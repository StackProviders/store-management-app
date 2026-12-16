"""Draws the My Store app icons (docs/UI_UX.md §9) and writes every Android,
iOS, web and Windows size.

The mark: two shop doorways, a small and a tall one, stand together as an "m";
the leg they share is gold (the sale). It is drawn here from its own measures,
the same ones as design/logo-2026/source/logo.js (the vector files for print
and for designers are in design/logo-2026). Change both or neither.

- Android: the rounded tile as the legacy icon; adaptive icon = the deep green
  ground (background) + the mark inside the 66 dp safe zone (foreground) + a
  one-colour mark for themed icons and, smaller, as the notification icon. The
  launch screen and the Android 12 splash are the mark on the deep green.
- iOS: full-bleed square with the mark (the system applies the mask); the
  launch screen is the mark on the deep green.
- Web: the rounded tile as favicon and "any" icons, full-bleed maskable and
  Apple touch icons.
- Windows: app_icon.ico, the rounded tile at every shell size.
- assets/branding/logo.png: the rounded tile for in-app use (sign-in pages);
  app_icon_512/1024.png for the store listings.

Usage: python tool/make_icons.py <app root>   (needs Pillow)
"""
import json
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw

ROOT = sys.argv[1]

INK_HEX = '#053B2D'  # the deep green: launch screens, the one-colour mark
WHITE, MINT, GOLD = (255, 255, 255), (52, 211, 153), (255, 182, 39)
GROUND = ((8, 74, 57), (4, 47, 36))  # the tile, top to bottom
TILE_RADIUS = 114 / 512  # corner radius of the rounded tile, as a share of its side

# The mark on a 512 canvas: sides, leg width, tops of the small and the tall
# doorway, baseline, foot radius, and the gap that parts them in one colour.
MARK = dict(x0=104, x1=408, leg=70, small=156, tall=100, base=412, foot=14, gap=15)
# Up to 32 px: wider doorways, and the mark fills more of the tile.
SMALL = dict(x0=72, x1=440, leg=80, small=146, tall=80, base=432, foot=8, gap=22)
SMALL_UP_TO = 32
NUDGE = (-5, -2)  # the mark is heavier on its right; this makes it look centred

# Mark size where a platform only shows a circle: farthest point of the mark
# from the centre, as a share of the canvas.
ADAPTIVE_REACH = 0.275  # 108 dp layer; the safe zone is a 66 dp circle (0.306)
MASKABLE_REACH = 0.37   # web maskable; the safe zone is a circle of 0.40
MARK_REACH = math.hypot((MARK['x1'] - MARK['x0']) / 2, (MARK['base'] - MARK['tall']) / 2) - 5
LAUNCH_PT = 120         # iOS launch image, points (LaunchScreen.storyboard)


class Pen:
    """Draws shapes given in 512-canvas units onto a large mask that is scaled
    down once at the end, so edges are smooth and neighbours leave no seam."""

    def __init__(self, size, scale=1.0, dx=0.0, dy=0.0):
        self.side = size * max(4, math.ceil(2048 / size))
        self.k = self.side / 512 * scale
        self.ox = self.side / 2 + (dx - 256) * self.k
        self.oy = self.side / 2 + (dy - 256) * self.k

    def mask(self):
        m = Image.new('L', (self.side, self.side), 0)
        return m, ImageDraw.Draw(m)

    def box(self, x0, y0, x1, y1):
        return (round(self.ox + x0 * self.k), round(self.oy + y0 * self.k),
                round(self.ox + x1 * self.k) - 1, round(self.oy + y1 * self.k) - 1)

    def doorway(self, x, top, width, m):
        """An arch: half circle over two legs with rounded feet."""
        r, leg, base, foot = width / 2, m['leg'], m['base'], m['foot']
        cy = top + r
        img, d = self.mask()
        d.ellipse(self.box(x, top, x + width, top + width), fill=255)
        d.rectangle(self.box(x, cy, x + width, base - 2 * foot), fill=255)
        d.ellipse(self.box(x + leg, top + leg, x + width - leg, top + width - leg), fill=0)
        d.rectangle(self.box(x + leg, cy, x + width - leg, base), fill=0)
        for lx in (x, x + width - leg):
            d.rectangle(self.box(lx, cy, lx + leg, base - foot), fill=255)
            d.rounded_rectangle(self.box(lx, base - 4 * foot, lx + leg, base), radius=foot * self.k, fill=255)
        return img


def draw_mark(size, scale=1.0, dx=0.0, dy=0.0, mono=None, m=MARK):
    """The mark on a transparent size×size canvas; `mono`: one colour only."""
    pen = Pen(size, scale, dx, dy)
    width = (m['x1'] - m['x0'] + m['leg']) / 2
    xb = m['x0'] + width - m['leg']
    small = pen.doorway(m['x0'], m['small'], width, m)
    tall = pen.doorway(xb, m['tall'], width, m)
    big = Image.new('RGBA', (pen.side, pen.side), (*(mono or WHITE), 0))
    if mono:
        # The small doorway stands in front: the tall one is cut back by the gap.
        r = width / 2
        cx, cy = m['x0'] + r, m['small'] + r
        cut = ImageDraw.Draw(tall)
        cut.ellipse(pen.box(cx - r - m['gap'], cy - r - m['gap'], cx + r + m['gap'], cy + r + m['gap']), fill=0)
        cut.rectangle(pen.box(xb - 1, cy, xb + m['leg'], 512), fill=0)
        big.putalpha(ImageChops.lighter(small, tall))
    else:
        for colour, shape in ((WHITE, small), (MINT, tall), (GOLD, ImageChops.darker(small, tall))):
            big.paste((*colour, 255), (0, 0), shape)
    return big.resize((size, size), Image.BOX)


def ground(size, visible=1.0):
    """The tile's deep green on a size×size square. With `visible` < 1 only the
    centre that share high shows the whole blend, the rest repeats its edge
    (adaptive icons show the middle 72 of 108 dp)."""
    column = Image.new('RGB', (1, size))
    for y in range(size):
        t = min(1, max(0, ((y + 0.5) / size - 0.5) / visible + 0.5))
        column.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(*GROUND)))
    return column.resize((size, size)).convert('RGBA')


def full_icon(size):
    """Full-bleed square with the mark (opaque)."""
    canvas = ground(size)
    if size <= SMALL_UP_TO:
        canvas.alpha_composite(draw_mark(size, m=SMALL))
    else:
        canvas.alpha_composite(draw_mark(size, dx=NUDGE[0], dy=NUDGE[1]))
    return canvas.convert('RGB')


def safe_mark(size, reach, mono=None):
    """The mark sized so its farthest point is `reach` × size from the centre."""
    return draw_mark(size, reach * 512 / MARK_REACH, *NUDGE, mono=mono)


def tile(size, margin=0.0):
    """The rounded tile (transparent corners) with `margin` of free space."""
    inner = max(1, round(size * (1 - 2 * margin)))
    body = full_icon(inner).convert('RGBA')
    ss = max(4, math.ceil(2048 / inner))  # supersampled mask for smooth corners
    mask = Image.new('L', (inner * ss, inner * ss), 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, inner * ss - 1, inner * ss - 1), radius=TILE_RADIUS * inner * ss, fill=255)
    body.putalpha(mask.resize((inner, inner), Image.BOX))
    canvas = Image.new('RGBA', (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(body, ((size - inner) // 2, (size - inner) // 2))
    return canvas


def fit_mark(size, fill, mono=None, m=MARK):
    """The mark alone, its longer side `fill` × size, centred."""
    longer = max(m['x1'] - m['x0'], m['base'] - m['tall'])
    return draw_mark(size, fill * 512 / longer, mono=mono, m=m)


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
    save(ground(px, visible=72 / 108).convert('RGB'), os.path.join(folder, 'ic_launcher_bg.png'))
    save(safe_mark(px, ADAPTIVE_REACH), os.path.join(folder, 'ic_launcher_foreground.png'))
    save(safe_mark(px, ADAPTIVE_REACH, mono=WHITE), os.path.join(folder, 'ic_launcher_monochrome.png'))
for density, px in notification.items():
    # Status-bar icon: Android draws only its alpha, so a white mark (20 of 24 dp).
    save(fit_mark(px, 20 / 24, mono=WHITE, m=SMALL), os.path.join(res, f'drawable-{density}', 'ic_notification.png'))

os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
write_text(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), '''<?xml version="1.0" encoding="utf-8"?>
<!-- Adaptive icon (Android 8+): the deep green ground behind the My Store mark;
     monochrome is used for themed icons (Android 13+). tool/make_icons.py -->
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_bg"/>
    <foreground android:drawable="@mipmap/ic_launcher_foreground"/>
    <monochrome android:drawable="@mipmap/ic_launcher_monochrome"/>
</adaptive-icon>
''')
write_text(os.path.join(res, 'values', 'ic_launcher_background.xml'), f'''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- The logo's deep green: launch screen and Android 12 splash.
         tool/make_icons.py -->
    <color name="ic_launcher_background">{INK_HEX}</color>
</resources>
''')

# -------------------------------------------------------------------- iOS
# App icon: square and opaque (the system applies the mask).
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

# Launch screen: the mark on the deep green (the storyboard's background).
launch = os.path.join(ROOT, 'ios', 'Runner', 'Assets.xcassets', 'LaunchImage.imageset')
for scale, name in ((1, 'LaunchImage.png'), (2, 'LaunchImage@2x.png'), (3, 'LaunchImage@3x.png')):
    save(fit_mark(LAUNCH_PT * scale, 1.0), os.path.join(launch, name))

# -------------------------------------------------------------------- Web
web = os.path.join(ROOT, 'web')
save(tile(64, margin=0.02), os.path.join(web, 'favicon.png'))
for px in (192, 512):
    save(tile(px, margin=0.04), os.path.join(web, 'icons', f'Icon-{px}.png'))
    maskable = ground(px)
    maskable.alpha_composite(safe_mark(px, MASKABLE_REACH))
    save(maskable.convert('RGB'), os.path.join(web, 'icons', f'Icon-maskable-{px}.png'))
save(full_icon(180), os.path.join(web, 'icons', 'apple-touch-icon.png'))

# ---------------------------------------------------------------- Windows
ico_sizes = [16, 20, 24, 32, 40, 48, 64, 96, 128, 256]
ico = os.path.join(ROOT, 'windows', 'runner', 'resources', 'app_icon.ico')
frames = [tile(px, margin=0.03 if px >= 48 else 0.0) for px in ico_sizes]
frames[-1].save(ico, format='ICO', sizes=[(px, px) for px in ico_sizes], append_images=frames[:-1])

# ----------------------------------------------- In-app logo, store listing
branding = os.path.join(ROOT, 'assets', 'branding')
save(tile(384), os.path.join(branding, 'logo.png'))
save(full_icon(1024), os.path.join(branding, 'app_icon_1024.png'))
save(full_icon(512), os.path.join(branding, 'app_icon_512.png'))
print('icons written')
