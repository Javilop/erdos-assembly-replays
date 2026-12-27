#!/usr/bin/env bash
# From the repository root on x86_64 Linux:
# bash ci/serial99.sh local /absolute/path/to/a/new-private-directory
# Reuse only your own private directory to resume.
set -euo pipefail
umask 077
ROOT="$PWD"
PDIR="$ROOT/p99"
source "$PDIR/pin.env"
MODE=${1:?local or hosted}
JOB=${2:?private directory or hosted phase}
[[ "$(uname -sm)" == "Linux x86_64" ]]
python3 -c 'import sys; sys.exit(int(sys.version_info < (3,11)))'
unset LEAN_PATH LEAN_SRC_PATH LEAN_SYSROOT LEAN LAKE_OVERRIDE_LEAN LAKE_ARTIFACT_CACHE
export LEAN_NUM_THREADS=1 OMP_NUM_THREADS=1 MALLOC_ARENA_MAX=2
if [[ $MODE == local ]]; then
  [[ $JOB == /* && $JOB != / ]]
  HOME99=$JOB
  JOB=local
  MINUTES=${SERIAL99_MINUTES:-0}
  [[ $MINUTES =~ ^(0|[1-9][0-9]*)$ ]]
elif [[ $MODE == hosted && ${GITHUB_ACTIONS:-} == true && ${SERIAL99_HOSTED:-} == github-hosted ]]; then
  [[ $JOB =~ ^[1234]$ ]]
  HOME99="$RUNNER_TEMP/serial99"
  MINUTES=300
else
  echo "Use local mode outside a hosted GitHub runner" >&2
  exit 1
fi
DEADLINE=$(( $(date +%s) + MINUTES * 60 ))
if [[ ! -e $HOME99 ]]; then
  mkdir -m 700 "$HOME99"
  printf '%s\n' "$SRC_SHA" > "$HOME99/serial99.state"
fi
[[ -d $HOME99 && ! -L $HOME99 && $(cat "$HOME99/serial99.state") == "$SRC_SHA" ]]
cd -P "$HOME99"
HOME99="$PWD"
exec 9>"session.lock"
flock -n 9 || { echo "A build already owns this directory"; exit 1; }
SRC="$HOME99/src"
if [[ $MODE == local ]]; then
  LOGS=$(mktemp -d "$HOME99/logs.XXXXXX")
else
  LOGS="$ROOT/logs/serial99-$JOB"
  mkdir -p "$LOGS"
  # Only on a disposable hosted VM. Leave existing swap and installed tools alone.
  free_g=$(df --output=avail -B1G "$RUNNER_TEMP" | tail -1)
  gb=$(( free_g - 30 ))
  (( gb <= SWAP_MAX_G )) || gb=$SWAP_MAX_G
  (( gb >= 20 )) || { echo "Insufficient temporary disk for hosted swap"; exit 1; }
  swap=$(mktemp "$RUNNER_TEMP/serial99.swap.XXXXXX")
  fallocate -l "${gb}G" "$swap"
  chmod 600 "$swap"
  sudo mkswap "$swap"
  sudo swapon "$swap"
fi
export SERIAL99_HOME="$HOME99" SERIAL99_LOG="$LOGS" SERIAL99_JOB="$JOB"
echo "Logs: $LOGS"
{ date -u; df -h .; free -m; cat /proc/swaps; } | tee "$LOGS/runner.txt"
(
  while :; do
    date -u +%FT%TZ
    free -m
    if [[ $MODE == hosted ]]; then ps -C lean -o pid=,rss=,etimes=,comm= || :; fi
    sleep 30
  done
) > "$LOGS/memory.txt" 2>&1 &
monitor=$!
finish() {
  local rc=$?
  kill "$monitor" 2>/dev/null || :
  if [[ -f $HOME99/compiler.jsonl ]]; then cp "$HOME99/compiler.jsonl" "$LOGS/"; fi
  exit "$rc"
}
trap finish EXIT
if [[ ! -e $SRC ]]; then
  stage=$(mktemp -d "$HOME99/checkout.XXXXXX")
  git init -q "$stage"
  git -C "$stage" fetch -q --depth 1 --no-tags "$SRC_REPO" "$SRC_SHA"
  git -C "$stage" checkout -q --detach FETCH_HEAD
  mv "$stage" "$SRC"
fi
cd "$SRC"
check_source() {
  [[ $(git rev-parse HEAD) == "$SRC_SHA" && ! -e lakefile.lean ]] || return 1
  git diff --exit-code HEAD -- . || return 1
  [[ $(tr -d '[:space:]' < lean-toolchain) == "leanprover/lean4:v$LEAN_VERSION" ]] || return 1
  python3 -B "$ROOT/ci/serial99.py" sources || return 1
  sha256sum --check --quiet --strict "$SRC_SUMS" || return 1
  echo "PASS all $(wc -l < "$SRC_SUMS") source hashes at $SRC_SHA"
}
check_source | tee "$LOGS/source.txt"
echo "== 3. No sorry, admit, axiom declaration or way round the kernel in the cited Lean files"
# The only matches allowed are the lines in $P/scan-expected.txt (comments), exactly.
grep -rnE '(^|[^A-Za-z_.])(sorry|admit)([^A-Za-z_]|$)|^\s*(private\s+|protected\s+)?axiom\s|native_decide|implemented_by|@\[extern|\bunsafe\b|csimp|ofReduceBool|reduceBool|skipKernelTC|run_cmd|run_tac|#eval|^\s*(local\s+|scoped\s+)?(elab|macro|syntax|macro_rules|elab_rules|initialize|builtin_initialize)\b|^import Lean\b' \
  --include='*.lean' $SCAN_DIRS | sort > "$LOGS/scan-matches.txt"
if ! diff "$PDIR/scan-expected.txt" "$LOGS/scan-matches.txt"; then
  echo "FAIL sorry, admit, axiom or a way round the kernel found"; exit 1
fi
cat "$LOGS/scan-matches.txt"
echo "PASS no sorry, admit, axiom, native_decide, implemented_by, extern, unsafe, csimp, reduceBool, #eval or custom elaborator in the Lean files under $SCAN_DIRS (only the comment line(s) above match)" \
  | tee "$LOGS/scan.txt"

if [[ ! -d $HOME99/toolchain ]]; then
  # The existing installer receives a fresh private directory.
  stage=$(mktemp -d "$HOME99/install.XXXXXX")
  RUNNER_TEMP="$stage" bash "$ROOT/ci/install-lean.sh" "$LEAN_VERSION" "$LEAN_SHA256"
  mv "$stage/toolchain" "$HOME99/toolchain"
fi
export PATH="$HOME99/toolchain/bin:$PATH"
lean --version | tee "$LOGS/toolchain.txt"
grep -F "version $LEAN_VERSION" "$LOGS/toolchain.txt"
echo "== 4. Pinned dependencies (Mathlib cache only; release tags of preferReleaseBuild packages removed)"
lake env true
python3 -B "$ROOT/ci/pins.py" | tee "$LOGS/pins.txt"
for d in .lake/packages/*/; do
  [[ ! -L "${d%/}" && $(realpath "$d") == "$SRC"/.lake/packages/* && $(git -C "$d" rev-parse --show-toplevel) == "$(realpath "$d")" ]] || exit 1
  if grep -qsE 'preferReleaseBuild' "${d}lakefile.toml" "${d}lakefile.lean"; then
    echo "deleting release tags in $d"
    git -C "$d" tag -l | xargs -r git -C "$d" tag -d > /dev/null
  fi
done
if [[ ! -f $HOME99/deps.ready ]]; then
  lake exe cache get 2>&1 | tail -n 5
  for path in .lake/build .lake/packages/formal_conjectures/.lake/build; do
    if [[ -d $path && -n $(find "$path" -name '*.olean' -print -quit) ]]; then
      echo "Unexpected project or formal-conjectures outputs before source compilation"
      exit 1
    fi
  done
  touch "$HOME99/deps.ready"
fi
FCPKG=.lake/packages/formal_conjectures
echo "$FC_PIN_FILE_SHA256  $FCPKG/FormalConjectures/ErdosProblems/99.lean" | sha256sum --check --strict
if [[ $MODE == hosted && $JOB != 1 ]]; then
  PREV="$RUNNER_TEMP/prev"
  (cd "$PREV"
   echo "$SERIAL99_PREVIOUS  SHA256SUMS" | sha256sum --strict -c -
   sha256sum --strict -c SHA256SUMS)
  zstd -dcq "$PREV/build.tar.zst" | tar --no-same-owner -xf -
  cp "$PREV/compiler.jsonl" "$HOME99/"
fi

# Give Lake an alternate Lean installation root. Only bin/lean is different.
# It takes a file lock, forwards all arguments unchanged to the original
# release, waits for it, records exit status / RSS / output hash, returns.
GATE="$HOME99/gate"
mkdir -p "$GATE/bin"
for f in "$HOME99/toolchain"/*; do
  [[ ${f##*/} == bin || -L "$GATE/${f##*/}" ]] || ln -s "$f" "$GATE/"
done
for f in "$HOME99/toolchain/bin"/*; do
  [[ ${f##*/} == lean || -L "$GATE/bin/${f##*/}" ]] || ln -s "$f" "$GATE/bin/"
done
install -m 755 "$ROOT/ci/serial99.py" "$GATE/bin/lean"
export LAKE_OVERRIDE_LEAN=1 LEAN_SYSROOT="$GATE"
[[ $(lake env printenv LEAN) == "$GATE/bin/lean" ]]
lake build +Erdos99Lean.Defs 2>&1 | tee "$LOGS/definitions.txt"
lake env lean "$PDIR/FCStatement.lean" 2>&1 | tee "$LOGS/statement.txt"
python3 -B "$ROOT/ci/axioms.py" "$LOGS/statement.txt" FCStatement99.statement_iff_pinned |
  tee "$LOGS/statement-axioms.txt"

# One scheduler with a single compiler permit. At a deadline only the
# interrupted job is incomplete. Lake rechecks its traces on the next launch.
rc=0
if [[ $MINUTES == 0 ]]; then
  lake build 2>&1 | tee "$LOGS/build.txt" || rc=$?
else
  left=$(( DEADLINE - $(date +%s) ))
  (( left >= 60 )) || { echo "Increase the allotted time"; exit 1; }
  timeout --signal=INT --kill-after=120 "${left}s" lake build 2>&1 | tee "$LOGS/build.txt" || rc=$?
fi
if [[ $rc != 0 && $rc != 124 ]]; then
  echo "Build failed, status $rc. Fix the cause before resuming."
  exit "$rc"
fi
flock -w 120 "$HOME99/compiler.lock" true
python3 -B "$ROOT/ci/serial99.py" status | tee "$LOGS/status.txt"
if [[ $MODE == hosted && $JOB != 4 ]]; then
  CARRY="$RUNNER_TEMP/carry"
  mkdir -p "$CARRY"
  dirs=()
  for d in .lake/build .lake/packages/*/.lake/build; do
    [[ $d == .lake/packages/mathlib/* || ! -d $d ]] || dirs+=("$d")
  done
  tar -cf - "${dirs[@]}" | zstd -q -T1 -3 -o "$CARRY/build.tar.zst"
  cp "$HOME99/compiler.jsonl" "$CARRY/"
  (cd "$CARRY"; sha256sum build.tar.zst compiler.jsonl > SHA256SUMS)
  printf 'digest=%s\n' "$(sha256sum "$CARRY/SHA256SUMS" | cut -d' ' -f1)" >> "$GITHUB_OUTPUT"
  echo "CHECKPOINT ONLY (job $JOB/4, Lake status $rc)"
  exit 0
fi
if [[ $rc != 0 ]]; then
  echo "INCOMPLETE at deadline. Local users can resume in the same directory."
  exit "$rc"
fi
lake build 2>&1 | tee "$LOGS/uptodate.txt"
python3 -B "$ROOT/ci/serial99.py" complete | tee "$LOGS/complete.txt"
check_source
python3 -B "$ROOT/ci/pins.py"
# Use the original unwrapped toolchain to recheck the adapter and replay Final.
unset LAKE_OVERRIDE_LEAN LEAN_SYSROOT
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
echo "ALL CHECKS PASSED for p99 ($SRC_REPO at $SRC_SHA)" | tee "$LOGS/summary.txt"
