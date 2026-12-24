"""far.py: what the rifles for far away share: a body blown up from its outline (stocks, grips, pads), the way of a bolt that is lifted before it runs, and how such a gun is built and drawn (belt.py, main()).
Props for a video game: the outside only.  Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand."""
import sys, os, math, json, shutil
HERE = os.path.dirname(os.path.abspath(__file__)); KIT = os.path.join(HERE, '..', 'kit')
for q in (HERE, KIT):
    if q not in sys.path: sys.path.insert(0, q)
import numpy as np, shape as sh, belt
from belt import UP, DOWN, BACK, FRONT, RIGHT, LEFT, side, above, below, tool, cut, loft, slab

def smooth_line(pts, n, closed=False):
    """A soft line through points, n even steps."""
    return sh.resample(sh.spline(pts, 40 * len(pts)), n)

def flat_inside(poly, step, keep=.55, extra=()):
    """Places inside an outline: a loose grid of them, none nearer to the outline than keep * step."""
    P = np.asarray(poly, float); lo, hi = P.min(0), P.max(0); gy, gz = np.meshgrid(np.arange(lo[0] + step / 2, hi[0], step), np.arange(lo[1] + step / 2, hi[1], step)); gy[1::2] += step / 2; q = np.stack([gy.ravel(), gz.ravel()], 1)
    if len(extra): e = np.asarray(extra, float); q = q[np.min(np.linalg.norm(q[:, None] - e[None], axis=2), 1) > step * .62]; q = np.r_[q, e]
    a, b = P, np.roll(P, -1, 0); inside = np.zeros(len(q), bool)
    for (y0, z0), (y1, z1) in zip(a, b):
        if y0 == y1 and z0 == z1: continue
        c = (z0 > q[:, 1]) != (z1 > q[:, 1]); t = np.divide(q[:, 1] - z0, z1 - z0, out=np.zeros(len(q)), where=c); inside ^= c & (q[:, 0] < y0 + t * (y1 - y0))
    d = b - a; L2 = np.maximum((d ** 2).sum(1), 1e-12); t = np.clip(((q[:, None] - a[None]) * d[None]).sum(2) / L2, 0, 1); near = np.min(np.linalg.norm(q[:, None] - a[None] - t[..., None] * d[None], axis=2), 1); return q[inside & (near > keep * step)]

def pillow(o, L, wide, soft, pid, step=.07, n=4, dens=1.0, extra=(), longest=.9, x=0.0, split=(), rim_dens=None):
    """A solid blown up from its outline L [(y, z)] as one sees it from the side: wide(y, z) half its width there, soft: how round its rim is (a number or one for each point). Its rim is unwrapped as strips, its two cheeks flat.
    split: places along y where a cheek is parted, so that no island is too long."""
    from mathutils import Vector, geometry
    L = np.asarray(L, float); K = len(L); m = sh.inward_normals(L); soft = np.broadcast_to(np.asarray(soft, float), (K,)); W = lambda P: np.asarray(wide(P[:, 0], P[:, 1]), float); fi = np.linspace(0, np.pi / 2, n + 1); half = []
    for f in fi: P = L + m * (soft * (1 - math.cos(f)))[:, None]; w = W(P); r = np.minimum(soft, w - .003); half.append((np.maximum(w - r * (1 - math.sin(f)), .0015), P))
    G = [np.c_[x - w, P] for w, P in half[::-1]] + [np.c_[x + w, P] for w, P in half]; G = np.array(G); R = len(G); I = o.add(G.reshape(-1, 3)).reshape(R, K)
    d = np.roll(L, -1, 0) - L; ln = np.linalg.norm(d, axis=1); cuts = [0]; run = 0.0
    for i in range(1, K):
        run += ln[i - 1]
        if run + ln[i] > longest: cuts.append(i); run = 0.0
    cuts.append(K); k = max(1, n // 2)                                    # the outer half of the rounding belongs to the rim, the inner one to the cheek
    sh.grid(o, G[n - k:n + 2 + k], pid, idx=I[n - k:n + 2 + k], parts=[(a, b, rim_dens or dens) for a, b in zip(cuts, cuts[1:])])
    q = flat_inside(half[-1][1], step, extra=extra); P = np.r_[half[-1][1], q]; res = geometry.delaunay_2d_cdt([Vector(p) for p in P], [], [list(range(K))], 1, 1e-6); V, F = np.array([tuple(v) for v in res[0]]), res[2]; orig = res[3]
    bins = lambda y: sum(y > c for c in split)
    for s, ring, order in ((1, I[-1], range(R - 1 - (n - k), R - 1)), (-1, I[0], range(0, n - k))):
        isl = {}; at = lambda y: isl.setdefault(bins(y), None); own = {}
        def island(y):
            b = bins(y)
            if isl.get(b) is None: isl[b] = sh.island(dens)
            return isl[b]
        w = W(V); ids = []
        for i, (v, og) in enumerate(zip(V, orig)):
            j = [c for c in og if c < K]; ids.append(int(ring[j[0]]) if j else int(o.add([(x + s * w[i], v[0], v[1])])[0]))
        uv = lambda i: (s * o.v[i][1], o.v[i][2])
        for t in F:
            ix = [ids[i] for i in t]
            if len(set(ix)) < 3: continue
            p = np.array([o.v[i] for i in ix])
            if sh.normal_of(p)[0] * s < 0: ix.reverse()
            o.face(ix, [uv(i) for i in ix], island(p[:, 1].mean()), pid)
        for r in order:                                                 # the inner rings of the rounding, folded into the cheek: their places in the picture are drawn out a little, as they lean
            for j in range(K):
                j2 = (j + 1) % K; ix = [int(I[r, j]), int(I[r, j2]), int(I[r + 1, j2]), int(I[r + 1, j])]
                if len(set(ix)) < 3: continue
                p = np.array([o.v[i] for i in ix])
                if sh.normal_of(p)[0] * s < 0: ix.reverse()
                o.face(ix, [uv(i) for i in ix], island(p[:, 1].mean()), pid)
    return I

def pillow_skin(L, wide, soft, x=0.0):
    """The same solid as a formula, for sh.shading(): how far a point lies outside of it. So its shading knows nothing of its triangles."""
    L = np.asarray(L, float); A_, B_ = L, np.roll(L, -1, 0); D = B_ - A_; L2 = np.maximum((D ** 2).sum(1), 1e-12); soft = np.broadcast_to(np.asarray(soft, float), (len(L),)); S2 = np.roll(soft, -1)
    def f(X, Y, Z):
        X, Y, Z = (np.asarray(q, float) for q in (X, Y, Z)); out = np.empty(len(X))
        for i in range(0, len(X), 4000):
            p = np.stack([Y[i:i + 4000], Z[i:i + 4000]], 1); t = np.clip(((p[:, None] - A_) * D).sum(2) / L2, 0, 1); d = np.linalg.norm(p[:, None] - A_ - t[..., None] * D, axis=2); j = d.argmin(1); k = np.arange(len(p)); u = t[k, j]; r = soft[j] * (1 - u) + S2[j] * u; w = np.asarray(wide(p[:, 0], p[:, 1]), float); r = np.minimum(r, w - .003); q = np.clip(1 - d[k, j] / r, 0, .985); out[i:i + 4000] = np.abs(X[i:i + 4000] - x) - (w - r * (1 - np.sqrt(1 - q * q)))
        return out
    return f

def plug(o, c, n, r, h=.005, pid='screw', seg=8, root=.003, dens=1.3, low=False):
    """A screw's or a pin's head; its slot or its hex is painted (sockets())."""
    sh.turned(o, [(-root, r), (h, r * .94)] if low else [(-root, r), (h - r * .16, r), (h, r * .84)], pid, c, n, seg, caps=(False, True), dens=dens)
def sockets(items):
    """The hole of a hex key or a star, or a slot, in heads: (middle, which way it looks, radius of the head, 'hex' or 'slot', turn)."""
    import surface as su
    def f(m, g, k):
        p, n = g.P[k], g.N[k]
        for c, l, r, kind, turn in items:
            l = np.asarray(l, np.float32); l = l / np.linalg.norm(l); d = p - np.asarray(c, np.float32); h = d @ l; on = (n @ l > .5) & (np.abs(h) < .03); q = d - h[:, None] * l
            if not on.any(): continue
            a = np.array([0, 1., 0], np.float32) if abs(l[1]) < .9 else np.array([1., 0, 0], np.float32); u = a - l * (a @ l); u /= np.linalg.norm(u); v = np.cross(l, u); t = math.radians(turn); x, y = q @ u * math.cos(t) + q @ v * math.sin(t), q @ v * math.cos(t) - q @ u * math.sin(t); e = np.hypot(x, y)
            if kind == 'slot': w = (1 - su.S(np.abs(y), r * .13, r * .24)) * (e < r * .84)
            else: a6 = np.arctan2(y, x); w = 1 - su.S(e * np.cos((a6 + np.pi / 6) % (np.pi / 3) - np.pi / 6), r * .42, r * .54)
            w = np.where(on & (e < r * 1.05), w, 0).astype(np.float32); m.h -= .005 * w; m.c = su.mix(m.c, (.006, .006, .006), .94 * w); m.r = su.mix(m.r, .8, w); m.m = m.m * (1 - .7 * w)
    return f

def lift_first(share=.3):
    """A bolt is lifted (spins) before it slides: teaches firstperson.moved() that way. The game does the same."""
    import firstperson as fp
    old = fp.moved
    def moved(q, part=1.0):
        if 'spins' not in q or 'slides' not in q: return old(q, part)
        s = q['spins']; a, b = min(part / share, 1.0), max((part - share) / (1 - share), 0.0); M = old(q, b); R = fp._turn(s['about'], s['degrees'] * a); c = np.array(s['at'], float); T = np.eye(4); T[:3, :3] = R; T[:3, 3] = c - R @ c; return M @ T
    fp.moved = moved

def main(path, gun, paint):
    """belt.main() with what the long guns say beyond it: gun.MORE goes to the top of gun.json; the sources are laid beside the finished file."""
    import files as fi
    fi.NAMES = tuple(fi.NAMES) + ('Shell',); lift_first(); here = os.path.dirname(os.path.abspath(path)); here = os.path.dirname(here) if os.path.basename(here) == 'final' else here; final = os.path.join(here, 'final'); belt.main(os.path.join(here, 'build.py'), gun, paint); what = sys.argv[1] if len(sys.argv) > 1 else 'all'
    if what in ('all', 'paint'):
        f = os.path.join(final, 'gun.json'); a = json.load(open(f)); a.update(gun.MORE); a['lights'] = []; json.dump(a, open(f, 'w'), indent=1); [shutil.copy(os.path.join(here, q), final) for q in ('gun.py', 'paint.py', 'build.py') if os.path.exists(os.path.join(here, q))]
