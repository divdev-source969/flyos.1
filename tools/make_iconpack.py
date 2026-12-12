#!/usr/bin/env python3
"""FlyOS Black Liquid Glass icon pack source generator.
Writes an Android resource tree for a *generic* icon pack: every icon that has no explicit mapping gets
a black glass squircle plate (iconback), a glossy highlight (iconupon) and a squircle mask (iconmask),
which Nova / Lawnchair / Kvaesitso / Smart Launcher apply to all apps.
usage: make_iconpack.py <outdir>   -> <outdir>/{AndroidManifest.xml,res/,assets/}"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageChops

S, SS = 192, 4            # final size, supersampling
PKG = "com.flyos.iconpack.blackliquidglass"
N = 5.0                   # superellipse exponent (iOS-like squircle)

def squircle_mask(size, inset=0.0):
    import math
    w = size * SS; r = (w / 2) * (1 - inset)
    pts = []
    for i in range(720):
        t = 2 * math.pi * i / 720
        c, s = math.cos(t), math.sin(t)
        x = abs(c) ** (2 / N) * (1 if c >= 0 else -1)
        y = abs(s) ** (2 / N) * (1 if s >= 0 else -1)
        pts.append((w / 2 + r * x, w / 2 + r * y))
    m = Image.new("L", (w, w), 0)
    ImageDraw.Draw(m).polygon(pts, fill=255)
    return m

def down(img): return img.resize((S, S), Image.LANCZOS)

def make_back():
    w = S * SS
    m = squircle_mask(S, 0.04)
    grad = Image.new("RGBA", (w, w))
    px = grad.load()
    for y in range(w):
        t = y / (w - 1)
        c = (int(26 - 18 * t), int(30 - 21 * t), int(44 - 32 * t), 255)   # #1A1E2C -> #080A10
        for x in range(w):
            px[x, y] = c
    back = Image.new("RGBA", (w, w), (0, 0, 0, 0)); back.paste(grad, (0, 0), m)
    # inner top glow
    glow = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse((w * 0.05, -w * 0.45, w * 0.95, w * 0.55), fill=(255, 255, 255, 46))
    glow = glow.filter(ImageFilter.GaussianBlur(w * 0.04))
    clipped = Image.new("RGBA", (w, w), (0, 0, 0, 0)); clipped.paste(glow, (0, 0), m)
    back = Image.alpha_composite(back, clipped)
    # edge stroke
    edge = ImageChops.subtract(m, squircle_mask(S, 0.04 + 0.018))
    ring = Image.new("RGBA", (w, w), (255, 255, 255, 0)); ring.putalpha(edge.point(lambda v: int(v * 0.35)))
    return down(Image.alpha_composite(back, ring))

def make_upon():
    w = S * SS
    m = squircle_mask(S, 0.04)
    hi = Image.new("RGBA", (w, w), (0, 0, 0, 0))
    ImageDraw.Draw(hi).ellipse((-w * 0.1, -w * 0.62, w * 1.1, w * 0.46), fill=(255, 255, 255, 38))
    hi = hi.filter(ImageFilter.GaussianBlur(w * 0.02))
    out = Image.new("RGBA", (w, w), (0, 0, 0, 0)); out.paste(hi, (0, 0), m)
    return down(out)

def make_mask():
    m = squircle_mask(S, 0.04)
    img = Image.new("RGBA", (S * SS, S * SS), (255, 255, 255, 0)); img.putalpha(m)
    return down(img)

def main(out):
    res = os.path.join(out, "res"); os.makedirs(os.path.join(res, "drawable-nodpi"), exist_ok=True)
    os.makedirs(os.path.join(res, "xml"), exist_ok=True); os.makedirs(os.path.join(res, "values"), exist_ok=True)
    os.makedirs(os.path.join(out, "assets"), exist_ok=True)
    d = os.path.join(res, "drawable-nodpi")
    make_back().save(os.path.join(d, "iconback.png"), optimize=True)
    make_upon().save(os.path.join(d, "iconupon.png"), optimize=True)
    make_mask().save(os.path.join(d, "iconmask.png"), optimize=True)
    appfilter = ('<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
                 '    <iconback img1="iconback" />\n    <iconupon img1="iconupon" />\n'
                 '    <iconmask img1="iconmask" />\n    <scale factor="0.62" />\n</resources>\n')
    open(os.path.join(res, "xml", "appfilter.xml"), "w").write(appfilter)
    open(os.path.join(out, "assets", "appfilter.xml"), "w").write(appfilter)
    open(os.path.join(res, "values", "strings.xml"), "w").write(
        '<?xml version="1.0" encoding="utf-8"?>\n<resources>\n'
        '    <string name="app_name">FlyOS Black Liquid Glass</string>\n</resources>\n')
    actions = ["com.novalauncher.THEME", "org.adw.launcher.THEMES", "com.anddoes.launcher.THEME",
               "app.lawnchair.icons.THEMED_ICON", "ch.deletescape.lawnchair.ICONPACK",
               "com.gau.go.launcherex.theme", "fr.neamar.kiss.THEME"]
    filters = "\n".join(f'            <intent-filter><action android:name="{a}" />'
                        f'<category android:name="android.intent.category.DEFAULT" /></intent-filter>'
                        if a not in ("com.novalauncher.THEME",) else
                        f'            <intent-filter><action android:name="{a}" /></intent-filter>' for a in actions)
    open(os.path.join(out, "AndroidManifest.xml"), "w").write(f'''<?xml version="1.0" encoding="utf-8"?>
<manifest xmlns:android="http://schemas.android.com/apk/res/android"
    package="{PKG}" android:versionCode="1" android:versionName="1.0">
    <application android:label="@string/app_name" android:hasCode="false">
        <!-- Icon packs are discovered by these intent filters; the activity is never launched. -->
        <activity android:name=".IconPackActivity" android:exported="true"
            android:label="@string/app_name">
{filters}
        </activity>
    </application>
</manifest>
''')

if __name__ == "__main__":
    main(sys.argv[1])
