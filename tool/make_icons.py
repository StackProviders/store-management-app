"""Draws the My Store app icons (docs/UI_UX.md §9) and writes every Android,
iOS, web and Windows size.

The mark: an open goods box with an M on it. It is drawn here from its own
measures, the same ones as design/logo/source/logo.js (the vector files for
print and for designers are in design/logo). Change both or neither.

- Android: the rounded tile as the legacy icon; adaptive icon = the green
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
- With the website's folder as a second argument, its icons too.

Usage: python tool/make_icons.py <app root> [<website root>]   (needs Pillow)
"""
import json
import math
import os
import sys

from PIL import Image, ImageChops, ImageDraw

ROOT = sys.argv[1]
WEBSITE = sys.argv[2] if len(sys.argv) > 2 else None

# The app's own greens (lib/app/theme.dart).
BRAND, HERO = (5, 150, 105), (6, 95, 70)  # brand, and the hero gradient's first
HERO_HEX = '#065F46'  # launch screens
WHITE, MINT = (255, 255, 255), (110, 231, 183)
TILE_RADIUS = 114 / 512  # corner radius of the rounded tile, as a share of its side

# The mark on a 512 canvas. One gap everywhere: between the two flaps, and
# between the flaps and the box. `ink` is the M's line width.
MARK = dict(gap=20, flap_top=96, flap_bottom=188, bottom=418, left=112, foot=54, corner=10, ink=42)
# Up to 32 px: a wider gap and a heavier M.
SMALL = dict(MARK, gap=30, flap_bottom=184, ink=50)
SMALL_UP_TO = 32
LETTER = [(188, 364), (188, 272), (256, 338), (324, 272), (324, 364)]
CENTRE_Y = (MARK['flap_top'] + MARK['bottom']) / 2  # the mark's own middle

# Mark size where a platform only shows a circle: farthest point of the mark
# from the centre, as a share of the canvas.
ADAPTIVE_REACH = 0.26   # 108 dp layer; the safe zone is a 66 dp circle (0.306)
MASKABLE_REACH = 0.35   # web maskable; the safe zone is a circle of 0.40
MARK_REACH = math.hypot(256 - MARK['left'] - MARK['foot'], MARK['bottom'] - MARK['foot'] - CENTRE_Y) + MARK['foot']
LAUNCH_PT = 120         # iOS launch image, points (LaunchScreen.storyboard)


def rounded(points):
    """A polygon [(x, y, radius)] with its corners rounded, as many points."""
    out = []
    for i, (x, y, r) in enumerate(points):
        ax, ay, _ = points[i - 1]
        bx, by, _ = points[(i + 1) % len(points)]
        a, b = math.atan2(ay - y, ax - x), math.atan2(by - y, bx - x)
        half = abs((b - a + math.pi) % (2 * math.pi) - math.pi) / 2
        mid = math.atan2(math.sin(a) + math.sin(b), math.cos(a) + math.cos(b))
        cx, cy = x + math.cos(mid) * r / math.sin(half), y + math.sin(mid) * r / math.sin(half)
        # From the touching point on one side to the one on the other.
        turn = math.pi / 2 - half
        sign = 1 if math.sin(b - a) < 0 else -1
        for k in range(33):
            t = mid + math.pi - sign * turn + sign * 2 * turn * k / 32
            out.append((cx + math.cos(t) * r, cy + math.sin(t) * r))
    return out


class Pen:
    """Draws shapes given in 512-canvas units onto a large mask that is scaled
    down once at the end, so edges are smooth and neighbours leave no seam."""

    def __init__(self, size, scale):
        self.side = size * max(4, math.ceil(2048 / size))
        self.k = self.side / 512 * scale
        self.ox = self.side / 2 - 256 * self.k
        self.oy = self.side / 2 - CENTRE_Y * self.k

    def at(self, x, y):
        return (self.ox + x * self.k, self.oy + y * self.k)

    def shape(self, *polygons):
        img = Image.new('L', (self.side, self.side), 0)
        d = ImageDraw.Draw(img)
        for points in polygons:
            d.polygon([self.at(x, y) for x, y in points], fill=255)
        return img

    def line(self, points, width):
        """A line with round ends and round outer corners."""
        img = Image.new('L', (self.side, self.side), 0)
        d = ImageDraw.Draw(img)
        h = width / 2
        for (x0, y0), (x1, y1) in zip(points, points[1:]):
            n = math.hypot(x1 - x0, y1 - y0)
            nx, ny = (y1 - y0) / n * h, -(x1 - x0) / n * h
            d.polygon([self.at(x0 + nx, y0 + ny), self.at(x1 + nx, y1 + ny), self.at(x1 - nx, y1 - ny), self.at(x0 - nx, y0 - ny)], fill=255)
        for x, y in points:
            (ax, ay), (bx, by) = self.at(x - h, y - h), self.at(x + h, y + h)
            d.ellipse((ax, ay, bx, by), fill=255)
        return img


def draw_mark(size, scale=1.0, mono=None, m=MARK):
    """The mark in the middle of a transparent size×size canvas; `mono`: one
    colour only, with the M cut out of the box."""
    pen = Pen(size, scale)
    top, low, half = m['flap_top'], m['flap_bottom'], m['gap'] / 2
    left = [(152, top, 22), (256 - half, top, m['corner']), (256 - half, low, 8), (96, low, 22)]
    flaps = pen.shape(rounded(left), rounded([(512 - x, y, r) for x, y, r in reversed(left)]))
    lid, l, foot, c = low + m['gap'], m['left'], m['foot'], m['corner']
    box = pen.shape(rounded([(l, lid, c), (512 - l, lid, c), (512 - l, m['bottom'], foot), (l, m['bottom'], foot)]))
    letter = pen.line(LETTER, m['ink'])
    if mono:
        big = Image.new('RGBA', (pen.side, pen.side), (*mono, 0))
        big.putalpha(ImageChops.subtract(ImageChops.lighter(flaps, box), letter))
    else:
        big = Image.new('RGBA', (pen.side, pen.side), (*WHITE, 0))
        for colour, shape in ((MINT, flaps), (WHITE, box), (HERO, letter)):
            big.paste((*colour, 255), (0, 0), shape)
    return big.resize((size, size), Image.BOX)


def ground(size, visible=1.0):
    """The tile's green on a size×size square, light at the top left. With
    `visible` < 1 only the centre that share wide shows the whole blend, the
    rest goes on at its edge (adaptive icons show the middle 72 of 108 dp)."""
    n = 256
    dots = []
    for j in range(n):
        for i in range(n):
            x, y = (((v + 0.5) / n - 0.5) / visible + 0.5 for v in (i, j))
            t = min(1, max(0, (0.35 * x + y) / 1.1225))
            dots.append(tuple(round(a + (b - a) * t) for a, b in zip(BRAND, HERO)))
    img = Image.new('RGB', (n, n))
    img.putdata(dots)
    return img.resize((size, size), Image.BICUBIC if size > n else Image.LANCZOS).convert('RGBA')


def full_icon(size):
    """Full-bleed square with the mark (opaque)."""
    canvas = ground(size)
    if size <= SMALL_UP_TO:
        canvas.alpha_composite(draw_mark(size, 1.12, m=SMALL))
    else:
        canvas.alpha_composite(draw_mark(size))
    return canvas.convert('RGB')


def safe_mark(size, reach, mono=None):
    """The mark sized so its farthest point is `reach` × size from the centre."""
    return draw_mark(size, reach * 512 / MARK_REACH, mono=mono)


def maskable(size):
    """Full-bleed square that survives any mask the platform puts on it."""
    canvas = ground(size)
    canvas.alpha_composite(safe_mark(size, MASKABLE_REACH))
    return canvas.convert('RGB')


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
    """The mark alone, its height `fill` × size, centred."""
    return draw_mark(size, fill * 512 / (m['bottom'] - m['flap_top']), mono=mono, m=m)


def save(img, path, **kwargs):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path, optimize=True, **kwargs)


def save_ico(path, sizes):
    frames = [tile(px, margin=0.03 if px >= 48 else 0.0) for px in sizes]
    frames[-1].save(path, format='ICO', sizes=[(px, px) for px in sizes], append_images=frames[:-1])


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
<!-- Adaptive icon (Android 8+): the green ground behind the My Store mark;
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
    <color name="ic_launcher_background">{HERO_HEX}</color>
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
    save(maskable(px), os.path.join(web, 'icons', f'Icon-maskable-{px}.png'))
save(full_icon(180), os.path.join(web, 'icons', 'apple-touch-icon.png'))

# ---------------------------------------------------------------- Windows
save_ico(os.path.join(ROOT, 'windows', 'runner', 'resources', 'app_icon.ico'), [16, 20, 24, 32, 40, 48, 64, 96, 128, 256])

# ----------------------------------------------- In-app logo, store listing
branding = os.path.join(ROOT, 'assets', 'branding')
save(tile(384), os.path.join(branding, 'logo.png'))
save(full_icon(1024), os.path.join(branding, 'app_icon_1024.png'))
save(full_icon(512), os.path.join(branding, 'app_icon_512.png'))

# ------------------------------------------- The website (../store-management)
if WEBSITE:
    save_ico(os.path.join(WEBSITE, 'app', 'favicon.ico'), [16, 32, 48])
    save(full_icon(180), os.path.join(WEBSITE, 'app', 'apple-icon.png'))
    save(full_icon(512), os.path.join(WEBSITE, 'public', 'app', 'my-store-icon-512.png'))
    for px in (72, 96, 128, 192, 384, 512):  # manifest.json: "any maskable"
        save(maskable(px), os.path.join(WEBSITE, 'public', 'icons', f'icon-{px}x{px}.png'))
print('icons written')
