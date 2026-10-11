"""Draws the Store Management app icon (docs/UI_UX.md §9): white storefront on
brand emerald, and writes every Android / iOS size. Usage: make_icons.py <app root>"""
import json
import os
import sys

from PIL import Image, ImageDraw

ROOT = sys.argv[1]
BRAND = (0, 153, 102, 255)  # #009966, web --primary
WHITE = (255, 255, 255, 255)
S = 1024  # master size


def storefront(size, color=WHITE, scale=1.0):
    """Transparent canvas with the storefront glyph centred, occupying `scale` of the canvas."""
    img = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    g = 1000 * scale / S  # glyph unit
    cx = S / 2

    def u(v):
        return v * g

    left, right = cx - u(330), cx + u(330)
    # Awning: a band with four scallops underneath.
    top, band_bottom = cx - u(300), cx - u(150)
    d.rounded_rectangle([left - u(20), top, right + u(20), band_bottom], radius=u(40), fill=color)
    scallops = 4
    w = (right - left + u(40)) / scallops
    for i in range(scallops):
        x0 = left - u(20) + i * w
        d.pieslice([x0, band_bottom - w / 2, x0 + w, band_bottom + w / 2], 0, 180, fill=color)
    # Building body (outline) under the awning.
    body_top, body_bottom = band_bottom + u(110), cx + u(330)
    stroke = u(60)
    d.rounded_rectangle([left, body_top, right, body_bottom], radius=u(30), outline=color, width=int(stroke))
    # Door and window.
    d.rounded_rectangle([cx - u(70), body_top + u(110), cx + u(110), body_bottom], radius=u(18), fill=color)
    d.rounded_rectangle([left + u(90), body_top + u(110), cx - u(150), body_top + u(270)], radius=u(18), fill=color)
    return img.resize((size, size), Image.LANCZOS) if size != S else img


def full_icon(size, rounded=False):
    bg = Image.new('RGBA', (S, S), (0, 0, 0, 0))
    d = ImageDraw.Draw(bg)
    if rounded:
        d.rounded_rectangle([0, 0, S - 1, S - 1], radius=int(S * 0.22), fill=BRAND)
    else:
        d.rectangle([0, 0, S, S], fill=BRAND)
    bg.alpha_composite(storefront(S, scale=0.8))
    out = bg.resize((size, size), Image.LANCZOS)
    return out if rounded else out.convert('RGB')


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True)


res = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
adaptive = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
for density, px in legacy.items():
    save(full_icon(px, rounded=True), os.path.join(res, f'mipmap-{density}', 'ic_launcher.png'))
for density, px in adaptive.items():
    # The adaptive foreground keeps the glyph inside the 66 dp safe zone.
    save(storefront(px, scale=0.64), os.path.join(res, f'mipmap-{density}', 'ic_launcher_foreground.png'))
    save(storefront(px, scale=0.64), os.path.join(res, f'mipmap-{density}', 'ic_launcher_monochrome.png'))

os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
with open(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w', encoding='utf8', newline='\n') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<!-- Adaptive icon (Android 8+); monochrome is used for themed icons (Android 13+). -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@color/ic_launcher_background"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''')
with open(os.path.join(res, 'values', 'ic_launcher_background.xml'), 'w', encoding='utf8', newline='\n') as f:
    f.write('''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- Brand emerald (#009966), same as the web primary color. -->
    <color name="ic_launcher_background">#009966</color>
</resources>
''')

# iOS: square, opaque (the system applies the mask).
iconset = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
with open(os.path.join(iconset, 'Contents.json'), encoding='utf8') as f:
    contents = json.load(f)
for image in contents['images']:
    name = image.get('filename')
    if not name:
        continue
    points = float(image['size'].split('x')[0])
    scale = int(image['scale'].rstrip('x'))
    save(full_icon(int(round(points * scale))), os.path.join(iconset, name))

# Store-listing master and a preview for review.
save(full_icon(512, rounded=True), os.path.join(ROOT, 'assets', 'branding', 'app_icon_512.png'))
save(full_icon(1024), os.path.join(ROOT, 'assets', 'branding', 'app_icon_1024.png'))
print('icons written')
