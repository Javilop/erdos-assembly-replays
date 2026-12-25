"""Check that every dependency checked out by Lake is at the revision pinned in lake-manifest.json.

Run in the root of the cited Lean project after `lake env true`.
"""
import json
import pathlib
import subprocess
import sys

manifest = json.loads(pathlib.Path("lake-manifest.json").read_text())
packages_dir = pathlib.Path(manifest.get("packagesDir", ".lake/packages"))
bad = 0
for pkg in manifest["packages"]:
    if pkg.get("type") != "git":
        print(f"FAIL {pkg['name']}: unexpected package type {pkg.get('type')}")
        bad += 1
        continue
    path = packages_dir / pkg["name"]
    head = subprocess.run(["git", "-C", str(path), "rev-parse", "HEAD"],
                          capture_output=True, text=True).stdout.strip()
    ok = head == pkg["rev"]
    bad += not ok
    release = any("preferReleaseBuild" in (path / f).read_text(errors="replace")
                  for f in ("lakefile.toml", "lakefile.lean") if (path / f).exists())
    note = " (sets preferReleaseBuild: release tags will be deleted)" if release else ""
    print(f"{'PASS' if ok else 'FAIL'} {pkg['name']} {pkg['url']} at {head or 'missing'}"
          f" (manifest {pkg['rev']}){note}")
if bad:
    sys.exit(f"{bad} dependency pin(s) do not match lake-manifest.json")
print("PASS every dependency is at its manifest revision")
