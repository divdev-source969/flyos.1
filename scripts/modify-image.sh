#!/bin/bash
# Repack a base GSI: remove/replace apps, install FlyOS parts, brand it.
# usage: modify-image.sh <base.img> <parts_dir> <out.img>
# needs: sudo, e2fsprogs, attr (setfattr), simg2img (only if the base is sparse), aapt2, python3
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
BASE="$1"; PARTS="$2"; OUT="$3"
KEYS="${KEYS:-$ROOT_DIR/build/keys}"
GROW_MB="${GROW_MB:-1024}"
WORK="$(cd "$(dirname "$OUT")" && pwd)"
IMG="$WORK/system.work.img"; MNT="$WORK/mnt"; REPORT="$WORK/flyos-report.txt"
: > "$REPORT"
log()  { echo "$*" | tee -a "$REPORT"; }
warn() { echo "WARN: $*" | tee -a "$REPORT"; }
SUDO=""; [ "$(id -u)" -eq 0 ] || SUDO="sudo"
# shellcheck source=lib/sdk.sh
. "$ROOT_DIR/scripts/lib/sdk.sh"; setup_sdk

# ---------- 0. every part must be there ----------
missing=0
need() { # glob workflow-name
  # shellcheck disable=SC2086
  if ! ls $PARTS/$1 >/dev/null 2>&1; then echo "ERROR: no $1 in parts -> run workflow \"$2\" first" >&2; missing=1; fi
}
need 'overlay-*.apk'                  "1 - Overlays + Tweaks app"
need 'FlyOSTweaks.apk'                "1 - Overlays + Tweaks app"
need 'app-Fossify*.apk'               "2 - Apps"
need 'app-OpenCamera.apk'             "2 - Apps"   # stock Camera2/Snap is removed
need 'app-Fennec.apk'                 "2 - Apps"   # stock Browser is removed
need 'app-HeliBoard.apk'              "2 - Apps"   # stock LatinIME is removed: no keyboard without it
need 'bootanimation.zip'              "3 - Boot animation"
need 'app-FlyOSBlackLiquidGlass.apk'  "4 - Icon pack"
[ "$missing" = 0 ] || exit 1

# ---------- 1. get a raw, growable ext4 ----------
magic4="$(head -c4 "$BASE" | od -An -tx1 | tr -d ' \n')"
if [ "$magic4" = "3aff26ed" ]; then
  log "base is sparse -> simg2img"; simg2img "$BASE" "$IMG"
else
  cp --reflink=auto "$BASE" "$IMG"
fi
[ "$(od -An -tx1 -j1080 -N2 "$IMG" | tr -d ' \n')" = "53ef" ] || {
  echo "ERROR: base image is not ext4 (erofs/other). Android 11 GSIs are ext4; pick another asset." >&2; exit 1; }

fsck_ok() { local rc=0; e2fsck -fy "$1" >/dev/null 2>&1 || rc=$?; [ "$rc" -le 1 ]; }
fs_feats() { dumpe2fs -h "$IMG" 2>/dev/null | sed -n 's/^Filesystem features: *//p'; }
fsck_ok "$IMG" || { echo "ERROR: e2fsck failed on base image" >&2; exit 1; }
log "base ext4 features: $(fs_feats)"

# Android system images are usually flagged read-only (feature 'read-only') and block-deduplicated
# (feature 'shared_blocks'). Linux refuses a read-write mount of the latter ("unsupported optional
# features (4000)", mount exit code 32), so both flags have to go before we mount.
case " $(fs_feats) " in *" read-only "*)
  tune2fs -O ^read-only "$IMG" >/dev/null 2>&1 || warn "could not clear the read-only flag" ;;
esac
truncate -s "+${GROW_MB}M" "$IMG"
resize2fs "$IMG" >/dev/null 2>&1 || warn "resize2fs grow failed; relying on free space in the base image"
case " $(fs_feats) " in *" shared_blocks "*)
  log "base has shared_blocks -> unsharing (needs free space; grown by ${GROW_MB} MB)"
  e2fsck -fy -E unshare_blocks "$IMG" >/dev/null 2>&1 || true
  # e2fsck leaves the flag set on some versions even though nothing is shared any more
  case " $(fs_feats) " in *" shared_blocks "*) debugfs -w -R "feature ^shared_blocks" "$IMG" >/dev/null 2>&1 || true ;; esac
  case " $(fs_feats) " in *" shared_blocks "*)
    echo "ERROR: could not clear shared_blocks (not enough free space? raise GROW_MB)" >&2; exit 1 ;;
  esac ;;
esac
fsck_ok "$IMG" || { echo "ERROR: e2fsck failed after preparing the image (features: $(fs_feats))" >&2; exit 1; }

# ---------- 2. mount ----------
mkdir -p "$MNT"
cleanup() { $SUDO umount "$MNT" 2>/dev/null || true; }
if ! $SUDO mount -o loop,rw "$IMG" "$MNT"; then
  echo "ERROR: rw mount failed. ext4 features: $(fs_feats)" >&2
  $SUDO dmesg 2>/dev/null | tail -n 5 >&2 || true
  exit 1
fi
trap cleanup EXIT

if   [ -f "$MNT/system/build.prop" ]; then R="$MNT/system"   # system-as-root image
elif [ -f "$MNT/build.prop" ];        then R="$MNT"
else echo "ERROR: build.prop not found; unknown image layout" >&2; ls "$MNT" >&2; exit 1; fi
if [ -d "$R/product" ] && [ ! -L "$R/product" ]; then P="$R/product"; else P="$R"; fi
log "system root: ${R#"$WORK"/}   product dir: ${P#"$WORK"/}"
log "free space after grow: $(df -h --output=avail "$MNT" | tail -1 | tr -d ' ')"

# ---------- helpers ----------
getlbl() { getfattr -h -n security.selinux --only-values "$1" 2>/dev/null | tr -d '\0' || true; }
setlbl() { # label path...
  local l="$1" hex; shift
  hex="$(printf '%s' "$l" | od -An -tx1 | tr -d ' \n')00"       # Android stores the trailing NUL
  for p in "$@"; do $SUDO setfattr -h -n security.selinux -v "0x$hex" "$p"; done
}
ref_apk="$(find "$R/app" "$P/app" -name '*.apk' 2>/dev/null | head -n1 || true)"
FILE_LBL=""; DIR_LBL=""
if [ -n "$ref_apk" ]; then FILE_LBL="$(getlbl "$ref_apk")"; DIR_LBL="$(getlbl "$(dirname "$ref_apk")")"; fi
: "${FILE_LBL:=u:object_r:system_file:s0}"; : "${DIR_LBL:=u:object_r:system_file:s0}"
log "selinux labels: files=$FILE_LBL dirs=$DIR_LBL"
label_tree() { # path : label every file/dir below (and including) path
  $SUDO find "$1" -type d -print0 | while IFS= read -r -d '' d; do setlbl "$DIR_LBL" "$d"; done
  $SUDO find "$1" -type f -print0 | while IFS= read -r -d '' f; do setlbl "$FILE_LBL" "$f"; done
}
put() { $SUDO install -D -m 0644 -o root -g root "$1" "$2"; }   # src dst
mkd() { $SUDO mkdir -p "$1"; $SUDO chmod 0755 "$1"; }
drop() { # dir name : remove one directory (guarded against empty vars)
  $SUDO rm -rf -- "${1:?}/${2:?}"
}

# ---------- 3. remove / replace apps ----------
log ""; log "== removed from base image"
while read -r name; do
  [ -n "$name" ] || continue
  found=0
  for d in "$R/app" "$R/priv-app" "$P/app" "$P/priv-app" "$R/system_ext/app" "$R/system_ext/priv-app"; do
    if [ -d "$d/$name" ]; then drop "$d" "$name"; log "removed ${d#"$R"/}/$name"; found=1; fi
  done
  [ "$found" = 1 ] || log "(not in base) $name"
done < <(grep -vE '^\s*(#|$)' "$ROOT_DIR/config/remove-packages.txt")

# ---------- 4. install apps ----------
log ""; log "== installed apps"
mkd "$P/app"; NEW=()
for apk in "$PARTS"/app-*.apk; do
  [ -f "$apk" ] || continue
  n="$(basename "$apk" .apk)"; n="${n#app-}"
  drop "$P/app" "$n"
  put "$apk" "$P/app/$n/$n.apk"; NEW+=("$P/app/$n"); log "app $n"
done
if [ -f "$PARTS/FlyOSTweaks.apk" ]; then
  put "$PARTS/FlyOSTweaks.apk" "$P/app/FlyOSTweaks/FlyOSTweaks.apk"; NEW+=("$P/app/FlyOSTweaks"); log "app FlyOSTweaks"
else warn "FlyOSTweaks.apk missing in parts"; fi

# ---------- 5. overlays (+ default-enable config) ----------
log ""; log "== overlays"
OVL=()
for apk in "$PARTS"/overlay-*.apk; do
  [ -f "$apk" ] || continue
  n="$(basename "$apk" .apk)"; n="${n#overlay-}"
  put "$apk" "$P/overlay/FlyOS${n}Overlay/FlyOS${n}Overlay.apk"; OVL+=("$apk"); log "overlay $n"
done
if [ "${#OVL[@]}" -gt 0 ]; then
  NEW+=("$P/overlay")
  CFG="$P/overlay/config/config.xml"
  $SUDO python3 - "$CFG" "$AAPT2" "$ROOT_DIR/config/overlay-defaults.txt" "${OVL[@]}" <<'PY'
import sys, os, re, subprocess
cfg, aapt2, dfile, apks = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4:]
defaults = {}
for l in open(dfile):
    l = l.strip()
    if l and not l.startswith("#") and "=" in l:
        k, v = l.split("=", 1); defaults[k.strip()] = v.strip().lower() == "on"
pk = []
for a in apks:
    name = os.path.basename(a)[len("overlay-"):-len(".apk")]
    pkg = subprocess.run([aapt2, "dump", "packagename", a], capture_output=True, text=True).stdout.strip()
    if pkg: pk.append((name, pkg, defaults.get(name, True)))
# config.xml order = overlay priority (later wins): follow the order of overlay-defaults.txt, so Cols* beat Tiles
order = list(defaults)
pk.sort(key=lambda t: order.index(t[0]) if t[0] in order else len(order))
pk = [(p, on) for _, p, on in pk]
lines = "".join(f'    <overlay package="{p}" enabled="{"true" if on else "false"}" mutable="true"/>\n' for p, on in pk)
if os.path.exists(cfg):
    s = open(cfg).read()
    s = re.sub(r'[ \t]*<overlay package="com\.flyos\.overlay\.[^"]*"[^>]*/>\n?', "", s)
    s = s.replace("</config>", lines + "</config>")
    open(cfg, "w").write(s)             # in place: keeps inode and label
else:
    os.makedirs(os.path.dirname(cfg), exist_ok=True)
    open(cfg, "w").write("<config>\n" + lines + "</config>\n")
os.chmod(cfg, 0o644)
print("overlay config:", cfg, "->", ", ".join(f"{p}={'on' if on else 'off'}" for p, on in pk))
PY
  log "overlay config.xml written (overlays enabled by default, still toggleable in FlyOS Tweaks)"
  log ""; log "== overlay resource check against the real SystemUI / framework-res"
  python3 "$ROOT_DIR/scripts/check_overlays.py" "$AAPT2" "$R" "${OVL[@]}" | tee -a "$REPORT"
fi

# ---------- 6. boot animation ----------
if [ -f "$PARTS/bootanimation.zip" ]; then
  put "$PARTS/bootanimation.zip" "$P/media/bootanimation.zip"; NEW+=("$P/media"); log ""; log "boot animation installed"
else warn "bootanimation.zip missing in parts"; fi

# ---------- 7. branding + props ----------
$SUDO python3 - "$R/build.prop" <<'PY'
import sys
p = sys.argv[1]
out = []
for l in open(p).read().splitlines():
    if l == "# FlyOS":
        break
    if l.startswith(("ro.product.system.model=", "ro.product.model=")):
        l = l.split("=", 1)[0] + "=FlyOS GSI"
    out.append(l)
out += ["", "# FlyOS",
  "ro.flyos.version=1.1", "ro.modversion=FlyOS-1.1",
  "persist.camera.HAL3.enabled=1", "persist.vendor.camera.HAL3.enabled=1",
  "persist.vendor.camera.privapp.list=net.sourceforge.opencamera",
  "vendor.camera.aux.packagelist=net.sourceforge.opencamera",
  "pm.dexopt.bg-dexopt=speed-profile", "pm.dexopt.install=speed-profile", ""]
open(p, "w").write("\n".join(out))      # in place: keeps inode and label
PY
log "build.prop branded"

# ---------- 8. selinux labels for everything new ----------
for p in "${NEW[@]}"; do label_tree "$p"; done

# ---------- 9. platform-key sanity check ----------
if [ -f "$KEYS/platform.x509.pem" ] && [ -f "$R/framework/framework-res.apk" ]; then
  want="$(openssl x509 -in "$KEYS/platform.x509.pem" -noout -fingerprint -sha256 | cut -d= -f2 | tr -d ':' | tr 'A-F' 'a-f')"
  have="$("$APKSIGNER" verify --print-certs "$R/framework/framework-res.apk" 2>/dev/null | sed -n 's/.*certificate SHA-256 digest: //p' | head -n1)"
  log ""
  if [ "$want" = "$have" ]; then log "platform key: MATCH (overlays + FlyOS Tweaks are signed like the system)"
  else warn "platform key MISMATCH (base=$have ours=$want): the base is not test-key signed, FlyOS Tweaks and the android/ overlays will NOT work"; fi
fi

# ---------- 10. finish ----------
sync
$SUDO umount "$MNT"; trap - EXIT
fsck_ok "$IMG" || { echo "ERROR: e2fsck failed after modification" >&2; exit 1; }
resize2fs -M "$IMG" >/dev/null 2>&1 || warn "could not shrink image"
bs="$(dumpe2fs -h "$IMG" 2>/dev/null | sed -n 's/^Block size: *//p')"
bc="$(dumpe2fs -h "$IMG" 2>/dev/null | sed -n 's/^Block count: *//p')"
truncate -s "$((bs * bc))" "$IMG"
mv "$IMG" "$OUT"
log ""; log "output: $(ls -lh "$OUT" | awk '{print $5}')"
