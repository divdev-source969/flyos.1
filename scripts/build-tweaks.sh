#!/bin/bash
# Builds flyos/FlyOSTweaks (plain javac + d8 + aapt2, no Gradle) -> <outdir>/FlyOSTweaks.apk, platform signed.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$(mkdir -p "${1:?usage: build-tweaks.sh <outdir>}" && cd "$1" && pwd)"
KEYS="${KEYS:-$ROOT/build/keys}"
# shellcheck source=lib/sdk.sh
. "$ROOT/scripts/lib/sdk.sh"; setup_sdk
SRC="$ROOT/flyos/FlyOSTweaks"
T="$(mktemp -d)"; trap 'rm -rf "$T"' EXIT

"$AAPT2" compile --dir "$SRC/res" -o "$T/res.zip"
"$AAPT2" link -o "$T/base.apk" -I "$ANDROID_JAR" --manifest "$SRC/AndroidManifest.xml" \
  --min-sdk-version 30 --target-sdk-version 30 "$T/res.zip"

mkdir -p "$T/classes" "$T/dex"
# shellcheck disable=SC2046
javac --release 8 -Xlint:-options -classpath "$ANDROID_JAR" -d "$T/classes" $(find "$SRC/src" -name '*.java')
if [ "${FLY_SKIP_DEX:-0}" = 1 ]; then echo "javac OK (dex skipped)"; exit 0; fi
# shellcheck disable=SC2046
"$D8" --lib "$ANDROID_JAR" --min-api 30 --output "$T/dex" $(find "$T/classes" -name '*.class')
( cd "$T/dex" && zip -q "$T/base.apk" classes.dex )

sign_apk "$T/base.apk" "$OUT/FlyOSTweaks.apk"
ls -l "$OUT/FlyOSTweaks.apk"
