"""The painted pictures of the TOOLS set, into paint/. Run with a Python that has PIL and numpy: S/venv/bin/python -I paint.py"""
import math, os, subprocess
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
H = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(H, 'paint'); os.makedirs(OUT, exist_ok=True)
_f = {os.path.basename(x.split(':')[0]): x.split(':')[0] for x in subprocess.run(['fc-list', ':', 'file'], capture_output=True, text=True).stdout.split('\n') if x.strip()}
def font(n, s): return ImageFont.truetype(_f[n], s)
BLACK, BOLD, SEMI, MED, MONO = 'InterDisplay-Black.otf', 'InterDisplay-Bold.otf', 'Inter-SemiBold.otf', 'Inter-Medium.otf', 'LiberationMono-Bold.ttf'
S = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def noise(w, h, cell, octaves=4, seed=0, fall=.5):
    r = np.random.default_rng(seed); out = np.zeros((h, w), np.float32); amp, tot = 1., 0.
    for _ in range(octaves):
        a = r.random((max(2, int(h / cell) + 3), max(2, int(w / cell) + 3))).astype(np.float32); b = np.asarray(Image.fromarray(a).resize((int(a.shape[1] * cell) + 1, int(a.shape[0] * cell) + 1), Image.BICUBIC)); out += amp * b[int(cell * .5):int(cell * .5) + h, int(cell * .5):int(cell * .5) + w]; tot += amp; amp *= fall; cell = max(cell / 2, 1.5)
    return out / tot
def mix(a, b, t): t = np.asarray(t)[..., None]; return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t
def put(name, a): Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + '.png'))
def text(d, xy, s, f, fill, spread=0, anchor='mm'):
    if not spread: d.text(xy, s, font=f, fill=fill, anchor=anchor); return
    n = sum(d.textlength(c, font=f) for c in s) + spread * (len(s) - 1); x = xy[0] - (n / 2 if anchor[0] == 'm' else 0)
    for c in s: d.text((x, xy[1]), c, font=f, fill=fill, anchor='l' + anchor[1]); x += d.textlength(c, font=f) + spread
def hand(im, xy, s, size, fill, seed=0, name=SEMI, gap=1.):
    """Written with a fat marker: each letter a little different."""
    r = np.random.default_rng(seed); x, y = xy; f = font(name, size)
    for c in s:
        g = Image.new('L', (size * 2, size * 2)); ImageDraw.Draw(g).text((size, size), c, font=f, fill=255, anchor='mm'); g = g.rotate(float(r.uniform(-7, 7)), Image.BICUBIC).filter(ImageFilter.GaussianBlur(size * .02)); w = f.getlength(c)
        im.paste(Image.new('RGB', g.size, fill), (int(x + w / 2 - size), int(y - size + r.uniform(-.05, .05) * size)), g); x += w * gap + size * .05

def can_label():
    w, h = 1536, 660; im = Image.new('RGB', (w, h), (238, 236, 228)); d = ImageDraw.Draw(im); k = (34, 33, 32); cx = w // 2
    d.rectangle([0, 14, w, 26], fill=k); d.rectangle([0, h - 40, w, h - 30], fill=k)
    text(d, (cx, 128), 'PAINT', font(BLACK, 132), k, 4); text(d, (cx, 240), 'FOR METAL AND WOOD', font(BOLD, 36), k, 2)
    d.rectangle([cx - 236, 282, cx + 236, 290], fill=k)
    for i, t in enumerate(('DRIES IN TEN MINUTES', 'SHAKE UNTIL IT RATTLES')): text(d, (cx, 328 + i * 47), t, font(BOLD, 39), k, 0)
    d.rounded_rectangle([cx - 226, 410, cx - 6, 500], 12, outline=k, width=6); text(d, (cx - 116, 456), 'MATTE', font(BLACK, 54), k); text(d, (cx + 116, 456), 'No. 0417', font(MONO, 48), k)
    text(d, (cx, 548), 'NET 11 OZ  ·  WORKSHOP SIZE', font(BOLD, 33), k)
    r = np.random.default_rng(4)
    for bx in (150, 1090 + 60):                               # small print, two columns at the sides
        text(d, (bx, 70), 'HOW TO USE' if bx < 500 else 'TAKE CARE', font(BOLD, 34), k, anchor='lm')
        words = 'shake the can one minute hold it a hand away from the gun and keep it moving two thin coats are better than a thick one wipe the nozzle when done keep away from fire heat and small walruses do not breathe the mist open a window store standing up no refund for painted hands made for work benches of every size'.split(); y = 108; i = int(r.integers(0, 20)); f = font(MED, 21)
        while y < 440:
            s = ''
            while d.textlength(s + words[i % len(words)], font=f) < 300: s += words[i % len(words)] + ' '; i += 1
            d.text((bx, y), s, font=f, fill=(66, 64, 62)); y += 26
        for q in range(3): d.rounded_rectangle([bx + q * 84, 470, bx + q * 84 + 66, 536], 8, outline=k, width=5)
        d.polygon([(bx + 33, 480), (bx + 54, 526), (bx + 12, 526)], fill=k); d.ellipse([bx + 98, 484, bx + 136, 522], outline=k, width=7); d.rectangle([bx + 184, 498, bx + 218, 508], fill=k)
    x = 24
    while x < 130: a = int(r.integers(2, 8)); d.rectangle([x, 330, x + a, 470], fill=k); x += a + int(r.integers(3, 8))
    a = np.asarray(im).astype(np.float32); a *= (.95 + .08 * noise(w, h, 90, 5, 1))[..., None]; g = S(noise(w, h, 150, 5, 2), .56, .78); a = mix(a, (168, 150, 120), g * .32)
    a = mix(a, (225, 221, 210), S(noise(w, h, 26, 4, 5), .66, .76) * .45); put('can_label', a)

def wheel():
    n = 768; im = Image.new('RGB', (n, n), (27, 27, 29)); d = ImageDraw.Draw(im); c = n / 2; al = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789&-.'
    d.ellipse([c - 372, c - 372, c + 372, c + 372], outline=(60, 60, 62), width=5); d.ellipse([c - 270, c - 270, c + 270, c + 270], outline=(70, 70, 72), width=5); f = font(BLACK, 60)
    for i, ch in enumerate(al):
        a = 2 * math.pi * i / len(al); g = Image.new('L', (110, 110)); ImageDraw.Draw(g).text((55, 55), ch, font=f, fill=255, anchor='mm'); g = g.rotate(-math.degrees(a), Image.BICUBIC); im.paste(Image.new('RGB', g.size, (238, 232, 214)), (int(c + 322 * math.sin(a) - 55), int(c - 322 * math.cos(a) - 55)), g)
        d.line([c + 262 * math.sin(a), c - 262 * math.cos(a), c + 236 * math.sin(a), c - 236 * math.cos(a)], fill=(196, 190, 174), width=5)
    text(d, (c, c - 142), 'TURN', font(BOLD, 40), (200, 190, 160), 6); text(d, (c, c + 142), 'SQUEEZE', font(BOLD, 40), (200, 190, 160), 6)
    a = np.asarray(im).astype(np.float32); a *= (.9 + .2 * noise(n, n, 60, 4, 3))[..., None]; a = mix(a, (120, 112, 98), S(noise(n, n, 40, 5, 4), .60, .75) * .25); put('wheel', a)

def dial():
    n = 768; c = n / 2; im = Image.new('RGB', (n, n), (236, 220, 176)); d = ImageDraw.Draw(im); k = (52, 34, 24); d.ellipse([c - 366, c - 366, c + 366, c + 366], outline=k, width=7)
    a0, a1 = -125, 125; val = (54, 60, 70, 80, 100, 120, 140, 160)
    for i in range(57):
        a = math.radians(a0 + (a1 - a0) * i / 56); big = i % 8 == 0; r = 338; q = 288 if big else 314; d.line([c + r * math.sin(a), c - r * math.cos(a), c + q * math.sin(a), c - q * math.cos(a)], fill=k, width=9 if big else 5)
    for i, v in enumerate(val):
        a = math.radians(a0 + (a1 - a0) * i / 7); text(d, (c + 234 * math.sin(a), c - 234 * math.cos(a)), str(v), font(BLACK, 66), k)
    text(d, (c, c + 218), 'TUNE', font(BLACK, 58), k, 10); text(d, (c, c + 296), 'LONG  ·  WAVE', font(BOLD, 34), k, 2); d.ellipse([c - 150, c - 150, c + 150, c + 150], fill=(214, 194, 146)); d.ellipse([c - 150, c - 150, c + 150, c + 150], outline=k, width=5)
    a = np.asarray(im).astype(np.float32); a *= (.93 + .12 * noise(n, n, 120, 4, 3))[..., None]; Y, X = np.mgrid[0:n, 0:n]; r = np.hypot(X - c, Y - c); a = mix(a, (170, 118, 60), S(r, 230, 384) * .34); put('dial', a)

def dymo():
    """Red tape with letters pushed out of it: colour and height."""
    w, h = 1024, 200; im = Image.new('RGB', (w, h), (0, 0, 0)); d = ImageDraw.Draw(im); text(d, (w / 2, h / 2), 'WALLY WAS HERE', font(BOLD, 98), (255, 255, 255), 3); m = np.asarray(im.filter(ImageFilter.GaussianBlur(2))).astype(np.float32)[..., 0] / 255
    n = noise(w, h, 40, 4, 2); a = mix(np.broadcast_to((176, 26, 24), (h, w, 3)) * (.94 + .12 * n[..., None]), (250, 236, 228), S(m, .35, .75) * (.80 + .2 * n)); put('dymo', a)
    put('dymo_h', np.repeat((np.asarray(Image.fromarray((m * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(5))).astype(np.float32))[..., None], 3, 2))

def tapes():
    for name, s, w, size, seed in (('tape_spares', 'SPARES', 640, 128, 3), ('tape_radio', 'WALLY FM', 760, 118, 6), ('tape_brush', 'CLEAN ME!', 800, 140, 9)):
        h = 200; im = Image.new('RGB', (w, h), (222, 204, 156)); f = font(SEMI, size); n = sum(f.getlength(c) + size * .05 for c in s); hand(im, ((w - n) / 2, h / 2), s, size, (38, 34, 36), seed, BOLD); a = np.asarray(im).astype(np.float32)
        a *= (.90 + .10 * noise(w, h, 80, 4, seed) + .10 * noise(w, h, 7, 2, seed + 1))[..., None]; cr = np.abs(np.sin(np.arange(w) * .13 + 5 * noise(w, 1, 60, 2, seed)[0])) ** 8; a *= (1 - .07 * cr)[None, :, None]; put(name, a)

def rag():
    n = 768; Y, X = np.mgrid[0:n, 0:n] / n; a = np.broadcast_to(np.array((214, 204, 180), np.float32), (n, n, 3)).copy(); bl = (70, 96, 128)
    for q in (.10, .15, .85, .90): a = mix(a, bl, .85 * (np.abs(X - q) < .012)); a = mix(a, bl, .75 * (np.abs(Y - q) < .012))
    a = mix(a, bl, .5 * (np.abs(X - .125) < .006)); a = mix(a, bl, .5 * (np.abs(X - .875) < .006))
    a *= (.90 + .16 * noise(n, n, 200, 5, 1))[..., None]; th = .5 + .25 * np.sin(X * n * 2 * math.pi / 6) + .25 * np.sin(Y * n * 2 * math.pi / 6); a *= (.93 + .10 * th)[..., None]
    grime = S(noise(n, n, 170, 6, 7), .50, .70); a = mix(a, (92, 78, 60), grime * .50); r = np.random.default_rng(12); N = noise(n, n, 9, 3, 8); V = noise(n, n, 60, 3, 18)
    def finger(x, y, ang, l, w, power):
        c, s = math.cos(ang), math.sin(ang); u = ((X - x) * c + (Y - y) * s) / l; v = (-(X - x) * s + (Y - y) * c) / w; rr = np.hypot(np.maximum(np.abs(u) - .5, 0) * 1.6, v) + (V - .5) * .5; return power * S(rr, .95, .55) * (.45 + .55 * S(N, .3, .55))
    D = np.zeros((n, n), np.float32)
    for hx, hy, ha in ((.36, .40, .3), (.66, .62, 2.2), (.70, .28, -.8), (.28, .74, 1.2)):          # four grips of an oily hand
        for i in range(4): t = (i - 1.5) * .062; D = np.maximum(D, finger(hx - t * math.sin(ha) + .012 * r.normal(), hy + t * math.cos(ha) + .012 * r.normal(), ha + .08 * r.normal(), .075 + .02 * (i in (1, 2)), .027, r.uniform(.75, .97)))
        D = np.maximum(D, finger(hx - .15 * math.cos(ha), hy - .15 * math.sin(ha), ha + 1.2, .05, .036, .85))
    for _ in range(7): x, y = r.uniform(.12, .88, 2); D = np.maximum(D, finger(x, y, r.uniform(0, 3), r.uniform(.02, .16), r.uniform(.012, .035), r.uniform(.35, .7)))
    a = mix(a, (24, 21, 20), D * .94); put('rag', a)

def tag():
    im = Image.new('RGB', (256, 160), (196, 54, 44)); d = ImageDraw.Draw(im); d.rectangle([8, 8, 247, 151], outline=(240, 214, 170), width=4); text(d, (128, 62), 'WALLY', font(BLACK, 66), (250, 238, 210)); text(d, (128, 116), 'SEWN AT HOME', font(BOLD, 26), (250, 238, 210)); a = np.asarray(im).astype(np.float32); a *= (.9 + .2 * noise(256, 160, 5, 2, 3))[..., None]; put('tag', a)
for f in (can_label, wheel, dial, dymo, tapes, rag, tag): f()
