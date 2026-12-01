#!/usr/bin/env python3
"""Generates Aangan brand assets (launcher icons, Play Store icon, feature
graphic, admin favicon). Run from the repo root:  python3 scripts/generate_brand_assets.py
Mark: a cream courtyard arch ("aangan") with a green leaf, on forest green."""
import math
import os
from PIL import Image, ImageDraw, ImageFilter, ImageFont

FOREST = (36, 92, 72)
FOREST_DARK = (26, 69, 54)
SAGE = (221, 233, 216)
CREAM = (245, 240, 230)
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def leaf(draw, cx, cy, length, width, angle_deg, fill):
    """Pointed leaf made of two circular arcs, rotated around its base."""
    pts = []
    steps = 60
    for side in (1, -1):
        for i in range(steps + 1):
            t = i / steps if side == 1 else 1 - i / steps
            x = t * length
            y = side * width * math.sin(math.pi * t) * (1 - 0.15 * t)
            pts.append((x, y))
    a = math.radians(angle_deg)
    rot = [(cx + x * math.cos(a) - y * math.sin(a), cy + x * math.sin(a) + y * math.cos(a)) for x, y in pts]
    draw.polygon(rot, fill=fill)
    # midrib
    end = (cx + length * 0.85 * math.cos(a), cy + length * 0.85 * math.sin(a))
    draw.line([(cx, cy), end], fill=CREAM, width=max(2, int(width * 0.12)))


def mark(size, rounded=True, bg=FOREST):
    s = size * 4  # supersample
    img = Image.new('RGBA', (s, s), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if rounded:
        d.rounded_rectangle([0, 0, s - 1, s - 1], radius=int(s * 0.22), fill=bg)
    else:
        d.rectangle([0, 0, s, s], fill=bg)
    # courtyard arch
    w, h = s * 0.50, s * 0.58
    x0, y1 = (s - w) / 2, s * 0.80
    top = y1 - h
    r = w / 2
    d.rectangle([x0, top + r, x0 + w, y1], fill=CREAM)
    d.pieslice([x0, top, x0 + w, top + 2 * r], 180, 360, fill=CREAM)
    # ground line
    d.rounded_rectangle([s * 0.18, y1 - s * 0.012, s * 0.82, y1 + s * 0.035], radius=int(s * 0.02), fill=SAGE)
    # leaf sprouting inside the arch
    base = (s * 0.5, y1 - s * 0.03)
    leaf(d, base[0], base[1], s * 0.30, s * 0.085, -62, FOREST)
    leaf(d, base[0], base[1] - s * 0.02, s * 0.22, s * 0.065, -128, FOREST_DARK)
    return img.resize((size, size), Image.LANCZOS)


def save(img, rel):
    path = os.path.join(ROOT, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)
    print('wrote', rel)


def main():
    # Android legacy launcher icons (flutter create keeps existing files)
    for folder, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
        save(mark(px), f'mobile/android/app/src/main/res/mipmap-{folder}/ic_launcher.png')
    # Play Store icon: 512x512, full-bleed (Play applies its own mask)
    save(mark(512, rounded=False).convert('RGB'), 'documentation/deployment/assets/play-icon-512.png')
    # In-app brand image
    save(mark(256), 'mobile/assets/brand/aangan_mark.png')
    # Admin favicon
    save(mark(64), 'admin/public/favicon.png')

    # Feature graphic 1024x500
    fg = Image.new('RGB', (1024, 500), FOREST)
    d = ImageDraw.Draw(fg)
    for i in range(500):  # subtle vertical gradient
        c = tuple(int(FOREST[k] + (FOREST_DARK[k] - FOREST[k]) * i / 500) for k in range(3))
        d.line([(0, i), (1024, i)], fill=c)
    icon = mark(300, rounded=True, bg=FOREST_DARK)
    shadow = Image.new('RGBA', (340, 340), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([20, 26, 320, 326], radius=66, fill=(0, 0, 0, 90))
    fg.paste(shadow.filter(ImageFilter.GaussianBlur(10)), (70, 80), shadow.filter(ImageFilter.GaussianBlur(10)))
    fg.paste(icon, (90, 100), icon)
    try:
        bold = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 92)
        reg = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf', 29)
    except OSError:
        bold = reg = ImageFont.load_default()
    d.text((440, 150), 'Aangan', font=bold, fill=CREAM)
    d.text((444, 270), 'Birds & livestock companion', font=reg, fill=SAGE)
    d.text((444, 320), 'Marketplace · Urdu voice AI · Care', font=reg, fill=SAGE)
    save(fg, 'documentation/deployment/assets/feature-graphic-1024x500.png')


if __name__ == '__main__':
    main()
