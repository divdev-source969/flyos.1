#!/bin/bash
# Source me. Finds (or installs) the Android SDK pieces we need and exports:
#   AAPT2 ANDROID_JAR ZIPALIGN APKSIGNER D8
# Every one can be pre-set from the environment (used for local testing).
setup_sdk() {
  export ANDROID_HOME="${ANDROID_HOME:-${ANDROID_SDK_ROOT:-/usr/local/lib/android/sdk}}"
  local bt="${FLY_BUILD_TOOLS:-30.0.3}" api="${FLY_API:-30}"
  local btdir="$ANDROID_HOME/build-tools/$bt" jar="$ANDROID_HOME/platforms/android-$api/android.jar"
  if [ -z "${AAPT2:-}" ] && { [ ! -x "$btdir/aapt2" ] || [ ! -f "$jar" ]; }; then
    echo "==> installing SDK build-tools $bt + platform $api"
    yes 2>/dev/null | "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" --licenses >/dev/null 2>&1 || true
    "$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "platforms;android-$api" "build-tools;$bt" >/dev/null
  fi
  export AAPT2="${AAPT2:-$btdir/aapt2}"
  export ANDROID_JAR="${ANDROID_JAR:-$jar}"
  export ZIPALIGN="${ZIPALIGN:-$btdir/zipalign}"
  export APKSIGNER="${APKSIGNER:-$btdir/apksigner}"
  export D8="${D8:-$btdir/d8}"
}

# sign_apk <in.apk> <out.apk>   (zipalign + apksigner with the platform key from keys/)
sign_apk() {
  local in="$1" out="$2" tmp
  tmp="$(mktemp -u).aligned.apk"
  "$ZIPALIGN" -p -f 4 "$in" "$tmp"
  "$APKSIGNER" sign --key "$KEYS/platform.pk8" --cert "$KEYS/platform.x509.pem" \
    --min-sdk-version 30 --out "$out" "$tmp"
  rm -f "$tmp" "$out.idsig"
}
