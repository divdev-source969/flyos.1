#!/bin/bash
# Generates and builds the FlyOS Black Liquid Glass icon pack -> <outdir>/app-FlyOSBlackLiquidGlass.apk
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mkdir -p "${1:?usage: build-iconpack.sh <outdir>}" && cd "$1" && pwd)"
KEYS="${KEYS:-$ROOT/build/keys}"
# shellcheck source=lib/sdk.sh
. "$ROOT/scripts/lib/sdk.sh"; setup_sdk
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT
python3 "$ROOT/tools/make_iconpack.py" "$T/src"
"$AAPT2" compile --dir "$T/src/res" -o "$T/res.zip"
"$AAPT2" link -o "$T/base.apk" -I "$ANDROID_JAR" --manifest "$T/src/AndroidManifest.xml" \
  -A "$T/src/assets" --min-sdk-version 30 --target-sdk-version 30 "$T/res.zip"
sign_apk "$T/base.apk" "$OUT/app-FlyOSBlackLiquidGlass.apk"
ls -l "$OUT/app-FlyOSBlackLiquidGlass.apk"
