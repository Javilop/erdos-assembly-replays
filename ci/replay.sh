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
  sha256sum lean-toolchain lakefile.toml lake-manifest.json
} | tee "$LOGS/source.txt"
test "$(tr -d '[:space:]' < lean-toolchain)" = "leanprover/lean4:v$LEAN_VERSION"
# Optional: proof files that live in a second repository (a submission that is compiled inside a
# formal-conjectures checkout). Each line of pNNN/added.txt is "<sha256> <path in ADD_REPO> <destination>".
# Files are fetched by the full commit SHA ADD_SHA and must match the pinned SHA-256.
if [ -n "${ADD_REPO:-}" ]; then
  echo "== 1b. Files from $ADD_REPO at $ADD_SHA (SHA-256 pinned in $P/added.txt)"
  while read -r sum from dest; do
    for x in "$from" "$dest"; do
      [[ "$x" =~ ^[A-Za-z0-9_][A-Za-z0-9_./-]*$ && "$x" != *..* ]] || { echo "FAIL bad path in added.txt: $x"; exit 1; }
    done
    mkdir -p "$(dirname "$dest")"
    curl --fail --location --silent --show-error --retry 5 -o "$dest" \
      "https://raw.githubusercontent.com/$ADD_REPO/$ADD_SHA/$from"
    echo "$sum  $dest" | sha256sum --check --strict
    echo "$dest <- $ADD_REPO at $ADD_SHA: $from"
  done < "$PDIR/added.txt" | tee "$LOGS/added.txt"
fi
# Optional: a library declaration appended to the lakefile, as the cited project's own checker does.
if [ -n "${LAKEFILE_APPEND:-}" ]; then
  printf '\n%s\n' "$LAKEFILE_APPEND" >> lakefile.toml
  { echo "appended to lakefile.toml:"; echo "$LAKEFILE_APPEND"; } | tee -a "$LOGS/source.txt"
fi
sha256sum $SORRY_SCAN | tee -a "$LOGS/source.txt"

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
# A kernel rejection always fails the job. If pin.env sets LEANCHECKER_CRASH_OK=1, a crash of the
# leanchecker process itself (killed by a signal) is reported as a NOTE instead.
# leanchecker replays every module whose name starts with the name it is given.
# An entry "X.*" stands for every built module strictly below X. Modules are replayed one per
# process, LEANCHECKER_JOBS (default 1) processes at a time: a single leanchecker given many modules
# replays them all in parallel, which ran out of memory on the runner for the 53 modules of #713 (i).
modules=""
set -f  # "X.*" is not a file pattern here
for m in $CHECK_MODULES; do
  case "$m" in
    *.\*)
      d=".lake/build/lib/lean/$(echo "${m%.\*}" | tr . /)"
      test -d "$d"
      modules="$modules $(cd .lake/build/lib/lean && find "${d#.lake/build/lib/lean/}" -name '*.olean' \
        | sed 's/\.olean$//' | tr / . | sort | tr '\n' ' ')" ;;
    *) modules="$modules $m" ;;
  esac
done
set +f
echo "replaying $(echo $modules | wc -w) module(s), ${LEANCHECKER_JOBS:-1} at a time"
: > "$LOGS/leanchecker-exit.txt"
printf '%s\n' $modules | xargs -P "${LEANCHECKER_JOBS:-1}" -I{} bash -c \
  'rc=0; lake env leanchecker -v "$1" > "$2/leanchecker-$1.txt" 2>&1 || rc=$?; echo "$1 $rc" >> "$2/leanchecker-exit.txt"' \
  _ {} "$LOGS"
replayed=""
for m in $modules; do
  rc="$(awk -v m="$m" '$1 == m { print $2 }' "$LOGS/leanchecker-exit.txt")"
  cat "$LOGS/leanchecker-$m.txt"
  if [ "$rc" -eq 0 ] && grep -Fq "replaying $m" "$LOGS/leanchecker-$m.txt"; then
    replayed="$replayed $m"
  elif [ "$rc" -ge 128 ] && [ "${LEANCHECKER_CRASH_OK:-0}" = 1 ]; then
    echo "NOTE leanchecker crashed on $m (exit $rc, signal $((rc - 128))); this is a crash of the tool, not a kernel rejection" | tee -a "$LOGS/axioms.txt"
    free -m || true
  else
    echo "FAIL leanchecker exit $rc on $m"; exit 1
  fi
done
test -n "$replayed"
echo "PASS leanchecker replayed:$replayed" | tee -a "$LOGS/axioms.txt"

if [ -z "${FC_FILES:-}" ]; then
  echo "== 8. NOTE formal-conjectures has no file for this problem: $P/FCAdapter.lean records the statement checked" \
    | tee "$LOGS/fc-text.txt"
else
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
fi

echo "ALL CHECKS PASSED for $P ($SRC_REPO at $SRC_SHA)" | tee "$LOGS/summary.txt"
