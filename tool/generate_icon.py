import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")

SS = 4
BASE = 1024
RING_R = 232
SAT_NODE_R = 26
LINE_W = 8
CENTER_NODE_R = 60
SAT_ANGLES = (45, 135, 225, 315)

BG_TOP = (8, 13, 35)
BG_BOTTOM = (33, 22, 84)


def draw_gradient(size):
    img = Image.new("RGB", (size, size), BG_TOP)
    d = ImageDraw.Draw(img)
    for y in range(size):
        t = y / (size - 1)
        t = t * t * (3 - 2 * t)
        color = tuple(round(a + (b - a) * t) for a, b in zip(BG_TOP, BG_BOTTOM))
        d.line([(0, y), (size, y)], fill=color)
    return img


def gradient_ball(draw, x, y, r, outer, inner, steps=24):
    for i in range(steps, 0, -1):
        t = i / steps
        color = tuple(round(o + (n - o) * (1 - t)) for o, n in zip(outer, inner))
        rr = r * t
        draw.ellipse([x - rr, y - rr, x + rr, y + rr], fill=color + (255,))


def draw_motif(size, with_ring=True):
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    c = size / 2
    k = size / BASE

    def pt(rad, ang_deg, cx=c, cy=c):
        a = math.radians(ang_deg)
        return (cx + rad * k * math.cos(a), cy + rad * k * math.sin(a))

    # wide ambient halo behind the network
    halo = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    hd = ImageDraw.Draw(halo)
    hd.ellipse(
        [c - 300 * k, c - 300 * k, c + 300 * k, c + 300 * k],
        fill=(40, 110, 255, 85),
    )
    halo = halo.filter(ImageFilter.GaussianBlur(110 * k))
    layer = Image.alpha_composite(layer, halo)

    # orbit ring with gaps centred on the satellites
    if with_ring:
        ring = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        rd = ImageDraw.Draw(ring)
        box = [c - RING_R * k, c - RING_R * k, c + RING_R * k, c + RING_R * k]
        for ang in SAT_ANGLES:
            rd.arc(box, ang + 22, ang + 68, fill=(120, 195, 255, 150), width=max(1, round(3 * k)))
        ring_glow = ring.filter(ImageFilter.GaussianBlur(6 * k))
        layer = Image.alpha_composite(layer, ring_glow)
        layer = Image.alpha_composite(layer, ring)

    # soft glow pass for lines + nodes
    glow = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    for ang in SAT_ANGLES:
        gd.line([(c, c), pt(RING_R, ang)], fill=(70, 185, 255, 255), width=int(20 * k))
    for ang in SAT_ANGLES:
        x, y = pt(RING_R, ang)
        r = SAT_NODE_R * 1.9 * k
        gd.ellipse([x - r, y - r, x + r, y + r], fill=(90, 200, 255, 255))
    r = CENTER_NODE_R * 1.7 * k
    gd.ellipse([c - r, c - r, c + r, c + r], fill=(120, 215, 255, 255))
    glow = glow.filter(ImageFilter.GaussianBlur(22 * k))
    layer = Image.alpha_composite(layer, glow)

    # crisp connectors
    d = ImageDraw.Draw(layer)
    for ang in SAT_ANGLES:
        d.line([(c, c), pt(RING_R, ang)], fill=(118, 214, 255, 255), width=max(2, round(LINE_W * k)))
    for ang in SAT_ANGLES:
        d.line(
            [pt(CENTER_NODE_R * 0.8, ang), pt(RING_R - SAT_NODE_R * 0.7, ang)],
            fill=(196, 240, 255, 255),
            width=max(1, round(2.2 * k)),
        )

    # satellite nodes
    for ang in SAT_ANGLES:
        x, y = pt(RING_R, ang)
        gradient_ball(d, x, y, SAT_NODE_R * k, (86, 184, 255), (255, 255, 255))

    # central node
    gradient_ball(d, c, c, CENTER_NODE_R * k, (70, 175, 255), (255, 255, 255))

    # sparkle dots halfway between satellites
    for ang in (0, 90, 180, 270):
        x, y = pt(RING_R + 16, ang)
        d.ellipse([x - 4.5 * k, y - 4.5 * k, x + 4.5 * k, y + 4.5 * k], fill=(150, 215, 255, 170))

    return layer


ZOOM = 1.15


def zoomed_motif(size_px, with_ring=True):
    big = draw_motif(BASE * SS, with_ring=with_ring)
    side = int(big.size[0] / ZOOM)
    off = (big.size[0] - side) // 2
    big = big.crop((off, off, off + side, off + side))
    return big.resize((size_px, size_px), Image.LANCZOS)


def build_full(size):
    big = draw_gradient(BASE * SS).convert("RGBA")
    big = Image.alpha_composite(big, zoomed_motif(BASE * SS))
    return big.resize((size, size), Image.LANCZOS)


def build_foreground(size):
    return zoomed_motif(size)


def build_monochrome(size):
    big = zoomed_motif(BASE * SS, with_ring=False)
    white = Image.new("RGBA", big.size, (255, 255, 255, 255))
    white.putalpha(big.split()[3])
    return white.resize((size, size), Image.LANCZOS)


MIPMAPS = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
FOREGROUND = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def main():
    for dens, size in MIPMAPS.items():
        build_full(size).save(os.path.join(RES, f"mipmap-{dens}", "ic_launcher.png"), optimize=True)
    for dens, size in FOREGROUND.items():
        build_foreground(size).save(os.path.join(RES, f"mipmap-{dens}", "ic_launcher_foreground.png"), optimize=True)
        build_monochrome(size).save(os.path.join(RES, f"mipmap-{dens}", "ic_launcher_monochrome.png"), optimize=True)

    anydpi = os.path.join(RES, "mipmap-anydpi-v26")
    os.makedirs(anydpi, exist_ok=True)
    with open(os.path.join(anydpi, "ic_launcher.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@color/ic_launcher_background" />\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
            '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome" />\n'
            "</adaptive-icon>\n"
        )
    with open(os.path.join(RES, "values", "ic_launcher_background.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            "<resources>\n"
            '    <color name="ic_launcher_background">#0A1230</color>\n'
            "</resources>\n"
        )
    print("icons written")
    build_full(1024).save(os.path.join(ROOT, "tool", "icon_preview.png"))


if __name__ == "__main__":
    main()
