"""shot.py: what the 12 gauge guns share: the barrel with its bore, the magazine tube, a shell, the plate that lifts it, a sleeve or a clamp round two tubes, and their paint.
Props for a video game: the outside only, and what a port lets one see.  Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); KIT = os.path.join(HERE, '..', 'kit')
for q in (HERE, KIT):
    if q not in sys.path: sys.path.insert(0, q)
import numpy as np, shape as sh
from belt import UP, DOWN, BACK, FRONT, RIGHT, LEFT, side, above, below, tool, cut, loft, slab
A = lambda *q: np.asarray(q, float)

# ── tubes ────────────────────────────────────────────────────────────────────
def barrel(o, rows, z, rb, chamber, seg=28, pid='barrel', islands=((0, None, .8),), end='crown'):
    """A barrel off the lathe: rows [(y, radius)] from its breech to its mouth; one skin in several islands, so that no seam shows; a chamber behind, a bore in front, both with depth."""
    a = np.arange(seg) * 2 * np.pi / seg - np.pi / 2; ring = lambda y, r: [(r * math.cos(t), y, z + r * math.sin(t)) for t in a]; n = len(rows) - 1
    I = sh.grid(o, [ring(*q) for q in rows], pid, parts=[(0, seg, d, i, n if j is None else j) for i, j, d in islands]); y0, r0 = rows[0]; y1, r1 = rows[-1]; ax = (A(1, 0, 0), A(0, 0, 1))
    for y, r, look, dy, deep, R, face, dens in ((y0, r0, BACK, 1, .22, chamber, 'breech', .6), (y1, r1, FRONT, -1, .30, rb, end, .9)):
        M = ([ring(y, R + .0035), ring(y + dy * .0035, R)] if dy < 0 else [ring(y, R)]) + [ring(y + dy * deep, R * .985)]; J = o.add(np.array(M).reshape(-1, 3)).reshape(len(M), seg)
        sh.grid(o, [ring(y, r), M[0]], face, idx=np.stack([I[0 if dy > 0 else -1], J[0]]), out=A(*look), plane=ax, dens=dens); sh.grid(o, M, 'bore', idx=J, inward=True, dens=.45); sh.cap(o, J[-1], 'bore', look, .2)
    return I
def two_rings(rb, zb, rt, zt, waist, n=9, m=9):
    """The outline of a clamp that holds a barrel and the tube under it, seen from the front: (x, z), a circle over a circle, joined by a waist."""
    b = math.asin(min(waist / rb, .99)); t = math.asin(min(waist / rt, .99)); U = np.linspace(-np.pi / 2 + b, 1.5 * np.pi - b, n); D = np.linspace(np.pi / 2 + t, 2.5 * np.pi - t, m)
    return np.r_[np.stack([rb * np.cos(U), zb + rb * np.sin(U)], 1), np.stack([rt * np.cos(D), zt + rt * np.sin(D)], 1)]

# ── what is loaded ───────────────────────────────────────────────────────────
def shell(o, y, z, long=.413, r=.0560, hull='hull', seg=14, dens=1.3, x=0.0, crimp=True, head=.088):
    """One 12 gauge shell, nose forward; y: its rim."""
    c = (x, 0, z); k = r / .0592; sh.turned(o, [(y, .0565 * k), (y + .0025, .0632 * k), (y + .0095, .0632 * k), (y + .0120, .0602 * k), (y + head, .0602 * k), (y + head + .0015, .0594 * k)], 'brass', c, FRONT, seg, caps=(False, False), dens=dens)
    f = sh.look_frame((x, y, z), BACK); sh.plate(o, sh.circle(.0565 * k, seg), f, [(0, 0), (.001, -.0002)], 'brass', dens * 1.1); sh.plate(o, sh.circle(.0150 * k, 10), f, [(0, -.001), (.0005, .0010)], 'primer', dens * 1.1)
    e = y + long; sh.turned(o, [(y + head + .0005, .0588 * k), (e - .020, .0588 * k), (e - .007, .0565 * k), (e, .0500 * k)] + ([(e - .005, .0400 * k), (e - .0125, .0070 * k)] if crimp else []), hull, c, FRONT, seg, caps=(False, True), dens=dens)
def lifter(o, y0, y1, w, z, th=.011, fork=True):
    """What lifts the next shell out of the tube: a plate in the loading port, a little deeper than the receiver's bottom, with a fork at its front."""
    L = [(-w, y0), (w, y0), (w, y1 - .024), (w * .72, y1), (w * .37, y1), (w * .32, y1 - .118), (-w * .32, y1 - .118), (-w * .37, y1), (-w * .72, y1), (-w, y1 - .024)]
    sh.prism(o, sh.rounded(L, (0, 0, .010, .008, 0, .014, .014, 0, .008, .010), 2), sh.through('z'), sh.soft_edge(z, z + th, .003, seg=1), 'lifter', [], 1.0, side_dens=.6)
def bars_round(o, f, spots, half, up, pid, dens=.9, n=5):
    """Low bars along a curved flank: f(a, t, h) with t from 0 to 1 round the flank; spots: where along it. n steps round, all of them in one place of the picture."""
    T = sh.Twins(); ts = np.linspace(0, 1, n)
    for a in spots:
        with T:
            G = [[f(a - half, t, -.001) for t in ts], [f(a - half * .55, t, up * (0 if t in (0, 1) else 1)) for t in ts], [f(a + half * .55, t, up * (0 if t in (0, 1) else 1)) for t in ts], [f(a + half, t, -.001) for t in ts]]; sh.grid(o, G, pid, closed=False, out=A(*f(a, .5, 1)) - A(*f(a, .5, 0)), dens=dens)
def main(path, gun, paint):
    """far.main(), and what gun.EXTRA says of single pieces (where a hand takes the bolt)."""
    import far, json; far.main(path, gun, paint); here = os.path.dirname(os.path.abspath(path)); here = os.path.dirname(here) if os.path.basename(here) == 'final' else here
    if (sys.argv[1] if len(sys.argv) > 1 else 'all') in ('all', 'paint') and hasattr(gun, 'EXTRA'):
        f = os.path.join(here, 'final', 'gun.json'); a = json.load(open(f)); [a['pieces'][k].update(v) for k, v in gun.EXTRA.items()]; json.dump(a, open(f, 'w'), indent=1)
