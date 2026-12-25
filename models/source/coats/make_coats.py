"""make_coats.py: paint for the guns.

    python3 make_coats.py <gun id>[,<gun id>...] | all | bench   [size=1024] [out=<folder>]

For every gun and pattern a light COAT in the gun's own unwrap: out/<id>/<Pattern>.png, and with them normal.png and rough.png.
What Roblox makes of a coat (AlphaMode Overlay):      seen = first * picture * alpha + second * (1 - alpha)
so alpha says which of the two colors is on, and the picture is light where paint is and dark where it is not. A texel's
pattern is worked out from its PLACE on the gun, not from its place in the unwrap: it runs over pieces and seams without a break.
In the second color a shadow is a black picture with a little alpha, and bare metal a dark picture with all of it.
"""
import ctypes, io, os, struct, subprocess, sys, time, zlib
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
import guns, wally
RAY = os.path.join(HERE, 'ray.lib')
if not os.path.exists(RAY): subprocess.run(['cc', '-O3', '-march=native', '-shared', '-fPIC', '-o', RAY, os.path.join(HERE, 'ray.c'), '-lm'], check=True)
C = ctypes.CDLL(RAY); fp = np.ctypeslib.ndpointer('f4', flags='C'); ip = np.ctypeslib.ndpointer('i4', flags='C'); I_, F_ = ctypes.c_int, ctypes.c_float
C.build.argtypes = [fp, I_]; C.sky.argtypes = [fp, fp, I_, fp, I_, F_, fp]; C.edge.argtypes = [fp, fp, I_, F_, F_, I_, fp]; C.raster.argtypes = [fp, ip, I_, I_, I_, fp, ip]
C.stamps.argtypes = [fp, fp, I_, fp, I_, F_, ip, fp]; C.fbm.argtypes = [fp, I_, I_, F_, F_, ctypes.c_uint32, fp]; C.strokes.argtypes = [fp, fp, I_, fp, I_, fp, ip]
PATTERNS = ('Solid', 'Blotch', 'Tiger', 'Wally', 'Gold')
NOT_ON_THE_BENCH = ('Flamethrower', 'FlintLock', 'TeslaRifle')
SMALL = ('DualBerettasL', 'DualBerettasR', 'FlareGun', 'FlintLock', 'Glock18', 'M1911A1', 'M9', 'Magnum357')     # twice as many texels a stud as a rifle

c4 = lambda a: np.ascontiguousarray(a, 'f4')
def S(x, a, b): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(P, f, octaves=3, seed=1, gain=.5):
    """about -1..1, f waves a stud (one number, or one for x, y, z)"""
    o = np.empty(len(P), 'f4'); C.fbm(c4(P * np.asarray(f, 'f4')), len(P), octaves, 2.03, gain, seed, o); return o
def around(m):
    d = np.random.default_rng(1).normal(size=(m, 3))          # points pushed apart from each other: even directions
    for _ in range(60):
        d /= np.linalg.norm(d, axis=1)[:, None]; v = d[:, None] - d[None]; r = (v ** 2).sum(2) + np.eye(m); d = d + (v / r[..., None] ** 1.5).sum(1) * (.6 / m)
    return c4(d / np.linalg.norm(d, axis=1)[:, None])
SKY = around(96)
def box(a, r):
    """mean over a square of 2r+1"""
    for ax in (0, 1):
        n = a.shape[ax]; c = np.concatenate([np.zeros_like(a.take([0], ax)), np.cumsum(a, ax, dtype='f8')], ax); lo = np.clip(np.arange(n) - r, 0, n); hi = np.clip(np.arange(n) + r + 1, 0, n)
        a = (c.take(hi, ax) - c.take(lo, ax)) / (2 * r + 1)
    return a
def soft(v, on, r, times=2):
    """smoothed, but only among the texels that belong to the gun"""
    a = np.zeros(on.shape); a[on] = v; w = on.astype('f8')
    for _ in range(times): a, w = box(a, r), box(w, r)
    return (a / np.maximum(w, 1e-6))[on]

class Gun:
    def __init__(g, name, size):
        g.name, g.W = name, size; g.pieces, P, N, U, I = guns.load(name); T = np.concatenate([P, N, U], 2).reshape(-1, 24); G = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
        img = np.zeros((size, size, 9), 'f4'); id_ = np.full((size, size), -1, 'i4'); g.twice = C.raster(c4(T), np.ascontiguousarray(I, 'i4'), len(T), size, size, img, id_)
        g.on = id_ >= 0; g.id = id_[g.on]; q = img[g.on]; g.P, g.N, g.G = (c4(q[:, a:a + 3]) for a in (0, 3, 6)); g.lo, g.hi = P.min((0, 1)), P.max((0, 1)); g.long = g.hi[2] - g.lo[2]; g.small = name in SMALL
        f = os.path.join(HERE, 'cache', f'{name}_{size}.npz')
        if os.path.exists(f): z = np.load(f); g.sky, g.whole, g.edge, g.wide = z['sky'], z['whole'], z['edge'], float(z['wide'])
        else:
            # open sky: of the piece alone (a magazine that is taken out is not black at its top), and a little of the whole gun
            g.sky = np.empty(len(g.P), 'f4'); reach = .22 if g.small else .40
            for k in range(len(g.pieces)):
                w = np.flatnonzero(g.id == k)
                if not len(w): continue
                C.build(c4(P[I == k].reshape(-1, 9)), int((I == k).sum())); g.sky[w] = g.open(w, reach)
            C.build(c4(P.reshape(-1, 9)), len(P)); g.whole = g.open(np.arange(len(g.P)), reach * .7)
            g.wide = .016 if g.small else .030; g.edge = soft(g.open(np.arange(len(g.P)), 0), g.on, 1, 1)
            r = max(1, size // 512); g.sky, g.whole = soft(g.sky, g.on, r), soft(g.whole, g.on, r)
            os.makedirs(os.path.dirname(f), exist_ok=True); np.savez(f, sky=g.sky.astype('f4'), whole=g.whole.astype('f4'), edge=g.edge.astype('f4'), wide=g.wide)
        pic = guns.pictures(name); g.pic = pic; col = np.asarray(Image.open(io.BytesIO(pic['color'])).convert('RGB').resize((size, size), Image.BOX), 'f4')[g.on] / 255
        g.own = col; g.lum = col @ np.array([.30, .59, .11], 'f4')
        g.wear()

    def open(g, w, reach):
        """How much sky there is over these texels. It changes slowly: worked out for one in four, the others have it from beside them."""
        y, x = np.nonzero(g.on); m = np.zeros(len(g.P), bool); m[w] = True; few = m & (y % 2 == 0) & (x % 2 == 0) if g.W > 600 else m; W = g.W
        def ask(k):
            o = np.empty(len(k), 'f4')
            if reach: C.sky(c4(g.P[k]), c4(g.N[k]), len(k), SKY, len(SKY), reach, o)
            else: C.edge(c4(g.P[k]), c4(g.G[k]), len(k), .004 if g.small else .006, g.wide * 1.6, 20, o)          # no reach: how far to an edge
            return o
        if few is m: return ask(w)
        a, n = np.zeros((W + 2, W + 2)), np.zeros((W + 2, W + 2)); k = np.flatnonzero(few); a[y[k] + 1, x[k] + 1] = ask(k); n[y[k] + 1, x[k] + 1] = 1; a, n = box(a, 1) * 9, box(n, 1) * 9; s, t = a[y + 1, x + 1], n[y + 1, x + 1]
        out = s / np.maximum(t, .5); lone = np.flatnonzero(m & (t < .5)); out[lone] = ask(lone); return out[w].astype('f4')
    def wear(g):
        P, n = g.P, len(g.P); k = 2.2 if g.small else 1.0; seed = sum(map(ord, g.name)) % 997
        mean = soft(g.lum, g.on, max(2, g.W // 128)); near = g.lum / np.maximum(mean, .02)
        g.dark = np.clip(np.maximum(1 - near, 0) - .10, 0, .7) * S(mean, .03, .10)                      # engraving, slots, seams the gun's own picture has
        bright = S(near, 1.28, 2.1) * S(g.lum, .22, .5)
        # what is never painted: deep inside (bore, port, magazine), red and copper and brass and glowing marks
        hi, lo = g.own.max(1), g.own.min(1); sat = (hi - lo) / np.maximum(hi, .02); red = S(sat, .72, .85) * S(hi, .35, .55) * (g.own[:, 0] > 1.6 * g.own[:, 1]); green = S(sat, .55, .7) * S(hi, .4, .6) * (g.own[:, 1] > 1.35 * g.own[:, 0])
        for part in range(len(g.pieces)):                                                             # a red spot is a mark, a red piece is wood
            w = g.id == part
            if w.any() and (red[w] > .1).mean() > .05: red[w] = 0
            if w.any() and (green[w] > .1).mean() > .05: green[w] = 0
        g.never = np.clip((1 - S(g.sky, .10, .24)) + red + green, 0, 1); g.marked = red + green > .1
        big, mid, fine = noise(P, 1.5 * k, 3, seed + 1), noise(P, 9 * k, 3, seed + 2), noise(P, 42 * k, 2, seed + 3)
        e = 1 - np.clip(g.edge / g.wide, 0, 1); hand = np.clip(.5 + .55 * big, 0, 1)
        chip = S(e * (.50 + .62 * hand) + .20 * mid + .13 * fine + .25 * bright * e, .60, .74)             # worn right through, in chips
        # scratches: a few long thin ones that only scuff the paint, some short ones down to the metal
        rng = np.random.default_rng(seed); m = 170; at = rng.integers(0, n, m); d = rng.normal(size=(m, 3)) * (.35, .6, 1); nr = g.G[at]; d -= (d * nr).sum(1)[:, None] * nr; d /= np.linalg.norm(d, axis=1)[:, None] + 1e-9; long = rng.uniform(.05, .34, m) ** 1.0 / k; long[rng.random(m) < .12] *= 2
        st = np.concatenate([P[at] - d * long[:, None] / 2, P[at] + d * long[:, None] / 2, (rng.uniform(.0022, .0042, m) * (1 if not g.small else .7))[:, None], np.ones((m, 1)), rng.uniform(-.02, .02, (m, 1))], 1)
        cut, who = np.empty(n, 'f4'), np.empty(n, 'i4'); C.strokes(P, g.G, n, c4(st), m, cut, who); through = rng.random(m) < .30; scratch = np.where(who >= 0, S(cut, .15, .7), 0) * (.55 + .45 * S(fine, -.4, .3)); deep = np.where(who >= 0, through[who], False)
        g.bare = np.clip(np.maximum(chip, scratch * deep * .85), 0, 1) * (1 - g.never); scuff = scratch * ~deep
        # how light the paint is: corners, spray that went on uneven, dust, engraving that shows through
        ao = np.clip(.42 + .72 * g.sky, 0, 1) * (.86 + .14 * np.clip(g.whole * 1.5, 0, 1)); cloud = 1 - .055 * np.clip(.5 + noise(P, (2.6 * k, 5 * k, 3.4 * k), 3, seed + 6), 0, 1.4); grain = 1 - .035 * np.clip(.5 + fine, 0, 1); rim = 1 - .10 * S(e, .25, .75) * (1 - chip)
        dirt = 1 - .16 * S(mid + .5 * big, .35, 1.0) * S(1 - g.sky, .25, .6)
        g.shade = np.clip(ao * cloud * grain * dirt * rim * (1 - .85 * g.dark) * (1 - .10 * scuff), .12, 1)
        g.metal = np.clip(.37 * (1 + .25 * mid + .18 * fine) * (.55 + .5 * g.sky), .08, .6); g.hand = hand; g.fine, g.mid = fine, mid

    # ── the patterns: 1 = first color, 0 = second, between = both ──────────────
    def Solid(g): return np.ones(len(g.P), 'f4')
    def Blotch(g):
        """Two cans: big soft patches, small ones beside them, and where one can went over the other half of each."""
        k = 2.0 if g.small else 1.0; q = g.P * (.55, 1.05, .80); w = np.stack([noise(g.P, 1.3 * k, 2, 41 + i) for i in range(3)], 1); q = q + w * .13 / k
        a = noise(q, 1.75 * k, 2, 11, .35); b = noise(q + 7.7, 1.75 * k, 2, 23, .35); s = noise(q - 3.1, 4.6 * k, 2, 31, .4)
        mist = .038 * g.fine + .030 * noise(g.P, 24 * k, 2, 47)                                         # the edge of a spray: grains of it land outside
        second = S(np.maximum(a - .13, s * .80 - .44) + mist, -.075, .105); both = S(np.maximum(b - .10, noise(q + 5.3, 4.4 * k, 2, 37, .4) * .8 - .42) + mist, -.075, .105)
        return 1 - np.maximum(second, both * .50)
    def Tiger(g):
        """Torn stripes that lean, thick in the middle and thin to a point."""
        k = 1.9 if g.small else 1.0; P = g.P; u = P[:, 2] + .62 * P[:, 1] + .10 * np.abs(P[:, 0]); v = P[:, 1] - .45 * P[:, 2]
        bend = noise(np.stack([P[:, 0] * .5, P[:, 1] * 1.6, P[:, 2] * 1.1], 1), k, 2, 61) * .17 / k + noise(np.stack([P[:, 0], v * 5, u * 2.2], 1), k, 2, 67) * .035 / k
        t = (u + bend) * 3.1 * k; at = np.abs((t + .5) % 1 - .5) * 2; row = np.floor(t + .5)                                                  # 0 in the middle of a stripe
        thick = .40 + .40 * noise(np.stack([row * 3.3, v * 1.9 * k, P[:, 0] * .8], 1), 1.0, 2, 71) + .10 * np.sin(row * 2.4)
        torn = .11 * noise(np.stack([P[:, 0] * 2, v * 7, u * 30], 1), k, 2, 73) + .05 * g.fine
        return S(at + torn - thick, -.05, .06)
    def Wally(g):
        half = (.105 if g.small else .160); st = g.scatter(half); who, uv = np.empty(len(g.P), 'i4'), np.zeros((len(g.P), 2), 'f4'); C.stamps(g.P, g.N, len(g.P), c4(st), len(st), half * .85, who, uv)
        p, dark = wally.look(uv[:, 0], uv[:, 1], half * g.tex()); in_ = who >= 0; g.stamps = len(st); g.ink = np.where(in_, dark, 0); return np.where(in_, p, 1.0)
    def scatter(g, half):
        """Where the heads go: a good way from each other, on places wide enough for one, tilted as they fall, but never on his head: with his tusks up he is a rabbit."""
        rng = np.random.default_rng(7); n = len(g.P); open_ = np.flatnonzero((g.sky > .55) & (g.whole > .4)); pts, nr = g.P[open_], g.N[open_]; sub = rng.permutation(len(open_))[:16000]; q, m = pts[sub], nr[sub]; dens = len(open_) / len(sub) / (g.tex() ** 2)
        kept, cand, score = [], rng.permutation(len(open_))[:3200], []
        for i in cand:
            c, w = pts[i], nr[i]; d = q - c; near = (np.abs(d @ w) < half * .45) & (m @ w > .6); r = d - np.outer(d @ w, w); score.append((near & ((r ** 2).sum(1) < (half * .92) ** 2)).sum() * dens / (np.pi * (half * .92) ** 2))
        score = np.array(score) + rng.random(len(score)) * .04; order = np.argsort(-score)
        for want, apart in ((.97, 2.25), (.88, 2.25), (.76, 2.2), (.64, 2.2)):             # the good places first, then what is left
            for o in order:
                i = cand[o]
                if score[o] >= want and all(((pts[i] - pts[j]) ** 2).sum() > (half * apart) ** 2 or nr[i] @ nr[j] < -.3 for j in kept): kept.append(i)
        out = []
        for i in kept:
            w = nr[i]; r = np.cross((0, 1, 0), w) if abs(w[1]) < .8 else np.cross((-1, 0, 0), w) ; r /= np.linalg.norm(r); u = np.cross(w, r); a = rng.uniform(-.55, .55); out.append(np.concatenate([pts[i], r * np.cos(a) + u * np.sin(a), u * np.cos(a) - r * np.sin(a), w, [half]]))
        return np.array(out, 'f4').reshape(-1, 13)
    def tex(g):
        """texels a stud"""
        if not hasattr(g, '_t'): _, P, _, U, _ = guns.load(g.name); e, f = U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]; g._t = g.W * (np.abs(e[:, 0] * f[:, 1] - e[:, 1] * f[:, 0]).sum() / np.linalg.norm(np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]), axis=1).sum()) ** .5
        return g._t

    # ── a pattern, the wear and what stays as it is, in one picture with alpha ──
    def coat(g, name):
        g.ink = 0
        if name == 'Gold': return g.gold()
        p = getattr(g, name)(); s, w, m = g.shade ** 2.2, g.bare, g.metal ** 2.2; ink = g.ink * (1 - w)
        A = p * s * (1 - w) * (1 - ink) + w * m; B = (1 - p) * s * (1 - w) * (1 - ink); a = 1 - B; rgb = np.where(a > .004, A / np.maximum(a, .004), 1.0)[:, None].repeat(3, 1)
        rgb = np.maximum(rgb, .28 * (1 - S(a, .10, .35))[:, None])                                         # nearly clear texels: light enough to leave no dark line when the picture is drawn small
        own = g.stays(1.25) ** 2.2; k = g.never[:, None]; f = 1 - (1 - a) * (1 - g.never); rgb = (rgb * (a * (1 - g.never))[:, None] + own * k) / np.maximum(f, .004)[:, None]
        return np.concatenate([np.clip(rgb, 0, 1) ** (1 / 2.2), f[:, None]], 1)
    def stays(g, k):
        """The gun's own color, for what is never painted: gray in the deep places (a gray picture is a small file), red and brass as they are."""
        return np.clip(np.where(g.marked[:, None], g.own, g.lum[:, None]) * k, 0, 1)
    def gold(g):
        """Polished: nothing worn off, darker only where a cloth does not reach."""
        s = np.clip(.30 + .95 * g.sky, 0, 1) * (1 - .7 * g.dark) * (1 - .05 * np.clip(.5 + g.mid, 0, 1)); s = np.maximum(s, 0.12); own = g.stays(1.1); k = g.never[:, None]
        return np.concatenate([s[:, None].repeat(3, 1) * (1 - k) + own * k, np.ones((len(s), 1))], 1)
    def rough(g):
        """green = rough, blue = metal, as a .glb has them: paint is dull, bare edges shine"""
        r = np.clip(.70 + .07 * g.mid - .06 * (g.hand - .5) + .10 * (1 - g.sky), 0, 1); r = r * (1 - g.bare) + .36 * g.bare; r = r * (1 - g.never) + .62 * g.never; return np.stack([np.zeros_like(r), r, .50 * g.bare], 1)

    def picture(g, v, steps=40):
        """Into the unwrap, eight texels over every border; steps: so many shades (a file with fewer is much smaller, nobody sees it)"""
        W, c = g.W, v.shape[1]; a = np.zeros((W, W, c), 'f4'); a[g.on] = v; have = g.on.copy()
        for _ in range(8):
            s, k = np.zeros_like(a), np.zeros((W, W), 'f4')
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (1, -1), (-1, 1), (-1, -1)):
                h = np.zeros_like(have); y0, y1, x0, x1 = max(dy, 0), W + min(dy, 0), max(dx, 0), W + min(dx, 0); src = np.s_[y0 - dy:y1 - dy, x0 - dx:x1 - dx]; h[y0:y1, x0:x1] = have[src]; f = np.zeros_like(a); f[y0:y1, x0:x1] = a[src] * have[src][..., None]; s += f; k += h
            new = ~have & (k > 0); a[new] = s[new] / k[new][:, None]; have |= new
        a[~have] = np.median(v, 0); a = np.round(np.round(np.clip(a, 0, 1) * (steps - 1)) * 255 / (steps - 1)).astype('u1'); return Image.fromarray(a, 'RGBA' if c == 4 else 'RGB')

def save(im, path):
    """A PNG without the filter other programs put on every row: with few shades that is a third smaller."""
    a = np.asarray(im); h, w, c = a.shape; raw = np.concatenate([np.zeros((h, 1), 'u1'), a.reshape(h, -1)], 1).tobytes(); k = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + k(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 6 if c == 4 else 2, 0, 0, 0)) + k(b'IDAT', zlib.compress(raw, 9)) + k(b'IEND', b''))

def normal(pic, size, steps=50):
    """The gun's own bumps, the length of every arrow made right again after it was made smaller."""
    a = np.asarray(Image.open(io.BytesIO(pic)).convert('RGB').resize((size, size), Image.BOX), 'f4') / 127.5 - 1; a /= np.linalg.norm(a, axis=2)[..., None] + 1e-6; q = 127 / (steps // 2 - 1)
    a = np.round(a * 127 / q) * q; return Image.fromarray(np.clip(np.round(a + 127.5 - .01), 0, 255).astype('u1'), 'RGB')

def make(name, size=None, out=None, patterns=PATTERNS):
    t = time.time(); size = size or (512 if name in SMALL else 1024); out = os.path.join(out or os.path.join(HERE, 'out'), name); os.makedirs(out, exist_ok=True); g = Gun(name, size); t1 = time.time() - t; sizes = {}
    for p in patterns:
        im = g.picture(g.coat(p), 64 if p == "Gold" else 34)
        if p == 'Gold': im = im.resize((512, 512), Image.BOX) if size > 512 else im
        if p in ('Solid', 'Gold'): im = im.convert('RGB')                                              # all of it is the first color
        save(im, f'{out}/{p}.png'); sizes[p] = os.path.getsize(f'{out}/{p}.png') // 1000
    save(normal(g.pic['normal'], size), out + '/normal.png'); save(g.picture(g.rough(), 32).resize((256, 256), Image.BOX), out + '/rough.png')
    for p in ('normal', 'rough'): sizes[p] = os.path.getsize(f'{out}/{p}.png') // 1000
    print(f'{name} {size}: {t1:.0f} s + {time.time() - t - t1:.0f} s, drawn twice {g.twice}, heads {getattr(g, "stamps", 0)}, bare {g.bare.mean():.3f}, never {g.never.mean():.3f}, KB {sizes} = {sum(sizes.values())}', flush=True); return g

if __name__ == '__main__':
    opt = dict(a.split('=', 1) for a in sys.argv[2:]); who = guns.ids() if sys.argv[1] in ('all', 'bench') else sys.argv[1].split(',')
    for n in who:
        if sys.argv[1] == 'bench' and n in NOT_ON_THE_BENCH: continue
        make(n, int(opt['size']) if 'size' in opt else None, opt.get('out') or os.path.join(HERE, 'out_more' if n in NOT_ON_THE_BENCH else 'out'), opt['only'].split(',') if 'only' in opt else PATTERNS)
