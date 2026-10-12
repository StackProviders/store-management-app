"""Builds the My Store app icon (docs/UI_UX.md §9) from the brand logo and
writes every Android / iOS size.

Source: assets/branding/logo_source.png (copy of the web app's
public/icons/shakib-electronics_logo.png): the white "SE" bag with a blue
handle on a dark rounded square.

- Android legacy icon and store listing: the logo as drawn (its own shape).
- Android adaptive icon: dark background color + the SE mark alone as the
  foreground (inside the 66 dp safe zone) + a white mark for themed icons.
- iOS: full-bleed dark square with the mark (the system applies the mask).
- assets/branding/logo.png: the logo for in-app use (Welcome screen).

Usage: python tool/make_icons.py <app root>   (needs Pillow and numpy)
"""
import json
import os
import sys

import numpy as np
from PIL import Image

ROOT = sys.argv[1]
SRC = os.path.join(ROOT, 'assets', 'branding', 'logo_source.png')
BG = (23, 23, 23)        # #171717, the logo's background
WHITE = (249, 249, 249)  # the letters
BLUE = (2, 132, 199)     # #0284C7, the handle
BG_HEX = '#171717'

# Mark height as a share of the canvas.
ADAPTIVE_MARK = 0.46  # 108 dp layer; keeps the mark inside the visible circle
IOS_MARK = 0.66


def extract_mark(logo):
    """The SE mark on transparency. Each pixel is un-blended against the dark
    background (toward white, or toward blue for the handle), so anti-aliased
    edges stay smooth instead of keeping a dark fringe."""
    px = np.asarray(logo).astype(np.float32)
    rgb, alpha = px[..., :3], px[..., 3] / 255
    bg = np.array(BG, np.float32)
    bluish = (rgb[..., 2] - rgb[..., 0]) > 40
    fg = np.where(bluish[..., None], np.array(BLUE, np.float32), np.array(WHITE, np.float32))
    direction = fg - bg
    coverage = ((rgb - bg) * direction).sum(-1) / (direction * direction).sum(-1)
    coverage = np.clip(coverage, 0, 1) * alpha
    coverage[coverage < 0.02] = 0
    out = np.zeros_like(px)
    out[..., :3] = fg
    out[..., 3] = coverage * 255
    mark = Image.fromarray(out.astype(np.uint8), 'RGBA')
    return mark.crop(mark.getbbox())


def place(mark, size, height_frac, background=None):
    """`mark` centred on a size×size canvas, `height_frac` of the canvas tall."""
    canvas = Image.new('RGBA', (size, size), (*background, 255) if background else (0, 0, 0, 0))
    h = max(1, round(size * height_frac))
    w = max(1, round(mark.width * h / mark.height))
    canvas.alpha_composite(mark.resize((w, h), Image.LANCZOS), ((size - w) // 2, (size - h) // 2))
    return canvas


def square_logo(logo, size, margin=0.04):
    """The logo as drawn (dark rounded square, transparent corners), fitted into a square."""
    inner = round(size * (1 - 2 * margin))
    scale = inner / max(logo.size)
    fitted = logo.resize((round(logo.width * scale), round(logo.height * scale)), Image.LANCZOS)
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(fitted, ((size - fitted.width) // 2, (size - fitted.height) // 2))
    return canvas


def white(mark):
    flat = Image.new('RGBA', mark.size, (255, 255, 255, 0))
    flat.putalpha(mark.getchannel('A'))
    return flat


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)


logo = Image.open(SRC).convert('RGBA')
mark = extract_mark(logo)

res = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
adaptive = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
for density, px in legacy.items():
    save(square_logo(logo, px), os.path.join(res, f'mipmap-{density}', 'ic_launcher.png'))
for density, px in adaptive.items():
    save(place(mark, px, ADAPTIVE_MARK), os.path.join(res, f'mipmap-{density}', 'ic_launcher_foreground.png'))
    save(place(white(mark), px, ADAPTIVE_MARK), os.path.join(res, f'mipmap-{density}', 'ic_launcher_monochrome.png'))
    # Left over from the previous gradient icon.
    stale = os.path.join(res, f'mipmap-{density}', 'ic_launcher_bg.png')
    if os.path.exists(stale):
        os.remove(stale)

os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
with open(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w', encoding='utf8', newline='\n') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<!-- Adaptive icon (Android 8+): logo background color, SE mark foreground;
     monochrome is used for themed icons (Android 13+). tool/make_icons.py -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''')
with open(os.path.join(res, 'values', 'ic_launcher_background.xml'), 'w', encoding='utf8', newline='\n') as f:
    f.write(f'''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- The logo's background: adaptive icon, launch screen and Android 12 splash. -->
    <color name="ic_launcher_background">{BG_HEX}</color>
</resources>
''')

# iOS: square, opaque (the system applies the mask).
iconset = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
with open(os.path.join(iconset, 'Contents.json'), encoding='utf8') as f:
    contents = json.load(f)
master_ios = place(mark, 1024, IOS_MARK, background=BG).convert('RGB')
for image in contents['images']:
    name = image.get('filename')
    if not name:
        continue
    points = float(image['size'].split('x')[0])
    scale = int(image['scale'].rstrip('x'))
    size = int(round(points * scale))
    save(master_ios.resize((size, size), Image.LANCZOS), os.path.join(iconset, name))

# Store listing, review previews and the in-app logo.
save(square_logo(logo, 512), os.path.join(ROOT, 'assets', 'branding', 'app_icon_512.png'))
save(master_ios, os.path.join(ROOT, 'assets', 'branding', 'app_icon_1024.png'))
save(square_logo(logo, 384, margin=0), os.path.join(ROOT, 'assets', 'branding', 'logo.png'))
print('icons written')
