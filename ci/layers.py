"""Build the Lean modules of a source tree that has no Lake project, in import order.

Usage: python3 -B ci/layers.py <layers file> <source dir> <output dir> <target module>
           [--full-path DIR]... [--prebuilt DIR]... [--heights LO:HI] [--no-full] [--shard I/N]
           [--jobs N] [--heavy-jobs N] [--heavy-size BYTES] [--heavy-prefix P]...
           [--min-free-mb MB] [--log FILE] [--plan-only]

Each line of the layers file is "<source root, relative to the source dir> [lean option]...".
Module A.B is the file A/B.lean under exactly one source root; it is compiled with
  lean -R <source root> <lean options> -o <output dir>/A/B.olean <source root>/A/B.lean
after every local module it imports. LEAN_PATH is the output dir and the --prebuilt dirs, plus
the --full-path directories (Mathlib and other prebuilt libraries) for modules whose imports
reach a module that is neither local nor part of the toolchain (Init, Std, Lean, Lake).

Only the import closure of the target is considered. One job may build part of it (--heights,
--no-full, --shard; the split depends only on the sources) if the modules it imports from the
other parts are in the --prebuilt dirs.

At most --jobs modules compile at once, at most --heavy-jobs of them "heavy" (at least
--heavy-size bytes of source, a name with a --heavy-prefix, or needing the full path), and a
module starts only while the machine has --min-free-mb of memory available. A per-module log of
seconds, peak memory and output is written to --log (default <output dir>/../layers-build.txt).
Any compiler error, or any message that mentions sorry, fails the build.
"""
import argparse
import os
import pathlib
import re
import subprocess
import sys
import threading
import time

ap = argparse.ArgumentParser()
ap.add_argument("layers")
ap.add_argument("src", type=pathlib.Path)
ap.add_argument("out", type=pathlib.Path)
ap.add_argument("target")
ap.add_argument("--full-path", action="append", default=[])
ap.add_argument("--prebuilt", action="append", default=[], type=pathlib.Path,
                help="directory of modules built by earlier jobs")
ap.add_argument("--jobs", type=int, default=4)
ap.add_argument("--heavy-jobs", type=int, default=2)
ap.add_argument("--heavy-size", type=int, default=400_000)
ap.add_argument("--heavy-prefix", action="append", default=[])
ap.add_argument("--min-free-mb", type=int, default=0,
                help="start a module only while MemAvailable is at least this much")
ap.add_argument("--log", type=pathlib.Path, default=None)
ap.add_argument("--heights", default="0:1000000",
                help="LO:HI, build only the modules that do not reach a non-local import whose "
                     "height (longest import chain to a leaf) is in this range, plus every module "
                     "that does, unless --no-full")
ap.add_argument("--no-full", action="store_true")
ap.add_argument("--shard", default="0/1", help="I/N, build every N-th selected module from I")
ap.add_argument("--plan-only", action="store_true", help="print the closure and stop")
args = ap.parse_args()

roots = []
for line in open(args.layers, encoding="utf-8"):
    parts = line.split()
    if parts and not parts[0].startswith("#"):
        roots.append((args.src / parts[0], parts[1:]))

mods = {}
for root, opts in roots:
    for f in sorted(root.rglob("*.lean")):
        name = ".".join(f.relative_to(root).with_suffix("").parts)
        if name in mods:
            sys.exit(f"FAIL module {name} occurs under two source roots")
        mods[name] = (root, opts, f)

CORE = {"Init", "Std", "Lean", "Lake"}  # shipped with the toolchain
IMPORT = re.compile(r"^(?:public\s+|private\s+)?(?:meta\s+)?import\s+(?:all\s+)?(.*)$")


def imports(path):
    """Module names in the header of a Lean file (up to the first command)."""
    found, depth = [], 0
    for line in open(path, encoding="utf-8"):
        s = line.strip()
        if depth:
            depth += s.count("/-") - s.count("-/")
            continue
        if not s or s.startswith("--"):
            continue
        if s.startswith("/-"):
            depth = s.count("/-") - s.count("-/")
            continue
        if s in ("prelude", "module"):
            continue
        m = IMPORT.match(s)
        if not m:
            break
        found += m.group(1).split("--")[0].split()
    return found


deps, external, todo = {}, set(), [args.target]
while todo:
    m = todo.pop()
    if m in deps:
        continue
    if m not in mods:
        sys.exit(f"FAIL target or import {m} is not a local module")
    deps[m] = []
    for d in imports(mods[m][2]):
        if d in mods:
            deps[m].append(d)
            todo.append(d)
        else:
            external.add(d)
            if d.split(".")[0] not in CORE:
                deps[m].append(None)

full = {}


def needs_full(m):
    if m not in full:
        full[m] = any(d is None or needs_full(d) for d in deps[m])
    return full[m]


sys.setrecursionlimit(20000)
for m in deps:
    needs_full(m)
    deps[m] = [d for d in deps[m] if d is not None]
print(f"{len(deps)} local modules in the closure of {args.target}; "
      f"{sum(full.values())} reach a non-local import; external roots: "
      f"{sorted({e.split('.')[0] for e in external})}", flush=True)

height = {}


def get_height(m):
    if m not in height:
        height[m] = 1 + max((get_height(d) for d in deps[m]), default=-1)
    return height[m]


lo, hi = map(int, args.heights.split(":"))
shard, shards = map(int, args.shard.split("/"))
chosen = sorted(m for m in deps
                if (lo <= get_height(m) <= hi and not full[m]) or (full[m] and not args.no_full))
mine = set(chosen[shard::shards])
print(f"this job: {len(mine)} modules (heights {lo}:{hi}, {'no ' if args.no_full else ''}"
      f"modules that reach a non-local import, shard {shard}/{shards})", flush=True)


def olean_of(m, base=None):
    return (base or args.out) / pathlib.Path(*m.split(".")).with_suffix(".olean")


missing = sorted({d for m in mine for d in deps[m] if d not in mine
                  and not any(olean_of(d, b).is_file() for b in [args.out, *args.prebuilt])})
if args.plan_only:
    sys.exit(0)
if missing:
    sys.exit(f"FAIL {len(missing)} imported module(s) are neither built here nor prebuilt: "
             f"{missing[:10]}")
args.out.mkdir(parents=True, exist_ok=True)
log_path = args.log or args.out.parent / "layers-build.txt"
log = open(log_path, "w", encoding="utf-8")
lock = threading.Condition()
done, running, failed = set(), {}, []
waiting = {m: set(deps[m]) & mine for m in mine}
started = time.time()


size = {m: mods[m][2].stat().st_size for m in mine}


def heavy(m):
    return full[m] or size[m] >= args.heavy_size or m.startswith(tuple(args.heavy_prefix))


def free_mb():
    for line in open("/proc/meminfo"):
        if line.startswith("MemAvailable:"):
            return int(line.split()[1]) // 1024
    return 1 << 30


def compile_one(m):
    root, opts, f = mods[m]
    olean = olean_of(m)
    olean.parent.mkdir(parents=True, exist_ok=True)
    path = [str(args.out), *map(str, args.prebuilt)] + (args.full_path if full[m] else [])
    env = dict(os.environ, LEAN_PATH=":".join(path))
    t0 = time.time()
    proc = subprocess.Popen(["lean", "-R", str(root), *opts, "-o", str(olean), str(f)],
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT, env=env)
    out = proc.stdout.read().decode("utf-8", "replace")
    _, status, usage = os.wait4(proc.pid, 0)
    proc.returncode = os.waitstatus_to_exitcode(status)
    secs = time.time() - t0
    bad = proc.returncode != 0 or re.search(r"(^|:)\s*error:|sorry", out, re.M)
    with lock:
        log.write(f"{'FAIL' if bad else 'ok'} {m} {secs:.1f}s {usage.ru_maxrss // 1024}MB "
                  f"rc={proc.returncode}\n")
        if out.strip():
            log.write("".join("    " + l + "\n" for l in out.strip().splitlines()))
        log.flush()
        del running[m]
        if bad:
            failed.append(m)
            print(f"FAIL {m} (exit {proc.returncode})\n{out}", flush=True)
        else:
            done.add(m)
            if len(done) % 100 == 0 or len(done) == len(mine):
                print(f"{len(done)}/{len(mine)} built after {time.time() - started:.0f}s",
                      flush=True)
        lock.notify_all()


# Modules are started one at a time, at least half a second apart, so that the memory reading
# includes the modules started just before.
last_start = 0.0
with lock:
    while len(done) < len(mine) and not failed:
        ready = sorted((m for m, w in waiting.items()
                        if m not in done and m not in running and w <= done),
                       key=lambda m: -size[m])
        if not running and not ready:
            sys.exit("FAIL import cycle: no module can be built")
        n_heavy = sum(1 for r in running if heavy(r))
        pick = next((m for m in ready
                     if not (heavy(m) and n_heavy >= args.heavy_jobs)), None)
        roomy = not running or free_mb() >= args.min_free_mb
        if (pick and len(running) < args.jobs and roomy
                and time.time() - last_start >= 0.5):
            running[pick] = True
            last_start = time.time()
            threading.Thread(target=compile_one, args=(pick,), daemon=True).start()
        else:
            lock.wait(timeout=0.25)
    while running:
        lock.wait()
log.close()
if failed:
    sys.exit(f"FAIL {len(failed)} module(s) did not compile: {failed}")
print(f"PASS built {len(done)} modules in {time.time() - started:.0f}s (log: {log_path})")
