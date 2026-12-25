#!/usr/bin/env bash
# Re-run one cited Lean proof at its pinned commit and check it against formal-conjectures.
# Usage (from the repository root, on a GitHub Ubuntu runner): bash ci/replay.sh p640
# All settings come from pNNN/pin.env. Nothing here runs the cited repository's own scripts.
set -euo pipefail
P="$1"
ROOT="$(pwd)"
PDIR="$ROOT/$P"
# shellcheck source=/dev/null
source "$PDIR/pin.env"
LOGS="$ROOT/logs/$P"
mkdir -p "$LOGS/fc"
SRC="$RUNNER_TEMP/src"

echo "== 1. Cited source at its pinned commit"
git init -q "$SRC"
git -C "$SRC" fetch -q --depth 1 --no-tags "$SRC_REPO" "$SRC_SHA"
git -C "$SRC" checkout -q --detach FETCH_HEAD
test "$(git -C "$SRC" rev-parse HEAD)" = "$SRC_SHA"
cd "$SRC/$SRC_SUBDIR"
{
  echo "source $SRC_REPO at $SRC_SHA, directory $SRC_SUBDIR"
  sha256sum lean-toolchain lakefile.toml lake-manifest.json $SORRY_SCAN
} | tee "$LOGS/source.txt"
test "$(tr -d '[:space:]' < lean-toolchain)" = "leanprover/lean4:v$LEAN_VERSION"

echo "== 2. Official Lean release v$LEAN_VERSION (checksum pinned)"
bash "$ROOT/ci/install-lean.sh" "$LEAN_VERSION" "$LEAN_SHA256"
export PATH="$RUNNER_TEMP/toolchain/bin:$PATH"
lean --version | tee "$LOGS/toolchain.txt"
lean --version | grep -F "version $LEAN_VERSION"

echo "== 3. No sorry, admit or axiom declaration in the cited proof files"
if grep -nE '(^|[^A-Za-z_.])(sorry|admit)([^A-Za-z_]|$)|^\s*(private\s+|protected\s+)?axiom\s' $SORRY_SCAN; then
  echo "FAIL sorry, admit or axiom found"; exit 1
fi
echo "PASS no sorry, admit or axiom declaration in: $SORRY_SCAN" | tee "$LOGS/sorry-scan.txt"

echo "== 4. Pinned dependencies (Mathlib cache only; release tags of preferReleaseBuild packages removed)"
lake env true
python3 -B "$ROOT/ci/pins.py" | tee "$LOGS/pins.txt"
for d in .lake/packages/*/; do
  if grep -qsE 'preferReleaseBuild' "${d}lakefile.toml" "${d}lakefile.lean"; then
    echo "deleting release tags in $d"
    git -C "$d" tag -l | xargs -r git -C "$d" tag -d > /dev/null
  fi
done
lake exe cache get 2>&1 | tail -n 5

echo "== 5. Build: lake build $BUILD_TARGETS"
lake build $BUILD_TARGETS 2>&1 | tee "$LOGS/build.txt"

echo "== 6. Statement adapter and axiom reports"
lake env lean "$PDIR/FCAdapter.lean" 2>&1 | tee "$LOGS/adapter.txt"
python3 -B "$ROOT/ci/axioms.py" "$LOGS/adapter.txt" $AXIOM_REPORTS | tee "$LOGS/axioms.txt"

echo "== 7. Kernel replay with leanchecker"
for m in $CHECK_MODULES; do
  lake env leanchecker -v "$m" 2>&1 | tee "$LOGS/leanchecker-$m.txt"
  grep -Fq "replaying $m" "$LOGS/leanchecker-$m.txt"
done
echo "PASS leanchecker replayed: $CHECK_MODULES" | tee -a "$LOGS/axioms.txt"

echo "== 8. Copied text against formal-conjectures at $FC_SHA"
for f in $FC_FILES; do
  curl --fail --location --silent --show-error --retry 5 -o "$LOGS/fc/$(basename "$f")" \
    "https://raw.githubusercontent.com/google-deepmind/formal-conjectures/$FC_SHA/$f"
done
(cd "$LOGS/fc" && sha256sum ./*) | tee "$LOGS/fc-files.txt"
python3 -B "$ROOT/ci/fc_text.py" "$PDIR/FCAdapter.lean" "$LOGS/fc" | tee "$LOGS/fc-text.txt"
for f in ${FC_PACKAGE_SAME:-}; do
  cmp ".lake/packages/formal_conjectures/$f" "$LOGS/fc/$(basename "$f")"
  echo "PASS the built formal_conjectures package has the same $f as FC at $FC_SHA" | tee -a "$LOGS/fc-text.txt"
done

echo "ALL CHECKS PASSED for $P ($SRC_REPO at $SRC_SHA)" | tee "$LOGS/summary.txt"
