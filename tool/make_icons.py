"""Builds the My Store app icons (docs/UI_UX.md §9) from the brand kit and
writes every Android, iOS, web and Windows size.

Source: assets/branding/logo_source.png, the brand kit's `app-icon-1024.png`:
a white storefront "M" mark (striped awning, mint growth arrow, cart) on a
green gradient rounded square, drawn on a light backdrop with a drop shadow.
The kit's PNGs and its .ico have no transparency, so nothing is copied as is:
the script lifts the mark and the gradient off the source and draws every
icon clean.

- Android: the rounded tile as the legacy icon; adaptive icon = the gradient
  (background) + the mark inside the 66 dp safe zone (foreground) + a white
  mark for themed icons; a white mark as the notification icon. The launch
  screen and the Android 12 splash use the brand green with the mark.
- iOS: full-bleed gradient square with the mark (the system applies the
  mask); the launch screen is the mark on the brand green.
- Web: the rounded tile as favicon and "any" icons, full-bleed maskable and
  Apple touch icons.
- Windows: app_icon.ico, the rounded tile at every shell size.
- assets/branding/logo.png: the rounded tile for in-app use (Welcome screen);
  app_icon_512/1024.png for the store listings.

Usage: python tool/make_icons.py <app root>   (needs Pillow and numpy)
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = sys.argv[1]
SRC = os.path.join(ROOT, 'assets', 'branding', 'logo_source.png')

# Brand kit "Primary": splash and launch-screen background, PWA background.
PRIMARY = (8, 127, 91)
PRIMARY_HEX = '#087F5B'
TILE_RADIUS = 0.2  # corner radius of the rounded tile, as a share of its side
SHADOW = (0, 40, 26)  # the mark's soft drop shadow (deep green)

# Mark size where a platform only shows a circle: farthest point of the mark
# from the centre, as a share of the canvas.
ADAPTIVE_RADIUS = 0.30   # 108 dp layer; the safe zone is a 66 dp circle (0.306)
MASKABLE_RADIUS = 0.38   # web maskable; the safe zone is a circle of 0.40
LAUNCH_PT = 120          # iOS launch image, points (LaunchScreen.storyboard)


def load_source(path):
    """The source as floats, the tile's box, its gradient and the mark.

    Returns (gradient grid, mark RGBA, anchor, tile side): the mark is cropped
    to its own box; `anchor` is the tile centre in the mark's pixels, so every
    icon keeps the kit's composition; `tile side` scales it like the kit."""
    px = np.asarray(Image.open(path).convert('RGB')).astype(np.float32)
    h, w, _ = px.shape

    # The tile: everything clearly darker than the near-white backdrop.
    green = (765 - px.sum(-1)) > 250
    ys, xs = np.where(green)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    tile = Image.new('L', (w, h), 0)
    ImageDraw.Draw(tile).rounded_rectangle((x0, y0, x1 - 1, y1 - 1), radius=TILE_RADIUS * min(x1 - x0, y1 - y0), fill=255)
    core = np.asarray(tile.filter(ImageFilter.MinFilter(31))) > 0  # off the rim

    # The gradient: medians of plain green on a 32×32 grid (no red: the mark
    # is white and mint, the shadows are dark), holes filled from their
    # neighbours, then smoothed so the source's JPEG blocks don't come along.
    plain = core & (px[..., 0] < 24) & (px[..., 1] > 40)
    n = 32
    grid = np.full((n, n, 3), np.nan, np.float32)
    for j in range(n):
        for i in range(n):
            ya, yb = y0 + (y1 - y0) * j // n, y0 + (y1 - y0) * (j + 1) // n
            xa, xb = x0 + (x1 - x0) * i // n, x0 + (x1 - x0) * (i + 1) // n
            m = plain[ya:yb, xa:xb]
            if m.sum() >= 0.6 * m.size:
                grid[j, i] = np.median(px[ya:yb, xa:xb][m], axis=0)
    known = ~np.isnan(grid[..., 0])
    grid = np.where(known[..., None], grid, 0)
    have = known.copy()
    while not have.all():
        p = np.pad(grid, ((1, 1), (1, 1), (0, 0)), mode='edge')
        q = np.pad(have, 1, mode='edge').astype(np.float32)
        total = (p[:-2, 1:-1] * q[:-2, 1:-1, None] + p[2:, 1:-1] * q[2:, 1:-1, None]
                 + p[1:-1, :-2] * q[1:-1, :-2, None] + p[1:-1, 2:] * q[1:-1, 2:, None])
        count = q[:-2, 1:-1] + q[2:, 1:-1] + q[1:-1, :-2] + q[1:-1, 2:]
        grow = ~have & (count > 0)
        grid = np.where(grow[..., None], total / np.maximum(count, 1)[..., None], grid)
        have = have | grow
    for _ in range(3):
        p = np.pad(grid, ((1, 1), (1, 1), (0, 0)), mode='edge')
        grid = (p[:-2, 1:-1] + p[2:, 1:-1] + p[1:-1, :-2] + p[1:-1, 2:] + 4 * p[1:-1, 1:-1]) / 8
    grid = Image.fromarray(np.clip(grid, 0, 255).astype(np.uint8), 'RGB')

    # The mark: colour-to-alpha against the gradient (so mint stays mint and
    # anti-aliased edges keep no green fringe), only where the pixel has red
    # in it, which leaves the drop shadows and the background grain behind.
    bg = np.zeros_like(px)
    bg[y0:y1, x0:x1] = np.asarray(grid.resize((x1 - x0, y1 - y0), Image.BICUBIC)).astype(np.float32)
    up = np.where(px > bg, (px - bg) / np.maximum(255 - bg, 1), 0)
    alpha = np.clip(up.max(-1), 0, 1) * np.clip((px[..., 0] - bg[..., 0] - 14) / 30, 0, 1)
    alpha[~core] = 0
    a = alpha[..., None]
    color = np.clip((px - (1 - a) * bg) / np.maximum(a, 1e-3), 0, 255)
    mark = Image.fromarray(np.dstack([color, alpha * 255]).astype(np.uint8), 'RGBA')
    box = mark.getbbox()
    anchor = ((x0 + x1) / 2 - box[0], (y0 + y1) / 2 - box[1])
    return grid, mark.crop(box), anchor, ((x1 - x0) + (y1 - y0)) / 2


GRID, MARK, ANCHOR, TILE_SIDE = load_source(SRC)

# Farthest solid point of the mark from the anchor, in source pixels.
_a = np.asarray(MARK.getchannel('A')) > 64
_ys, _xs = np.where(_a)
MARK_REACH = float(np.sqrt((_xs + 0.5 - ANCHOR[0]) ** 2 + (_ys + 0.5 - ANCHOR[1]) ** 2).max())


def gradient(size, visible=1.0):
    """The tile's gradient on a size×size square. With `visible` < 1 only the
    centre that share wide shows the whole gradient, the rest repeats its
    edge (adaptive icons show the middle 72 of 108 dp)."""
    inner = max(1, round(size * visible))
    img = np.asarray(GRID.resize((inner, inner), Image.BICUBIC))
    lo = (size - inner) // 2
    img = np.pad(img, ((lo, size - inner - lo), (lo, size - inner - lo), (0, 0)), mode='edge')
    return Image.fromarray(img, 'RGB').convert('RGBA')


def draw_mark(canvas, scale, shadow=True, mark=None):
    """The mark on `canvas` (in place), `scale` canvas px per source px, its
    anchor on the canvas centre."""
    mark = mark or MARK
    w, h = max(1, round(mark.width * scale)), max(1, round(mark.height * scale))
    m = mark.resize((w, h), Image.LANCZOS)
    x = round(canvas.width / 2 - ANCHOR[0] * scale)
    y = round(canvas.height / 2 - ANCHOR[1] * scale)
    if shadow:
        side = canvas.width
        pad = max(2, round(side * 0.05))
        blur = Image.new('L', (w + 2 * pad, h + 2 * pad), 0)
        blur.paste(m.getchannel('A'), (pad, pad))
        blur = blur.filter(ImageFilter.GaussianBlur(side * 0.012)).point(lambda v: int(v * 0.35))
        layer = Image.new('RGBA', blur.size, (*SHADOW, 0))
        layer.putalpha(blur)
        canvas.alpha_composite(layer, (x - pad, y - pad + round(side * 0.008)))
    canvas.alpha_composite(m, (x, y))
    return canvas


def full_icon(size):
    """Full-bleed gradient square with the mark at the kit's size (opaque)."""
    return draw_mark(gradient(size), size / TILE_SIDE).convert('RGB')


def safe_icon(size, radius, background=True, shadow=True, mark=None):
    """The mark sized so its farthest point is `radius` × size from the centre."""
    canvas = gradient(size) if background else Image.new('RGBA', (size, size), (0, 0, 0, 0))
    return draw_mark(canvas, radius * size / MARK_REACH, shadow=shadow, mark=mark)


def tile(size, margin=0.0):
    """The rounded tile (transparent corners) with `margin` of free space."""
    inner = max(1, round(size * (1 - 2 * margin)))
    body = full_icon(inner).convert('RGBA')
    ss = 4  # supersampled mask for smooth corners
    mask = Image.new('L', (inner * ss, inner * ss), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, inner * ss - 1, inner * ss - 1), radius=TILE_RADIUS * inner * ss, fill=255)
    body.putalpha(mask.resize((inner, inner), Image.LANCZOS))
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(body, ((size - inner) // 2, (size - inner) // 2))
    return canvas


def white(mark):
    flat = Image.new('RGBA', mark.size, (255, 255, 255, 0))
    flat.putalpha(mark.getchannel('A'))
    return flat


def fit_mark(size, fill, mark):
    """`mark` (no shadow) with its box `fill` × size on its longer side, centred."""
    scale = fill * size / max(mark.size)
    m = mark.resize((max(1, round(mark.width * scale)), max(1, round(mark.height * scale))), Image.LANCZOS)
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(m, ((size - m.width) // 2, (size - m.height) // 2))
    return canvas


def save(img, path, **kwargs):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True, **kwargs)


def write_text(path, text):
    with open(path, 'w', encoding='utf8', newline='\n') as f:
        f.write(text)


# ---------------------------------------------------------------- Android
res = os.path.join(ROOT, 'android', 'app', 'src', 'main', 'res')
legacy = {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}
adaptive = {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}
notification = {'mdpi': 24, 'hdpi': 36, 'xhdpi': 48, 'xxhdpi': 72, 'xxxhdpi': 96}
for density, px in legacy.items():
    save(tile(px, margin=0.04), os.path.join(res, f'mipmap-{density}', 'ic_launcher.png'))
for density, px in adaptive.items():
    folder = os.path.join(res, f'mipmap-{density}')
    save(gradient(px, visible=72 / 108).convert('RGB'), os.path.join(folder, 'ic_launcher_bg.png'))
    save(safe_icon(px, ADAPTIVE_RADIUS, background=False), os.path.join(folder, 'ic_launcher_foreground.png'))
    save(safe_icon(px, ADAPTIVE_RADIUS, background=False, shadow=False, mark=white(MARK)),
         os.path.join(folder, 'ic_launcher_monochrome.png'))
for density, px in notification.items():
    # Status-bar icon: Android draws only its alpha, so a white mark (20 of 24 dp).
    save(fit_mark(px, 20 / 24, white(MARK)), os.path.join(res, f'drawable-{density}', 'ic_notification.png'))

os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
write_text(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), '''<?xml version="1.0" encoding="utf-8"?>
<!-- Adaptive icon (Android 8+): the brand gradient behind the My Store mark;
     monochrome is used for themed icons (Android 13+). tool/make_icons.py -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_bg"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''')
write_text(os.path.join(res, 'values', 'ic_launcher_background.xml'), f'''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- Brand green (My Store brand kit "Primary"): launch screen and
         Android 12 splash. tool/make_icons.py -->
    <color name="ic_launcher_background">{PRIMARY_HEX}</color>
</resources>
''')

# -------------------------------------------------------------------- iOS
# App icon: square and opaque (the system applies the mask).
iconset = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'AppIcon.appiconset')
with open(os.path.join(iconset, 'Contents.json'), encoding='utf8') as f:
    contents = json.load(f)
master = full_icon(1024)
for image in contents['images']:
    name = image.get('filename')
    if not name:
        continue
    points = float(image['size'].split('x')[0])
    scale = int(image['scale'].rstrip('x'))
    size = int(round(points * scale))
    save(master if size == 1024 else master.resize((size, size), Image.LANCZOS), os.path.join(iconset, name))

# Launch screen: the mark on the brand green (the storyboard's background).
launch = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'LaunchImage.imageset')
for scale, name in ((1, 'LaunchImage.png'), (2, 'LaunchImage@2x.png'), (3, 'LaunchImage@3x.png')):
    save(fit_mark(LAUNCH_PT * scale, 1.0, MARK), os.path.join(launch, name))

# -------------------------------------------------------------------- Web
web = os.path.join(ROOT, 'web')
save(tile(64, margin=0.02), os.path.join(web, 'favicon.png'))
for px in (192, 512):
    save(tile(px, margin=0.04), os.path.join(web, 'icons', f'Icon-{px}.png'))
    save(safe_icon(px, MASKABLE_RADIUS).convert('RGB'), os.path.join(web, 'icons', f'Icon-maskable-{px}.png'))
save(full_icon(180), os.path.join(web, 'icons', 'apple-touch-icon.png'))

# ---------------------------------------------------------------- Windows
ico_sizes = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
ico = os.path.join(ROOT, 'windows', 'runner', 'resources', 'app_icon.ico')
frames = [tile(px, margin=0.03 if px >= 48 else 0.0) for px in ico_sizes]
frames[-1].save(ico, format='ICO', sizes=[(px, px) for px in ico_sizes], append_images=frames[:-1])

# ----------------------------------------------- In-app logo, store listing
branding = os.path.join(ROOT, 'assets', 'branding')
save(tile(384), os.path.join(branding, 'logo.png'))
save(master, os.path.join(branding, 'app_icon_1024.png'))
save(full_icon(512), os.path.join(branding, 'app_icon_512.png'))
print('icons written')
