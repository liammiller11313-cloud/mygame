"""wally.py: Wally's head as a stencil: a round head, two whisker pads, two long tusks. look(u, v): u right, v up, -1..1 -> (which color: 1 first, 0 second; how much dark ink)."""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
N = 512; K = 3
def _draw():
    W = N * K; p = lambda x, y: ((x + 1) / 2 * W, (1 - y) / 2 * W)
    def oval(d, x, y, a, b, f): d.ellipse([*p(x - a, y + b), *p(x + a, y - b)], fill=f)
    color = Image.new('L', (W, W), 255); d = ImageDraw.Draw(color); ink = Image.new('L', (W, W), 0); i = ImageDraw.Draw(ink)
    def tusk(s, grow, f, dd):
        o, n = [], 26
        for k in range(n + 1): t = k / n; w = (.118 * (1 - t) ** .5 + .008) + grow; o.append((s * (.225 + .075 * np.sin(t * 2.2)) - w, -.20 - t * .66 - (grow if k == n else 0)))
        for k in range(n, -1, -1): t = k / n; w = (.118 * (1 - t) ** .5 + .008) + grow; o.append((s * (.225 + .075 * np.sin(t * 2.2)) + w, -.20 - t * .66 - (grow if k == n else 0)))
        dd.polygon([p(*q) for q in o], fill=f)
    # the head, wider at the cheeks
    oval(d, 0, .36, .56, .52, 0); oval(d, 0, .06, .70, .44, 0)
    # tusks: first color, with a rim of the second round them so that they stand out from the ground they lie on
    for s in (-1, 1): tusk(s, .078, 0, d)
    for s in (-1, 1): tusk(s, 0, 255, d)
    for s in (-1, 1): oval(d, s * (.225 + .075 * np.sin(2.2)), -.875, .062, .065, 0); tusk(s, 0, 255, d)
    # whisker pads over them, with a thin light line round them
    for s in (-1, 1): oval(d, s * .275, -.06, .335, .275, 255)
    for s in (-1, 1): oval(d, s * .275, -.055, .285, .228, 0)
    # nose, eyes with a spark, brows; three whisker dots on each side
    oval(i, 0, .175, .150, .100, 255)
    for s in (-1, 1):
        oval(i, s * .285, .43, .092, .105, 255); oval(i, s * .285 + .03, .465, .030, .030, 0)
        for x, y in ((.20, .02), (.36, -.01), (.27, -.13)): oval(i, s * x, y, .036, .036, 235)
    f = lambda m: np.asarray(m.resize((N, N), Image.BOX), 'f4') / 255
    return f(color), f(ink)
_c, _i = _draw()
_soft = {}
def _blur(m, k):
    r = max(1, int(3 * k)); w = np.exp(-.5 * (np.arange(-r, r + 1) / max(k, .3)) ** 2); w /= w.sum(); p = np.pad(m, r, mode='edge'); p = np.apply_along_axis(np.convolve, 0, p, w, 'valid'); return np.apply_along_axis(np.convolve, 1, p, w, 'valid').astype('f4')
def look(u, v, half=200):
    """half: how many texels half a head is wide; the stencil is softened by as much as a texel is"""
    if half not in _soft: _soft[half] = [_blur(m, N / 2 / half * .45) for m in (_c, _i)]
    x, y = np.clip((u + 1) / 2 * N - .5, 0, N - 1.001), np.clip((1 - v) / 2 * N - .5, 0, N - 1.001); a, b = x.astype(int), y.astype(int); s, t = x - a, y - b
    f = lambda m: (m[b, a] * (1 - s) + m[b, a + 1] * s) * (1 - t) + (m[b + 1, a] * (1 - s) + m[b + 1, a + 1] * s) * t
    return f(_soft[half][0]), f(_soft[half][1]) * .985
if __name__ == '__main__':
    a = np.linspace(-1, 1, 400); u, v = np.meshgrid(a, -a); c, i = look(u.ravel(), v.ravel()); f, s = np.array([214, 200, 170.]), np.array([96, 70, 52.]); q = (c[:, None] * f + (1 - c[:, None]) * s) * (1 - i[:, None]); q = q.reshape(400, 400, 3).astype('u1'); im = Image.fromarray(q)
    o = Image.new('RGB', (900, 400)); o.paste(im, (0, 0))
    for k, z in enumerate((100, 52, 26)): o.paste(im.resize((z, z), Image.BOX).resize((160, 160), Image.BICUBIC), (410 + 165 * k, 20))
    o.save('wally.png')
