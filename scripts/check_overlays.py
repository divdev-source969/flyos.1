#!/usr/bin/env python3
"""Check that every resource an overlay defines exists in the APK it targets.
usage: check_overlays.py <aapt2> <system_root> <overlay.apk>...
Prints one line per overlay; exit 0 always (the caller decides what a MISSING means)."""
import re, subprocess, sys, os

aapt2, root, overlays = sys.argv[1], sys.argv[2], sys.argv[3:]
RES = re.compile(r"^\s*resource 0x[0-9a-fA-F]{8} (?:style/)?(\w+)/(\S+)")

def run(*a):
    return subprocess.run(list(a), capture_output=True, text=True).stdout

def dump(apk):
    return {(m.group(1), m.group(2)) for l in run(aapt2, "dump", "resources", apk).splitlines() if (m := RES.match(l))}

def target_apk(pkg):
    if pkg == "android":
        pats = ["framework/framework-res.apk"]
    elif pkg == "com.android.systemui":
        pats = ["priv-app/SystemUI/SystemUI.apk", "system_ext/priv-app/SystemUI/SystemUI.apk"]
    else:
        return None
    for p in pats:
        f = os.path.join(root, p)
        if os.path.exists(f):
            return f
    return None

cache = {}
for ov in overlays:
    name = os.path.basename(ov)
    m = re.search(r"targetPackage='([^']+)'", run(aapt2, "dump", "badging", ov))
    if not m:
        m = re.search(r'targetPackage[^"]*"([^"]+)"', run(aapt2, "dump", "xmltree", "--file", "AndroidManifest.xml", ov))
    tp = m.group(1) if m else None
    tgt = target_apk(tp) if tp else None
    if not tgt:
        print(f"SKIP    {name}: cannot locate target ({tp})")
        continue
    cache.setdefault(tgt, dump(tgt))
    mine = dump(ov)
    miss = sorted(f"{t}/{n}" for t, n in mine
                  if (t, n) not in cache[tgt] and t in ("dimen", "drawable", "string", "integer", "color", "bool", "layout", "fraction"))
    if miss:
        print(f"MISSING {name} -> {tp}: not found in target: {', '.join(miss)}")
    else:
        print(f"OK      {name} -> {tp} ({len(mine)} resources)")
