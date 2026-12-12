# FlyOS GSI (Android 11, a64) - free-runner edition

A full AOSP 11 source build needs ~150-250 GB of disk and many hours; a free GitHub runner has ~14 GB and a 6 h
limit, and the free artifact quota (500 MB) cannot carry build output between jobs. So the build is split into
**5 workflows**. Everything FlyOS-specific is built from this repo; only the untouched AOSP/Treble base is a
prebuilt GSI (phh v313) that workflow 5 repacks.

## Run order
| Order | Workflow | Produces | Time |
|---|---|---|---|
| 1 | `1 - Overlays + Tweaks app` | 7 overlays + FlyOS Tweaks app | ~2 min |
| 2 | `2 - Apps` | Fossify x4, Open Camera, Fennec, HeliBoard | ~2 min |
| 3 | `3 - Boot animation` | feather boot animation | ~1 min |
| 4 | `4 - Icon pack` | Black Liquid Glass icon pack | ~1 min |
| **5 (last)** | `5 - Assemble FlyOS image` | **one `FlyOS-a64-*.img.xz`** with all of the above | ~10-15 min |

1-4 are independent (any order, or all at once); **5 must be last**. Or just run `0 - Build everything`, which does
1-4 in parallel and then 5. Parts travel through the rolling pre-release `parts`; 5 stops with a message naming
the workflow to run if one part is missing. The image appears under Releases -> `flyos-N` (release notes =
build report).

Flash: `unxz`, `fastboot flash system FlyOS-*.img` (`fastboot reboot fastboot` first on dynamic-partition devices),
`fastboot -w`, reboot. If 5 reports that its asset pattern matched 0 or 2+ files it prints all asset names: pass the right
glob in `base_pattern` (A-only 32-bit: `*arm-aonly-vanilla*.img.xz` - v313 has no arm32_binder64 A-only image; arm64: `*arm64-ab-vanilla*.img.xz` + `abi` = arm64-v8a in 2).

## Changes in v3.1 (first real run)
- `modify-image.sh`: the base GSI is ext4 with the `shared_blocks` flag, which Linux refuses to mount read-write
  (`mount` exit 32, "unsupported optional features (4000)"). The script now clears `read-only`, unshares blocks and
  clears `shared_blocks` before mounting, logs the ext4 features, and prints them plus `dmesg` if the mount still fails.
  Tested end to end on a synthetic image carrying both flags.

## Changes in v3 (workflow review)
- `0` gets a `preflight` job: fails in seconds if `abi` and `base_pattern` disagree (arm64 Fennec on an arm32 base).
- `3` and `4` use `actions/setup-python` (system `pip install` is blocked on Ubuntu 24.04 runners).
- `5`: clear error if the `parts` release does not exist; a re-run no longer fails on the existing `flyos-N` tag.
- `modify-image.sh` now also requires OpenCamera, Fennec and HeliBoard, because the stock camera, browser and keyboard are removed.
- Default `base_pattern` checked against the real v313 asset list: matches exactly one file.
- Not verifiable from here (no network to F-Droid, GitHub API rate limited): Fossify asset names, F-Droid `index-v1.json`
  still being served, Fennec F-Droid still being published.

## Look
Opaque glass, no blur anywhere. Resource names below were checked against the AOSP 11 (`android-11.0.0_r48`) source.
- **Squircle tiles**: replaces `ic_qs_circle` (the shape behind every tile icon) with a squircle.
- **Tile size/layout** (Tweaks, pick one): *Compact* = 4 small squircles per row, *Wide* = 2 big squircles per row.
  This changes the whole grid. Different sizes **inside one grid** (big next to small) needs SystemUI Java changes
  (`TileLayout`/`QSTileBaseView`) and is not possible in this build.
- **Glass QS panel**: opaque gradient + glass edge highlight (`qs_background_primary`), 30dp corners, light/dark.
- **Lockscreen clock** (Tweaks, pick one): *Big* 96dp medium weight, *Heavy* 112dp black weight (default).
  Done by overlaying `widget_big_font_size` and the `widget_big` style. The stacked hour-over-minute layout needs a
  layout/Java change and is not included.
- **Icon pack**: black liquid-glass plate (+ gloss, squircle mask) applied to *all* icons by launchers that support icon
  packs (Nova, Lawnchair, Kvaesitso, Smart Launcher). The stock AOSP launcher cannot use icon packs: install one of those.
- Boot animation, Fossify apps, Open Camera, Fennec, HeliBoard, FlyOS name and props.

## FlyOS Tweaks app
Switches for every overlay above (radio behaviour for tile layout and clock), animation speed, "Apply FlyOS defaults",
"Reset all". First boot applies the defaults in `config/overlay-defaults.txt` (via `overlay/config/config.xml`, with the app
as fallback) and sets animation scales to 0.85x.

## Checks workflow 5 performs (see report)
- **Overlay resource names** are looked up in the base's real SystemUI.apk / framework-res.apk (`OK`/`MISSING`).
- **Platform key**: compares the base's framework-res signer with the AOSP test key used to sign Tweaks and the overlays.
  MISMATCH means Tweaks cannot toggle overlays.

## Not possible without a source build
Per-tile mixed sizes, stacked clock, real blur, the old SystemUI/SettingsProvider source patches (the scrim one was a
no-op: 1f is already the default).

## Untested
Written without a device or the real base image. Verified locally: overlays/icon pack/Tweaks build and sign (Tweaks only
javac-checked), and the repack script on a synthetic ext4 image. Not verified: d8 step, F-Droid/Fossify downloads, the base asset
name, an actual boot. The two layout overlays are the most likely to need a tweak after you see them on screen.
