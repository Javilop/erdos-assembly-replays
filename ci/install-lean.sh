#!/usr/bin/env bash
# Install an official Lean release (Ubuntu x86_64) after checking its SHA-256.
# Usage: bash ci/install-lean.sh <version> <sha256>
# The checksums in pNNN/pin.env are the digests GitHub publishes for the release assets
# of leanprover/lean4.
set -euo pipefail
version="$1"
sha="$2"
cd "$RUNNER_TEMP"
archive="lean-$version-linux.tar.zst"
curl --fail --location --silent --show-error --retry 5 --retry-all-errors --max-time 600 \
  -o "$archive" "https://github.com/leanprover/lean4/releases/download/v$version/$archive"
echo "$sha  $archive" | sha256sum --check
rm -rf toolchain
mkdir toolchain
tar --zstd -xf "$archive" --strip-components=1 -C toolchain
rm "$archive"
"$RUNNER_TEMP/toolchain/bin/lean" --version
