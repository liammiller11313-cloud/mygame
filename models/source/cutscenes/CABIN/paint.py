"""The pictures on the instruments and the placards. Run with a Python that has PIL."""
import math, os, random
from PIL import Image, ImageDraw, ImageFont
H = os.path.dirname(os.path.abspath(__file__)); K = 2
F = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def font(s): return ImageFont.truetype(F, s * K)
G, AM, BL, WH, RED = (70, 230, 150), (255, 172, 56), (90, 196, 255), (230, 230, 226), (255, 70, 50)
dim = lambda c, k: tuple(int(q * k) for q in c)
im = Image.new('RGB', (1024 * K, 1024 * K), (4, 6, 6)); d = ImageDraw.Draw(im); R = {}
def cell(n, x, y, w, h, bg): R[n] = (x, y, w, h); d.rectangle([x * K, y * K, (x + w) * K, (y + h) * K], fill=bg); return lambda *p: [(x + a) * K if i % 2 == 0 else (y + a) * K for i, a in enumerate(p)]
def text(p, s, c, sz, anchor='mm'): d.text(tuple(p), s, fill=c, font=font(sz), anchor=anchor)
def clip(x, y, w, h, f):
    t = Image.new('RGB', im.size, (0, 0, 0)); m = Image.new('L', im.size, 0); ImageDraw.Draw(m).rectangle([x * K, y * K, (x + w) * K, (y + h) * K], fill=255); q = im.copy(); f(ImageDraw.Draw(q)); im.paste(q, (0, 0), m)
# 1: which way is up, in green
p = cell('d0', 0, 0, 380, 292, dim(G, .16))
def f(d):
    a = math.radians(-9); cx, cy = 190, 150
    def r(x, y): return ((cx + x * math.cos(a) - y * math.sin(a)) * K, (cy + x * math.sin(a) + y * math.cos(a)) * K)
    d.polygon([r(-400, 0), r(400, 0), r(400, 400), r(-400, 400)], fill=dim(G, .42)); d.line([r(-400, 0), r(400, 0)], fill=G, width=9 * K)
    for i, w in ((-2, 60), (-1, 40), (1, 40), (2, 60)): d.line([r(-w, i * 44), r(w, i * 44)], fill=G, width=6 * K)
clip(0, 0, 380, 292, f); d.line(p(100, 150, 160, 150, 160, 168), fill=WH, width=10 * K); d.line(p(280, 150, 220, 150, 220, 168), fill=WH, width=10 * K); d.ellipse(p(182, 142, 198, 158), fill=WH); d.rectangle(p(10, 60, 62, 240), fill=dim(G, .1)); d.rectangle(p(318, 60, 370, 240), fill=dim(G, .1))
for i in range(6): d.line(p(44, 72 + i * 32, 62, 72 + i * 32), fill=G, width=5 * K); d.line(p(318, 72 + i * 32, 336, 72 + i * 32), fill=G, width=5 * K)
text(p(36, 32), '80', G, 34); text(p(344, 32), '240', G, 30)
# 2: the engine, in amber
p = cell('d1', 384, 0, 380, 292, dim(AM, .13))
for i, (h, t) in enumerate(((.72, 'N1'), (.78, 'N2'), (.55, 'OIL'), (.62, 'TEMP'), (.34, 'FUEL'))):
    x = 22 + i * 70; d.rectangle(p(x, 40, x + 46, 230), fill=dim(AM, .24)); d.rectangle(p(x, 40 + 190 * (1 - h), x + 46, 230), fill=AM if i != 4 else RED); d.line(p(x - 5, 80, x + 51, 80), fill=RED, width=6 * K); text(p(x + 23, 256), t, AM, 21)
# 3: what is around, in green
p = cell('d2', 0, 300, 380, 292, dim(G, .12)); c = (190, 262)
for q in range(40): a = math.radians(200 + q * 1.6); d.pieslice(p(c[0] - 240, c[1] - 240, c[0] + 240, c[1] + 240), 200 + q * 1.6, 202 + q * 1.6, fill=dim(G, .14 + .010 * q))
for r in (80, 160, 240): d.arc(p(c[0] - r, c[1] - r, c[0] + r, c[1] + r), 190, 350, fill=dim(G, .8), width=5 * K)
for a in (210, 240, 270, 300, 330): d.line(p(*c, c[0] + 240 * math.cos(math.radians(a)), c[1] + 240 * math.sin(math.radians(a))), fill=dim(G, .45), width=4 * K)
random.seed(4)
for a, r in ((230, 120), (236, 190), (252, 150), (285, 205), (300, 100), (318, 180), (262, 90)): x, y = c[0] + r * math.cos(math.radians(a)), c[1] + r * math.sin(math.radians(a)); d.ellipse(p(x - 9, y - 9, x + 9, y + 9), fill=(200, 255, 220))
im.paste((4, 6, 6), (0, 592 * K, 768 * K, 600 * K))
# 4: the map, in blue
p = cell('d3', 384, 300, 380, 292, dim(BL, .16))
def f(d):
    o = lambda *q: [(384 + a) * K if i % 2 == 0 else (300 + a) * K for i, a in enumerate(q)]
    d.polygon(o(0, 0, 130, 0, 90, 80, 130, 150, 60, 230, 90, 292, 0, 292), fill=dim(BL, .42)); d.line(o(90, 292, 170, 210, 250, 190, 300, 90, 380, 60), fill=WH, width=8 * K, joint='curve'); d.line(o(170, 0, 210, 100, 380, 170), fill=dim(BL, .7), width=6 * K); d.line(o(210, 100, 180, 200, 200, 292), fill=dim(BL, .7), width=6 * K)
    for i in range(5): d.line(o(i * 95, 0, i * 95, 292), fill=dim(BL, .3), width=3 * K); d.line(o(0, i * 73, 380, i * 73), fill=dim(BL, .3), width=3 * K)
    d.polygon(o(250, 160, 272, 214, 250, 200, 228, 214), fill=(255, 255, 255)); d.ellipse(o(286, 74, 316, 104), outline=AM, width=8 * K)
clip(384, 300, 380, 292, f)
# the radio on the console
p = cell('con', 768, 0, 252, 366, dim(G, .12))
for i, t in enumerate(('121.50', '243.00', '118.30', '34.750')): d.rectangle(p(16, 18 + i * 62, 236, 66 + i * 62), fill=dim(G, .24)); text(p(126, 43 + i * 62), t, G if i else WH, 40)
for i in range(3):
    for j in range(2): d.rectangle(p(20 + i * 74, 276 + j * 42, 80 + i * 74, 306 + j * 42), fill=dim(G, .6 if (i + j) % 2 else .95))
# round ones
def dial(n, x, y, a, col, marks=10, red=None):
    p = cell(n, x, y, 124, 124, (5, 7, 8)); d.ellipse(p(2, 2, 122, 122), fill=(16, 20, 21))
    if red: d.arc(p(8, 8, 116, 116), red[0], red[1], fill=RED, width=9 * K)
    for i in range(marks): q = math.radians(135 + i * 270 / (marks - 1)); d.line(p(62 + 40 * math.cos(q), 62 + 40 * math.sin(q), 62 + 54 * math.cos(q), 62 + 54 * math.sin(q)), fill=WH, width=6 * K)
    q = math.radians(a); d.line(p(62 - 12 * math.cos(q), 62 - 12 * math.sin(q), 62 + 46 * math.cos(q), 62 + 46 * math.sin(q)), fill=col, width=10 * K); d.ellipse(p(52, 52, 72, 72), fill=col)
dial('r0', 768, 370, 250, AM, 9, (30, 45)); dial('r1', 896, 370, 300, AM, 9, (350, 45)); dial('r2', 768, 498, 200, WH, 7); dial('r3', 896, 498, 330, G, 9, (10, 45))
# over the pilots' heads
for i, (n, c) in enumerate((('o0', AM), ('o1', G), ('o2', AM))):
    p = cell(n, [0, 384, 0][i], [600, 600, 792][i], 380, 186, dim(c, .10))
    for a in range(5):
        for b in range(2): on = (a * 3 + b * 5 + i * 2) % 7; d.rounded_rectangle(p(14 + a * 72, 16 + b * 84, 74 + a * 72, 84 + b * 84), 8 * K, fill=dim(c, .95 if on < 3 else .38)); d.line(p(26 + a * 72, 58 + b * 84, 62 + a * 72, 58 + b * 84), fill=dim(c, .1 if on < 3 else .8), width=8 * K)
# the row of small lamps
p = cell('an', 384, 792, 510, 90, (8, 9, 9))
for i, (t, c, on) in enumerate((('FIRE', RED, 0), ('OIL', AM, 0), ('DOOR', AM, 1), ('GEN', G, 1), ('RPM', RED, 0), ('FUEL', AM, 1))): d.rounded_rectangle(p(6 + i * 84, 8, 82 + i * 84, 82), 8 * K, fill=dim(c, 1 if on else .22)); text(p(44 + i * 84, 45), t, (10, 10, 10) if on else dim(c, .8), 24)
p = cell('com', 770, 630, 200, 150, (190, 186, 170)); d.line(p(100, 0, 100, 150), fill=RED, width=9 * K); [d.line(p(20 + i * 32, 90, 20 + i * 32, 130), fill=(20, 20, 20), width=7 * K) for i in range(6)]; text(p(100, 45), 'N 3', (20, 20, 20), 48)
os.makedirs(H + '/paint', exist_ok=True); im.resize((1024, 1024), Image.LANCZOS).save(H + '/paint/panel.png')
# placards
im = Image.new('RGB', (1024, 1024), (200, 200, 200)); d = ImageDraw.Draw(im); K = 1; Q = {}
def plate(n, x, y, w, h, bg, fg, lines, sz, edge=True):
    Q[n] = (x, y, w, h); d.rectangle([x, y, x + w, y + h], fill=bg)
    if edge: d.rectangle([x + 9, y + 9, x + w - 9, y + h - 9], outline=fg, width=7)
    for i, t in enumerate(lines): d.text((x + w / 2, y + h / 2 + (i - (len(lines) - 1) / 2) * sz * 1.18), t, fill=fg, font=font(sz), anchor='mm')
plate('belts', 0, 0, 512, 200, (196, 158, 58), (24, 24, 22), ['BUCKLE UP', 'BEFORE LIFT-OFF'], 46); plate('head', 0, 210, 512, 150, (150, 34, 26), (226, 220, 206), ['MIND YOUR HEAD'], 42); plate('load', 0, 370, 512, 230, (54, 60, 46), (196, 196, 176), ['MAX LOAD', '2200 LB', '6 SEATS'], 46); plate('aid', 0, 610, 400, 150, (222, 220, 210), (160, 30, 26), ['FIRST AID'], 58)
im.save(H + '/paint/placard.png')
import json; json.dump({'panel': R, 'placard': Q}, open(H + '/paint/cells.json', 'w'))
