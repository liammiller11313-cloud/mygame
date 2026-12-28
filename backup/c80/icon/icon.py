"""icon.py <weapon.png with alpha> <out folder> [glow=x,y,r] [spin=...] : the round pass icon of LAMPLIGHTER, in the style of the one that is on Roblox
(flat brass ring with four screws, a thin light line inside it, dark green ground, dust in the light). 1024 and 512, drawn at 2048."""
import sys, os, numpy as np
from PIL import Image, ImageFilter
S = 2048; rng = np.random.default_rng(7)
y, x = np.mgrid[0:S, 0:S].astype('f4'); u = (x + .5) / S - .5; v = (y + .5) / S - .5; r = np.hypot(u, v); a = np.arctan2(v, u)
def smooth(lo, hi, t): t = np.clip((t - lo) / (hi - lo), 0, 1); return t * t * (3 - 2 * t)
def noise(cells, seed, octaves=4):
    g = np.random.default_rng(seed); out = np.zeros((S, S), 'f4'); amp = 1; total = 0
    for o in range(octaves):
        n = cells * 2 ** o; im = Image.fromarray(g.random((n + 1, n + 1)).astype('f4')).resize((S, S), Image.BICUBIC); out += np.asarray(im) * amp; total += amp; amp *= .5
    return out / total
def back(glow):
    gx, gy, gr = glow; d = np.hypot(u - gx, v - gy)
    base = np.array([14, 58, 45], 'f4') + (np.array([30, 104, 78], 'f4') - np.array([14, 58, 45], 'f4')) * np.exp(-(d / (gr * 1.9)) ** 2)[..., None]
    base *= (.80 + .34 * noise(5, 3))[..., None]
    base *= (1 - .74 * smooth(.16, .445, r))[..., None]                 # dark toward the rim
    warm = np.array([255, 178, 84], 'f4')
    base = screen(base, warm * (.62 * np.exp(-(d / (gr * 1.35)) ** 2))[..., None] + np.array([255, 128, 30], 'f4') * (.40 * np.exp(-(d / (gr * 2.0)) ** 2))[..., None])
    # shafts of light out of the lantern, as through smoke
    th = np.arctan2(v - gy, u - gx); shafts = np.zeros_like(r)
    for k, (at, wide, strong) in enumerate(((-2.5, .16, .8), (-1.95, .10, .5), (-1.2, .13, .6), (-.35, .2, .55), (2.6, .14, .7), (1.9, .09, .35), (.7, .12, .3))):
        q = np.angle(np.exp(1j * (th - at))); shafts += strong * np.exp(-(q / wide) ** 2)
    base = screen(base, warm * (shafts * .24 * np.exp(-(d / .33) ** 2) * (.6 + .8 * noise(9, 5)))[..., None])
    return base
def street():
    """a street in the dark behind it: two rows of lamps that somebody has lit already, small and out of focus, and their light on the wet road"""
    out = np.zeros((S, S, 3), 'f4'); vx, vy = -.03, .075
    for side, px, py in ((1, .372, .030), (-1, -.405, -.150)):
        for k in range(7 if side < 0 else 1):
            t = .62 ** k; x0, y0 = vx + (px - vx) * t, vy + (py - vy) * t
            if np.hypot(x0, y0) > .40: continue
            q = .0235 * t + .0016; d = np.hypot(u - x0, v - y0); fog = .45 + .55 * t ** .5
            out += (np.array([255, 190, 98], 'f4') * fog * (.92 * (1 - smooth(q * .80, q * 1.12, d)) * (.78 + .3 * smooth(q * .4, q, d)) + .42 * np.exp(-(d / (q * 3.1)) ** 2))[..., None])
            foot = vy + (.33 - vy) * t; wet = np.exp(-((u - x0) / (q * (.75 + .2 * np.sin(v * 900 / t)))) ** 2) * np.exp(-((v - foot) / (.055 * t + .004)) ** 2) * smooth(foot - .07 * t, foot, v)
            out += np.array([232, 140, 60], 'f4') * (wet * .42 * fog)[..., None]
            post = np.exp(-((u - x0) / (.0022 * t + .0004)) ** 2) * smooth(y0 + q, y0 + q + .002, v) * (1 - smooth(foot - .01 * t, foot, v)); out -= np.array([20, 40, 34], 'f4') * (post * .9)[..., None]
    return out * (1 - smooth(.33, .425, r))[..., None]
def screen(under, light): return 255 - (255 - np.clip(under, 0, 255)) * (1 - np.clip(light, 0, 255) / 255)
def ring():
    """color and alpha of the frame"""
    out = np.zeros((S, S, 3), 'f4'); al = np.zeros((S, S), 'f4'); e = 1.2 / S
    def lay(col, m): nonlocal out, al; out = out * (1 - m[..., None]) + col * m[..., None]; al = np.maximum(al, m)
    R0, R1 = .4345, .4775
    lay(np.array([9, 10, 13], 'f4'), smooth(R1 - .004, R1 - .004 + e, r) * (1 - smooth(.4990, .4990 + e, r)))          # the dark plate round it
    lay(np.array([5, 6, 7], 'f4'), smooth(.4205, .4235, r) * (1 - smooth(R0, R0 + e, r)))                               # the shadow gap inside it
    # brass, brushed along the ring, lit from above on the left
    brush = np.asarray(Image.fromarray(np.random.default_rng(11).random((64, 2048)).astype('f4')).resize((4096, 64), Image.BICUBIC))
    line = brush[np.clip(((r - R0) / (R1 - R0) * 63), 0, 63).astype(int), ((a + np.pi) / (2 * np.pi) * 4095).astype(int)]
    wear = noise(26, 21); light = .82 + .30 * np.cos(a + 2.35) + .10 * np.cos(2 * (a + 2.2)); t = (r - R0) / (R1 - R0)
    bevel = 1 + .42 * np.exp(-((t - .06) / .06) ** 2) + .30 * np.exp(-((t - .94) / .06) ** 2) - .22 * np.exp(-((t - .17) / .05) ** 2) - .25 * np.exp(-((t - .83) / .05) ** 2)
    brass = np.array([188, 134, 44], 'f4') * (light * bevel * (.86 + .22 * line) * (.80 + .40 * wear))[..., None]
    brass += np.array([62, 58, 40], 'f4') * (np.clip(np.cos(a + 2.2), 0, 1) ** 6 * .55)[..., None]
    dark = smooth(.71, .77, noise(70, 33)); brass *= (1 - .42 * dark)[..., None]
    lay(brass, smooth(R0, R0 + e, r) * (1 - smooth(R1, R1 + e, r)))
    lay(np.array([206, 198, 176], 'f4') * (.62 + .45 * np.cos(a + 2.35) ** 2)[..., None], smooth(.4238, .4238 + e, r) * (1 - smooth(.4278, .4278 + e, r)))   # the thin light line
    for k in range(4):                                                                                                 # four screws
        q = np.pi / 4 + k * np.pi / 2; m = (R0 + R1) / 2; cx, cy = np.cos(q) * m, np.sin(q) * m; d = np.hypot(u - cx, v - cy); turn = .6 + 1.1 * k
        lay(np.array([48, 32, 10], 'f4'), (1 - smooth(.0155, .0175, d)) * .75)
        shade = 1 + .9 * ((u - cx) * -.7 + (v - cy) * -.7) / .012
        lay(np.array([58, 60, 62], 'f4') * np.clip(shade, .3, 2)[..., None], 1 - smooth(.0125, .0125 + e, d))
        slot = np.abs((u - cx) * np.sin(turn) - (v - cy) * np.cos(turn)); lay(np.array([9, 9, 10], 'f4'), (1 - smooth(.0017, .0017 + e, slot)) * (1 - smooth(.0105, .0105 + e, d)))
    for q in (.52, 1.18, 2.02, 2.9, 3.62, 4.4, 5.05, 5.9):                                                             # small rivets
        m = (R0 + R1) / 2 + .006 * np.sin(q * 5); d = np.hypot(u - np.cos(q) * m, v - np.sin(q) * m); lay(np.array([52, 38, 16], 'f4'), (1 - smooth(.0026, .0026 + e, d)) * .8)
    return out, al
def dust(glow, n=95, near=False):
    out = np.zeros((S, S), 'f4'); g = np.random.default_rng(41 if near else 40)
    for _ in range(n):
        q = g.uniform(0, 2 * np.pi); d = abs(g.normal(0, .19)) + .03; px, py = glow[0] + np.cos(q) * d, glow[1] + np.sin(q) * d
        if np.hypot(px, py) > .41: continue
        size = g.uniform(.0010, .0030) * (1.9 if near else 1); i, j = int((py + .5) * S), int((px + .5) * S); w = int(size * S * 4) + 2; ys, xs = slice(max(i - w, 0), i + w), slice(max(j - w, 0), j + w)
        out[ys, xs] += np.exp(-(np.hypot(u[ys, xs] - px, v[ys, xs] - py) / size) ** 2) * g.uniform(.35, 1)
    return np.clip(out, 0, 1)
def make(weapon, folder, glow=(-.12, -.10, .15), stem='Lamplighter_pass_icon', lit=.26, star=.85, pop=1):
    col = back(glow); st = street(); col = screen(np.clip(col + np.minimum(st, 0), 0, 255), np.maximum(st, 0)); w = weapon.convert('RGBA').resize((S, S), Image.LANCZOS) if weapon else Image.new('RGBA', (S, S))
    col = screen(col, np.array([255, 206, 132], 'f4') * (dust(glow) * .75)[..., None])
    rc, ra = ring(); col = col * (1 - ra[..., None]) + rc * ra[..., None]
    wa = np.asarray(w.getchannel('A')).astype('f4') / 255; wc = np.asarray(w.convert('RGB')).astype('f4')
    sh = np.asarray(w.getchannel('A').filter(ImageFilter.GaussianBlur(26))).astype('f4') / 255; sh = np.roll(sh, (26, 18), (0, 1)); col *= (1 - .62 * sh * (1 - wa))[..., None]
    col = col * (1 - wa[..., None]) + wc * wa[..., None]
    d = np.hypot(u - glow[0], v - glow[1]); col = screen(col, np.array([255, 160, 66], 'f4') * (lit * np.exp(-(d / (glow[2] * .62)) ** 2) + .10 * np.exp(-(d / (glow[2] * 1.6)) ** 2))[..., None])   # its light lies over everything near it
    col = screen(col, np.array([255, 216, 150], 'f4') * (dust(glow, 26, True) * .8)[..., None])
    fx, fy = u - glow[0], v - glow[1]; ray = lambda a_, l_, w_: np.exp(-np.abs(fx * np.cos(a_) + fy * np.sin(a_)) / l_) * np.exp(-((-fx * np.sin(a_) + fy * np.cos(a_)) / (w_ * (.25 + np.exp(-np.abs(fx * np.cos(a_) + fy * np.sin(a_)) / l_)))) ** 2)
    col = screen(col, np.array([255, 224, 168], 'f4') * star * (.75 * ray(-.10, .070, .0034) + .60 * ray(1.47, .055, .0034) + .30 * ray(.72, .034, .0026) + .30 * ray(-.86, .034, .0026) + .55 * np.exp(-(d / .030) ** 2))[..., None])
    if pop:                                                                                                            # a little more light and color, as the other icon has
        g_ = col.mean(-1, keepdims=True); col = np.clip(g_ + (col - g_) * (1 + .16 * pop), 0, 255); col = 255 * (col / 255) ** (1 - .13 * pop)
    cut = 1 - smooth(.4990, .4990 + 1.5 / S, r); os.makedirs(folder, exist_ok=True)
    big = Image.fromarray(np.dstack([np.clip(col, 0, 255), cut * 255]).astype('u1'), 'RGBA'); flat = Image.new('RGBA', (S, S), (0, 0, 0, 255)); flat.alpha_composite(big); flat = flat.convert('RGB')
    for n in (1024, 512): flat.resize((n, n), Image.LANCZOS).save(f'{folder}/{stem}_{n}.png')
    flat.resize((150, 150), Image.LANCZOS).save(f'{folder}/{stem}_150.png')
if __name__ == '__main__':
    opt = dict(o.split('=', 1) for o in sys.argv[3:]); g = tuple(float(t) for t in opt.get('glow', '-.12,-.10,.15').split(','))
    make(None if sys.argv[1] == 'none' else Image.open(sys.argv[1]), sys.argv[2], g, lit=float(opt.get('lit', .26)), star=float(opt.get('star', .85)), pop=float(opt.get('pop', 1)))
