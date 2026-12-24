"""poly.py: what the small molded submachine guns share: screw heads with their sockets, plates and pockets on a flank, and the skins: steel, aluminum, molded plastic.
Props for a video game: the outside only. Studs, muzzle +Y, top +Z, right side +X. The upper part of the file is for gun.py, the lower one for paint.py."""
import math
import numpy as np, shape as sh, ar15 as ar
A = lambda *q: np.asarray(q, float); side = ar.side; f32 = np.float32
NUBS = []                                            # every head that was built: middle, which way it looks, radius, height, kind; the paint cuts its socket

def nub(o, c, n, r, h=.0050, seg=8, pid='screw', dens=1.3, kind='hex', turn=0.0):
    """A screw's or a pin's head in few triangles. kind: 'hex' or 'slot' or 'dimple' or 'plain': what the paint cuts into it."""
    NUBS.append((tuple(map(float, c)), tuple(map(float, n)), r, h, kind, turn)); sh.plate(o, sh.circle(r, seg, math.pi / seg), sh.look_frame(c, n), [(0, -.001), (r * .16, h)], pid, dens)
def flat_pin(c, n, r, kind='dimple'): NUBS.append((tuple(map(float, c)), tuple(map(float, n)), r, 0.0, kind + '-flush', 0.0))              # one that lies level with the wall: all of it is paint
def plate(o, s, L, w, up, pid, bev=.004, root=.003, r=0, n=2, holes=(), dens=1.0, **kw):
    """Something flat that stands on a flank: its outline, how high."""
    return sh.prism(o, sh.rounded(L, r, n) if r else A(*L), side(s, w), [(0, -root), (0, up - bev * .8), (bev, up)], pid, holes, dens, caps=(False, True), **kw)
def pocket(s, L, w, deep, pid, r=.008, bev=.004, n=2, dens=1.0): return lambda t: sh.prism(t, sh.rounded(L, r, n), side(s, w), [(bev * .4, -deep), (0, -bev * .5), (-bev, .004)], pid, dens=dens)
def bars(o, f, at, half, lo, hi, up, pid, dens=.9, step=.55):
    """Low bars across a surface: f(a, b, h). They share one place in the picture."""
    T = sh.Twins()
    for a in at:
        with T: q = [f(a + e, b, h) for e, h in ((-half, -.0008), (-half * step, up), (half * step, up), (half, -.0008)) for b in (lo, hi)]; I = sh.grid(o, [q[0:2], q[2:4], q[4:6], q[6:8]], pid, closed=False, out=A(*f(0, 0, 1)) - A(*f(0, 0, 0)), dens=dens); w = A(*f(0, 1, 0)) - A(*f(0, 0, 0)); sh.cap(o, I[:, 0], pid, -w, dens * .6); sh.cap(o, I[:, 1], pid, w, dens * .6)

# ── the surface ──────────────────────────────────────────────────────────────
import surface as su, marks as mk
from surface import S, V, nz, mix
BLACK = (.010, .0095, .009)
def tell(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return tell(f, getattr(f0, 'kind', 'phosphate'), getattr(f0, 'colour', None))
def blob(p, c, r): return np.exp(-(((p - np.asarray(c, f32)) / np.asarray(r, f32)) ** 2).sum(1))
def coat(colour, metal, rough, seed, under=(.40, .40, .39), wear=1.0, grain=1.0, scratches=24, dirt=.45, handled=(), along=(0, 1, 0), brushed=0.0, shine=.30, lo=.34, hi=.70, much=.90):
    """A dark skin on metal: its own shade and grain, gray where it wears thin, bright at the edges that hands and slings rub. handled: (place, reach, how much)."""
    def f(g, k):
        p = g.P[k]; m = su.Mat(len(p), colour, metal, rough); _, _, id_ = su.cells(p, 300, seed + 3); fine, cloud, big = nz(p, 150, 2, seed + 1), nz(p, 11, 4, seed), nz(p, 3.2, 3, seed + 2)
        m.c *= (1 + .08 * cloud + .07 * big + grain * (.07 * fine + .14 * (id_ - .5)))[:, None]; m.r += (.05 * cloud + .04 * fine * grain).astype(f32); m.h += (grain * (.00006 * (id_ - .5) + .00003 * fine)).astype(f32)
        if brushed: a, x, h = su.frame_of(p, along); line = nz(V(a * 4, x * 150, h * 150), 1, 2, seed + 9); m.c *= (1 + .12 * brushed * line)[:, None]; m.r += (.05 * brushed * line).astype(f32); m.h += (.00005 * brushed * line).astype(f32)
        gray = np.asarray(colour) * 1.7 + .030; thin = S(nz(p, 15, 4, seed + 6) + .9 * g.halo[k], .40, 1.35) * wear; m.c = mix(m.c, gray, .45 * thin); m.r = mix(m.r, shine + .10, .4 * thin); m.m = np.maximum(m.m, .75 * thin)
        for c, r, q in handled:
            d = blob(p, c, r); a = np.clip(d * (.60 + .50 * nz(p, 48, 4, seed + 11, gain=.6)) + .6 * g.halo[k] * d, 0, 1) * q; m.c = mix(m.c, np.asarray(under) * .50, a); m.m = np.maximum(m.m, .9 * a); m.r = mix(m.r, shine, .8 * a)
        su.line_wear(m, g, k, seed + 7, scratches, (.21, .21, .21), .42, (.012, .06)); e = S(1.10 * g.edge[k] * (.72 + .50 * nz(p, 46, 3, seed + 9) + .40 * nz(p, 7, 2, seed + 10)), lo, hi) * wear
        m.c = mix(m.c, under, much * np.clip(e, 0, 1)); m.m = np.maximum(m.m, .97 * e); m.r = mix(m.r, .28, e); su.grime(m, g, k, p, dirt, (.022, .021, .0195)); return m
    return tell(f, 'phosphate', None)
def molded(colour, seed, wear=1.0, grain=1.0, rough=.60, dirt=.7, scratches=18, edge=(.120, .117, .112), much=.75, lo=.30, hi=.80, polish=1.0):
    """Glass-filled plastic: a fine spark-eroded grain, a cloudy bloom of gray, edges scuffed pale (never bright), shiny where a hand lies."""
    def f(g, k):
        p = g.P[k]; c = np.asarray(colour, f32); m = su.Mat(len(p), c, 0.0, rough); f1, _, id_ = su.cells(p, 170, seed + 1); peb = S(f1, .15, .75); fine = nz(p, 120, 2, seed + 2); cloud, big = nz(p, 9, 4, seed), nz(p, 2.6, 3, seed + 3); hd = np.clip(su.hand(g, k) * (.8 + .4 * nz(p, 8, 3, seed + 4)), 0, 1) * polish
        m.c *= (1 + .10 * cloud + .10 * big + grain * (.10 * (.5 - peb) + .08 * fine + .08 * (id_ - .5)))[:, None]; m.h -= (.0007 * peb * grain * (1 - .8 * hd)).astype(f32); m.r = (rough + .05 * cloud + .05 * peb * grain).astype(f32); m.r = mix(m.r, .36, .75 * hd); m.c = mix(m.c, c * 1.25 + .004, .5 * hd)
        bloom = S(nz(p, 6, 4, seed + 5) + .45 * g.halo[k], .10, 1.25) * wear; m.c = mix(m.c, c * 1.75 + .014, .42 * bloom); su.line_wear(m, g, k, seed + 7, scratches, c * 2.2 + .05, .45, (.012, .07))
        e = S(g.edge[k] * (.80 + .45 * nz(p, 42, 3, seed + 9) + .35 * nz(p, 6, 2, seed + 10)), lo, hi) * wear * S(g.ao2[k], .25, .6); m.c = mix(m.c, edge, much * np.clip(e, 0, 1)); m.r = mix(m.r, .48, .6 * e); su.grime(m, g, k, p, dirt, (.038, .036, .033)); return m
    return tell(f, 'polymer', colour)
def heads(m, g, k):
    """Sockets, slots and dimples of everything in NUBS, and a line of dirt round each head."""
    p, n = g.P[k], g.N[k]
    for c, d, r, h, kind, turn in NUBS:
        c, d = np.asarray(c, f32), np.asarray(d, f32); d = d / np.linalg.norm(d); v = p - c; q = np.flatnonzero((np.abs(v) < r * 2.2).all(1))
        if not len(q): continue
        w = v[q]; z = w @ d; near = (z > -.004) & (z < h + .006) & (n[q] @ d > .5)
        if not near.any(): continue
        q, w = q[near], w[near]; f = sh.look_frame((0, 0, 0), d); a, b = w @ f(1, 0, 0), w @ f(0, 1, 0); rr = np.hypot(a, b); t = math.radians(turn); a, b = a * math.cos(t) + b * math.sin(t), b * math.cos(t) - a * math.sin(t); s = r * .56
        if kind.startswith('hex'): e = np.max([np.abs(a * math.cos(i * math.pi / 3) + b * math.sin(i * math.pi / 3)) for i in range(3)], 0) - s * .866
        elif kind.startswith('slot'): e = np.maximum(np.abs(b) - max(.0030, r * .15), rr - r * .86)
        elif kind.startswith('dimple'): e = rr - r * .42
        else: e = np.full(len(q), 1.0)
        e = e.astype(f32); hole = 1 - S(e, -.0016, .0010); rim = S(e, .0000, .0022) * (1 - S(e, .0030, .0060)); m.c[q] = mix(m.c[q], BLACK, .93 * hole); m.r[q] = mix(m.r[q], .75, hole); m.m[q] *= 1 - .6 * hole; m.h[q] -= .0060 * hole; m.c[q] = mix(m.c[q], np.minimum(m.c[q] * 2.2 + .05, .45), .45 * rim)
        if kind.endswith('flush'): ring = 1 - S(np.abs(rr - r), .0010, .0032); m.c[q] = mix(m.c[q], (.10, .10, .105), .8 * (1 - S(rr, r * .8, r)) * (1 - hole)); m.m[q] = np.maximum(m.m[q], .8 * (1 - S(rr, r * .8, r))); m.c[q] = mix(m.c[q], BLACK, .8 * ring); m.h[q] -= .003 * ring
def around(m, g, k):
    """The dirt that gathers round each head on the wall it stands in."""
    p = g.P[k]
    for c, d, r, h, kind, turn in NUBS:
        if kind.endswith('flush'): continue
        v = p - np.asarray(c, f32); q = np.flatnonzero((np.abs(v) < r * 1.8).all(1) & (g.N[k] @ np.asarray(d, f32) > .8))
        if len(q): rr = np.linalg.norm(v[q], axis=1); w = 1 - S(rr, r * 1.02, r * 1.35); m.c[q] = mix(m.c[q], BLACK, .7 * w); m.r[q] = mix(m.r[q], .8, .6 * w)
def pips(place, inside, pitch=.0215, r=.0062, up=.0034, bright=1.7):
    """A field of small round points for a wet hand. place(p, n) -> u, v, how much; inside(u, v) -> 0..1."""
    def f(m, g, k):
        u, v, w = place(g.P[k], g.N[k]); row = np.floor(v / (pitch * .866)); uu = u + (row % 2) * pitch / 2; d = np.hypot(uu - (np.floor(uu / pitch) + .5) * pitch, v - (row + .5) * pitch * .866); w = (w * inside(u, v)).astype(f32); dot = (1 - S(d, r * .55, r * 1.25)) * w
        m.h += (up * (dot - .35 * w)).astype(f32); m.c *= (1 - .38 * w * (1 - dot))[:, None]; m.c = mix(m.c, m.c * bright + .010, .55 * dot); m.r = mix(m.r, .46, .5 * dot)
    return f
def grooves(axis, at, half=.0040, deep=.0040, where=None, bow=None):
    """Straight dark grooves across something, at given places along an axis."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; x = p[:, axis] + (0 if bow is None else bow(p)); d = np.min([np.abs(x - z) for z in at], 0); w = (1 - S(d, half * .6, half * 1.4)) * (1.0 if where is None else where(p, n)); w = w.astype(f32); m.h -= deep * w; m.c *= (1 - .68 * w)[:, None]; m.r = mix(m.r, .8, .5 * w); m.m *= 1 - .4 * w
    return f
def dusty(much=.35): return ar.dusty(much, (.070, .067, .061))
sooty, calm, edgy = ar.sooty, ar.calm, ar.edgy
def words(items, where, filled=None, worn=.25, deep=.0022, size=(1.0, .5)):
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2)
    for t, at, h in items: mk.text(cv, t, at, h, middle=True, w=h * .125, unsteady=.12)
    return mk.cut(cv, where, deep, .10, filled, worn)
