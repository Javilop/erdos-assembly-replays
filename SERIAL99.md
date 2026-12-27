# Erdős 99 · one Lean compiler at a time

This is an independent **build procedure** for [Hunter Clinton's Lean proof at 9b6fb00](https://github.com/HAClinton/erdos99-lean/tree/9b6fb00edb36e2997ea757fab97ef02ad00e53ec).
Credit for the proof, its certificates and its dependencies remains with the
authors cited there. The procedure checks the same theorem and statements as
[the earlier replay](https://github.com/Javilop/erdos-assembly-replays/actions/runs/51940427802).
It adds serialization, per-process memory measurements and a complete inventory.

## Independent local run

Use an unprivileged account on a fresh x86-64 Linux machine, e.g. Ubuntu 24.04.
Use a reviewed checkout of this repository, with Python 3.11+, Bash, Git,
curl, GNU coreutils, grep, diff, tar, zstd, procps and util-linux. The commands
need outbound access to GitHub and Mathlib's ordinary cache. Run from the
checkout root. Choose a new private state directory on a volume with ample
free space, preferably at least 30 GiB excluding swap.

```bash
state="$(mktemp -d)/build"
printf 'Save this state path for resumption: %s\n' "$state"
bash ci/serial99.sh local "$state"
```

Local mode does not change swap, install system packages or require sudo.
For a dedicated low-memory machine, check available RAM, swap and any cgroup
limits first. On a 16 GiB host I recommend allowing 32–48 GiB of swap if
possible. The serial memory requirement will depend on the machine. A hard
container memory limit with swap disabled can still kill a single compiler.
One large certificate must fit. No proof file is split or rewritten.

To resume, supply the **same absolute path** and same checkout. Do not copy
another party's build into it. If you have an older build from a different
method, give this procedure a fresh path. To stop the main build at a
checkpoint, for example after a budget of four hours including setup, run

```bash
SERIAL99_MINUTES=240 bash ci/serial99.sh local "$state"
```

The cutoff applies to the main Lake invocation. A deadline returns 124 in
local mode. Repeating the command lets Lake validate its traces and redo
unfinished work. Ordinary compilation errors and out-of-memory exits are
failures. Diagnose those before resuming. Never treat a progress count or
a checkpoint as acceptance. The success marker is **ALL CHECKS PASSED for p99**.

## What is checked

1. The source commit and author's SHA256SUMS digest are fixed. Every listed
   file is checked. The project includes 1,035 E99Hoop modules and 103 more
   in Erdos99Lean, Reduction and SkeletonChain. The existing source scan and
   exception for one comment remain in force.
2. Lean 4.33.1 comes from the official Linux archive checked against the
   SHA-256 in [p99/pin.env](p99/pin.env). The package revisions must match
   lake-manifest.json. The script uses the Mathlib dependency cache. It
   checks that no project or formal-conjectures modules are already built
   in a new state before building them locally.
3. Lake checks the pinned formal-conjectures statement first. It then builds
   the whole project with one Lean thread requested. A second safeguard uses
   [Lake's installation override](https://github.com/leanprover/lean4/blob/v4.33.1/src/lake/Lake/Config/InstallPath.lean#L411-L428).
   The only changed entry in a temporary toolchain view is bin/lean. The
   [launcher](ci/serial99.py) holds an exclusive file lock for the lifetime
   of the unmodified official compiler and passes its arguments and output
   through. Lake retains control of imports, options, traces and diagnostics.
   This does not lower heartbeat limits, skip certificate evaluations or
   pre-supply the author's compiled files.
4. A second Lake build must complete. All 1,138 output names and hashes
   must match successful compiler records tied to the pinned source hashes.
   The source and dependency checks run again. The unwrapped toolchain checks
   FCAdapter99.fc_erdos_99, its definitional match, the axiom lists of that
   adapter and E99Hoop.erdos_99_final, and replays E99Hoop.Final with
   leanchecker. This last replay covers the final module using Lean’s own kernel.
   All earlier project modules are checked during the clean source build. Both statement text comparisons against the pinned versions
   of formal-conjectures remain part of the final checks.

## Memory records and the meaning of 813

The state directory retains compiler.jsonl, with a start record identifying
each source before compilation and an end record giving its exit status,
elapsed timestamps, peak resident set in KiB from wait4 and output hash when
applicable. If the machine stopped abruptly, inspect the last starts without
matching successful ends. Each run also writes a separate logs directory.
The inventory.tsv rows describe completed or pending files. memory.txt samples
host RAM and swap every 30 seconds. Per-process RSS includes shared mappings
and excludes swapped-out pages. Adding RSS across processes does not measure
total memory demand.

The previous public run's [prepare job](https://github.com/Javilop/erdos-assembly-replays/actions/runs/51940427802/job/160589492638)
used up to three concurrent compilers for the base and two for the rest.
The logs-99-prepare artifact sampled every minute. At 13:15:56 UTC on
26 December 2026, the machine reported 15,705 MiB RAM used and 24,579 MiB
swap used with Slim/W6/Tip/R073w and R072w running together. This was the
largest swap sample. A single observed RSS reached 13,552 MiB in
Slim/S04/Dat/A132p9. These are samples from the older parallel run.

Completion 813 among E99Hoop files in that run was Price.Coords, taking
5.9 seconds. Entry 813 by sorted source path is Slim/W6/Fast/A139q, a
different file. A count of 813 does not identify a failing module in a
different build. The new logs use names throughout, with no exception or
shortcut at 813.

## Optional hosted run

Manually dispatch [serial-99.yml](.github/workflows/serial-99.yml) from the
Actions tab. It uses four successive disposable hosted VMs with temporary
swap. Only jobs from this same run pass build state onward. The next job
checks the checkpoint against a digest exported by its predecessor. Logs
and the intermediate state are separate artifacts. Only the final job
can report success of the complete verification. The local recipe does
not download any of these artifacts.
