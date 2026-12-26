#!/usr/bin/env bash
# Re-run a cited Lean proof that is a Lake project too large for one CI job (Erdős 99:
# HAClinton/erdos99-lean) at its pinned commit, and check it against formal-conjectures.
# Usage (from the repository root, on a GitHub Ubuntu runner; see .github/workflows/replay-99.yml):
#   bash ci/replay-chain.sh p99 prepare   source checks, statement check, then `lake build` until
#                                         the job's time budget runs out
#   bash ci/replay-chain.sh p99 build     continue the build left by the job before
#   bash ci/replay-chain.sh p99 final     finish the build (it must end without error), statement
#                                         adapter, axioms, leanchecker, formal-conjectures text
# Lake itself builds the project, as the authors' README says (`lake exe cache get`, `lake build`).
# A job stops Lake when its budget runs out; the files built so far (the project's and
# formal-conjectures') pass to the next job as an artifact ($RUNNER_TEMP/prev -> $RUNNER_TEMP/carry),
# and Lake there rebuilds only what is missing. A module stopped half-way has no trace file, so
# Lake builds it again. Only the last job must end with a complete, error-free build.
# Nothing here runs the cited repository's own scripts; its lakefile is declarative TOML.
set -euo pipefail
P="$1"
PHASE="$2"
ROOT="$(pwd)"
PDIR="$ROOT/$P"
# shellcheck source=/dev/null
source "$PDIR/pin.env"
LOGS="$ROOT/logs/$P/$PHASE"
mkdir -p "$LOGS"
SRC="$RUNNER_TEMP/src"
PREV="$RUNNER_TEMP/prev"
CARRY="$RUNNER_TEMP/carry"
DEADLINE=$(( $(date +%s) + BUILD_MINUTES * 60 ))

echo "== 0. Runner: free disk space, add a swap file, log memory every minute"
df -h / /mnt | tee "$LOGS/machine.txt"
sudo rm -rf /usr/share/dotnet /usr/local/lib/android /opt/ghc /usr/local/.ghcup \
  /opt/hostedtoolcache/CodeQL /usr/local/share/boost /usr/share/swift /usr/local/share/powershell \
  /usr/local/share/chromium /usr/lib/jvm /opt/microsoft /opt/google
sudo docker image prune --all --force > /dev/null 2>&1 || true
sudo swapoff -a || true
sudo rm -f /mnt/swapfile
free_g() { df --output=avail -BG "$1" | tail -n 1 | tr -dc '0-9'; }
if [ "$(stat -c %d /mnt)" != "$(stat -c %d /)" ] && [ "$(free_g /mnt)" -ge 40 ]; then
  SWAP=/mnt/swap99; SWAP_G=$(( $(free_g /mnt) - 4 ))
else
  SWAP=/swap99; SWAP_G=$(( $(free_g /) - 25 ))
fi
if [ "$SWAP_G" -gt "$SWAP_MAX_G" ]; then SWAP_G=$SWAP_MAX_G; fi
[ "$SWAP_G" -ge 16 ] || { echo "FAIL only ${SWAP_G} GB free for swap"; exit 1; }
sudo fallocate -l "${SWAP_G}G" "$SWAP"
sudo chmod 600 "$SWAP"
sudo mkswap "$SWAP" > /dev/null
sudo swapon "$SWAP"
{ nproc; free -m; swapon --show; df -h / /mnt; } | tee -a "$LOGS/machine.txt"
(
  set +eo pipefail
  while true; do
    {
      date -u +%T
      free -m | awk 'NR > 1 { print "  " $0 }'
      ps -eo rss=,etimes=,args= --sort=-rss | awk '$3 ~ /(^|\/)lean$/' | head -n 4 \
        | awk '{ printf "  %6d MB %6d s", $1 / 1024, $2; for (i = 4; i <= NF; i++) if ($i ~ /\.lean$/) printf " %s", $i; print "" }'
    } >> "$LOGS/memory.txt"
    sleep 60
  done
) > /dev/null 2>&1 &
MONITOR=$!
trap 'kill $MONITOR 2> /dev/null || true' EXIT

echo "== 1. Cited source at its pinned commit"
git init -q "$SRC"
git -C "$SRC" fetch -q --depth 1 --no-tags "$SRC_REPO" "$SRC_SHA"
git -C "$SRC" checkout -q --detach FETCH_HEAD
test "$(git -C "$SRC" rev-parse HEAD)" = "$SRC_SHA"
cd "$SRC"
test ! -e lakefile.lean
{
  echo "source $SRC_REPO at $SRC_SHA"
  sha256sum lean-toolchain lakefile.toml lake-manifest.json
} | tee "$LOGS/source.txt"
test "$(tr -d '[:space:]' < lean-toolchain)" = "leanprover/lean4:v$LEAN_VERSION"
sha256sum --check --quiet --strict "$SRC_SUMS"
echo "PASS all $(wc -l < "$SRC_SUMS") files match the author's manifest $SRC_SUMS" | tee -a "$LOGS/source.txt"
echo "$(find $SCAN_DIRS -name '*.lean' | wc -l) Lean files under $SCAN_DIRS" | tee -a "$LOGS/source.txt"

echo "== 2. Official Lean release v$LEAN_VERSION (checksum pinned)"
bash "$ROOT/ci/install-lean.sh" "$LEAN_VERSION" "$LEAN_SHA256"
export PATH="$RUNNER_TEMP/toolchain/bin:$PATH"
lean --version | tee "$LOGS/toolchain.txt"
lean --version | grep -F "version $LEAN_VERSION"

if [ "$PHASE" = prepare ]; then
  echo "== 3. No sorry, admit, axiom declaration or way round the kernel in the cited Lean files"
  # The only matches allowed are the lines in $P/scan-expected.txt (comments), exactly.
  grep -rnE '(^|[^A-Za-z_.])(sorry|admit)([^A-Za-z_]|$)|^\s*(private\s+|protected\s+)?axiom\s|native_decide|implemented_by|@\[extern|\bunsafe\b|csimp|ofReduceBool|reduceBool|skipKernelTC|run_cmd|run_tac|#eval|^\s*(local\s+|scoped\s+)?(elab|macro|syntax|macro_rules|elab_rules|initialize|builtin_initialize)\b|^import Lean\b' \
    --include='*.lean' $SCAN_DIRS | sort > "$LOGS/scan-matches.txt" || true
  if ! diff "$PDIR/scan-expected.txt" "$LOGS/scan-matches.txt"; then
    echo "FAIL sorry, admit, axiom or a way round the kernel found"; exit 1
  fi
  cat "$LOGS/scan-matches.txt"
  echo "PASS no sorry, admit, axiom, native_decide, implemented_by, extern, unsafe, csimp, reduceBool, #eval or custom elaborator in the Lean files under $SCAN_DIRS (only the comment line(s) above match)" \
    | tee "$LOGS/scan.txt"
fi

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
FCPKG=.lake/packages/formal_conjectures
echo "$FC_PIN_FILE_SHA256  $FCPKG/FormalConjectures/ErdosProblems/99.lean" | sha256sum --check --strict
if [ "$PHASE" != prepare ]; then
  echo "== 4b. Files built by the jobs before (artifact)"
  ls -la "$PREV"
  zstd -dcq "$PREV/build.tar.zst" | tar -xf -
  echo "restored $(find .lake/build -name '*.olean' | wc -l) project modules" | tee "$LOGS/restored.txt"
fi

# build <threads> <targets...>: run Lake, at most <threads> files at a time, until the job's
# deadline. Sets BUILD_RC (0: the build ended without error; 124: stopped at the deadline).
build() {
  local threads="$1"; shift
  local mins=$(( (DEADLINE - $(date +%s)) / 60 ))
  BUILD_RC=0
  if [ "$mins" -lt 5 ]; then BUILD_RC=124; return 0; fi
  echo "lake build $* (LEAN_NUM_THREADS=$threads, at most $mins min)" | tee -a "$LOGS/build.txt"
  LEAN_NUM_THREADS="$threads" timeout --signal=INT --kill-after=120 "${mins}m" lake build "$@" \
    2>&1 | tee -a "$LOGS/build.txt" || BUILD_RC=$?
  pkill -KILL -x lean 2> /dev/null || true
  echo "lake build exit $BUILD_RC" | tee -a "$LOGS/build.txt"
}

# build_all: lake build of everything until the deadline; if it fails before the deadline (a file
# killed for lack of memory, say), once more with one file at a time.
build_all() {
  build "$THREADS"
  if [ "$BUILD_RC" != 0 ] && [ "$BUILD_RC" != 124 ]; then
    echo "NOTE lake build failed (exit $BUILD_RC); once more with one file at a time" | tee -a "$LOGS/build.txt"
    build 1
  fi
}

# save: pass the project's and the dependencies' built files (Mathlib's come from its cache) on.
save() {
  local dirs=()
  for d in .lake/build .lake/packages/*/.lake/build; do
    case "$d" in .lake/packages/mathlib/*) ;; *) [ -d "$d" ] && dirs+=("$d") ;; esac
  done
  mkdir -p "$CARRY"
  tar -cf - "${dirs[@]}" | zstd -q -T0 -3 -o "$CARRY/build.tar.zst"
  { echo "saved: ${dirs[*]}"; ls -la "$CARRY"; df -h /; } | tee "$LOGS/saved.txt"
}

case "$PHASE" in
prepare)
  echo "== 5a. Statement check: the current formal-conjectures text against the pinned constant"
  build "$BASE_THREADS" +Erdos99Lean.Defs
  [ "$BUILD_RC" = 0 ] || { echo "FAIL could not build formal-conjectures' 99.lean"; exit 1; }
  lake env lean "$PDIR/FCStatement.lean" 2>&1 | tee "$LOGS/statement.txt"
  python3 -B "$ROOT/ci/axioms.py" "$LOGS/statement.txt" FCStatement99.statement_iff_pinned \
    | tee -a "$LOGS/statement.txt"
  echo "== 5b. Build: the $(wc -l < "$PDIR/$BASE_MODULES") modules of height 0 to 25 in the import graph"
  mapfile -t base < "$PDIR/$BASE_MODULES"
  for m in "${base[@]}"; do
    [[ "$m" =~ ^[A-Za-z][A-Za-z0-9_.]*$ ]] || { echo "FAIL bad module name: $m"; exit 1; }
  done
  build "$BASE_THREADS" "${base[@]/#/+}"
  echo "== 5c. Build: lake build (all of E99Hoop), until the deadline"
  build_all
  save
  ;;
build)
  echo "== 5. Build: lake build (all of E99Hoop), continued, until the deadline"
  build_all
  save
  ;;
final)
  echo "== 5. Build: lake build (all of E99Hoop); it must end without error"
  build_all
  if [ "$BUILD_RC" != 0 ]; then
    echo "FAIL lake build did not end without error (exit $BUILD_RC)"; exit 1
  fi
  build "$THREADS"
  [ "$BUILD_RC" = 0 ]
  echo "PASS lake build: every one of the $(find .lake/build -name '*.olean' | wc -l) modules of the project is built and up to date" \
    | tee -a "$LOGS/build.txt"

  echo "== 6. Statement adapter and axiom reports"
  lake env lean "$PDIR/FCAdapter.lean" 2>&1 | tee "$LOGS/adapter.txt"
  python3 -B "$ROOT/ci/axioms.py" "$LOGS/adapter.txt" $AXIOM_REPORTS | tee "$LOGS/axioms.txt"

  echo "== 7. Kernel replay with leanchecker"
  replayed=""
  for m in $CHECK_MODULES; do
    rc=0
    lake env leanchecker -v "$m" > "$LOGS/leanchecker-$m.txt" 2>&1 || rc=$?
    cat "$LOGS/leanchecker-$m.txt"
    if [ "$rc" -eq 0 ] && grep -Fq "replaying $m" "$LOGS/leanchecker-$m.txt"; then
      replayed="$replayed $m"
    else
      echo "FAIL leanchecker exit $rc on $m"; exit 1
    fi
  done
  echo "PASS leanchecker replayed:$replayed" | tee -a "$LOGS/axioms.txt"

  echo "== 8. Copied text against formal-conjectures at $FC_SHA"
  mkdir -p "$LOGS/fc" "$LOGS/fc-pin"
  for f in $FC_FILES; do
    curl --fail --location --silent --show-error --retry 5 -o "$LOGS/fc/$(basename "$f")" \
      "https://raw.githubusercontent.com/google-deepmind/formal-conjectures/$FC_SHA/$f"
    curl --fail --location --silent --show-error --retry 5 -o "$LOGS/fc-pin/$(basename "$f")" \
      "https://raw.githubusercontent.com/google-deepmind/formal-conjectures/$FC_PIN_SHA/$f"
  done
  (cd "$LOGS/fc" && sha256sum ./*) | tee "$LOGS/fc-files.txt"
  python3 -B "$ROOT/ci/fc_text.py" "$PDIR/FCAdapter.lean" "$LOGS/fc" | tee "$LOGS/fc-text.txt"
  python3 -B "$ROOT/ci/fc_text.py" "$PDIR/FCStatement.lean" "$LOGS/fc" | tee -a "$LOGS/fc-text.txt"
  cmp "$FCPKG/FormalConjectures/ErdosProblems/99.lean" "$LOGS/fc-pin/99.lean"
  echo "PASS the built formal_conjectures package has the same 99.lean as formal-conjectures at $FC_PIN_SHA" \
    | tee -a "$LOGS/fc-text.txt"
  { echo "99.lean, $FC_PIN_SHA (built) against $FC_SHA (copied):"
    diff "$LOGS/fc-pin/99.lean" "$LOGS/fc/99.lean" || true; } | tee -a "$LOGS/fc-text.txt"
  echo "ALL CHECKS PASSED for $P ($SRC_REPO at $SRC_SHA)" | tee "$LOGS/summary.txt"
  ;;
*)
  echo "unknown phase $PHASE"; exit 1
  ;;
esac
