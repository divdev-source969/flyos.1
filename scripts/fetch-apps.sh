#!/bin/bash
# Download prebuilt APKs into $1 (needs gh, curl, jq; GH_TOKEN for gh)
set -euo pipefail
OUT="$1"; mkdir -p "$OUT"; T="$(mktemp -d)"

gh_apk() { # repo outname
  rm -rf "${T:?}/${2:?}" && mkdir -p "$T/$2"
  gh release download -R "FossifyOrg/$1" -p '*foss*.apk' -D "$T/$2" 2>/dev/null \
   || gh release download -R "FossifyOrg/$1" -p '*.apk' -D "$T/$2"
  f=""
  for c in "$T/$2"/*.apk; do
    case "${c,,}" in *debug*|*unsigned*) continue;; esac
    f="$c"; break
  done
  [ -n "$f" ] || { echo "no apk for $1"; exit 1; }
  cp "$f" "$OUT/app-$2.apk"; echo "ok $1 -> app-$2.apk"
}
gh_apk Gallery      FossifyGallery
gh_apk Calculator   FossifyCalculator
gh_apk Clock        FossifyClock
gh_apk File-Manager FossifyFileManager

# Open Camera from F-Droid
vc=$(curl -fsSL https://f-droid.org/api/v1/packages/net.sourceforge.opencamera | jq -r '.suggestedVersionCode')
curl -fsSL -o "$OUT/app-OpenCamera.apk" "https://f-droid.org/repo/net.sourceforge.opencamera_${vc}.apk"
echo "ok OpenCamera $vc"

# Fennec F-Droid (Firefox) - pick newest APK built for this ABI from the F-Droid index
ABI="${FLY_ABI:-armeabi-v7a}"
curl -fsSL -o "$T/index-v1.json" https://f-droid.org/repo/index-v1.json
apk=$(jq -r --arg abi "$ABI" '[.packages["org.mozilla.fennec_fdroid"][]? | select((.nativecode // []) | index($abi))] | sort_by(.versionCode) | last | .apkName // empty' "$T/index-v1.json")
[ -n "$apk" ] || { echo "Fennec APK for $ABI not found in F-Droid index"; exit 1; }
curl -fsSL -o "$OUT/app-Fennec.apk" "https://f-droid.org/repo/$apk"
echo "ok Fennec ($ABI): $apk"

# HeliBoard keyboard (replaces AOSP LatinIME)
hv=$(curl -fsSL https://f-droid.org/api/v1/packages/helium314.keyboard | jq -r '.suggestedVersionCode')
curl -fsSL -o "$OUT/app-HeliBoard.apk" "https://f-droid.org/repo/helium314.keyboard_${hv}.apk"
echo "ok HeliBoard $hv"
