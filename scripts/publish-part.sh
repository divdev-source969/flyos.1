#!/bin/bash
# Hand-off between workflows: uploads files to the rolling pre-release "parts" of this repo.
# Needs GH_TOKEN + GH_REPO (set in the workflows) and `permissions: contents: write`.
set -euo pipefail
if ! gh release view parts >/dev/null 2>&1; then
  # several workflows can start at once: tolerate losing the creation race
  gh release create parts --prerelease --title "FlyOS build parts" \
    --notes "Rolling hand-off between the FlyOS workflows. Written by workflows 1-4, read by workflow 5." \
    || gh release view parts >/dev/null
fi
gh release upload parts "$@" --clobber
