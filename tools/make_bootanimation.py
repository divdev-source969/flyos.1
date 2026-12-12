#!/usr/bin/env python3
"""FlyOS boot animation: a feather turns around (loops while booting), then flies away
before SystemUI appears. Output: flyos/bootanimation/bootanimation.zip (stored, no compression)."""
import math, os, shutil, zipfile, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageEnhance

W, H, FPS = 720, 1280, 30
SPIN_FRAMES, INTRO_FRAMES, FLY_FRAMES = 60, 18, 48
TILT = -18.0
CX, CY = W // 2, 540
OUT = os.environ.get("OUT_DIR") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "build", "bootanimation")

def bez(p0, p1, p2, t):
    a = (1 - t) ** 2; b = 2 * (1 - t) * t; c = t * t
    return (a * p0[0] + b * p1[0] + c * p2[0], a * p0[1] + b * p1[1] + c * p2[1])

def make_feather(fw=300, fh=900):
    """Feather lying upright, quill at the bottom. 2x supersampled later by resize."""
    S = 2
    w, h = fw * S, fh * S
    p0, p1, p2 = (w * 0.50, h * 0.97), (w * 0.38, h * 0.55), (w * 0.60, h * 0.03)
    N = 220
    pts, nrm = [], []
    for i in range(N + 1):
        t = i / N
        x, y = bez(p0, p1, p2, t)
        x2, y2 = bez(p0, p1, p2, min(1, t + 0.002))
        x1, y1 = bez(p0, p1, p2, max(0, t - 0.002))
        dx, dy = x2 - x1, y2 - y1
        l = math.hypot(dx, dy) or 1
        pts.append((x, y)); nrm.append((-dy / l, dx / l))
    def width(t, side):
        if t < 0.14: return 0.0
        u = (t - 0.14) / 0.86
        prof = math.sin(math.pi * u ** 0.62) ** 0.9
        return w * (0.27 if side > 0 else 0.19) * prof
    left = [(pts[i][0] + nrm[i][0] * width(i / N, 1), pts[i][1] + nrm[i][1] * width(i / N, 1)) for i in range(N + 1)]
    right = [(pts[i][0] - nrm[i][0] * width(i / N, -1), pts[i][1] - nrm[i][1] * width(i / N, -1)) for i in range(N + 1)]
    poly = left + right[::-1]

    mask = Image.new("L", (w, h), 0)
    md = ImageDraw.Draw(mask)
    md.polygon(poly, fill=255)
    # feather splits (wedge cuts) for a natural look
    for i0, side_edge, k in ((int(N * 0.46), left, 1), (int(N * 0.62), right, -1)):
        a = side_edge[i0]; c = side_edge[i0 + 16]
        m = pts[i0 + 8]
        inner = (m[0] + (a[0] - m[0]) * 0.35, m[1] + (a[1] - m[1]) * 0.35)
        md.polygon([a, inner, c], fill=0)
    # soft notch near the tip for a natural look
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    grad = Image.new("RGBA", (w, h))
    gd = ImageDraw.Draw(grad)
    for y in range(h):
        k = y / h
        c = (int(235 - 70 * k), int(244 - 45 * k), int(255 - 10 * k), 255)  # pale top -> blue-ish base
        gd.line([(0, y), (w, y)], fill=c)
    img.paste(grad, (0, 0), mask)
    d = ImageDraw.Draw(img, "RGBA")
    # barbs
    for i in range(int(N * 0.14), N, 2):
        for side, edge in ((1, left), (-1, right)):
            ex, ey = edge[min(N, i + 26)]
            d.line([pts[i], (ex, ey)], fill=(30, 60, 115, 95), width=2)
    # wispy fluff near the quill
    for i in range(int(N * 0.10), int(N * 0.30), 3):
        for side, edge in ((1, left), (-1, right)):
            ex, ey = edge[min(N, i + 14)]
            ex2 = pts[i][0] + (ex - pts[i][0]) * 1.5; ey2 = pts[i][1] + (ey - pts[i][1]) * 1.5
            d.line([pts[i], (ex2, ey2)], fill=(210, 230, 255, 70), width=2)
    # quill
    for i in range(N):
        t = i / N
        wd = int(7 * S * (1 - 0.65 * t)) + 2
        d.line([pts[i], pts[i + 1]], fill=(250, 252, 255, 255), width=wd)
    # glow
    glow = img.filter(ImageFilter.GaussianBlur(14))
    glow = ImageEnhance.Brightness(glow).enhance(1.1)
    out = Image.alpha_composite(glow, img)
    return out.resize((fw, fh), Image.LANCZOS)

def pose(base, sx=1.0, tilt=TILT, scale=1.0, dim=1.0, flip=False):
    im = base
    if flip: im = im.transpose(Image.FLIP_LEFT_RIGHT)
    w = max(3, int(im.width * scale * max(0.03, abs(sx))))
    h = max(3, int(im.height * scale))
    im = im.resize((w, h), Image.LANCZOS)
    if dim != 1.0:
        r, g, b, a = im.split()
        rgb = ImageEnhance.Brightness(Image.merge("RGB", (r, g, b))).enhance(dim)
        im = Image.merge("RGBA", (*rgb.split(), a))
    return im.rotate(tilt, resample=Image.BICUBIC, expand=True)

def font(size):
    for p in ("/usr/share/fonts/opentype/inter/InterDisplay-Medium.otf",
              "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"):
        if os.path.exists(p): return ImageFont.truetype(p, size)
    return ImageFont.load_default()

def frame(im, cx, cy, alpha=1.0, label_alpha=1.0):
    f = Image.new("RGB", (W, H), (0, 0, 0))
    if alpha < 1.0:
        a = im.getchannel("A").point(lambda v: int(v * alpha)); im = im.copy(); im.putalpha(a)
    f.paste(im, (int(cx - im.width / 2), int(cy - im.height / 2)), im)
    if label_alpha > 0:
        t = Image.new("RGBA", (W, H), (0, 0, 0, 0))
        ImageDraw.Draw(t).text((W / 2, 1010), "FlyOS", font=font(54), fill=(235, 242, 255, int(210 * label_alpha)), anchor="mm")
        f.paste(t, (0, 0), t)
    return f

def ease(u): return u * u * (3 - 2 * u)

def main():
    base = make_feather()
    out = os.path.abspath(OUT); tmp = os.path.join(out, "_build")
    shutil.rmtree(tmp, ignore_errors=True)
    parts = {"intro": [], "spin": [], "fly": []}
    for i in range(INTRO_FRAMES):
        u = ease(i / (INTRO_FRAMES - 1))
        parts["intro"].append(frame(pose(base, scale=0.8 + 0.2 * u), CX, CY, alpha=u, label_alpha=u))
    for i in range(SPIN_FRAMES):
        th = 2 * math.pi * i / SPIN_FRAMES; c = math.cos(th)
        parts["spin"].append(frame(pose(base, sx=c, flip=c < 0, dim=1.0 if c >= 0 else 0.78), CX, CY + 14 * math.sin(th)))
    for i in range(FLY_FRAMES):
        u = i / (FLY_FRAMES - 1); e = ease(u)
        cx = CX + 460 * e + 38 * math.sin(u * 2 * math.pi * 1.5) * (1 - 0.4 * u)
        cy = CY - 900 * e ** 1.15
        sx = 0.55 + 0.45 * math.cos(u * 2 * math.pi * 2)
        tilt = TILT - 38 * e
        al = 1.0 if u < 0.6 else max(0.0, 1 - (u - 0.6) / 0.4)
        parts["fly"].append(frame(pose(base, sx=sx, flip=sx < 0, tilt=tilt, scale=1 - 0.65 * e), cx, cy, alpha=al, label_alpha=max(0, 1 - u * 3)))
    os.makedirs(out, exist_ok=True)
    zpath = os.path.join(out, "bootanimation.zip")
    with zipfile.ZipFile(zpath, "w", zipfile.ZIP_STORED) as z:
        z.writestr("desc.txt", f"{W} {H} {FPS}\np 1 0 intro\np 0 0 spin\np 1 0 fly\n")
        for name, frs in parts.items():
            for i, fr in enumerate(frs):
                p = os.path.join("/tmp", f"{name}_{i:03d}.png"); fr.convert('P', palette=Image.ADAPTIVE, colors=96).save(p, optimize=True)
                z.write(p, f"{name}/{i:03d}.png"); os.remove(p)
    # preview strip
    sel = [parts["intro"][-1], parts["spin"][8], parts["spin"][15], parts["spin"][22], parts["spin"][38], parts["fly"][10], parts["fly"][22], parts["fly"][34]]
    sheet = Image.new("RGB", (W // 3 * 4, H // 3 * 2))
    for k, fr in enumerate(sel):
        sheet.paste(fr.resize((W // 3, H // 3)), ((k % 4) * W // 3, (k // 4) * H // 3))
    sheet.save(os.path.join(out, "preview.png"))
    print("wrote", zpath, os.path.getsize(zpath) // 1024, "KB")

if __name__ == "__main__":
    main()
