#!/usr/bin/env bash
# Re-run a cited Lean proof whose sources are not a Lake project (Erdős 939: dumbjack/erdos-939-lean)
# at its pinned commit, split over several jobs, and check it against formal-conjectures.
# Usage (from the repository root, on a GitHub Ubuntu runner; see .github/workflows/replay-939.yml):
#   bash ci/replay-layers.sh p939 prepare        checks, then the modules of heights 0 to 8
#   bash ci/replay-layers.sh p939 oai            the OAI library (openai/math) the top modules import
#   bash ci/replay-layers.sh p939 height H I N   shard I of N of the modules of height H
#   bash ci/replay-layers.sh p939 final          the rest, statement adapter, axioms, leanchecker,
#                                                formal-conjectures text
# Modules built by earlier jobs are in $RUNNER_TEMP/prev (OAI in $RUNNER_TEMP/oai); each job
# writes its own to $RUNNER_TEMP/new, and the workflow passes them on as artifacts. The heights and
# shards depend only on the sources (ci/layers.py). Nothing here runs the cited repository's own
# scripts: ci/layers.py compiles the local modules, and Lake builds OAI from the authors'
# declarative oai_deps/lakefile.toml and manifest.
set -euo pipefail
P="$1"
PHASE="$2"
ROOT="$(pwd)"
PDIR="$ROOT/$P"
# shellcheck source=/dev/null
source "$PDIR/pin.env"
LOGS="$ROOT/logs/$P/$PHASE${3:+-$3}${4:+-$4}"
mkdir -p "$LOGS"
SRC="$RUNNER_TEMP/src"
DEP="$RUNNER_TEMP/dep"
PREV="$RUNNER_TEMP/prev"
NEW="$RUNNER_TEMP/new"
mkdir -p "$PREV" "$NEW"

echo "== 1. Cited source at its pinned commit"
git init -q "$SRC"
git -C "$SRC" fetch -q --depth 1 --no-tags "$SRC_REPO" "$SRC_SHA"
git -C "$SRC" checkout -q --detach FETCH_HEAD
test "$(git -C "$SRC" rev-parse HEAD)" = "$SRC_SHA"
cd "$SRC"
{
  echo "source $SRC_REPO at $SRC_SHA"
  sha256sum lean-toolchain "$DEP_LAKEFILE" "$DEP_MANIFEST" $DEP_TARGET_LISTS
} | tee "$LOGS/source.txt"
test "$(tr -d '[:space:]' < lean-toolchain)" = "leanprover/lean4:v$LEAN_VERSION"
sha256sum --check --quiet --strict "$SRC_SUMS"
echo "PASS all $(wc -l < "$SRC_SUMS") files match the authors' manifest $SRC_SUMS" | tee -a "$LOGS/source.txt"

echo "== 2. Official Lean release v$LEAN_VERSION (checksum pinned)"
bash "$ROOT/ci/install-lean.sh" "$LEAN_VERSION" "$LEAN_SHA256"
export PATH="$RUNNER_TEMP/toolchain/bin:$PATH"
lean --version | tee "$LOGS/toolchain.txt"
lean --version | grep -F "version $LEAN_VERSION"

# Sets up the OAI project: openai/math at DEP_SHA, only the modules in $P/$DEP_MODULES, with the
# authors' Lake configuration, and Mathlib from its cache.
setup_dep() {
  git init -q "$DEP"
  git -C "$DEP" remote add origin "$DEP_REPO"
  git -C "$DEP" config core.sparseCheckout true
  sed 's#\.#/#g; s#^#/'"$DEP_SUBDIR"'/#; s#$#.lean#' "$PDIR/$DEP_MODULES" > "$DEP/.git/info/sparse-checkout"
  git -C "$DEP" fetch -q --depth 1 --no-tags --filter=blob:none origin "$DEP_SHA"
  git -C "$DEP" checkout -q --detach FETCH_HEAD
  test "$(git -C "$DEP" rev-parse HEAD)" = "$DEP_SHA"
  test "$(find "$DEP" -name '*.lean' | wc -l)" = "$(wc -l < "$PDIR/$DEP_MODULES")"
  cd "$DEP/$DEP_SUBDIR"
  test ! -e lakefile.lean
  cp "$SRC/lean-toolchain" lean-toolchain
  cp "$SRC/$DEP_LAKEFILE" lakefile.toml
  cp "$SRC/$DEP_MANIFEST" lake-manifest.json
  lake env true
  python3 -B "$ROOT/ci/pins.py" | tee "$LOGS/pins.txt"
  for d in .lake/packages/*/; do
    if grep -qsE 'preferReleaseBuild' "${d}lakefile.toml" "${d}lakefile.lean"; then
      echo "deleting release tags in $d"
      git -C "$d" tag -l | xargs -r git -C "$d" tag -d > /dev/null
    fi
  done
  lake exe cache get 2>&1 | tail -n 5
}

build() {  # build <description> <ci/layers.py selection options>...
  local what="$1"
  shift
  echo "== 5. Build $what of the import closure of $TARGET (ci/layers.py)"
  cd "$SRC"
  local heavy_args=()
  for h in $HEAVY_PREFIXES; do heavy_args+=(--heavy-prefix "$h"); done
  python3 -B "$ROOT/ci/layers.py" "$PDIR/layers.txt" "$SRC" "$NEW" "$TARGET" --prebuilt "$PREV" \
    "${heavy_args[@]}" --jobs "$JOBS" --heavy-jobs "$HEAVY_JOBS" --min-free-mb "$MIN_FREE_MB" \
    --log "$LOGS/build.txt" "$@" | tee "$LOGS/build-summary.txt"
  du -sh "$NEW" "$PREV" | tee -a "$LOGS/build-summary.txt"
  df -h "$RUNNER_TEMP" | tee -a "$LOGS/build-summary.txt"
}

case "$PHASE" in
prepare)
  echo "== 3. No sorry, admit or axiom declaration in the cited Lean files"
  # The only matches allowed are the lines in $P/sorry-scan-expected.txt (comments), exactly.
  grep -rnE '(^|[^A-Za-z_.])(sorry|admit)([^A-Za-z_]|$)|^\s*(private\s+|protected\s+)?axiom\s' \
    --include='*.lean' $SORRY_SCAN | sort > "$LOGS/sorry-scan-matches.txt" || true
  if ! diff "$PDIR/sorry-scan-expected.txt" "$LOGS/sorry-scan-matches.txt"; then
    echo "FAIL sorry, admit or axiom found"; exit 1
  fi
  cat "$LOGS/sorry-scan-matches.txt"
  echo "PASS no sorry, admit or axiom declaration in the $(find $SORRY_SCAN -name '*.lean' | wc -l) Lean files under $SORRY_SCAN (only the comment line(s) above match)" \
    | tee "$LOGS/sorry-scan.txt"
  build "the modules of heights 0 to 8" --heights 0:8 --no-full
  ;;
oai)
  echo "== 4. $DEP_REPO at $DEP_SHA: the $(wc -l < "$PDIR/$DEP_MODULES") OAI modules needed"
  setup_dep
  mapfile -t targets < <(cd "$SRC" && cat $DEP_TARGET_LISTS)
  for t in "${targets[@]}"; do
    [[ "$t" =~ ^[A-Za-z][A-Za-z0-9_.]*$ ]] || { echo "FAIL bad module name in $DEP_TARGET_LISTS: $t"; exit 1; }
  done
  lake build "${targets[@]}" 2>&1 | tee "$LOGS/dep-build.txt" | tail -n 3
  cp -R .lake/build/lib/lean/. "$NEW/"
  echo "PASS built $(find "$NEW" -name '*.olean' | wc -l) OAI modules" | tee -a "$LOGS/dep-build.txt"
  ;;
height)
  H="$3"; I="$4"; N="$5"
  build "shard $I of $N of the modules of height $H" --heights "$H:$H" --no-full --shard "$I/$N"
  ;;
final)
  echo "== 4. Mathlib cache for the OAI library (the OAI modules come from the oai job)"
  setup_dep
  FULL_PATH="$RUNNER_TEMP/oai"
  for d in "$DEP/$DEP_SUBDIR"/.lake/packages/*/.lake/build/lib/lean; do FULL_PATH="$FULL_PATH:$d"; done
  full_args=()
  IFS=: read -r -a dirs <<< "$FULL_PATH"
  for d in "${dirs[@]}"; do full_args+=(--full-path "$d"); done
  build "the other modules (heights 13 and up, and every module that imports Mathlib or OAI)" \
    --heights 13:1000000 "${full_args[@]}"
  export LEAN_PATH="$NEW:$PREV:$FULL_PATH"

  echo "== 6. Statement adapter and axiom reports"
  cd "$SRC"
  lean "$PDIR/FCAdapter.lean" 2>&1 | tee "$LOGS/adapter.txt"
  python3 -B "$ROOT/ci/axioms.py" "$LOGS/adapter.txt" $AXIOM_REPORTS | tee "$LOGS/axioms.txt"

  echo "== 7. Kernel replay with leanchecker (one module per process)"
  replayed=""
  for m in $CHECK_MODULES; do
    rc=0
    leanchecker -v "$m" > "$LOGS/leanchecker-$m.txt" 2>&1 || rc=$?
    cat "$LOGS/leanchecker-$m.txt"
    if [ "$rc" -eq 0 ] && grep -Fq "replaying $m" "$LOGS/leanchecker-$m.txt"; then
      replayed="$replayed $m"
    else
      echo "FAIL leanchecker exit $rc on $m"; exit 1
    fi
  done
  echo "PASS leanchecker replayed:$replayed" | tee -a "$LOGS/axioms.txt"

  echo "== 8. Copied text against formal-conjectures at $FC_SHA"
  mkdir -p "$LOGS/fc"
  for f in $FC_FILES; do
    curl --fail --location --silent --show-error --retry 5 -o "$LOGS/fc/$(basename "$f")" \
      "https://raw.githubusercontent.com/google-deepmind/formal-conjectures/$FC_SHA/$f"
  done
  (cd "$LOGS/fc" && sha256sum ./*) | tee "$LOGS/fc-files.txt"
  python3 -B "$ROOT/ci/fc_text.py" "$PDIR/FCAdapter.lean" "$LOGS/fc" | tee "$LOGS/fc-text.txt"
  for pair in ${FC_VENDORED_SAME:-}; do
    cmp "$SRC/${pair%%=*}" "$LOGS/fc/$(basename "${pair#*=}")"
    echo "PASS the cited copy ${pair%%=*} is byte-identical to ${pair#*=} at $FC_SHA" | tee -a "$LOGS/fc-text.txt"
  done
  echo "ALL CHECKS PASSED for $P ($SRC_REPO at $SRC_SHA)" | tee "$LOGS/summary.txt"
  ;;
*)
  echo "unknown phase $PHASE"; exit 1
  ;;
esac
