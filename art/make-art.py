"""Draws the Claude FM app icon and the DMG window background.

Run with: python3 art/make-art.py   (needs Pillow and the Inter font)
Writes art/AppIcon.png (1024 px), art/background.png (660x400) and art/background@2x.png.
"""
import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
SS = 4  # supersampling for smooth edges

TERRACOTTA = (201, 100, 66)
TERRA_DEEP = (166, 74, 46)
CREAM = (244, 236, 224)
NIGHT_TOP = (44, 40, 38)
NIGHT_BOTTOM = (22, 20, 19)
INK = (31, 28, 26)


def font(weight, size):
    for path in (f"/usr/share/fonts/opentype/inter/Inter-{weight}.otf",
                 f"/usr/share/fonts/opentype/inter/InterDisplay-{weight}.otf"):
        if os.path.exists(path):
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def vertical_gradient(size, top, bottom):
    w, h = size
    g = Image.new("RGB", (1, h))
    for y in range(h):
        t = y / max(h - 1, 1)
        g.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(top, bottom)))
    return g.resize((w, h))


def icon():
    S = 1024 * SS
    img = Image.new("RGBA", (S, S), (0, 0, 0, 0))

    # macOS icon grid: an 824 px rounded square centred on the 1024 canvas.
    inset, size, radius = 100 * SS, 824 * SS, 185 * SS
    box = (inset, inset, inset + size, inset + size)

    shadow = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((box[0], box[1] + 14 * SS, box[2], box[3] + 14 * SS),
                                             radius, fill=(0, 0, 0, 110))
    img.alpha_composite(shadow.filter(ImageFilter.GaussianBlur(18 * SS)))

    mask = Image.new("L", (S, S), 0)
    ImageDraw.Draw(mask).rounded_rectangle(box, radius, fill=255)
    tile = vertical_gradient((S, S), NIGHT_TOP, NIGHT_BOTTOM).convert("RGBA")
    d = ImageDraw.Draw(tile)

    # The stream's dotted night sky, fading towards the middle.
    step = 26 * SS
    for y in range(inset + step, inset + int(size * 0.42), step):
        fade = 1 - (y - inset) / (size * 0.42)
        for x in range(inset + step // 2, inset + size, step):
            r = 3.2 * SS
            a = int(60 + 90 * fade)
            d.ellipse((x - r, y - r, x + r, y + r), fill=(CREAM[0], CREAM[1], CREAM[2], a))

    # Radio body.
    bx0, by0, bx1, by1 = 230 * SS, 430 * SS, 794 * SS, 800 * SS
    # Antenna.
    d.line((330 * SS, by0 + 10 * SS, 270 * SS, 240 * SS), fill=CREAM, width=18 * SS)
    d.ellipse((242 * SS, 212 * SS, 298 * SS, 268 * SS), fill=TERRACOTTA)
    # Handle.
    d.rounded_rectangle((380 * SS, 365 * SS, 644 * SS, 445 * SS), 40 * SS, outline=CREAM, width=22 * SS)
    d.rounded_rectangle((bx0, by0, bx1, by1), 70 * SS, fill=CREAM)

    # Speaker grille in terracotta dots.
    cx, cy, R = 395 * SS, 615 * SS, 120 * SS
    d.ellipse((cx - R, cy - R, cx + R, cy + R), fill=TERRACOTTA)
    gs = 30 * SS
    for gy in range(cy - R + gs // 2, cy + R, gs):
        for gx in range(cx - R + gs // 2, cx + R, gs):
            if (gx - cx) ** 2 + (gy - cy) ** 2 < (R - 18 * SS) ** 2:
                r = 8 * SS
                d.ellipse((gx - r, gy - r, gx + r, gy + r), fill=TERRA_DEEP)

    # Tuning window with ticks and a needle.
    wx0, wy0, wx1, wy1 = 560 * SS, 505 * SS, 735 * SS, 600 * SS
    d.rounded_rectangle((wx0, wy0, wx1, wy1), 22 * SS, fill=INK)
    for i in range(7):
        x = wx0 + 24 * SS + i * (wx1 - wx0 - 48 * SS) // 6
        h = 24 * SS if i % 2 == 0 else 14 * SS
        d.line((x, wy1 - 18 * SS - h, x, wy1 - 18 * SS), fill=CREAM, width=5 * SS)
    d.line((wx0 + 108 * SS, wy0 + 14 * SS, wx0 + 108 * SS, wy1 - 14 * SS), fill=TERRACOTTA, width=9 * SS)

    # Two knobs.
    for kx in (598 * SS, 698 * SS):
        r = 34 * SS
        d.ellipse((kx - r, 680 * SS - r, kx + r, 680 * SS + r), fill=INK)
        d.line((kx, 680 * SS - r + 10 * SS, kx, 680 * SS - 6 * SS), fill=CREAM, width=8 * SS)

    # Sound waves coming off the top right.
    for i, rad in enumerate((70, 120, 170)):
        rr = rad * SS
        ox, oy = 720 * SS, 400 * SS
        d.arc((ox - rr, oy - rr, ox + rr, oy + rr), 290, 340, fill=(*TERRACOTTA, 255 - i * 60), width=20 * SS)

    img.paste(tile, (0, 0), mask)
    img = img.resize((1024, 1024), Image.LANCZOS)
    img.save(os.path.join(HERE, "AppIcon.png"))


def arrow(d, s):
    """A curved arrow from the app towards the Applications folder."""
    x0, x1, y = 262 * s, 398 * s, 196 * s
    pts = []
    for i in range(41):
        t = i / 40
        x = x0 + (x1 - x0) * t
        yy = y - math.sin(math.pi * t) * 26 * s
        pts.append((x, yy))
    w = 7 * s
    d.line(pts, fill=CREAM, width=w, joint="curve")
    for p in (pts[0],):
        d.ellipse((p[0] - w / 2, p[1] - w / 2, p[0] + w / 2, p[1] + w / 2), fill=CREAM)
    # Head, pointed along the curve's final direction.
    (ax, ay), (bx, by) = pts[-3], pts[-1]
    ang = math.atan2(by - ay, bx - ax)
    L, spread = 26 * s, math.radians(32)
    tip = (bx + math.cos(ang) * 6 * s, by + math.sin(ang) * 6 * s)
    left = (tip[0] - L * math.cos(ang - spread), tip[1] - L * math.sin(ang - spread))
    right = (tip[0] - L * math.cos(ang + spread), tip[1] - L * math.sin(ang + spread))
    d.polygon([tip, left, right], fill=CREAM)


def background(scale):
    s = scale * SS
    W, H = 660 * s, 400 * s
    img = vertical_gradient((W, H), (208, 108, 74), (186, 88, 56)).convert("RGBA")
    d = ImageDraw.Draw(img)

    # Dotted field rising from the bottom, like the stream's water.
    step = 14 * s
    for y in range(int(H * 0.62), H, step):
        t = (y - H * 0.62) / (H * 0.38)
        for x in range(step // 2, W, step):
            wobble = math.sin(x / (60 * s) + y / (40 * s))
            if wobble + t * 1.6 > 0.4:
                r = 1.7 * s
                d.ellipse((x - r, y - r, x + r, y + r), fill=(*TERRA_DEEP, 255))

    title = font("SemiBold", 28 * s)
    d.text((W / 2, 46 * s), "Claude FM", font=title, fill=CREAM, anchor="mm")
    sub = font("Regular", 14 * s)
    d.text((W / 2, 74 * s), "Music for thinking and building, in your menu bar", font=sub,
           fill=(*CREAM, 215), anchor="mm")

    arrow(d, s)

    hint = font("Medium", 15 * s)
    d.text((W / 2, 336 * s), "Drag Claude FM into Applications to install", font=hint, fill=CREAM, anchor="mm")

    img = img.resize((660 * scale, 400 * scale), Image.LANCZOS).convert("RGB")
    name = "background.png" if scale == 1 else f"background@{scale}x.png"
    img.save(os.path.join(HERE, name), dpi=(72 * scale, 72 * scale))


if __name__ == "__main__":
    icon()
    background(1)
    background(2)
