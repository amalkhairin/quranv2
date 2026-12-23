"""Buat ikon launcher, ikon notifikasi, dan logo splash untuk aplikasi Android.

Logo: bintang 8 sudut (rub el hizb) putih dengan buku terbuka, di atas hijau emerald.
Pakai: python scripts/make_icons.py
"""

import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
RES = ROOT / "app" / "android" / "app" / "src" / "main" / "res"
ASSETS = ROOT / "app" / "assets" / "images"

EMERALD = (14, 122, 90, 255)
EMERALD_DARK = (10, 92, 68, 255)
GOLD = (227, 182, 90, 255)
WHITE = (255, 255, 255, 255)
SS = 4  # supersampling supaya tepi halus

DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def star_points(cx, cy, r):
    """Bintang 8 sudut dari dua persegi yang diputar 45 derajat."""
    pts = []
    inner = r * math.cos(math.pi / 4) / math.cos(math.pi / 8)
    for i in range(16):
        ang = -math.pi / 2 + i * math.pi / 8
        rr = r if i % 2 == 0 else inner
        pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
    return pts


def draw_logo(size, color=WHITE, accent=GOLD, scale=1.0):
    """Gambar logo (tanpa latar) di kanvas transparan ukuran size x size."""
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    c = s / 2
    r = s * 0.40 * scale
    d.polygon(star_points(c, c, r), fill=color)
    # lubang tengah berbentuk lingkaran agar buku terlihat
    hole = r * 0.66
    d.ellipse((c - hole, c - hole, c + hole, c + hole), fill=(0, 0, 0, 0))
    # buku terbuka
    bw, bh = r * 0.95, r * 0.62
    top = c - bh * 0.45
    left = [(c, top + bh * 0.12), (c - bw / 2, top), (c - bw / 2, top + bh * 0.82), (c, top + bh)]
    right = [(c, top + bh * 0.12), (c + bw / 2, top), (c + bw / 2, top + bh * 0.82), (c, top + bh)]
    d.polygon(left, fill=color)
    d.polygon(right, fill=color)
    gap = max(1, int(r * 0.035))
    d.line([(c, top + bh * 0.14), (c, top + bh * 0.98)], fill=accent if accent else (0, 0, 0, 0), width=gap * 2)
    return img.resize((size, size), Image.LANCZOS)


def background(size, rounded):
    s = size * SS
    img = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    grad = Image.new("RGBA", (s, s))
    gd = ImageDraw.Draw(grad)
    for y in range(s):
        t = y / (s - 1)
        col = tuple(int(EMERALD[i] * (1 - t) + EMERALD_DARK[i] * t) for i in range(3)) + (255,)
        gd.line([(0, y), (s, y)], fill=col)
    mask = Image.new("L", (s, s), 0)
    md = ImageDraw.Draw(mask)
    if rounded:
        md.rounded_rectangle((0, 0, s - 1, s - 1), radius=int(s * 0.22), fill=255)
    else:
        md.rectangle((0, 0, s, s), fill=255)
    img.paste(grad, (0, 0), mask)
    return img.resize((size, size), Image.LANCZOS)


def save(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path)


def main():
    for name, k in DENSITIES.items():
        # Ikon lama (persegi membulat) untuk Android < 8
        n = int(48 * k)
        icon = background(n, rounded=True)
        icon.alpha_composite(draw_logo(n, scale=0.82))
        save(icon, RES / f"mipmap-{name}" / "ic_launcher.png")

        # Adaptive icon: foreground 108dp, logo di zona aman 66dp
        f = int(108 * k)
        save(draw_logo(f, scale=0.50), RES / f"mipmap-{name}" / "ic_launcher_foreground.png")
        save(draw_logo(f, color=WHITE, accent=None, scale=0.50), RES / f"mipmap-{name}" / "ic_launcher_monochrome.png")

        # Ikon notifikasi: putih polos di latar transparan
        nsz = int(24 * k)
        save(draw_logo(nsz, color=WHITE, accent=None, scale=1.18), RES / f"drawable-{name}" / "ic_stat_notify.png")

        # Logo splash untuk Android < 12 (96dp)
        ssz = int(96 * k)
        save(draw_logo(ssz, scale=1.0), RES / f"drawable-{name}" / "splash_logo.png")

        # Ikon splash Android 12+: 288dp, logo di lingkaran 192dp
        a = int(288 * k)
        save(draw_logo(a, scale=0.55), RES / f"drawable-{name}" / "splash_icon.png")

    anydpi = RES / "mipmap-anydpi-v26"
    anydpi.mkdir(parents=True, exist_ok=True)
    (anydpi / "ic_launcher.xml").write_text(
        '<?xml version="1.0" encoding="utf-8"?>\n'
        '<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">\n'
        '    <background android:drawable="@color/ic_launcher_background"/>\n'
        '    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>\n'
        '    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>\n'
        '</adaptive-icon>\n',
        encoding="utf-8",
    )

    big = background(1024, rounded=True)
    big.alpha_composite(draw_logo(1024, scale=0.82))
    save(big, ROOT / "app" / "assets" / "images" / "icon_1024.png")
    save(draw_logo(512, scale=1.0), ASSETS / "logo.png")
    print("Ikon dibuat di", RES)


if __name__ == "__main__":
    main()
