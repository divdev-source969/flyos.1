#!/bin/bash
# Downloads the public AOSP *test* platform key into $1. Stock phh/TrebleDroid GSIs are signed with it,
# which is what lets our overlays and FlyOS Tweaks be "platform signed". The image step verifies this.
set -euo pipefail
OUT="${1:?usage: fetch-platform-key.sh <dir>}"; TAG="${AOSP_TAG:-android-11.0.0_r48}"
mkdir -p "$OUT"
for f in platform.pk8 platform.x509.pem; do
  curl -fsSL --retry 3 -o "$OUT/$f" \
    "https://raw.githubusercontent.com/aosp-mirror/platform_build/$TAG/target/product/security/$f"
done
openssl x509 -in "$OUT/platform.x509.pem" -noout -fingerprint -sha256
