"""The pictures of the house: drawn as flat shapes first, then gone over with a brush, stroke by stroke. PIL and numpy.
    python -I paint.py [name ...]   -> paint/<name>.png"""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageChops
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(HERE, 'paint')
CAL = '/usr/share/fonts/truetype/crosextra/Caladea-Bold.ttf'; CALR = '/usr/share/fonts/truetype/crosextra/Caladea-Italic.ttf'; INTER = '/usr/share/fonts/opentype/inter/InterDisplay-ExtraBold.otf'
font = lambda f, s: ImageFont.truetype(f, int(s))
CREAM = (230, 216, 186); INK = (34, 30, 32); RED = (158, 48, 38); MUSTARD = (212, 156, 58)

class Sheet:
    """Drawn three times as large; places in hundredths of the width and height, y down."""
    def __init__(s, w, h, back=(255, 255, 255), up=2):
        s.w, s.h, s.up = w, h, up; s.im = Image.new('RGB', (w * up, h * up), back); s.d = ImageDraw.Draw(s.im)
    def p(s, x, y): return (x * s.w * s.up / 100, y * s.h * s.up / 100)
    def poly(s, P, c): s.d.polygon([s.p(*q) for q in P], fill=c)
    def oval(s, x, y, rx, ry, c, line=None, w=0): a, b = s.p(x - rx, y - ry), s.p(x + rx, y + ry); s.d.ellipse([a, b], fill=c, outline=line, width=int(w * s.up))
    def box(s, x, y, w, h, c, r=0, line=None, lw=0): s.d.rounded_rectangle([s.p(x, y), s.p(x + w, y + h)], r * s.up, fill=c, outline=line, width=int(lw * s.up))
    def line(s, P, c, w): s.d.line([s.p(*q) for q in P], fill=c, width=max(1, int(w * s.up)), joint='curve'); [s.d.ellipse([q[0] - w * s.up / 2, q[1] - w * s.up / 2, q[0] + w * s.up / 2, q[1] + w * s.up / 2], fill=c) for q in (s.p(*P[0]), s.p(*P[-1]))]
    def fade(s, y0, y1, a, b, x0=0, x1=100):
        for i in range(int(y0 * s.h * s.up / 100), int(y1 * s.h * s.up / 100)):
            f = (i / (s.h * s.up / 100) - y0) / (y1 - y0); s.d.line([(x0 * s.w * s.up / 100, i), (x1 * s.w * s.up / 100, i)], fill=tuple(int(p + (q - p) * f) for p, q in zip(a, b)))
    def text(s, t, x, y, size, c, f=CAL, turn=0, anchor='mm', bold=0):
        F = font(f, size * s.up); l = Image.new('L', s.im.size, 0); ImageDraw.Draw(l).text(s.p(x, y), t, 255, F, anchor=anchor, stroke_width=int(bold * s.up))
        if turn: l = l.rotate(turn, Image.BICUBIC, center=s.p(x, y))
        s.im.paste(Image.new('RGB', s.im.size, c), (0, 0), l); s.d = ImageDraw.Draw(s.im)
    def end(s): return s.im.resize((s.w, s.h), Image.LANCZOS)

def noise(h, w, cell, seed, octaves=4):
    r = np.random.default_rng(seed); out = np.zeros((h, w)); a = 1.
    for o in range(octaves):
        c = max(cell / 2 ** o, 1.5); g = r.random((int(h / c) + 3, int(w / c) + 3)); im = Image.fromarray((g * 255).astype(np.uint8)).resize((int(g.shape[1] * c), int(g.shape[0] * c)), Image.BICUBIC)
        out += a * (np.asarray(im, float)[:h, :w] / 255 - .5); a *= .5
    return out
def hand(P, r, k=.5):
    """A line drawn by hand: never quite straight."""
    out = []
    for a, b in zip(P, P[1:]):
        n = max(2, int(math.hypot(b[0] - a[0], b[1] - a[1]) / 4))
        for i in range(n): f = i / n; out.append((a[0] + (b[0] - a[0]) * f + r.normal(0, k), a[1] + (b[1] - a[1]) * f + r.normal(0, k)))
    return out + [P[-1]]

def oil(im, seed=1, flow=None, passes=((26, 9), (15, 5), (8, 2.6)), jit=9, keep=.25):
    """Goes over it with three brushes, each stroke along the shapes, the smallest only where something is."""
    r = np.random.default_rng(seed); a = np.asarray(im, float); h, w = a.shape[:2]; up = 2
    g = np.asarray(im.convert('L').filter(ImageFilter.GaussianBlur(2.5)), float); gy, gx = np.gradient(g); mag = np.hypot(gx, gy)
    def sm(x, q):
        k = np.exp(-.5 * (np.arange(-int(q * 2.5), int(q * 2.5) + 1) / q) ** 2); k /= k.sum(); m = len(k) // 2
        for ax in (0, 1): x = np.apply_along_axis(lambda l: np.convolve(np.pad(l, m, 'edge'), k, 'valid'), ax, x)
        return x
    xx, xy, yy = sm(gx * gx, 7), sm(gx * gy, 7), sm(gy * gy, 7); ang = .5 * np.arctan2(2 * xy, xx - yy) + math.pi / 2; calm = np.hypot(xx - yy, 2 * xy) < 1.2
    if flow is not None: ang = np.where(calm, flow(*np.meshgrid(np.arange(w) / w, np.arange(h) / h)), ang)
    ang = ang + noise(h, w, 60, seed) * .8
    can = Image.fromarray(np.clip(a * .9 + 8, 0, 255).astype(np.uint8)).resize((w * up, h * up)); d = ImageDraw.Draw(can)
    for (ln, wd) in passes:
        src = np.asarray(im.filter(ImageFilter.GaussianBlur(wd * .45)), float); m = int(w * h / (ln * wd) * 3.2); xs, ys = r.uniform(0, w, m), r.uniform(0, h, m)
        if wd < 4: q = r.random(m) < np.clip(mag[ys.astype(int), xs.astype(int)] / 5, .10, 1); xs, ys = xs[q], ys[q]
        for x, y in zip(xs, ys):
            t = ang[int(y), int(x)]; L = ln * r.uniform(.6, 1.2) / 2; c = src[int(y), int(x)] + r.normal(0, jit) * np.array([1, 1, 1]) + r.normal(0, jit * .45, 3); bend = r.normal(0, .25); n = max(3, int(wd * 1.1))
            for b in range(n):
                o = (b / (n - 1) - .5) * wd; cc = tuple(int(v) for v in np.clip(c + r.normal(0, 7), 0, 255)); q = []
                for f in (-1 + r.uniform(0, .3), 0, 1 - r.uniform(0, .3)): tt = t + bend * f; q.append(((x + math.cos(tt) * L * f - math.sin(t) * o) * up, (y + math.sin(tt) * L * f + math.cos(t) * o) * up))
                d.line(q, fill=cc, width=int(max(1.6, wd / n * 1.5) * up))
    return Image.blend(can.resize((w, h), Image.LANCZOS), im, keep)

def aged(im, seed, warm=.12, edge=.25):
    """Varnish gone yellow, darker toward the frame."""
    a = np.asarray(im, float) / 255; h, w = a.shape[:2]; y, x = np.mgrid[0:h, 0:w]; d = np.minimum(np.minimum(x / w, 1 - x / w) * w / h, np.minimum(y / h, 1 - y / h)); s = 1 - edge * np.exp(-d / .06) + .05 * noise(h, w, 90, seed)
    a = a * s[..., None] * (np.array([1, .95, .80]) * warm + 1 - warm); return Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8))

# ── the paintings ──────────────────────────────────────────────────────────
def hills():
    s = Sheet(720, 480); s.fade(0, 30, (150, 142, 130), (222, 168, 108)); s.fade(30, 62, (222, 168, 108), (246, 208, 132))
    for x, y, a, b, c in ((20, 14, 26, 4, (176, 146, 124)), (52, 9, 22, 3, (190, 152, 122)), (78, 21, 24, 3.4, (232, 170, 110)), (30, 27, 20, 2.4, (240, 184, 118)), (88, 10, 20, 3.6, (170, 142, 124))): s.oval(x, y, a, b, c)
    s.oval(67, 38, 17, 25, (248, 214, 140)); s.oval(67, 38, 10, 15, (252, 226, 158)); s.oval(67, 38, 5.6, 8.4, (255, 243, 200))
    hill = lambda f, c: s.poly([(x, f(x)) for x in range(-2, 104, 2)] + [(104, 104), (-4, 104)], c)
    hill(lambda x: 50 - 7 * math.sin(x * .055 + .5) - 3 * math.sin(x * .13), (170, 146, 116)); hill(lambda x: 56 - 8 * math.sin(x * .047 + 3.6) + 1.5 * math.sin(x * .17), (136, 130, 98)); hill(lambda x: 64 - 9 * math.sin(x * .04 + .2), (110, 118, 82))
    # light on the shoulders of the hills
    s.poly([(44, 60), (62, 57), (84, 62), (92, 68), (70, 65), (54, 64)], (164, 152, 92)); hill(lambda x: 76 - 8 * math.sin(x * .036 + 3.3), (84, 100, 66))
    s.poly([(64, 81), (80, 76), (100, 72), (102, 80), (84, 83)], (128, 128, 72))
    s.poly([(47, 104), (60, 104), (54, 92), (43, 86), (47, 80), (60, 75), (62, 72), (60.4, 72), (57, 74.4), (43, 79), (37, 86), (46, 93)], (206, 172, 116))      # the road
    hill(lambda x: 92 - 6 * math.sin(x * .05 + 1.4) if x < 40 else 112, (54, 66, 46))
    # a house with one light in it
    s.poly([(70, 70), (70, 62), (74, 57), (78, 62), (78, 70)], (206, 182, 142)); s.poly([(69, 62.6), (74, 56), (79, 62.6), (78, 63), (74, 58.4), (70, 63)], (116, 56, 44)); s.poly([(78, 62.5), (84, 62.5), (84, 70), (78, 70)], (166, 140, 108)); s.poly([(74, 56.4), (81, 56.4), (85, 62.6), (79, 62.6)], (134, 66, 50)); s.box(72.6, 63.6, 2.8, 4, (255, 226, 130)); s.box(80, 53.5, 1.4, 4, (110, 60, 48))
    for x, y, k in ((63, 71, 1.), (88.5, 71, 1.25), (92, 73, .9), (14, 82, 2.2), (6, 86, 2.6), (24, 86, 1.7)):
        for i in range(4): s.poly([(x - (3.2 - i * .7) * k, y - i * 2.6 * k), (x + (3.2 - i * .7) * k, y - i * 2.6 * k), (x, y - (i * 2.6 + 5) * k)], [(44, 62, 48), (52, 72, 52), (60, 80, 54), (72, 88, 56)][i])
        s.box(x - .4 * k, y, .8 * k, 2.4 * k, (62, 44, 34))
    for i in range(9): s.line([(49 - i * .8, 96 - i * 2), (48.4 - i * .8, 92.4 - i * 2)], (74, 58, 42), 1.6)
    return aged(oil(s.end(), 3, lambda x, y: .15 * np.sin(x * 7) + 0 * y), 3)

def boat():
    s = Sheet(640, 460); s.fade(0, 58, (126, 156, 168), (214, 214, 196)); s.fade(58, 100, (92, 132, 142), (34, 66, 86))
    for x, y, a, b, c in ((20, 16, 20, 7, (214, 216, 208)), (32, 12, 15, 8, (232, 230, 218)), (12, 21, 18, 5, (198, 204, 200)), (82, 26, 20, 6, (226, 222, 206)), (92, 21, 13, 7, (238, 232, 216))): s.oval(x, y, a, b, c)
    s.poly([(-2, 58.5), (-2, 50), (6, 47), (14, 50), (22, 55), (30, 58.5)], (104, 118, 98)); s.poly([(8, 48), (8.8, 32), (12.2, 32), (13, 48.6)], (236, 228, 208)); s.poly([(8.3, 42), (8.5, 38), (12.4, 38), (12.7, 42)], (172, 58, 44)); s.box(8.6, 28, 3.8, 4.4, (250, 226, 140)); s.poly([(8, 28.4), (10.5, 24), (13, 28.4)], (120, 48, 40))
    s.oval(10.5, 30, 8.5, 9.5, (192, 204, 190)); s.oval(10.5, 30, 5, 5.6, (222, 218, 180)); s.box(8.9, 28, 3.2, 4.2, (255, 240, 176)); s.poly([(8, 28.4), (10.5, 24), (13, 28.4)], (120, 48, 40))
    s.poly([(53, 12), (54, 66), (52, 66)], (84, 56, 40)); s.poly([(54.5, 14), (55.5, 58), (79, 59), (69, 38)], (244, 232, 204)); s.poly([(54.5, 14), (55.5, 58), (63, 58.4), (60, 34)], (220, 204, 172)); s.poly([(51.6, 18), (51.2, 57), (36, 58), (43, 38)], (206, 92, 62)); s.poly([(53, 8.6), (62, 11), (53, 13.4)], (172, 52, 40))
    for y in (30, 44): s.line([(55, y), (66 + (y - 30) * .45, y + 1)], (198, 180, 148), 1.4)
    s.poly([(32, 62), (81, 62), (74, 74), (40, 74)], (132, 62, 42)); s.poly([(32, 62), (81, 62), (79.6, 64.6), (33.4, 64.6)], (232, 208, 164)); s.poly([(38, 70), (77, 70), (74, 74), (40, 74)], (92, 42, 32)); s.box(60, 57.6, 3.2, 5, (196, 150, 64)); s.oval(61.5, 55.6, 1.7, 2.2, (214, 168, 132)); s.poly([(59.6, 55), (63.6, 55), (62.4, 52.4), (60.6, 52.4)], (60, 80, 104))
    r = np.random.default_rng(4)
    for i in range(110):
        y = r.uniform(60, 99); x = r.uniform(-4, 100); L = 2 + (y - 58) * .22; c = [(150, 184, 186), (58, 98, 114), (200, 214, 204), (44, 80, 98)][i % 4]; s.line([(x, y), (x + L * .5, y - .5), (x + L, y)], c, 1.2 + (y - 58) * .05)
    for y in np.arange(76, 98, 2.4): w = 15 - (y - 76) * .4; o = r.uniform(-3, 3); s.line([(57 - w + o, y), (57 + w + o, y)], [(150, 96, 74), (214, 200, 170), (112, 66, 52)][int(y) % 3], 2)
    s.line([(36, 75), (44, 77.5), (60, 77), (78, 75)], (232, 236, 224), 2.6)
    for x, y in ((74, 24), (82, 32), (30, 28)): s.line([(x - 3, y - 1), (x - 1, y - 2.2), (x, y), (x + 1, y - 2.2), (x + 3, y - 1)], (70, 80, 86), 1.5)
    return aged(oil(s.end(), 5, lambda x, y: .1 * np.sin(x * 9 + y * 4)), 5)

def person(s, x, y, k, skin, hair, shirt, style, turn=0, tall=60, glasses=False):
    """Shoulders and a head like the people on the couch have: square, with soft corners."""
    dark = lambda c, f=.8: tuple(int(v * f) for v in c); q = k * s.w / 100
    s.box(x - 10 * k, y + 9.4 * k, 20 * k, tall, shirt, 4 * q); s.box(x - 10 * k, y + 13 * k, 4.4 * k, tall, dark(shirt), 3 * q); s.box(x - 3 * k, y + 5 * k, 6 * k, 6 * k, dark(skin, .82)); s.poly([(x - 4 * k, y + 9.3 * k), (x + 4 * k, y + 9.3 * k), (x, y + 13 * k)], dark(skin, .88))
    if style == 'long': s.box(x - 8.6 * k, y - 8 * k, 17.2 * k, 20 * k, dark(hair, .85), 4 * q)
    s.box(x - 6.8 * k, y - 6.4 * k, 13.6 * k, 13.2 * k, skin, 3.2 * q); s.box(x - 6.8 * k, y - 4 * k, 3 * k, 9.6 * k, dark(skin, .88), 2.4 * q)
    s.oval(x - 3.6 * k + turn, y + 2.7 * k, 1.5 * k, 1.1 * k, tuple(int(a * .8 + b * .2) for a, b in zip(skin, (220, 90, 70)))); s.oval(x + 4.2 * k + turn, y + 2.7 * k, 1.5 * k, 1.1 * k, tuple(int(a * .8 + b * .2) for a, b in zip(skin, (220, 90, 70))))
    for e in (-2.5, 3.1): s.oval(x + e * k + turn, y + .2 * k, .85 * k, 1.15 * k, INK); s.line([(x + (e - 1.2) * k + turn, y - 2.4 * k), (x + (e + 1.2) * k + turn, y - 2.6 * k)], dark(hair, .8), 1.1 * k)
    if glasses:
        for e in (-2.5, 3.1): s.oval(x + e * k + turn, y + .2 * k, 2.2 * k, 2.1 * k, None, (60, 44, 34), 1.3 * k)
        s.line([(x - .4 * k + turn, y), (x + 1 * k + turn, y)], (60, 44, 34), 1.2 * k)
    s.line([(x - 1.9 * k + turn, y + 3.6 * k), (x + .3 * k + turn, y + 4.7 * k), (x + 2.6 * k + turn, y + 3.5 * k)], (120, 52, 44), 1.2 * k)
    if style == 'long': s.poly([(x - 7.6 * k, y + 1 * k), (x - 8 * k, y - 7 * k), (x - 3 * k, y - 9.6 * k), (x + 5 * k, y - 9.2 * k), (x + 8 * k, y - 6 * k), (x + 7.4 * k, y + 1 * k), (x + 5.6 * k, y - 4 * k), (x - 1 * k, y - 5 * k), (x - 5.4 * k, y - 2.4 * k)], hair)
    elif style == 'short': s.poly([(x - 7.4 * k, y - .6 * k), (x - 7.6 * k, y - 7.4 * k), (x - 2 * k, y - 9.4 * k), (x + 6 * k, y - 8.8 * k), (x + 7.6 * k, y - 5 * k), (x + 7.2 * k, y - .6 * k), (x + 5.8 * k, y - 4 * k), (x - 5.4 * k, y - 4.4 * k)], hair)
    elif style == 'curl': [s.oval(x + a * k, y + b * k, 2.7 * k, 2.4 * k, dark(hair, c)) for a, b, c in ((-6.6, -2, .9), (-6.2, -5.4, 1), (-3, -7.8, .92), (1, -8.4, 1.06), (4.6, -7, .95), (6.8, -4, 1), (7, -1, .9), (-1, -6.4, 1), (3, -6, .9))]
    elif style == 'cap': s.box(x - 7.4 * k, y - 9 * k, 14.8 * k, 5.6 * k, hair, 3 * q); s.box(x - 1 * k, y - 4.6 * k, 10.6 * k, 1.8 * k, dark(hair, .75), 1 * q)

def family():
    s = Sheet(480, 620); s.fade(0, 36, (150, 186, 194), (222, 220, 192)); s.poly([(-2, 38), (-2, 27), (12, 23), (28, 30), (46, 25), (66, 31), (84, 24), (102, 29), (102, 38)], (112, 134, 116)); s.poly([(-2, 38), (20, 33), (60, 35), (102, 32), (102, 40), (-2, 40)], (84, 112, 84)); s.fade(36, 56, (150, 190, 192), (92, 142, 150)); s.fade(56, 100, (140, 150, 84), (84, 104, 58))
    for i in range(16): s.line([(8 + i * 37 % 84, 39 + i % 8 * 2), (14 + i * 37 % 84, 39 + i % 8 * 2)], (206, 224, 214), 1.6)
    s.poly([(78, 40), (78, 6), (82, 6), (83, 40)], (92, 70, 52)); [s.oval(80 + a, 8 + b, 13, 6.4, c) for a, b, c in ((-6, 0, (84, 108, 60)), (8, -3, (98, 122, 66)), (12, 5, (76, 98, 56)), (-2, -7, (112, 134, 72)))]
    person(s, 34, 30, 1.45, (206, 158, 122), (74, 48, 34), (58, 88, 94), 'short', .4, 70, True); person(s, 65, 33, 1.36, (150, 104, 74), (38, 28, 26), (176, 62, 48), 'long', -.4, 70)
    person(s, 23, 60, 1.15, (188, 138, 100), (54, 36, 28), (214, 160, 62), 'curl', .3, 50); person(s, 75, 61, 1.1, (168, 118, 86), (70, 92, 132), (222, 206, 172), 'cap', -.3, 50)
    dog_(s, 49, 72, .50); return aged(oil(s.end(), 7, lambda x, y: .2 * np.sin(x * 5), ((16, 6), (9, 3.4), (5, 1.8)), 6, .45), 7)

def dog_(s, x, y, k):
    kx = k; ky = k * s.w / s.h; q = lambda P: [(x + a * kx, y + b * ky) for a, b in P]; B, D, L = (164, 112, 70), (98, 64, 44), (232, 206, 164)
    s.poly(q([(-22, 60), (-20, 26), (-10, 14), (10, 14), (20, 26), (23, 60)]), B); s.poly(q([(-10, 60), (-9, 30), (0, 20), (9, 30), (10, 60)]), L); s.poly(q([(-22, 60), (-20, 26), (-13, 18), (-13, 60)]), (134, 90, 58))
    s.poly(q([(-17, 14), (0, 20), (17, 14), (17, 20), (0, 27), (-17, 20)]), (176, 50, 42)); s.oval(x, y + 27 * ky, 3.2 * kx, 3.2 * ky, (222, 178, 78))
    s.poly(q([(-17, 8), (-19, -10), (-12, -22), (0, -25), (12, -22), (19, -10), (17, 8), (8, 18), (-8, 18)]), B); s.poly(q([(-4, -24), (4, -24), (5, -6), (8, 2), (-8, 2), (-5, -6)]), L)
    s.poly(q([(-12, -21), (-22, -20), (-28, -4), (-26, 9), (-20, 10), (-16, -4)]), D); s.poly(q([(12, -21), (22, -20), (28, -4), (26, 9), (20, 10), (16, -4)]), (112, 74, 50))
    s.oval(x, y + 8 * ky, 11 * kx, 9 * ky, L); s.oval(x, y + 3 * ky, 4.8 * kx, 3.6 * ky, INK); s.oval(x - 1.4 * kx, y + 2 * ky, 1.3 * kx, .9 * ky, (150, 146, 150)); s.line(q([(0, 6), (0, 10)]), INK, 1.8 * k); s.line(q([(-6, 9.6), (-3, 12), (0, 10), (3, 12), (6, 9.6)]), INK, 1.8 * k); s.poly(q([(-2.6, 11.6), (2.6, 11.6), (2, 17), (-2, 17)]), (214, 104, 100))
    for e in (-9, 9): s.oval(x + e * kx, y - 5 * ky, 3.1 * kx, 3.5 * ky, INK); s.oval(x + (e + 1) * kx, y - 6.4 * ky, 1.1 * kx, 1.2 * ky, (250, 246, 236)); s.line(q([(e - 3.4, -11.5), (e + 3.4, -11.8)]), D, 1.8 * k)

def dog():
    s = Sheet(480, 480); s.fade(0, 100, (112, 134, 120), (70, 88, 82)); s.oval(50, 40, 44, 42, (142, 160, 136)); s.oval(56, 32, 28, 26, (166, 178, 148)); dog_(s, 50, 50, 1.28)
    return aged(oil(s.end(), 9, lambda x, y: np.arctan2(y - .5, x - .5) + 1.57, ((22, 8), (13, 4.5), (7, 2.4)), 9, .3), 9)

def map():
    s = Sheet(560, 560, (222, 202, 158)); r = np.random.default_rng(6); n = noise(560, 560, 120, 2)
    s.poly([(0, 60), (10, 58), (18, 64), (24, 74), (20, 84), (27, 94), (28, 100), (0, 100)], (138, 170, 168)); s.line([(0, 60), (10, 58), (18, 64), (24, 74), (20, 84), (27, 94), (28, 100)], (84, 112, 112), 2)
    for i in range(3): s.line([(0, 64 + i * 4), (9 - i, 62 + i * 4), (15 - i * 1.6, 68 + i * 3), (20 - i * 2, 77 + i * 2)], (112, 146, 148), 1)
    s.line(hand([(100, 20), (84, 26), (74, 38), (58, 42), (46, 54), (36, 56), (22, 70)], r, .5), (94, 134, 140), 6); s.line(hand([(100, 20), (84, 26), (74, 38), (58, 42), (46, 54), (36, 56), (22, 70)], r, .4), (138, 172, 170), 3)
    for x, y in [(62, 14), (68, 11), (74, 15), (70, 20), (58, 20), (80, 11)]: s.poly([(x - 5, y + 5), (x, y - 5), (x + 5, y + 5)], (176, 148, 104)); s.poly([(x, y - 5), (x + 5, y + 5), (x + 1, y + 5)], (128, 100, 70)); s.line([(x - 5, y + 5), (x, y - 5), (x + 5, y + 5)], (92, 66, 46), 1.4)
    for x, y in r.uniform((36, 72), (62, 94), (22, 2)): s.poly([(x - 1.8, y + 2), (x, y - 3), (x + 1.8, y + 2)], (104, 120, 76)); s.line([(x, y + 2), (x, y + 3.2)], (86, 62, 42), 1)
    road = lambda P: (s.line(P, (124, 74, 52), 5.5), s.line(P, (226, 180, 128), 2.2))
    road([(20, 28), (34, 34), (50, 32)]); road([(50, 32), (56, 48), (66, 62), (82, 74)]); road([(66, 62), (50, 66), (34, 70), (28, 84)]); road([(20, 28), (12, 12), (14, 0)]); road([(82, 74), (90, 88), (88, 100)]); road([(82, 74), (100, 66)])
    for x, y, t, dx, dy, z in ((20, 28, 'ZOMBIEVILLE', 14, -8, 48), (82, 74, 'CLINTON', -5, 8.6, 50), (50, 32, 'CROSSROADS', 5, 8.2, 44)): s.oval(x, y, 2.5, 2.5, (160, 46, 36), (70, 30, 24), 2); s.text(t, x + dx, y + dy, z, (62, 38, 28), CAL)
    s.poly([(63, 57.4), (66, 54), (69, 57.4), (69, 62), (63, 62)], (178, 52, 40)); s.text('home', 77.5, 58, 46, (178, 40, 32), CALR, 6); s.oval(66, 58.8, 6.4, 7, None, (178, 40, 32), 2.6)
    cx, cy = 88, 45
    for i in range(8): a = i * math.pi / 4; L = 8 if i % 2 == 0 else 4.6; [s.poly([(cx, cy), (cx + math.sin(a + o * .3) * 2.2, cy - math.cos(a + o * .3) * 2.2), (cx + math.sin(a) * L, cy - math.cos(a) * L)], c) for o, c in ((-1, (70, 44, 32)), (1, (190, 156, 104)))]
    s.text('N', cx, cy - 11.4, 26, (70, 44, 32)); s.box(3, 3, 94, 94, None, 0, (92, 62, 42), 4); s.box(4.6, 4.6, 90.8, 90.8, None, 0, (142, 104, 70), 1.5)
    a = np.asarray(s.end(), float); a *= (1 + .22 * n + .05 * noise(560, 560, 14, 3))[..., None]
    for k in (187, 373): a[:, k - 2:k] *= .86; a[:, k:k + 2] *= 1.07; a[k - 2:k] *= .86; a[k:k + 2] *= 1.07
    return aged(Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)), 11, .1, .35)

# ── the clock, the calendar ────────────────────────────────────────────────
def clock():
    s = Sheet(512, 512, (236, 226, 200)); s.oval(50, 50, 50, 50, (238, 229, 205)); s.oval(50, 50, 45.6, 45.6, None, INK, 3.4); s.oval(50, 50, 42.4, 42.4, None, INK, 2.4)
    for i in range(60):
        a = i * math.tau / 60; b = i % 5 == 0; r0 = 42.4; s.line([(50 + math.sin(a) * r0, 50 - math.cos(a) * r0), (50 + math.sin(a) * 45.6, 50 - math.cos(a) * 45.6)], INK, 8 if b else 2.6)
    for h in range(1, 13): a = h * math.tau / 12; s.text(str(h), 50 + math.sin(a) * 34, 50 - math.cos(a) * 34 + .3, 66, INK, CAL)
    s.oval(50, 50, 5, 5, (208, 192, 158)); s.im = s.im
    a = np.asarray(s.end(), float); y, x = np.mgrid[0:512, 0:512]; d = np.hypot(x - 256, y - 256) / 256; a *= (1 - .22 * np.clip((d - .72) / .28, 0, 1) ** 2 + .05 * noise(512, 512, 120, 4))[..., None] * np.array([1, .985, .95]); return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

def calendar():
    r = np.random.default_rng(8); p = Sheet(460, 260); p.fade(0, 70, (62, 88, 116), (178, 190, 198)); p.oval(80, 20, 5, 8.8, (246, 238, 208))
    hill = lambda f, c: p.poly([(x, f(x)) for x in range(-2, 104, 2)] + [(104, 104), (-4, 104)], c); hill(lambda x: 56 - 10 * math.sin(x * .06 + .3), (166, 184, 198)); hill(lambda x: 70 - 8 * math.sin(x * .05 + 2.6), (206, 216, 222)); hill(lambda x: 84 - 6 * math.sin(x * .05 + .5), (232, 236, 238))
    for x, y, k in ((12, 74, 1.2), (22, 78, .9), (90, 76, 1.3), (80, 72, .8), (34, 70, .6)):
        for i in range(4): p.poly([(x - (6 - i * 1.3) * k, y - i * 8 * k), (x + (6 - i * 1.3) * k, y - i * 8 * k), (x, y - (i * 8 + 14) * k)], (38 + i * 6, 66 + i * 6, 60 + i * 4)); p.line([(x - (4.6 - i * 1.1) * k, y - (i * 8 + 1.6) * k), (x, y - (i * 8 + 12) * k)], (226, 232, 236), 3 * k)
    p.poly([(52, 78), (52, 62), (60, 48), (68, 62), (68, 78)], (128, 58, 46)); p.poly([(49.6, 64), (60, 44), (70.4, 64), (67, 64), (60, 51), (53, 64)], (238, 240, 242)); p.box(57.4, 63, 5.4, 9, (255, 214, 110)); p.box(65, 46, 2.4, 10, (108, 56, 46))
    for i in range(60): p.oval(r.uniform(0, 100), r.uniform(0, 100), .45, .8, (244, 246, 248))
    top = oil(p.end(), 3, None, ((14, 5), (8, 2.6)), 6, .4)
    s = Sheet(460, 640, (240, 233, 214)); s.im.paste(top.resize((920, 500)), (0, 0)); s.d = ImageDraw.Draw(s.im); s.text('DECEMBER', 50, 45, 52, RED, CAL)
    for i, d in enumerate('SMTWTFS'): s.text(d, 9.5 + i * 13.5, 52, 25, (110, 92, 76), CAL)
    for day in range(1, 32):
        c, w = (day + 1) % 7, (day + 1) // 7; x, y = 9.5 + c * 13.5, 58.6 + w * 7.9; s.box(x - 6.2, y - 3.6, 12.4, 7.2, (233, 224, 202) if c not in (0, 6) else (228, 212, 188), 2); s.text(str(day), x - 1.0, y, 33, RED if c == 0 else INK, CAL)
        if day < 19: s.line(hand([(x - 5, y - 2.6), (x + 5, y + 2.8)], r, .35), (176, 52, 44), 3.4); 
        if day == 19: s.oval(x - .6, y, 6.6, 4.4, None, (196, 40, 34), 4.4); s.oval(x - .2, y + .2, 7, 4.6, None, (196, 40, 34), 2.4)
        if day == 25: s.poly([(x + 3, y + 2), (x + 4.4, y - 2.4), (x + 5.8, y + 2)], (60, 110, 70))
    s.text('PIZZA NIGHT!', 66, 97.2, 36, (196, 40, 34), CALR, 3, bold=.5); s.line(hand([(84, 74.5), (90, 82), (84, 95)], r, .2), (196, 40, 34), 2)
    a = np.asarray(s.end(), float); a *= (1 + .06 * noise(640, 460, 160, 5))[..., None]; return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))

# ── the fridge ─────────────────────────────────────────────────────────────
def wax(s, P, c, w, r, close=False):
    """A wax crayon in a small hand: pressed on, going over the line."""
    for k in range(3): s.line(hand(P + ([P[0]] if close else []), r, .7), tuple(int(v + r.normal(0, 10)) for v in c), w * r.uniform(.5, 1))
def scribble(s, x0, y0, x1, y1, c, r, n=14, w=5):
    P = []
    for i in range(n): f = i / (n - 1); P += [(x0 + r.normal(0, 1), y0 + (y1 - y0) * f), (x1 + r.normal(0, 1), y0 + (y1 - y0) * (f + .5 / n))]
    s.line(P, c, w)
def grainy(s, seed):
    a = np.asarray(s.end(), float); h, w = a.shape[:2]; paper = np.array([246, 240, 224.]); m = (noise(h, w, 3.5, seed, 1) + .5) > .80; a[m] = a[m] * .35 + paper * .65; return Image.fromarray(np.clip(a * (1 + .04 * noise(h, w, 80, seed))[..., None], 0, 255).astype(np.uint8))
def kidhouse():
    s = Sheet(360, 290, (246, 240, 224)); r = np.random.default_rng(1); scribble(s, 0, 88, 100, 100, (96, 160, 80), r, 8, 9); scribble(s, 27, 46, 67, 88, (214, 104, 76), r, 15, 8); wax(s, [(27, 88), (27, 46), (67, 46), (67, 88)], (150, 50, 40), 6, r); scribble(s, 38, 28, 56, 44, (110, 76, 62), r, 8, 8); wax(s, [(22, 47), (47, 20), (72, 47)], (90, 56, 46), 7, r); s.box(42, 64, 11, 24, (70, 96, 150)); s.box(31, 53, 9, 11, (250, 220, 110)); s.box(55, 53, 9, 11, (250, 220, 110))
    s.oval(86, 17, 7, 9, (244, 196, 60)); [wax(s, [(86 + math.cos(a) * 9, 17 + math.sin(a) * 11), (86 + math.cos(a) * 14, 17 + math.sin(a) * 17)], (244, 180, 50), 4, r) for a in np.arange(0, 6.2, .8)]; wax(s, [(12, 88), (12, 62)], (110, 76, 52), 7, r); s.oval(12, 52, 8, 12, (86, 150, 82)); return grainy(s, 1)
def kidfamily():
    s = Sheet(300, 390, (250, 238, 204)); r = np.random.default_rng(2); scribble(s, 0, 91, 100, 100, (96, 160, 80), r, 6, 9)
    for x, y, h, c in ((17, 30, 40, (70, 130, 190)), (40, 34, 36, (206, 70, 96)), (62, 48, 24, (226, 166, 50)), (81, 52, 21, (90, 160, 90))): wax(s, [(x, y + 8), (x, y + 8 + h * .7)], c, 13, r); wax(s, [(x - 10, y + 20), (x, y + 13), (x + 10, y + 20)], c, 5, r); wax(s, [(x, y + 8 + h * .6), (x - 5, 90)], (60, 60, 80), 5, r); wax(s, [(x, y + 8 + h * .6), (x + 5, 90)], (60, 60, 80), 5, r); s.oval(x, y, 7.4, 6.6, (236, 190, 150)); s.oval(x - 2.6, y - 1, 1, 1, INK); s.oval(x + 2.6, y - 1, 1, 1, INK); s.line([(x - 3, y + 2.2), (x, y + 3.6), (x + 3, y + 2.2)], (170, 50, 44), 2.4)
    s.text('MY FAMILY', 50, 11, 44, (70, 90, 170), INTER, 3); return grainy(s, 2)
def kidwally():
    s = Sheet(340, 330, (244, 240, 228)); r = np.random.default_rng(3); scribble(s, 0, 2, 100, 60, (74, 84, 130), r, 26, 10); s.oval(52, 60, 33, 34, (250, 214, 110)); s.oval(52, 60, 28, 31, (150, 104, 80)); wax(s, [(52 + 28 * math.cos(a), 60 + 31 * math.sin(a)) for a in np.arange(0, 6.3, .3)], (100, 64, 50), 6, r); s.oval(52, 70, 15, 16, (255, 226, 120)); s.oval(41, 42, 2.4, 3, INK); s.oval(62, 42, 2.4, 3, INK); s.oval(45, 52, 8, 6, (214, 176, 146)); s.oval(59, 52, 8, 6, (214, 176, 146)); s.oval(52, 47, 3.4, 2.6, INK)
    s.poly([(45, 57), (49, 57), (46, 71)], (252, 250, 240)); s.poly([(55, 57), (59, 57), (58, 71)], (252, 250, 240)); wax(s, [(24, 62), (12, 72)], (130, 88, 68), 12, r); wax(s, [(80, 62), (92, 70)], (130, 88, 68), 12, r); s.text('WALLY', 50, 92, 54, (196, 56, 46), INTER, -4)
    return grainy(s, 3)
def shopping():
    s = Sheet(200, 330, (242, 232, 158)); [s.line([(6, y), (94, y)], (206, 196, 128), 1) for y in range(16, 98, 9)]; [s.text(t, 12, 13 + i * 11.6, 32, (54, 60, 100), CALR, 0, 'lm') for i, t in enumerate(('Milk', 'Eggs', 'Oranges', 'Batteries', 'Candles', 'Popcorn'))]; s.line([(8, 13), (42, 12)], (54, 60, 100), 2.4); s.line([(8, 36), (66, 35)], (54, 60, 100), 2.4); s.line([(8, 71), (70, 70)], (54, 60, 100), 2.4); return s.end()

# ── boxes ──────────────────────────────────────────────────────────────────
def cereal():
    s = Sheet(280, 400, (206, 112, 40)); s.oval(50, 62, 42, 26, (58, 72, 116)); s.oval(50, 74, 40, 16, (236, 232, 220)); s.oval(50, 70, 36, 11, (250, 246, 232)); r = np.random.default_rng(5)
    for i in range(34): a, q = r.uniform(0, 6.28), r.uniform(0, 1) ** .5; x, y = 50 + math.cos(a) * 31 * q, 69 + math.sin(a) * 8 * q; s.oval(x, y, 4, 2.8, (226, 166, 70), (176, 112, 44), 1.6)
    s.oval(80, 40, 8, 5.6, (250, 232, 160)); s.text('MOON', 47, 15, 76, (255, 240, 200), INTER, 4, bold=1); s.text('PUFFS', 50, 30, 76, (255, 224, 96), INTER, 4, bold=1); return s.end()
def boxgame():
    s = Sheet(420, 110, (44, 84, 92)); s.poly([(0, 100), (0, 70), (20, 40), (34, 72), (50, 60), (100, 90), (100, 100)], (70, 120, 90)); s.oval(12, 26, 5, 18, (240, 206, 110)); s.text('LOST ISLAND', 59, 44, 44, (246, 224, 160), INTER); return s.end()
def photo():
    """Two children and the cup, some summer."""
    s = Sheet(300, 230); s.fade(0, 50, (176, 204, 214), (220, 226, 210)); s.fade(50, 100, (126, 156, 84), (92, 122, 62)); person(s, 34, 38, 1.7, (188, 138, 100), (54, 36, 28), (178, 56, 46), 'curl', 0, 60); person(s, 68, 42, 1.6, (168, 118, 86), (70, 92, 132), (178, 56, 46), 'cap', 0, 60); s.oval(51, 74, 6.4, 9, (232, 186, 82)); s.box(48.6, 80, 5, 10, (206, 156, 60)); s.box(45, 89, 12, 5, (60, 40, 32)); return aged(s.end(), 4, .2, .2)
def globe():
    """The world of a school globe, laid flat."""
    s = Sheet(480, 240, (84, 132, 152)); n = noise(240, 480, 70, 14, 5); a = np.asarray(s.end(), float); y = np.abs(np.linspace(-1, 1, 240))[:, None]; e = np.minimum(np.arange(480), 479 - np.arange(480)) / 60.; n = n - .18 * (1 - np.clip(e, 0, 1))[None]; land = n > .10; cold = (y > .86) & (n > -.2); sand = noise(240, 480, 40, 5)[..., None]
    a = np.where(land[..., None], np.where(sand > .05, np.array([178, 170, 104.]), np.array([126, 146, 86.])), a); shore = land ^ np.roll(land, 2, 1) | land ^ np.roll(land, 2, 0); a[shore] = (70, 74, 60); a[np.broadcast_to(cold, land.shape)] = (228, 228, 216)
    for k in range(0, 480, 40): a[:, k:k + 1] *= .8
    for k in range(30, 240, 30): a[k:k + 1] *= .8
    return Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
def marks():
    """How tall they were, in pencil on the door's casing: a strip 0.42 wide, from 2.4 to 5.0 studs up. White is no mark."""
    s = Sheet(134, 832, (255, 255, 255)); r = np.random.default_rng(12); y = lambda h: 100 * (5.0 - h) / 2.6
    for h, t, c in ((2.62, 'Mia 3', (170, 70, 80)), (2.94, 'Mia 4', (170, 70, 80)), (3.16, 'Sam 5', (70, 84, 130)), (3.38, 'Mia 6', (170, 70, 80)), (3.62, 'Sam 7', (70, 84, 130)), (3.90, 'Mia 8', (170, 70, 80)), (4.16, 'Sam 9', (70, 84, 130)), (4.44, 'Sam 10', (70, 84, 130)), (4.62, 'Mia 11', (170, 70, 80))): s.line(hand([(6, y(h)), (72, y(h) + r.normal(0, .12))], r, .12), c, 4.2); s.text(t, 48, y(h) - 2.0, 37, c, CALR, r.uniform(-4, 4), bold=1.1)
    return s.end()
if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for k in sys.argv[1:] or ('hills boat family dog map clock calendar kidhouse kidfamily kidwally shopping cereal boxgame photo globe marks'.split()):
        globals()[k]().save(os.path.join(OUT, k + '.png')); print(k, flush=True)
