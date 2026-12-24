"""The painted pictures of the TABLE set, into paint/. Run with a Python that has PIL and numpy."""
import math, os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
H = os.path.dirname(os.path.abspath(__file__)); OUT = os.path.join(H, 'paint'); os.makedirs(OUT, exist_ok=True)
FD = sys.argv[1] if len(sys.argv) > 1 else ''
import subprocess
_f = subprocess.run(['fc-list', ':', 'file'], capture_output=True, text=True).stdout.replace(':', '').split('\n'); _f = {os.path.basename(x.strip()): x.strip() for x in _f if x.strip()}
def font(n, s): return ImageFont.truetype(_f[n], s)
FAT, BOLD, SERIF, SCRIPT = 'InterDisplay-Black.otf', 'InterDisplay-Bold.otf', 'Caladea-Bold.ttf', 'FreeSerifBoldItalic.ttf'

def noise(w, h, cell, octaves=4, seed=0, fall=.5):
    r = np.random.default_rng(seed); out = np.zeros((h, w), np.float32); amp, tot = 1., 0.
    for _ in range(octaves):
        a = r.random((max(2, int(h / cell) + 3), max(2, int(w / cell) + 3))).astype(np.float32); im = Image.fromarray(a).resize((int(a.shape[1] * cell) + 1, int(a.shape[0] * cell) + 1), Image.BICUBIC); b = np.asarray(im); out += amp * b[int(cell * .5):int(cell * .5) + h, int(cell * .5):int(cell * .5) + w]; tot += amp; amp *= fall; cell = max(cell / 2, 1.5)
    return out / tot
S = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def mix(a, b, t): t = np.asarray(t)[..., None]; return np.asarray(a, np.float32) * (1 - t) + np.asarray(b, np.float32) * t
def put(name, a): Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(OUT, name + '.png'))
def text(d, xy, s, f, fill, spread=0, anchor='mm', edge=None, w=0):
    if not spread: d.text(xy, s, font=f, fill=fill, anchor=anchor, stroke_width=w, stroke_fill=edge); return
    n = sum(d.textlength(c, font=f) for c in s) + spread * (len(s) - 1); x = xy[0] - n / 2
    for c in s: d.text((x, xy[1]), c, font=f, fill=fill, anchor='l' + anchor[1], stroke_width=w, stroke_fill=edge); x += d.textlength(c, font=f) + spread
def paper(im, seed=0, wear=1., cell=60):
    """A print that has been handled: a little uneven, pale where it folds and rubs."""
    a = np.asarray(im.convert('RGB')).astype(np.float32); h, w = a.shape[:2]; a *= (.94 + .12 * noise(w, h, cell, 5, seed))[..., None]; e = np.minimum.reduce([np.arange(w)[None].repeat(h, 0), np.arange(h)[:, None].repeat(w, 1), w - 1 - np.arange(w)[None].repeat(h, 0), h - 1 - np.arange(h)[:, None].repeat(w, 1)]) / min(w, h)
    k = wear * S(noise(w, h, cell / 3, 4, seed + 1) - e * 9, .38, .62) * .75; return mix(a, (214, 200, 176), k)

# ── the pizza, from above: 1024 texels over 2.12 studs ──────────────────────
def pizza():
    N = 1280; y, x = (np.mgrid[0:N, 0:N] + .5) / N * 2 - 1; r = np.hypot(x, y); a = np.arctan2(y, x); wob = .022 * np.sin(3 * a + 1) + .016 * np.sin(5 * a + 2.2) + .01 * np.sin(9 * a)
    big, mid, fine = noise(N, N, 160, 4, 1), noise(N, N, 46, 4, 2), noise(N, N, 12, 3, 3); rim = r + wob * .6 + .03 * (big - .5)
    crust = S(rim, .82, .875); dough = mix((226, 170, 98), (176, 104, 46), S(mid * .6 + big * .5, .42, .68)); dough = mix(dough, (112, 58, 26), S(noise(N, N, 70, 4, 9), .58, .72) * S(r, .86, .97) * .8); dough = mix(dough, (240, 202, 142), S(fine, .55, .8) * .35)
    sauce = mix((204, 78, 30), (170, 52, 20), mid); cheese = mix((244, 192, 88), (250, 222, 146), S(big, .35, .65)); cheese = mix(cheese, (226, 146, 54), S(mid, .5, .72) * .7)
    # blisters: where the cheese has browned
    br = noise(N, N, 30, 3, 5); hot = S(br, .60, .74); cheese = mix(cheese, (172, 96, 34), hot * .75); cheese = mix(cheese, (104, 52, 22), S(br, .70, .84) * .6)
    show = S(noise(N, N, 60, 4, 7) + S(r, .55, .9) * .10, .60, .69); top = mix(cheese, sauce, show * .7); edge = S(rim, .76, .82) * (1 - crust); top = mix(top, sauce, edge * .9); col = mix(top, dough, crust)
    H_ = .42 + .10 * (mid - .5) + .08 * hot - .07 * show * (1 - crust); H_ = H_ * (1 - crust) + crust * (.62 + .18 * (mid - .5) + .06 * (fine - .5)); ro = .34 + .1 * mid; ro = ro * (1 - crust) + crust * .72
    rng = np.random.default_rng(8)
    # basil, torn small
    for _ in range(26):
        q, t = math.sqrt(rng.random()) * .74, rng.random() * 6.28; cx, cy = q * math.cos(t), q * math.sin(t); s, b = rng.uniform(.018, .04), rng.random() * 6.28; u, v = (x - cx) * math.cos(b) + (y - cy) * math.sin(b), -(x - cx) * math.sin(b) + (y - cy) * math.cos(b); m = 1 - S(np.hypot(u, v * 2.3 + .3 * s * np.sin(u / s * 3)), s * .8, s); col = mix(col, (58, 84, 34), m * .9); H_ += .05 * m
    col *= (.93 + .14 * fine)[..., None]; put('pizza_color', col); put('pizza_height', np.repeat((H_ * 255)[..., None], 3, 2)); put('pizza_rough', np.repeat((ro * 255)[..., None], 3, 2))
    # one round of pepperoni, seen from above
    M = 256; y, x = (np.mgrid[0:M, 0:M] + .5) / M * 2 - 1; r = np.hypot(x, y); n = noise(M, M, 26, 4, 11); c = mix((186, 52, 30), (150, 34, 20), n); fat = S(noise(M, M, 11, 2, 12), .66, .78); c = mix(c, (222, 128, 92), fat * .7); c = mix(c, (92, 22, 12), S(r, .72, .98) * (.55 + .45 * n)); put('pepperoni', c)

def card():
    """The lid's print, on the side that faces the TV."""
    N = 1024; im = Image.new('RGB', (N, N), (222, 204, 168)); d = ImageDraw.Draw(im); R, Y = (164, 44, 34), (238, 190, 92); d.rectangle((40, 40, N - 40, N - 40), outline=R, width=14); d.rectangle((66, 66, N - 66, N - 66), outline=R, width=4); c, q = (512, 430), 262
    d.ellipse((c[0] - q, c[1] - q, c[0] + q, c[1] + q), fill=(196, 122, 58)); d.ellipse((c[0] - q + 30, c[1] - q + 30, c[0] + q - 30, c[1] + q - 30), fill=Y)
    for i in range(9): t = i * 2.4; k = 200 * math.sqrt((i + .6) / 9); x, y = c[0] + k * math.cos(t), c[1] + k * math.sin(t); d.ellipse((x - 34, y - 34, x + 34, y + 34), fill=R)
    for i in range(4): t = i * math.pi / 4 + .2; d.line((c[0] - q * math.cos(t), c[1] - q * math.sin(t), c[0] + q * math.cos(t), c[1] + q * math.sin(t)), fill=(196, 122, 58), width=7)
    for k in range(3): d.line([(412 + k * 100 + 16 * math.sin(j / 5), 150 - j * 2.0) for j in range(34)], fill=R, width=11)
    text(d, (512, 796), 'HOT PIZZA', font(FAT, 146), R, 6); text(d, (512, 902), 'STRAIGHT TO YOUR DOOR', font(BOLD, 48), R, 5); a = paper(im, 3, .5, 90); n = noise(N, N, 22, 4, 5); a = mix(a, (206, 180, 138), S(n, .55, .75) * .5); put('lid', a)

def cans():
    W, HH = 1024, 512
    for i, (name, word, c, c2, dot) in enumerate((('can_red', 'CHERRY', (176, 34, 36), (236, 222, 196), (240, 120, 110)), ('can_blue', 'BERRY', (34, 84, 146), (224, 230, 236), (120, 170, 226)), ('can_green', 'LIME', (52, 122, 62), (236, 230, 200), (170, 214, 110)))):
        im = Image.new('RGB', (W, HH), c); d = ImageDraw.Draw(im); rng = np.random.default_rng(i)
        for k in range(2):
            ox = k * 512 + 256; d.polygon([(ox - 256, 330), (ox + 256, 180), (ox + 256, 300), (ox - 256, 450)], fill=c2)
            for _ in range(26): x, y, r = ox + rng.integers(-250, 250), rng.integers(30, 480), rng.integers(4, 17); d.ellipse((x - r, y - r, x + r, y + r), outline=dot, width=4)
            t = Image.new('RGBA', (512, 256), (0, 0, 0, 0)); e = ImageDraw.Draw(t); text(e, (256, 74), word, font(FAT, 92), c2, edge=tuple(int(q * .5) for q in c), w=7); text(e, (256, 172), 'FIZZ', font(FAT, 118), c, edge=c2, w=5); t = t.rotate(16, resample=Image.BICUBIC, center=(256, 128)); im.paste(t, (ox - 256, 150 - 20), t)
            d.text((ox, 494), '12 FL OZ', font=font(BOLD, 22), fill=c2, anchor='mm')
        put(name, np.asarray(im))

def magazine():
    W, HH = 860, 1100; a = np.zeros((HH, W, 3), np.float32); y, x = np.mgrid[0:HH, 0:W].astype(np.float32); y /= HH; x /= W; a[:] = (206, 98, 58); n = noise(W, HH, 200, 4, 2); a = mix(a, (232, 150, 84), S(1 - y + .3 * n, .5, 1.2) * .6); im = Image.fromarray(a.astype(np.uint8)); d = ImageDraw.Draw(im)
    # a cabin in the snow under a big moon, a light in it
    d.rectangle((60, 300, 800, 930), fill=(44, 66, 92)); d.ellipse((520, 340, 700, 520), fill=(244, 230, 186)); d.polygon([(60, 640), (250, 470), (430, 640), (600, 520), (800, 660), (800, 930), (60, 930)], fill=(74, 100, 122)); d.polygon([(60, 760), (300, 700), (560, 740), (800, 690), (800, 930), (60, 930)], fill=(224, 230, 234))
    for tx, th in ((130, 190), (210, 140), (690, 210), (620, 130)):
        for k in range(3): q = th * (.32 + .1 * k); yy = 740 - th + k * th * .28; d.polygon([(tx, yy), (tx - q * .55, yy + th * .42), (tx + q * .55, yy + th * .42)], fill=(38, 66, 58))
    d.rectangle((330, 640, 530, 770), fill=(112, 66, 42)); d.polygon([(300, 650), (430, 550), (560, 650)], fill=(232, 236, 238)); d.rectangle((370, 680, 420, 730), fill=(250, 200, 96)); d.rectangle((450, 680, 495, 770), fill=(78, 44, 30)); d.rectangle((480, 540, 510, 600), fill=(112, 66, 42))
    C = (246, 234, 206); text(d, (430, 150), 'WEEKEND', font(FAT, 158), C, 2, edge=(120, 44, 26), w=0); text(d, (430, 254), 'AT HOME WITH THE WHOLE FAMILY', font(BOLD, 32), C, 4); text(d, (430, 990), '20 COZY MEALS', font(FAT, 66), C, 3); text(d, (430, 1050), 'FOR A LONG WINTER NIGHT', font(BOLD, 30), C, 5); put('magazine', paper(im, 7, .55, 80))

def boxes():
    def game(name, w, h, c, c2, title, draw):
        im = Image.new('RGB', (w, h), c); d = ImageDraw.Draw(im); draw(d); d.rectangle((14, 14, w - 14, h - 14), outline=c2, width=8); text(d, (w // 2, int(h * .78)), title, font(FAT, int(h * (.13 if len(title) < 14 else .115))), c2, 0 if len(title) > 14 else 3, edge=tuple(int(q * .5) for q in c), w=6); put(name, paper(im, len(title), .9, 50))
    def hills(d):
        d.ellipse((620, 80, 760, 220), fill=(244, 214, 130)); d.polygon([(0, 420), (260, 190), (520, 420), (760, 250), (1024, 440), (1024, 730), (0, 730)], fill=(30, 60, 92)); d.line([(80, 700), (300, 560), (480, 600), (640, 470), (820, 400)], fill=(244, 214, 130), width=16)
    def lamps(d):
        for i in range(9): x, y = 130 + (i % 5) * 190, 120 + (i // 5) * 190 + (i % 2) * 40; d.ellipse((x - 46, y - 56, x + 46, y + 56), fill=(246, 200, 98)); d.rectangle((x - 26, y - 70, x + 26, y - 54), fill=(70, 26, 20)); d.line((x, y - 70, x, 0), fill=(70, 26, 20), width=5)
    game('game_blue', 1024, 724, (52, 92, 134), (244, 226, 180), 'THE LONG WAY HOME', hills); game('game_red', 1024, 752, (172, 58, 44), (250, 224, 170), 'NINE LANTERNS', lamps)

def spines():
    """Seven cases and five books, side by side: each 128 wide, 760 high."""
    names = ['NIGHT MILES 2', 'ROOFTOPS', 'DEEP LAKE', 'KITE CLUB', 'LAST TRAIN', 'MOLE PATROL', 'NIGHT MILES']; cs = [(36, 98, 60), (150, 44, 36), (38, 62, 110), (206, 150, 54), (58, 58, 66), (116, 60, 110), (36, 98, 60)]; im = Image.new('RGB', (128 * 12, 760), (40, 40, 40)); d = ImageDraw.Draw(im)
    for i, (n, c) in enumerate(zip(names, cs)):
        x = i * 128; d.rectangle((x, 0, x + 127, 759), fill=c); d.rectangle((x, 0, x + 127, 60), fill=(222, 220, 212)); d.ellipse((x + 46, 14, x + 82, 48), fill=c); t = Image.new('RGBA', (640, 100), (0, 0, 0, 0)); text(ImageDraw.Draw(t), (320, 50), n, font(FAT, 62), (244, 240, 228), 2); t = t.rotate(-90, expand=True); im.paste(t, (x + 14, 90), t)
    bs = [('STARS FOR BEGINNERS', (44, 62, 96), (228, 200, 130)), ('THE LIGHTHOUSE', (126, 48, 40), (236, 216, 176)), ('BREAD', (196, 170, 122), (92, 48, 32)), ('ONE MORE WINTER', (60, 88, 70), (232, 220, 186)), ('KNOTS', (92, 70, 52), (230, 200, 140))]
    for i, (n, c, k) in enumerate(bs):
        x = (7 + i) * 128; d.rectangle((x, 0, x + 127, 759), fill=c)
        for yy in (50, 74, 690, 714): d.rectangle((x, yy, x + 127, yy + 7), fill=k)
        t = Image.new('RGBA', (600, 100), (0, 0, 0, 0)); s = 64
        while ImageDraw.Draw(t).textlength(n, font=font(SERIF, s)) > 570: s -= 3
        text(ImageDraw.Draw(t), (300, 50), n, font(SERIF, s), k); t = t.rotate(-90, expand=True); im.paste(t, (x + 14, 84), t)
    put('spines', paper(im, 4, .25, 40))

def photo():
    """Everybody at the lake, a summer ago."""
    W, HH = 540, 720; y, x = np.mgrid[0:HH, 0:W].astype(np.float32); y /= HH; x /= W; a = mix((150, 190, 208), (226, 216, 190), S(y, 0, .5)); a = mix(a, (96, 142, 150), S(y, .5, .505)); a = mix(a, (120, 140, 84), S(y + .03 * np.sin(x * 9), .66, .67)); im = Image.fromarray(a.astype(np.uint8)); d = ImageDraw.Draw(im); d.polygon([(0, 360), (120, 300), (260, 350), (400, 290), (540, 345), (540, 362), (0, 362)], fill=(86, 118, 98))
    for cx, top, s, skin, hair, shirt in ((130, 250, 1., (196, 150, 118), (60, 38, 26), (150, 44, 36)), (300, 220, 1.08, (150, 104, 74), (32, 24, 22), (206, 150, 54)), (430, 360, .78, (226, 184, 150), (150, 92, 44), (62, 92, 110)), (215, 420, .66, (178, 128, 94), (40, 28, 22), (92, 140, 96))):
        r = 52 * s; d.rounded_rectangle((cx - 74 * s, top + 96 * s, cx + 74 * s, 760), 50 * s, fill=shirt); d.ellipse((cx - r * 1.08, top - r * .35, cx + r * 1.08, top + r * 1.5), fill=hair); d.ellipse((cx - r * .9, top + r * .1, cx + r * .9, top + 2 * r), fill=skin)
        for q in (-1, 1): d.ellipse((cx + q * r * .36 - 5 * s, top + r * .92, cx + q * r * .36 + 5 * s, top + r * 1.12), fill=(40, 26, 22))
        d.arc((cx - r * .4, top + r * .95, cx + r * .4, top + r * 1.6), 20, 160, fill=(120, 50, 40), width=int(5 * s) + 1)
    put('photo', paper(im, 9, .0))

def marks():
    # Wally's name for his base: white is letter
    im = Image.new('L', (1024, 160), 0); text(ImageDraw.Draw(im), (512, 78), 'WALLY', font(FAT, 134), 255, 26); im = im.filter(ImageFilter.GaussianBlur(2)); im.save(os.path.join(OUT, 'wally_name.png'))
    # the remote from above: 340 x 980 to a thousandth of a stud, what is printed on it
    k = 2; im = Image.new('L', (340 * k, 980 * k), 0); d = ImageDraw.Draw(im); P = lambda x, z: ((x + .17) * 1000 * k, (z + .49) * 1000 * k)
    for r in range(3):
        for c in (-1, 0, 1): text(d, P(c * .1, .14 + r * .12), str(r * 3 + c + 2), font(BOLD, 46 * k), 255)
    text(d, P(0, .47 - .012), '', font(BOLD, 30 * k), 255); text(d, P(-.08, -.440), 'POWER', font(BOLD, 18 * k), 255); text(d, P(0, -.268), 'CH', font(BOLD, 24 * k), 255); text(d, P(-.125, -.02), 'VOL', font(BOLD, 20 * k), 255); text(d, P(.125, -.02), 'MUTE', font(BOLD, 18 * k), 255)
    im.save(os.path.join(OUT, 'remote_print.png'))
    # the doily: thread and holes, 1.6 studs
    N = 900; y, x = (np.mgrid[0:N, 0:N] + .5) / N * 2 - 1; r = np.hypot(x, y); a = np.arctan2(y, x); h = np.zeros((N, N), np.float32)
    for i in range(1, 12): q = i * .078; h = np.maximum(h, 1 - S(np.abs(r - q - .008 * np.sin(a * (12 if i % 2 else 24))), .010, .02))
    for i in range(11): q0 = i * .078; n = 8 + 8 * (i // 2) ; n = [8, 16, 16, 32, 24, 48, 24, 48, 32, 64, 64][i]; f = np.abs(((a / 2 / math.pi * n + .5 * (i % 2)) % 1) - .5) * 2 * math.pi * np.maximum(r, .02) / n; h = np.maximum(h, (1 - S(f, .008, .018)) * (r > q0) * (r < q0 + .078))
    petal = 1 - S(np.abs(np.abs(np.sin(a * 6)) * .16 + .30 - r), .014, .03); h = np.maximum(h, petal); put('doily', np.repeat((h * 255)[..., None], 3, 2))

if __name__ == '__main__':
    for f in (pizza, card, cans, magazine, boxes, spines, photo, marks): f()
