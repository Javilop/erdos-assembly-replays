"""Check that the formal-conjectures text copied into an adapter is verbatim.

Usage: python3 -B ci/fc_text.py <pNNN/FCAdapter.lean> <directory of fetched FC files>

The adapter marks two kinds of block:
  -- FC-VERBATIM-BEGIN <path>          ... -- FC-VERBATIM-END
      must occur in the FC file <path>, up to whitespace;
  -- FC-STATEMENT-BEGIN <path> <name>  ... -- FC-STATEMENT-END
      "theorem <name> :" + block + ":= by" must occur in <path>, up to whitespace.
The FC files were fetched by full commit SHA (see FC_SHA in pNNN/pin.env).
"""
import pathlib
import re
import sys


def norm(s):
    return " ".join(s.split())


adapter = pathlib.Path(sys.argv[1]).read_text(encoding="utf-8")
fc_dir = pathlib.Path(sys.argv[2])
pattern = re.compile(
    r"^-- FC-(VERBATIM|STATEMENT)-BEGIN (\S+)(?: (\S+))?\n(.*?)^-- FC-\1-END$",
    re.M | re.S)
blocks = list(pattern.finditer(adapter))
statements = 0
bad = 0
for m in blocks:
    kind, path, name, body = m.groups()
    fc = norm((fc_dir / pathlib.Path(path).name).read_text(encoding="utf-8"))
    if kind == "STATEMENT":
        statements += 1
        needle = norm(f"theorem {name} : {body} := by")
        label = f"statement of {name}"
    else:
        needle = norm(body)
        label = f"block starting {body.strip().splitlines()[0][:60]!r}"
    ok = needle in fc
    bad += not ok
    print(f"{'PASS' if ok else 'FAIL'} {label} is verbatim in {path}")
if not blocks or statements == 0:
    sys.exit("FAIL no FC-STATEMENT block found")
if bad:
    sys.exit(1)
print(f"PASS {len(blocks)} block(s) match formal-conjectures verbatim")
