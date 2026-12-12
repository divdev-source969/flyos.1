#!/bin/bash
# Builds every flyos/overlay/<Name> into <outdir>/overlay-<Name>.apk (platform signed).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mkdir -p "${1:?usage: build-overlays.sh <outdir>}" && cd "$1" && pwd)"
KEYS="${KEYS:-$ROOT/build/keys}"
# shellcheck source=lib/sdk.sh
. "$ROOT/scripts/lib/sdk.sh"; setup_sdk
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

for d in "$ROOT"/flyos/overlay/*/; do
  n="$(basename "$d")"
  echo "--> overlay $n"
  "$AAPT2" compile --dir "$d/res" -o "$T/$n.res.zip"
  "$AAPT2" link -o "$T/$n.unsigned.apk" -I "$ANDROID_JAR" --manifest "$d/AndroidManifest.xml" \
    --min-sdk-version 30 --target-sdk-version 30 "$T/$n.res.zip"
  sign_apk "$T/$n.unsigned.apk" "$OUT/overlay-$n.apk"
done
ls -l "$OUT"/overlay-*.apk
