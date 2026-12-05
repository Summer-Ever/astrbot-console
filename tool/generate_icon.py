import os

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
RES = os.path.join(ROOT, "android", "app", "src", "main", "res")
TOOL = os.path.join(ROOT, "tool")

# Master artwork rasterized from tool/astrbot-logo-orbit-toggle.svg (1024x1024).
MASTER = os.path.join(TOOL, "logo_master.png")
# Same artwork with the background rect removed, for adaptive-icon foreground.
FG = os.path.join(TOOL, "logo_fg.png")

# Keep foreground content inside the 66/108dp adaptive safe zone.
FG_SCALE = 0.86

MIPMAPS = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
FOREGROUND = {"mdpi": 108, "hdpi": 162, "xhdpi": 216, "xxhdpi": 324, "xxxhdpi": 432}


def build_full(size):
    return Image.open(MASTER).convert("RGB").resize((size, size), Image.LANCZOS)


def build_foreground(size):
    art = Image.open(FG).convert("RGBA")
    side = int(size * FG_SCALE)
    art = art.resize((side, side), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    off = (size - side) // 2
    canvas.alpha_composite(art, (off, off))
    return canvas


def main():
    for dens, size in MIPMAPS.items():
        build_full(size).save(os.path.join(RES, f"mipmap-{dens}", "ic_launcher.png"), optimize=True)
    for dens, size in FOREGROUND.items():
        build_foreground(size).save(
            os.path.join(RES, f"mipmap-{dens}", "ic_launcher_foreground.png"), optimize=True
        )
        mono = os.path.join(RES, f"mipmap-{dens}", "ic_launcher_monochrome.png")
        if os.path.exists(mono):
            os.remove(mono)

    anydpi = os.path.join(RES, "mipmap-anydpi-v26")
    os.makedirs(anydpi, exist_ok=True)
    with open(os.path.join(anydpi, "ic_launcher.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <background android:drawable="@drawable/ic_launcher_background" />\n'
            '    <foreground android:drawable="@mipmap/ic_launcher_foreground" />\n'
            "</adaptive-icon>\n"
        )

    drawable = os.path.join(RES, "drawable", "ic_launcher_background.xml")
    with open(drawable, "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            '<shape xmlns:android="http://schemas.android.com/apk/res/android">\n'
            '    <gradient\n'
            '        android:angle="135"\n'
            '        android:startColor="#0B1126"\n'
            '        android:centerColor="#111B3A"\n'
            '        android:endColor="#191742"\n'
            '        android:type="linear" />\n'
            "</shape>\n"
        )

    with open(os.path.join(RES, "values", "ic_launcher_background.xml"), "w", encoding="utf-8") as f:
        f.write(
            '<?xml version="1.0" encoding="utf-8"?>\n'
            "<resources>\n"
            '    <color name="ic_launcher_background">#0B1126</color>\n'
            "</resources>\n"
        )

    # In-app logo asset
    assets = os.path.join(ROOT, "assets", "branding")
    os.makedirs(assets, exist_ok=True)
    build_full(256).save(os.path.join(assets, "astrbot_logo.png"), optimize=True)

    build_full(1024).save(os.path.join(TOOL, "icon_preview.png"))
    print("icons + logo asset written")


if __name__ == "__main__":
    main()
