"""Draws the memo's product pictures (NEXT_TASKS 55) from one list, for both
places that print them, so the app's PDF and the website's memo stay the same:

- lib/core/pdf/memo_goods.dart (this app), and
- with the server's folder as a second argument, its lib/memo-goods.ts.

Most are outlines of the Phosphor icon font the app already carries (MIT,
assets/fonts/phosphor/LICENSE-Phosphor.txt). What the set does not have
(router, ONU, fridge, AC, rod, cement ...) is drawn here in the same manner:
a 256 square, 16 wide strokes, round ends.

A key is what a shop's settings keep: never rename or remove one, only add.

Usage: python tool/make_memo_goods.py <app root> [<server root>]
"""
import math
import os
import sys

import struct


class Ttf:
    def __init__(self, path):
        self.d = open(path, 'rb').read()
        n = struct.unpack('>H', self.d[4:6])[0]
        self.t = {}
        for i in range(n):
            tag, _, off, length = struct.unpack('>4sIII', self.d[12 + 16 * i:28 + 16 * i])
            self.t[tag.decode()] = (off, length)
        h = self.t['head'][0]
        self.upem = struct.unpack('>H', self.d[h + 18:h + 20])[0]
        self.long = struct.unpack('>h', self.d[h + 50:h + 52])[0]
        self.n = struct.unpack('>H', self.d[self.t['maxp'][0] + 4:self.t['maxp'][0] + 6])[0]
        hh = self.t['hhea'][0]
        self.asc, self.desc = struct.unpack('>hh', self.d[hh + 4:hh + 8])
        self.nh = struct.unpack('>H', self.d[hh + 34:hh + 36])[0]
        self.cmap = self._cmap()
        self.names = self._names()

    def _cmap(self):
        base = self.t['cmap'][0]
        out = {}
        for i in range(struct.unpack('>H', self.d[base + 2:base + 4])[0]):
            off = base + struct.unpack('>HHI', self.d[base + 4 + 8 * i:base + 12 + 8 * i])[2]
            fmt = struct.unpack('>H', self.d[off:off + 2])[0]
            if fmt == 12:
                for g in range(struct.unpack('>I', self.d[off + 12:off + 16])[0]):
                    a, b, s = struct.unpack('>III', self.d[off + 16 + 12 * g:off + 28 + 12 * g])
                    for c in range(a, b + 1):
                        out[c] = s + c - a
            elif fmt == 4:
                sc = struct.unpack('>H', self.d[off + 6:off + 8])[0] // 2
                rd = lambda o, f: struct.unpack('>%d%s' % (sc, f), self.d[o:o + 2 * sc])
                ends, starts = rd(off + 14, 'H'), rd(off + 16 + 2 * sc, 'H')
                deltas, ro = rd(off + 16 + 4 * sc, 'h'), rd(off + 16 + 6 * sc, 'H')
                for k in range(sc):
                    for c in range(starts[k], ends[k] + 1):
                        if c == 0xFFFF:
                            continue
                        if ro[k] == 0:
                            g = (c + deltas[k]) & 0xFFFF
                        else:
                            p = off + 16 + 6 * sc + 2 * k + ro[k] + 2 * (c - starts[k])
                            g = struct.unpack('>H', self.d[p:p + 2])[0]
                            g = (g + deltas[k]) & 0xFFFF if g else 0
                        if g:
                            out.setdefault(c, g)
        return out

    def _names(self):
        off, length = self.t['post']
        if struct.unpack('>I', self.d[off:off + 4])[0] != 0x20000:
            return {}
        n = struct.unpack('>H', self.d[off + 32:off + 34])[0]
        idx = struct.unpack('>%dH' % n, self.d[off + 34:off + 34 + 2 * n])
        p, strings = off + 34 + 2 * n, []
        while p < off + length:
            size = self.d[p]
            strings.append(self.d[p + 1:p + 1 + size].decode('latin1'))
            p += 1 + size
        return {strings[i - 258]: g for g, i in enumerate(idx) if i >= 258 and i - 258 < len(strings)}

    def _loca(self, g):
        o = self.t['loca'][0]
        if self.long:
            a, b = struct.unpack('>II', self.d[o + 4 * g:o + 4 * g + 8])
        else:
            a, b = (2 * v for v in struct.unpack('>HH', self.d[o + 2 * g:o + 2 * g + 4]))
        return a, b

    def contours(self, g):
        a, b = self._loca(g)
        if a == b:
            return []
        o = self.t['glyf'][0] + a
        nc = struct.unpack('>h', self.d[o:o + 2])[0]
        p = o + 10
        if nc < 0:
            out = []
            while True:
                flags, sub = struct.unpack('>HH', self.d[p:p + 4])
                p += 4
                if flags & 1:
                    dx, dy = struct.unpack('>hh', self.d[p:p + 4]); p += 4
                else:
                    dx, dy = struct.unpack('>bb', self.d[p:p + 2]); p += 2
                assert not flags & (8 | 0x40 | 0x80), 'scaled parts are not handled'
                out += [[(x + dx, y + dy, on) for x, y, on in c] for c in self.contours(sub)]
                if not flags & 0x20:
                    return out
        ends = struct.unpack('>%dH' % nc, self.d[p:p + 2 * nc])
        p += 2 * nc
        p += 2 + struct.unpack('>H', self.d[p:p + 2])[0]
        total, flags = ends[-1] + 1, []
        while len(flags) < total:
            f = self.d[p]; p += 1
            flags.append(f)
            if f & 8:
                flags += [f] * self.d[p]; p += 1

        def axis(short, same):
            nonlocal p
            v, out = 0, []
            for f in flags:
                if f & short:
                    v += self.d[p] if f & same else -self.d[p]; p += 1
                elif not f & same:
                    v += struct.unpack('>h', self.d[p:p + 2])[0]; p += 2
                out.append(v)
            return out

        xs = axis(2, 16)
        ys = axis(4, 32)
        out, s = [], 0
        for e in ends:
            out.append([(xs[i], ys[i], flags[i] & 1) for i in range(s, e + 1)])
            s = e + 1
        return out

    def advance(self, g):
        o = self.t['hmtx'][0] + 4 * min(g, self.nh - 1)
        return struct.unpack('>H', self.d[o:o + 2])[0]

    def svg_path(self, g, box=256):
        """Absolute M/L/Q/Z on a [box]-unit square, y down."""
        k = box / self.upem
        f = lambda v: '%d' % round(v)  # under 0.05 pt off where a memo prints it
        pt = lambda x, y: '%s %s' % (f(x * k), f((self.asc - y) * k))
        out = []
        for c in self.contours(g):
            if len(c) < 2:
                continue
            pts = []
            for i, (x, y, on) in enumerate(c):
                px, py, pon = c[i - 1]
                if not on and not pon:
                    pts.append(((x + px) / 2, (y + py) / 2, 1))
                pts.append((x, y, on))
            i0 = next(i for i, q in enumerate(pts) if q[2])
            pts = pts[i0:] + pts[:i0] + [pts[i0]]
            last = pt(*pts[0][:2])
            out.append('M' + last)
            i = 1
            while i < len(pts):
                if pts[i][2]:
                    to = pt(*pts[i][:2]); i += 1
                    if to != last and i < len(pts):  # Z draws the closing line
                        out.append('L' + to)
                else:
                    to = pt(*pts[i + 1][:2])
                    out.append('Q' + pt(*pts[i][:2]) + ' ' + to); i += 2
                last = to
            out.append('Z')
        return ''.join(out)


# -- Pictures the icon set does not have ---------------------------------------

def line(*pts):
    return 'M' + 'L'.join('%g %g' % p for p in pts)


def rect(x, y, w, h, r=12):
    return (f'M{x + r} {y}L{x + w - r} {y}Q{x + w} {y} {x + w} {y + r}L{x + w} {y + h - r}Q{x + w} {y + h} {x + w - r} {y + h}'
            f'L{x + r} {y + h}Q{x} {y + h} {x} {y + h - r}L{x} {y + r}Q{x} {y} {x + r} {y}Z')


def circle(cx, cy, r):
    k = 0.5523 * r
    g = lambda *v: ' '.join('%g' % round(n, 1) for n in v)
    return (f'M{g(cx + r, cy)}C{g(cx + r, cy + k, cx + k, cy + r, cx, cy + r)}C{g(cx - k, cy + r, cx - r, cy + k, cx - r, cy)}'
            f'C{g(cx - r, cy - k, cx - k, cy - r, cx, cy - r)}C{g(cx + k, cy - r, cx + r, cy - k, cx + r, cy)}Z')


def dot(x, y):
    """A stroke of no length: its round ends make the dot."""
    return f'M{x} {y}L{x + 0.1:g} {y}'


OWN = {
    'router': [rect(28, 132, 200, 76, 16), line((76, 132), (58, 56)), line((180, 132), (198, 56)), dot(76, 170), dot(108, 170), line((148, 170), (196, 170))],
    'onu': [rect(44, 60, 168, 148, 16), dot(84, 100), dot(116, 100), dot(148, 100), dot(180, 100), rect(76, 144, 36, 32, 4), rect(144, 144, 36, 32, 4)],
    'fridge': [rect(64, 24, 128, 200, 16), line((64, 100), (192, 100)), line((92, 56), (92, 72)), line((92, 128), (92, 160)), line((84, 224), (84, 236)), line((172, 224), (172, 236))],
    'ac': [rect(24, 56, 208, 88, 16), line((56, 112), (200, 112)), 'M80 176Q96 188 80 200Q64 212 80 224', 'M128 176Q144 188 128 200Q112 212 128 224', 'M176 176Q192 188 176 200Q160 212 176 224'],
    'iron': ['M32 184L224 184L208 112Q204 88 176 88L112 88Q48 104 32 184Z', 'M112 88Q112 56 144 56L192 56', line((104, 136), (168, 136)), line((32, 208), (224, 208))],
    'cold_drink': ['M72 80L184 80L168 216Q167 224 158 224L98 224Q89 224 88 216Z', line((128, 80), (144, 24), (176, 24)), line((78, 128), (178, 128)), dot(116, 168), dot(140, 188)],
    'oil': ['M88 88L88 208Q88 224 104 224L168 224Q184 224 184 208L184 88Q184 72 160 64L160 40L112 40L112 64Q88 72 88 88Z', line((104, 24), (168, 24)), 'M136 112Q112 144 112 160Q112 184 136 184Q160 184 160 160Q160 144 136 112Z'],
    'rice': ['M80 72Q40 112 48 192Q50 224 80 224L176 224Q206 224 208 192Q216 112 176 72Z', 'M80 72L64 32Q96 48 128 32Q160 48 192 32L176 72', line((80, 72), (176, 72)), 'M128 112Q108 136 128 160Q148 136 128 112Z', 'M92 148Q84 176 108 188Q114 164 92 148Z', 'M164 148Q172 176 148 188Q142 164 164 148Z'],
    'rod': [line((24, 168), (168, 24)), line((56, 200), (200, 56)), line((88, 232), (232, 88)), line((72, 88), (168, 184)), line((112, 48), (208, 144))],
    'cement': ['M40 40Q128 60 216 40Q204 128 216 216Q128 196 40 216Q52 128 40 40Z', line((92, 104), (164, 104)), line((92, 136), (164, 136)), line((108, 168), (148, 168))],
    'jewellery': ['M72 48L184 48L232 104L128 216L24 104Z', line((24, 104), (232, 104)), 'M128 48L88 104L128 216L168 104Z'],
    'tin': ['M24 72Q44 48 64 72Q84 96 104 72Q124 48 144 72Q164 96 184 72Q208 48 232 72L232 184Q208 160 184 184Q164 208 144 184Q124 160 104 184Q84 208 64 184Q44 160 24 184Z', line((64, 72), (64, 184)), line((104, 72), (104, 184)), line((144, 72), (144, 184)), line((184, 72), (184, 184))],
    'tiles': [rect(40, 40, 176, 176, 8), line((128, 40), (128, 216)), line((40, 128), (216, 128)), line((64, 104), (104, 64)), line((152, 192), (192, 152))],
    'tap': ['M24 120L120 120Q128 120 128 112L128 88L160 88L160 112Q160 120 168 120L176 120Q216 120 216 160L216 176L176 176L176 168Q176 160 168 160L24 160Z', line((144, 88), (144, 48)), line((104, 48), (184, 48)), line((196, 208), (196, 220))],
    'gas': ['M72 104Q72 72 104 72L152 72Q184 72 184 104L184 200Q184 224 160 224L96 224Q72 224 72 200Z', 'M96 72L96 40Q96 32 104 32L152 32Q160 32 160 40L160 72', line((128, 72), (128, 56)), line((72, 136), (184, 136))],
    'saree': ['M56 48L168 48Q200 48 200 80L200 208L88 208Q56 208 56 176Z', line((56, 88), (200, 88)), line((56, 168), (200, 168)), 'M128 108Q108 128 128 148Q148 128 128 108Z', dot(88, 128), dot(168, 128)],
    'pump': [circle(96, 136, 56), circle(96, 136, 20), 'M96 80L96 40L136 40', 'M152 136L216 136L216 176L144 176', line((40, 216), (216, 216)), line((72, 188), (64, 216)), line((120, 188), (128, 216))],
}

# -- The list ------------------------------------------------------------------
#
# key, the shop types it is offered to first (empty: the general ones), Bangla
# name, English name, and the icon-font code (None: drawn above).

E, G, P, C, W, D = 'electronics', 'grocery', 'pharmacy', 'construction', 'clothing', 'paddy'
GOODS = [
    ('mobile', [E], 'মোবাইল', 'Mobile', 0xe1e0),  # deviceMobile
    ('router', [E], 'রাউটার', 'Router', None),
    ('onu', [E], 'অনু', 'ONU', None),
    ('laptop', [E], 'ল্যাপটপ', 'Laptop', 0xe586),  # laptop
    ('computer', [E], 'কম্পিউটার', 'Computer', 0xe562),  # desktopTower
    ('tv', [E], 'টিভি', 'TV', 0xe754),  # television
    ('cctv', [E], 'সিসি ক্যামেরা', 'CCTV', 0xeca4),  # securityCamera
    ('headphone', [E], 'হেডফোন', 'Headphones', 0xe2a6),  # headphones
    ('speaker', [E], 'স্পিকার', 'Speaker', 0xea08),  # speakerHifi
    ('charger', [E], 'চার্জার', 'Charger', 0xeb5c),  # plugCharging
    ('battery', [E], 'ব্যাটারি', 'Battery', 0xe0c0),  # batteryFull
    ('fan', [E], 'ফ্যান', 'Fan', 0xe9f2),  # fan
    ('bulb', [E, C], 'বাল্ব', 'Bulb', 0xe2dc),  # lightbulb
    ('switch_socket', [E, C], 'সুইচ ও প্লাগ', 'Switch, plug', 0xe946),  # plug
    ('cable', [E, C], 'ক্যাবল', 'Cable', 0xeb56),  # plugs
    ('fridge', [E], 'ফ্রিজ', 'Fridge', None),
    ('ac', [E], 'এসি', 'AC', None),
    ('washing_machine', [E], 'ওয়াশিং মেশিন', 'Washing machine', 0xede8),  # washingMachine
    ('oven', [E], 'ওভেন', 'Oven', 0xed8c),  # oven
    ('rice_cooker', [E], 'রাইস কুকার', 'Rice cooker', 0xe764),  # cookingPot
    ('iron', [E], 'আয়রন', 'Iron', None),
    ('ips', [E], 'আইপিএস', 'IPS', 0xee30),  # carBattery
    ('solar', [E], 'সোলার', 'Solar', 0xed7a),  # solarPanel
    ('pump', [E, C], 'পানির পাম্প', 'Water pump', None),
    ('watch', [E], 'ঘড়ি', 'Watch', 0xe4e6),  # watch
    ('sim', [E], 'সিম কার্ড', 'SIM card', 0xe664),  # simCard
    ('camera', [E], 'ক্যামেরা', 'Camera', 0xe10e),  # camera
    ('printer', [E], 'প্রিন্টার', 'Printer', 0xe3dc),  # printer
    ('keyboard', [E], 'কিবোর্ড', 'Keyboard', 0xe2d8),  # keyboard
    ('mouse', [E], 'মাউস', 'Mouse', 0xe33a),  # mouse
    ('game', [E], 'গেমিং', 'Gaming', 0xe26e),  # gameController
    ('torch', [E], 'টর্চ', 'Torch', 0xe246),  # flashlight
    ('hair_dryer', [E], 'হেয়ার ড্রায়ার', 'Hair dryer', 0xea66),  # hairDryer
    ('service', [E], 'সার্ভিসিং', 'Servicing', 0xe5d4),  # wrench

    ('rice', [G, D], 'চাল', 'Rice', None),
    ('oil', [G], 'তেল', 'Oil', None),
    ('egg', [G], 'ডিম', 'Eggs', 0xe812),  # egg
    ('fish', [G], 'মাছ', 'Fish', 0xe728),  # fish
    ('vegetable', [G], 'সবজি', 'Vegetables', 0xed38),  # carrot
    ('fruit', [G], 'ফল', 'Fruit', 0xee40),  # orange
    ('spice', [G], 'মসলা', 'Spices', 0xe94a),  # pepper
    ('tea', [G], 'চা', 'Tea', 0xe8e6),  # teaBag
    ('coffee', [G], 'কফি', 'Coffee', 0xe1c2),  # coffee
    ('bread', [G], 'রুটি', 'Bread', 0xe81c),  # bread
    ('biscuit', [G], 'বিস্কুট', 'Biscuits', 0xe6ca),  # cookie
    ('cold_drink', [G], 'কোমল পানীয়', 'Cold drinks', None),
    ('ice_cream', [G], 'আইসক্রিম', 'Ice cream', 0xe804),  # iceCream
    ('cake', [G], 'কেক ও মিষ্টি', 'Cake, sweets', 0xe780),  # cake
    ('jar', [G], 'মধু ও ঘি', 'Honey, ghee', 0xe7e1),  # jarLabel
    ('soap', [G], 'সাবান', 'Soap', 0xe630),  # handSoap
    ('broom', [G], 'ঘর পরিষ্কার', 'Cleaning', 0xec54),  # broom
    ('gas', [G], 'গ্যাস', 'Gas cylinder', None),

    ('medicine', [P], 'ওষুধ', 'Medicine', 0xe700),  # pill
    ('syringe', [P], 'ইনজেকশন', 'Injection', 0xe968),  # syringe
    ('first_aid', [P], 'ফার্স্ট এইড', 'First aid', 0xe570),  # firstAidKit
    ('bandage', [P], 'ব্যান্ডেজ', 'Bandage', 0xe0b2),  # bandaids
    ('pressure', [P], 'প্রেশার মাপা', 'Blood pressure', 0xe2ac),  # heartbeat
    ('thermometer', [P], 'থার্মোমিটার', 'Thermometer', 0xe5c6),  # thermometer
    ('stethoscope', [P], 'স্টেথোস্কোপ', 'Stethoscope', 0xe7ea),  # stethoscope
    ('mask', [P], 'মাস্ক', 'Mask', 0xe56a),  # faceMask
    ('eye_drop', [P], 'ড্রপ', 'Drops', 0xe568),  # eyedropper
    ('tooth', [P], 'দাঁতের যত্ন', 'Dental care', 0xe9cc),  # tooth
    ('baby', [P, G], 'শিশুর যত্ন', 'Baby care', 0xe774),  # baby
    ('lab', [P], 'পরীক্ষা', 'Tests', 0xe7a0),  # testTube
    ('wheelchair', [P], 'হুইলচেয়ার', 'Wheelchair', 0xe4e8),  # wheelchair

    ('rod', [C], 'রড', 'Rod', None),
    ('cement', [C], 'সিমেন্ট', 'Cement', None),
    ('brick', [C], 'ইট', 'Bricks', 0xe688),  # wall
    ('tin', [C], 'টিন', 'Tin sheet', None),
    ('paint', [C], 'রং', 'Paint', 0xe392),  # paintBucket
    ('paint_roller', [C], 'ব্রাশ ও রোলার', 'Brush, roller', 0xe6f4),  # paintRoller
    ('pipe', [C], 'পাইপ', 'Pipe', 0xed86),  # pipe
    ('tap', [C], 'কল ও ফিটিংস', 'Taps, fittings', None),
    ('shower', [C], 'শাওয়ার', 'Shower', 0xe776),  # shower
    ('sanitary', [C], 'স্যানিটারি', 'Sanitary', 0xe79a),  # toilet
    ('tiles', [C], 'টাইলস', 'Tiles', None),
    ('hammer', [C], 'যন্ত্রপাতি', 'Tools', 0xe80e),  # hammer
    ('hardware', [C], 'হার্ডওয়্যার', 'Hardware', 0xeca0),  # toolbox
    ('nut_bolt', [C], 'নাট-বল্টু', 'Nuts, bolts', 0xe38c),  # nut
    ('lock', [C], 'তালা', 'Locks', 0xe2fa),  # lock
    ('door', [C], 'দরজা', 'Doors', 0xe61c),  # door
    ('ladder', [C], 'মই', 'Ladder', 0xe9e4),  # ladder

    ('shirt', [W], 'শার্ট', 'Shirts', 0xe670),  # tShirt
    ('pants', [W], 'প্যান্ট', 'Pants', 0xec88),  # pants
    ('dress', [W], 'থ্রি-পিস', 'Dresses', 0xea7e),  # dress
    ('saree', [W], 'শাড়ি', 'Saree', None),
    ('cloth', [W], 'কাপড়', 'Clothes', 0xea92),  # shirtFolded
    ('winter', [W], 'শীতের কাপড়', 'Winter wear', 0xecd0),  # hoodie
    ('shoes', [W], 'জুতা', 'Shoes', 0xe80c),  # sneaker
    ('heels', [W], 'লেডিস জুতা', "Ladies' shoes", 0xe8e8),  # highHeel
    ('bag', [W], 'ব্যাগ', 'Bags', 0xe29c),  # handbag
    ('cap', [W], 'ক্যাপ', 'Caps', 0xea28),  # baseballCap
    ('belt', [W], 'বেল্ট', 'Belts', 0xea2c),  # belt
    ('sunglasses', [W, P], 'চশমা', 'Glasses', 0xe816),  # sunglasses
    ('bedsheet', [W], 'বিছানার চাদর', 'Bed sheets', 0xe0cc),  # bed
    ('towel', [W], 'তোয়ালে', 'Towels', 0xede6),  # towel
    ('tailor', [W], 'দর্জি', 'Tailoring', 0xeae0),  # scissors
    ('yarn', [W], 'সুতা', 'Yarn', 0xed9a),  # yarn

    ('paddy', [D, G], 'ধান', 'Paddy', 0xec68),  # grains
    ('seed', [D], 'বীজ ও সার', 'Seed, fertiliser', 0xebae),  # plant
    ('feed', [D], 'গরুর খাবার', 'Cattle feed', 0xeabe),  # cow
    ('tractor', [D], 'কৃষি যন্ত্র', 'Farm machines', 0xec6e),  # tractor
    ('truck', [D, C], 'পরিবহন', 'Transport', 0xe4b4),  # truck

    ('goods', [], 'সব পণ্য', 'All goods', 0xe390),  # package
    ('gift', [], 'গিফট', 'Gifts', 0xe276),  # gift
    ('book', [], 'বই', 'Books', 0xe758),  # books
    ('stationery', [], 'খাতা-কলম', 'Stationery', 0xe906),  # pencilRuler
    ('toys', [], 'খেলনা', 'Toys', 0xe596),  # puzzlePiece
    ('sports', [], 'খেলার সামগ্রী', 'Sports', 0xe716),  # soccerBall
    ('furniture', [], 'ফার্নিচার', 'Furniture', 0xe012),  # armchair
    ('jewellery', [], 'গয়না', 'Jewellery', None),
    ('cosmetics', [], 'কসমেটিকস', 'Cosmetics', 0xe7e4),  # sprayBottle
    ('food', [], 'খাবার', 'Food', 0xeaa4),  # bowlFood
    ('motorcycle', [], 'মোটরসাইকেল', 'Motorcycle', 0xe80a),  # motorcycle
    ('bicycle', [], 'সাইকেল', 'Bicycle', 0xe0d6),  # bicycle
    ('tyre', [], 'টায়ার', 'Tyres', 0xedd2),  # tire
    ('parts', [], 'পার্টস', 'Spare parts', 0xe270),  # gear
    ('flower', [], 'ফুল', 'Flowers', 0xeacc),  # flowerTulip
    ('nursery', [], 'চারা গাছ', 'Plants', 0xec22),  # pottedPlant
    ('mobile_banking', [], 'মোবাইল ব্যাংকিং', 'Mobile banking', 0xea8c),  # handCoins
]


# -- Writing -------------------------------------------------------------------

def pictures(root):
    font = Ttf(os.path.join(root, 'assets/fonts/phosphor/Phosphor-Regular.ttf'))
    seen = set()
    for key, types, bn, en, code in GOODS:
        assert key not in seen and len(bn) <= 40 and len(en) <= 40, key
        seen.add(key)
        stroke = code is None
        yield key, types, bn, en, ''.join(OWN[key]) if stroke else font.svg_path(font.cmap[code]), stroke
    assert set(OWN) <= seen


def write(path, text):
    with open(path, 'w', encoding='utf-8', newline='\n') as out:
        out.write(text)
    print('%s: %d KB' % (path, len(text.encode()) // 1024))


def main():
    root = sys.argv[1]
    goods = list(pictures(root))
    quoted = lambda v: '"%s"' % v if "'" in v else "'%s'" % v
    write(os.path.join(root, 'lib/core/memo_goods_data.dart'),
          '// Made by tool/make_memo_goods.py; change that and run it again.\n'
          '// The pictures without `stroke` are outlines of Phosphor icons (MIT,\n'
          '// assets/fonts/phosphor/LICENSE-Phosphor.txt).\n'
          '// dart format off\n'
          "part of 'memo_goods.dart';\n\n"
          'const _goods = <MemoGood>[\n' +
          ''.join("  MemoGood('%s', bn: %s, en: %s, types: [%s], path: '%s'%s),\n" % (
              key, quoted(bn), quoted(en), ', '.join('ShopTypeId.' + t for t in types), path, ', stroke: true' if stroke else '')
              for key, types, bn, en, path, stroke in goods) +
          '];\n')
    if len(sys.argv) > 2:
        write(os.path.join(sys.argv[2], 'lib/memo-goods.ts'),
              '/**\n'
              ' * The pictures a shop may put under its memo\'s heading (app NEXT_TASKS ৫৫),\n'
              ' * by the key its settings keep: a path on a 256 square. Made by the app\'s\n'
              ' * tool/make_memo_goods.py, so the PDF and the web draw the same; change the\n'
              ' * list there. The app shows the names, a shop\'s settings carry its own.\n'
              ' *\n'
              ' * The pictures without `stroke` are outlines of Phosphor icons\n'
              ' * (https://phosphoricons.com), MIT License, Copyright (c) 2020-2021\n'
              ' * Phosphor Icons.\n'
              ' */\n'
              'export type MemoGoodPicture = { d: string; stroke?: true }\n\n'
              'export const MEMO_GOODS: Readonly<Record<string, MemoGoodPicture>> = {\n' +
              ''.join('    %s: { d: "%s"%s },\n' % (key, path, ', stroke: true' if stroke else '') for key, _, _, _, path, stroke in goods) +
              '}\n')


if __name__ == '__main__':
    main()
