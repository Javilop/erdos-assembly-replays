"""Read the output of `lake env lean pNNN/FCAdapter.lean` and check its `#print axioms` reports.

Usage: python3 -B ci/axioms.py <adapter log> <constant> [<constant> ...]
Every named constant must have a report, and every report may use only propext,
Classical.choice and Quot.sound. Any error message, or any mention of sorryAx, fails.
"""
import re
import sys

STANDARD = {"propext", "Classical.choice", "Quot.sound"}
log = open(sys.argv[1], encoding="utf-8", errors="replace").read()
wanted = sys.argv[2:]
if re.search(r"(^|[\s:])error:", log, re.M) or "sorryAx" in log:
    sys.exit("FAIL the adapter log contains an error or sorryAx")
reports = {}
for m in re.finditer(r"'([^']+)' depends on axioms: \[([^\]]*)\]", log):
    reports[m.group(1)] = {a.strip() for a in m.group(2).split(",") if a.strip()}
for m in re.finditer(r"'([^']+)' does not depend on any axioms", log):
    reports[m.group(1)] = set()
bad = 0
for name in wanted:
    if name not in reports:
        print(f"FAIL no axiom report for {name}")
        bad += 1
        continue
    extra = reports[name] - STANDARD
    bad += bool(extra)
    shown = ", ".join(sorted(reports[name])) or "none"
    print(f"{'FAIL' if extra else 'PASS'} {name} depends on: {shown}")
if bad:
    sys.exit(1)
print("PASS only the standard axioms propext, Classical.choice and Quot.sound")
