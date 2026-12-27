#!/usr/bin/env python3
"""Measure and serialize the official Lean compiler, or audit the resulting local inventory."""
import fcntl
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import time

ROOTS = {"E99Hoop": 1035, "Erdos99Lean": 88, "Reduction": 5, "SkeletonChain": 10}


def require(ok, message):
    if not ok:
        raise SystemExit("FAIL " + str(message))


def digest(path):
    with open(path, "rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def emit(path, row):
    with open(path, "a", encoding="utf-8") as f:
        print(json.dumps(row, separators=(",", ":"), sort_keys=True), file=f, flush=True)


def compiler():
    # Keep stdout and stderr intact for Lake's JSON protocol. The real compiler
    # inherits the lock in case its parent is interrupted at a job boundary.
    home = Path(os.environ["SERIAL99_HOME"])
    src = home / "src"
    lean = home / "toolchain/bin/lean"
    args = sys.argv[1:]
    with open(home / "compiler.lock", "a") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        row = dict(job=os.environ["SERIAL99_JOB"], pid=os.getpid(), start_ns=time.time_ns())
        for arg in args:
            if arg.endswith(".lean"):
                path = Path(arg).resolve()
                if path.is_relative_to(src):
                    row["file"] = str(path.relative_to(src))
                    if row["file"].split("/")[0] in ROOTS:
                        row["source_sha256"] = digest(path)
        key = home / "compiler.jsonl"
        emit(key, dict(row, event="start"))
        child = subprocess.Popen([str(lean), *args], pass_fds=(lock.fileno(),))
        _, status, usage = os.wait4(child.pid, 0)
        child.returncode = os.waitstatus_to_exitcode(status)
        row.update(event="end", end_ns=time.time_ns(), rc=child.returncode,
                   maxrss_kib=usage.ru_maxrss if sys.platform != "darwin" else usage.ru_maxrss // 1024)
        if "source_sha256" in row and child.returncode == 0 and "-o" in args:
            obj = Path(args[args.index("-o") + 1])
            row["olean_sha256"] = digest(obj)
        emit(key, row)
        return child.returncode if child.returncode >= 0 else 128 - child.returncode


def inventory(src):
    manifest = src / "SHA256SUMS"
    require(digest(manifest) == "56f873cfd5c42664297964efe0162a11d916626f3e7eb70f85813d9faa329f51",
            "source manifest digest")
    expected = dict(line.split("  ", 1)[::-1] for line in manifest.read_text().splitlines())
    project = {}
    for stem, count in ROOTS.items():
        paths = sorted((src / stem).rglob("*.lean"))
        require(len(paths) == count, (stem, len(paths), count))
        for path in paths:
            name = str(path.relative_to(src))
            require(not path.is_symlink() and digest(path) == expected.get(name), name)
            project[name] = expected[name]
    return project


def audit(mode):
    src = Path.cwd()
    project = inventory(src)
    if mode == "sources":
        print(f"PASS {len(project)} pinned project sources {ROOTS}")
        return
    require(mode in ("status", "complete"), mode)
    home = Path(os.environ["SERIAL99_HOME"])
    folder = Path(os.environ["SERIAL99_LOG"])
    events = home / "compiler.jsonl"
    built = {}
    for line in events.read_text().splitlines():
        x = json.loads(line)
        name = x.get("file")
        if x["event"] == "end" and name in project and "olean_sha256" in x:
            require(x["source_sha256"] == project[name], name)
            built[name] = x
    objroot = src / ".lake/build/lib/lean"
    objects = {str(f.relative_to(objroot).with_suffix(".lean")): f
               for f in objroot.rglob("*.olean")}
    verified = {}
    with open(folder / "inventory.tsv", "w", encoding="utf-8") as f:
        print("file\tsha256\tjob\tseconds\tmaxrss_KiB\tolean_sha256\tstate", file=f)
        for name, sha in project.items():
            row = built.get(name)
            if row and name in objects and digest(objects[name]) == row["olean_sha256"]:
                verified[name] = row
                secs = (row["end_ns"] - row["start_ns"]) / 1e9
                print(name, sha, row["job"], round(secs, 2), row["maxrss_kib"],
                      row["olean_sha256"], "verified", sep="\t", file=f)
            else:
                print(name, sha, "", "", "", "", "pending", sep="\t", file=f)
    count = sum(x.startswith("E99Hoop/") for x in verified)
    print(f"COMPILER RECORDS + OUTPUT HASHES {len(verified)}/1138 ({count}/1035 E99Hoop)")
    for name in sorted(verified, key=lambda x: -verified[x]["maxrss_kib"])[:12]:
        print("maxRSS", verified[name]["maxrss_kib"], "KiB", name)
    if mode == "complete":
        require(set(project) == set(objects), "project .olean inventory mismatch")
        missing = sorted(project.keys() - verified.keys())
        require(not missing, f"missing successful compiler records or output hashes: {missing[:8]}")
        print("PASS all 1138 project outputs matched independently recorded compiler outputs")


if __name__ == "__main__":
    if Path(sys.argv[0]).name == "lean":
        sys.exit(compiler())
    audit(sys.argv[1])
