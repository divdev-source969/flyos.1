#!/bin/bash
# Downloads the base GSI release asset and decompresses it to <out.img>.
# Usage: fetch-base.sh <out.img>      env: BASE_REPO BASE_TAG BASE_PATTERN GH_TOKEN
set -euo pipefail
OUT="${1:?usage: fetch-base.sh <out.img>}"
REPO="${BASE_REPO:-phhusson/treble_experimentations}"
TAG="${BASE_TAG:-v313}"
PATTERN="${BASE_PATTERN:-*arm32_binder64-ab-vanilla*.img.xz}"

mapfile -t names < <(gh release view "$TAG" -R "$REPO" --json assets -q '.assets[].name')
[ "${#names[@]}" -gt 0 ] || { echo "release $TAG of $REPO has no assets"; exit 1; }
match=()
for n in "${names[@]}"; do
  # shellcheck disable=SC2254
  case "$n" in $PATTERN) match+=("$n");; esac
done
if [ "${#match[@]}" -ne 1 ]; then
  echo "pattern '$PATTERN' matched ${#match[@]} assets in $REPO@$TAG. Available:" >&2
  printf '  %s\n' "${names[@]}" >&2
  exit 1
fi
asset="${match[0]}"
echo "==> base image: $REPO@$TAG / $asset"
dir="$(dirname "$OUT")"; mkdir -p "$dir"
gh release download "$TAG" -R "$REPO" -p "$asset" -D "$dir" --clobber
case "$asset" in
  *.xz) xz -dc "$dir/$asset" > "$OUT";;
  *.gz) gzip -dc "$dir/$asset" > "$OUT";;
  *.img) mv "$dir/$asset" "$OUT";;
  *) echo "unknown asset type: $asset"; exit 1;;
esac
rm -f "$dir/$asset"
ls -lh "$OUT"
