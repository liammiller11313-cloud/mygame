"""belt.py: what the guns with a belt share: rounds and links, the way of the belt, the feed tray, the inside of a feed cover, rails, the place of the box, their paint, and how they are built and drawn.
Props for a video game: the outside only, and what an open cover lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand."""
import sys, os, math, json
HERE = os.path.dirname(os.path.abspath(__file__)); KIT = os.path.join(HERE, '..', 'kit'); REF = os.path.join(HERE, '..', 'guns', 'ref')
if KIT not in sys.path: sys.path.insert(0, KIT)
import numpy as np, shape as sh, surface as su, marks as mk
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
side = lambda s, x=0.0: (lambda a, b, h: np.array([s * (x + h), a, b]))  # a flank: along the gun, up, out
below = lambda z: (lambda a, b, h: np.array([a, b, z - h]))              # under a roof: across, along, down
above = lambda z: (lambda a, b, h: np.array([a, b, z + h]))
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def cut(o, since, *build):
    """One cutter after the other: where two overlap in one tool the metal stays."""
    for q in build: sh.carve(o, tool(q), since)
def loft(o, rows, section, pid, dens=1.0, ends=(True, True), split=2, end_pid=None, axis=1):
    """Rings along the gun (axis=1) or up it (axis=2): rows [(y, ...)], section(*row) -> outline in the other two."""
    G = [[(a, r[0], b) if axis == 1 else (a, b, r[0]) for a, b in section(*r)] for r in rows]; K = len(G[0]); q = np.linspace(0, K, split + 1).round().astype(int); I = sh.grid(o, G, pid, parts=[(a, b, dens) for a, b in zip(q, q[1:])]); d = np.eye(3)[axis] * np.sign(rows[-1][0] - rows[0][0])
    if ends[0]: sh.cap(o, I[0], end_pid or pid, -d, dens)
    if ends[1]: sh.cap(o, I[-1], end_pid or pid, d, dens)
    return I
def slab(o, y0, y1, z0, z1, w, pid, r=.01, bev=.006, dens=1.0, seg=1, x=0.0, **kw):
    """A block across the gun, w half as wide, round `x`."""
    return sh.prism(o, sh.rounded([(y0, z0), (y1, z0), (y1, z1), (y0, z1)], r, 2), sh.through('x', x), sh.soft_edge(-w, w, bev, seg=seg), pid, dens=dens, **kw)
def rail(o, place, long, w=.124, h=.044, pitch=.0625, slot=.030, deep=.022, foot=.045, pid='rail', dens=1.0):
    """A rail with every tooth, ten triangles each. place(along, across, up)."""
    n = int((long + slot) / pitch); a0 = (long - (n * pitch - slot)) / 2; hw = w / 2; f = h - deep; out = np.array(place(0, 0, 1)) - np.array(place(0, 0, 0)); d = np.array(place(1, 0, 0)) - np.array(place(0, 0, 0)); pt = lambda a, sec: [place(a, b, z) for b, z in sec]
    low = [(-foot, -.003), (-foot, f - .012), (-hw, f - .002), (hw, f - .002), (foot, f - .012), (foot, -.003)]; I = sh.grid(o, [pt(0, low), pt(long, low)], pid, closed=False, out=out, dens=dens); sh.cap(o, I[0], pid, -d, dens); sh.cap(o, I[-1], pid, d, dens)
    sec = [(-hw, f - .003), (-hw + deep * .55, h), (hw - deep * .55, h), (hw, f - .003)]; T = [sh.Twins() for _ in range(3)]
    for i in range(n):
        a = a0 + i * pitch
        with T[i * 7 % 3]: J = sh.grid(o, [pt(a, sec), pt(a + pitch - slot, sec)], pid, closed=False, out=out, dens=dens); sh.cap(o, J[0], pid, -d, dens * .7); sh.cap(o, J[-1], pid, d, dens * .7)
def studs(o, spots, r=.0135, h=.0055, pid='rivet', seg=6, dens=1.1):
    """Rivets and the ends of pins: (point, which way they look). All of one size share their place in the picture."""
    T = sh.Twins()
    for c, n in spots:
        with T: sh.turned(o, [(-.002, r), (h, r * .72)], pid, c, n, seg, caps=(False, True), dens=dens)

# ── the belt ─────────────────────────────────────────────────────────────────
def one_round(o, base, L, r, tip='tip', seg=7, dens=1.5, along=(1, 0), link=(.24, .27), pitch=.078):
    """One round, nose forward, and the link round its case. along: which way the belt runs here (x, z): the link's two wings reach half a pitch that way and lie in those of its neighbours, so that the belt hangs together."""
    sh.turned(o, [(0, r * .97), (L * .665, r * .93), (L * .735, r * .67)], 'case', base, FRONT, seg, caps=(True, False), dens=dens); sh.turned(o, [(L * .725, r * .69), (L * .90, r * .47), (L, r * .06)], ['tip', tip], base, FRONT, seg, caps=(False, False), dens=dens)
    t = np.array(along, float); t /= np.linalg.norm(t); n = np.array([-t[1], t[0]]); b = np.asarray(base, float); w = pitch / 2 / r + .05
    ring = lambda y, u, e, c, h: [(b[0] + (t[0] * p + n[0] * q) * r, b[1] + y, b[2] + (t[1] * p + n[1] * q) * r) for p, q in ((u, e), (c, h), (-c, h), (-u, e), (-u, -e), (-c, -h), (c, -h), (u, -e))]
    sh.grid(o, [ring(L * link[0] - .001, .84, .2, .5, .74), ring(L * link[0], w, .30, .62, 1.07), ring(L * (link[0] + link[1]), w, .006, .46, .82)], 'link', dens=dens)
def belt(o, way, pitch, L, r, y, first=0, every=5, seg=7, start=.0, most=30, deep=0):
    """Rounds along a line in the plane across the gun: way [(x, z)], from the box up into the tray. y: where their bases lie. Every fifth one has a red tip. deep: how many at its lower end lie in the dark of the box and are made simpler."""
    W = sh.spline(way, 200); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(W, axis=0), axis=1))]; n = min(most, int((d[-1] - start) / pitch) + 1); T, R, D = sh.Twins(), sh.Twins(), sh.Twins()
    for i in range(n):
        s = d[-1] - i * pitch; p = [np.interp(s, d, W[:, k]) for k in (0, 1)]; q = [np.interp(min(s + .01, d[-1]), d, W[:, k]) - np.interp(max(s - .01, 0), d, W[:, k]) for k in (0, 1)]; red = (i - first) % every == 0
        if i >= n - deep: red = False
        with (D if i >= n - deep else R if red else T): one_round(o, (p[0], y, p[1]), L, r, 'tracer' if red else 'tip', seg - 2 if i >= n - deep else seg, along=q, pitch=pitch)
    c = np.array(round_places(way, pitch))
    for q in ('case', 'tip', 'tracer'): sh.shading(q, lambda x, y_, z: np.min(np.hypot(np.asarray(x)[:, None] - c[None, :, 0], np.asarray(z)[:, None] - c[None, :, 1]), 1))          # round, whatever the number of its sides
    return n

# ── under the cover ──────────────────────────────────────────────────────────
def tray(o, y0, y1, z, w, lip=.055, slot=(.045, .30), mouth=.09, th=.018, dens=1.2, guides=(.10, .52), n=3):
    """The feed tray: a pressed plate, its left end bent down where the belt climbs over it, the slot the bolt pushes the rounds through, two raised guides that keep them straight. guides: where they lie, in parts of y0..y1."""
    xs = [(-w - lip, z - lip * .95), (-w - lip * .72, z - lip * .36), (-w - lip * .30, z - lip * .05), (-w + .010, z)]
    L = [(x, q) for x, q in xs] + [(w - .008, z), (w - .008, z - th)] + [(x + th * k, q - th) for (x, q), k in zip(xs[::-1], (0, .3, .75, .95))]; m = o.mark()
    sh.prism(o, np.array(L), sh.through('y'), [(0, y0), (0, y1)], 'tray', dens=dens, longest=.3)
    s, long = slot; cut(o, m, lambda t: sh.prism(t, sh.rounded([(-s, y0 - .05), (s, y0 - .05), (s, y0 + long - .03), (s * .45, y0 + long + .03), (-s * .45, y0 + long + .03), (-s, y0 + long - .03)], (0, 0, .015, .012, .012, .015), 2), sh.through('z'), [(0, z - .1), (0, z + .1)], 'trayedge', dens=.6))
    for g in guides:
        c = y0 + (y1 - y0) * g
        for a, b in ((-w - lip * .3, -s - .018), (s + .016, w - .025)): sh.stamp(o, sh.stadium((a + .012, c), (b - .010, c), .0085, 3), above(z), 'tray', .0075, .005, dens)
def coils(o, a, b, r, pid='spring', seg=8, dens=1.0):
    """A spring as a round bar: its turns are painted (coil_paint), they are too fine to be shapes."""
    a, b = np.asarray(a, float), np.asarray(b, float); sh.turned(o, [(0, r), (np.linalg.norm(b - a), r)], pid, a, b - a, seg, caps=(False, False), dens=dens)
def round_places(way, pitch):
    W = sh.spline(way, 200); d = np.r_[0, np.cumsum(np.linalg.norm(np.diff(W, axis=0), axis=1))]; n = int(d[-1] / pitch) + 1; return [(float(np.interp(d[-1] - i * pitch, d, W[:, 0])), float(np.interp(d[-1] - i * pitch, d, W[:, 1]))) for i in range(n)]

def feed_works(c, z0, lever, pivot, slide, leaves, wide=.118, seg=14, deep=1.0):
    """The inside of a feed cover, under its roof z0: the bent lever the bolt drives with its long groove, its pivot, the slide with two rows of pawls and the springs behind them, the leaves that hold the rounds down."""
    dn = below(z0); a, b = lever; q = lambda t: a + (b - a) * t; k = wide / .118
    T = sh.rounded([(-.040 * k, a), (.030 * k, a), (.046 * k, q(.303)), (.038 * k, q(.578)), (.012 * k, q(.817)), (-.022 * k, b), (-.062 * k, b), (-.040 * k, q(.817)), (-.022 * k, q(.578)), (-.022 * k, q(.303))], (.02, .02, 0, 0, 0, .018, .018, 0, 0, 0), 3)
    sh.prism(c, T, dn, sh.soft_edge(-.002, .062, .006, 0, 1), 'lever', [sh.Hole(sh.rounded([(-.016 * k, q(.037)), (.012 * k, q(.037)), (.024 * k, q(.303)), (.018 * k, q(.569)), (-.002 * k, q(.569)), (-.002 * k, q(.303))], .006, 2), .0, .040, 'leverin', 'leverin', .8)], 1.2, caps=(False, True)); sh.turned(c, [(.058, .030), (.074, .030), (.079, .024)], 'pinhead', (.002, pivot, z0), DOWN, seg, caps=(False, True), dens=1.3)
    y0, y1 = slide; sh.box(c, (-wide, y0, z0 - .038), (wide, y1, z0 + .002), 'slide', .005, 'z', seg=1, r=0, dens=1.2); L = (y1 - y0) * .32
    for x in (-.78 * wide, -.24 * wide):                            # they catch behind the rounds and pull them inward
        for y in (y0 + .012, y0 + (y1 - y0) * .60): sh.prism(c, np.array([(x - .024, .030), (x + .026, .030), (x + .026, .070 * deep), (x + .006, .084 * deep), (x - .024, .046)]), lambda p, r, h, y=y: np.array([p, y + h, z0 - r]), [(0, 0), (0, L)], 'pawl', dens=1.1)
    x = .51 * wide; sh.prism(c, np.array([(x, .020), (x + .052, .020), (x + .052, .046), (x + .028, .082 * deep), (x, .060 * deep)]), lambda p, r, h: np.array([p, y0 + .030 + h, z0 - r]), [(0, 0), (0, (y1 - y0) * .65)], 'pawl', dens=1.1)
    for s in (-1, 1): coils(c, (s * .64 * wide, y0 - .16, z0 - .022), (s * .64 * wide, y0 + .002, z0 - .022), .0175)
    u, v = leaves
    for x in (-.72 * wide, .51 * wide): sh.sweep(c, [(u, z0 - .004), (u + (v - u) * .4, z0 - .046), (v, z0 - .064)], .0170, .0042, .001, 'holdown', cx=x, dens=1.1)

# ── paint ────────────────────────────────────────────────────────────────────
nz, S, mix, V, L = su.nz, su.S, su.mix, su.V, su.look; f32 = np.float32; A = lambda q: np.asarray(q, f32)
BARE = A((.300, .296, .288))
def rgb(r, g, b):
    """A color as one reads it off a picture (sRGB, 0 to 255), made linear."""
    return tuple(round(c / 3294.6 if c <= 10 else ((c / 255 + .055) / 1.055) ** 2.4, 4) for c in (r, g, b))
def steel(g, k, seed=1, c=(.060, .065, .076), rough=.38, wear=1.0, edge=None, dirt=.7, scratches=22, along=FRONT, matte=.3, plum=.30, rusty=.12, to=(.150, .152, .157), hand=.5):
    """Blackened steel, each part in its own dark: clouds of blue and plum, rubbed gray where it is handled, bright at its edges. matte: how much grain it has."""
    p, n = g.P[k], g.N[k]; a, x, h = su.frame_of(p, along); line = nz(V(a * 3, x * 90, h * 90), 1, 2, seed + 9); cl, f = nz(p, 5, 4, seed), nz(p, 34, 3, seed + 2); c = A(c); m = su.Mat(len(p), m=1.0)
    m.c = mix(c * .74, c * 1.26, .5 + .62 * cl); m.c = mix(m.c, c.mean() * A((1.28, .98, .92)), plum * S(nz(p, (6, 2.6, 6), 3, seed + 1), .1, 1.1)); m.c = m.c * (1 + .06 * line * (1 - matte) + .06 * f)[:, None]; m.r = (rough + .022 * cl + .035 * line * (1 - matte) + .03 * f).astype(f32); m.h += (.00006 * line * (1 - matte)).astype(f32)
    if matte: f1, _, id_ = su.cells(p, 210, seed + 3); m.c *= (1 + matte * .20 * (id_ - .5))[:, None]; m.h += (.00012 * matte * (id_ - .5)).astype(f32); m.r += .10 * matte
    su.rub(m, g, k, np.maximum(su.hand(g, k), .70 * S(nz(p, (8, 3, 8), 3, seed + 6), .30, 1.1)), to, max(rough - .07, .24), hand * wear); su.line_wear(m, g, k, seed + 7, scratches, su.SILVER * .9, .36, (.02, .11), along); su.worn_edges(m, g, k, p, 'blued', wear if edge is None else edge); su.rust(m, p, rusty, seed + 4); su.grime(m, g, k, p, dirt); return m
def dark(seed, c, rough=.40, wear=1.0, then=(), metal=1.0, **kw):
    """steel() with things laid over it. metal: under 1 for a coat (phosphate, paint) that shows its own color and not the room's."""
    then = [then] if callable(then) else list(then)
    def f(g, k): m = steel(g, k, seed, c, rough, wear, **kw); m.m = m.m * metal; [q(m, g, k) for q in then]; return m
    f.colour = tuple(c); return f
def edgy(lo=.14, hi=.46, to=(.40, .395, .385), rough=.30, much=1.0, seed=61):
    """Edges that hands, slings and trucks have rubbed bright, so that a dark part shows its shape on a small screen."""
    def f(m, g, k): p = g.P[k]; v = nz(p, 17, 4, seed); e = S(g.edge[k] * (1 + .55 * v), lo, hi) * S(g.ao2[k], .38, .72) * (.55 + .45 * S(nz(p, 5, 3, seed + 1), -.5, .4)) * much; m.c = mix(m.c, to, e); m.r = mix(m.r, rough, .8 * e); m.m = mix(m.m, 1, e * (1.0 if min(to) > .2 else 0))
    return f
def sooty(axis, a, b, much=.8, seed=5):
    def f(m, g, k): p = g.P[k]; su.soot(m, p, S(p[:, axis], a, b) * much * (.6 + .5 * nz(p, 13, 4, seed)))
    return f
def scuffed(seed, to=(.115, .110, .112), much=.7, dull=.62):
    """Plastic that has been leaned on walls and dragged over sills: fine long scuffs in bundles, dull rubbed fields."""
    def f(m, g, k):
        p = g.P[k]; a = S(nz(p, (5, 2.6, 5), 4, seed), .02, .75); s = S(nz(V(p[:, 0] * 55, p[:, 1] * 5, p[:, 2] * 55), 1, 3, seed + 1), .42, .80) * S(nz(p, 4, 3, seed + 2), -.25, .45); s2 = S(nz(V(p[:, 0] * 70, (p[:, 1] + .8 * p[:, 2]) * 60, (p[:, 2] - .8 * p[:, 1]) * 3), 1, 2, seed + 3), .60, .90) * S(nz(p, 5, 3, seed + 4), .10, .6) * .7
        m.c = mix(m.c, m.c * 1.45 + .006, .55 * a * much); m.c = mix(m.c, to, .30 * np.maximum(s, s2) * much); m.r = mix(m.r, dull, .7 * a); m.h -= (.0003 * np.maximum(s, s2)).astype(f32)
    return f
def dusty(much=.5, tint=(.115, .100, .078), seed=31):
    """Dust that has settled where no hand comes, on what looks up and in corners."""
    def f(m, g, k): p, n = g.P[k], g.N[k]; w = np.clip((.80 - g.ao2[k]) * 1.1 + .20 * np.clip(n[:, 2], 0, 1) + .26 * nz(p, 11, 4, seed) - .08, 0, 1) * much; m.c = mix(m.c, tint, .5 * w); m.r = mix(m.r, .82, .7 * w); m.m *= 1 - .5 * w
    return f
def rubbed(at, r, to=(.30, .30, .305), much=.6, rough=.34, seed=7):
    """Where something has struck or rubbed for years."""
    def f(m, g, k): p = g.P[k]; d = np.linalg.norm((p - A(at)) / A(r), axis=1); w = np.clip(1.25 - d + .55 * nz(p, 24, 4, seed), 0, 1); su.rub(m, g, k, w, to, rough, much, seed + 1)
    return f
def words(items, where, size=(1.0, .6), deep=.0022, filled=None, worn=.3):
    """Letters struck into a face, or painted (filled). items: (text, (u, v), height)."""
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2)
    for t, at, h in items: mk.text(cv, t, at, h, middle=True, w=h * .115, unsteady=.35)
    return mk.cut(cv, where, deep, .10, filled, worn)
def stencil(items, where, size, colour=(.44, .40, .27), worn=.45):
    cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2)
    for t, at, h in items: mk.text(cv, t, at, h, middle=True, w=h * .15, unsteady=.2)
    return mk.painted(cv, where, colour, worn)
def grooves(axis, at, half=.0030, deep=.0025, dark=.7, where=None):
    """Cut grooves at places along an axis."""
    def f(m, g, k):
        p = g.P[k]; d = np.min([np.abs(p[:, axis] - q) for q in at], 0); w = 1 - S(d, half * .6, half * 1.4); w = w * where(p, g.N[k]) if where else w; m.h -= deep * w; m.c = m.c * (1 - dark * w)[:, None]; m.r = mix(m.r, .7, .5 * w)
    return f
def seams(pairs, half=.0032, deep=.0035, face=0, dark=.62):
    """Where a thing is put together or stiffened: a thin groove along a line on a flank (face 0: pairs in (y, z)), on a top (face 2: (x, y)) or an end (face 1: (x, z))."""
    ax = [i for i in range(3) if i != face]
    def f(m, g, k):
        p = g.P[k][:, ax]; w = np.zeros(len(p), f32)
        for a, b in pairs: a, b = A(a), A(b); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1); w = np.maximum(w, 1 - S(np.linalg.norm(p - a - t[:, None] * d, axis=1), half * .6, half * 1.5))
        w = w * (np.abs(g.N[k][:, face]) > .55); m.h -= deep * w; m.c = m.c * (1 - dark * w)[:, None]
    return f
def welds(spots, r=.0115, face=0):
    """Spot welds: shallow round prints with a burnt ring. spots: (y, z) on the flanks."""
    def f(m, g, k):
        p, n = g.P[k], np.abs(g.N[k][:, face]) > .8
        for y, z in spots: d = np.hypot(p[:, 1] - y, p[:, 2] - z); i = n & (d < r * 1.8); q = np.where(i, 1 - S(d, r * .55, r), 0); ring = np.where(i, np.clip(1 - np.abs(d - r) / (r * .45), 0, 1), 0); m.h -= (.0016 * q).astype(f32); m.c = m.c * (1 - .38 * ring)[:, None]; m.c = mix(m.c, (.125, .122, .118), .28 * q)
    return f
def heads(items, sunk=False):
    """Screws, rivets and pins too small to be shapes: (point, which way it looks, radius, the slot's turn or None). A groove round it, a low dome, a slot."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]
        for c, l, r, turn in items:
            l = A(l); l = l / np.linalg.norm(l); d = p - A(c); h = d @ l; q = d - h[:, None] * l; e = np.linalg.norm(q, axis=1); on = (n @ l > .6) & (np.abs(h) < .02) & (e < r * 1.7)
            if not on.any(): continue
            e = np.where(on, e, 9.); w = 1 - S(e, r * .86, r * .98); ring = np.clip(1 - np.abs(e - r * 1.04) / (r * .16 + .0016), 0, 1); m.h += (.0030 * w * (1 - .35 * np.clip(e / r, 0, 1) ** 2) - .0030 * ring).astype(f32); m.c = mix(m.c, m.c * 1.5 + .018, .7 * w); m.c = m.c * (1 - .72 * ring)[:, None]; m.r = mix(m.r, .36, .6 * w); m.m = mix(m.m, 1, w)
            if turn is not None:
                a = np.array([0, 1., 0], f32) if abs(l[1]) < .9 else np.array([1., 0, 0], f32); u = a - l * (a @ l); u /= np.linalg.norm(u); v = np.cross(l, u); t = math.radians(turn); x, y = q @ u * math.cos(t) + q @ v * math.sin(t), q @ v * math.cos(t) - q @ u * math.sin(t); s = np.where(on, (1 - S(np.abs(y), r * .13, r * .24)) * (1 - S(np.abs(x), r * .72, r * .82)), 0); m.h -= (.0040 * s).astype(f32); m.c = mix(m.c, (.008, .008, .008), .93 * s); m.r = mix(m.r, .8, s); m.m *= 1 - .6 * s
    return f
def coil_paint(axis, pitch, base):
    """The turns of a spring on a round bar."""
    def f(g, k):
        m = base(g, k); p, n = g.P[k], g.N[k]; a, b = [i for i in range(3) if i != axis]; t = p[:, axis] / pitch + np.arctan2(n[:, b], n[:, a]) / (2 * np.pi); w = np.cos(2 * np.pi * t) * .5 + .5; m.c = m.c * (.10 + 1.15 * w ** 1.3)[:, None]; m.h += (.0040 * np.sqrt(w)).astype(f32); m.r = mix(.75, m.r, w); return m
    f.colour = (.13, .13, .135); return f
def run_marks(axis, a, b, face, much=.5, seed=17, tone=(.33, .325, .315), fine=150):
    """What something that runs to and fro has polished: long bright lines on a face that looks along `face`."""
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; ax = [i for i in range(3) if i != axis]; q = V(p[:, axis] * 2.2, p[:, ax[0]] * fine, p[:, ax[1]] * fine); w = S(n @ A(face), .6, .9) * S(p[:, axis], a, a + .05) * (1 - S(p[:, axis], b - .05, b)) * S(nz(q, 1, 3, seed), -.35, .75) * much; m.c = mix(m.c, tone, w); m.r = mix(m.r, .28, .7 * w)
    return f
def calm(look, much=.2):
    """A thin sheet or a small tooth is all edge to the renderer and would be rubbed white all over: its edges count only so much."""
    def f(g, k): e, h = g.edge[k].copy(), g.halo[k].copy(); g.edge[k], g.halo[k] = e * much, h * much; m = look(g, k); g.edge[k], g.halo[k] = e, h; return m
    f.kind = getattr(look, 'kind', None); f.colour = getattr(look, 'colour', None); return f
def case_paint(seed=3, L=.34, y=.77):
    """Brass: the rim's groove, the primer in its base, dull in the middle, a ring where the neck was heated."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; e = g.edge[k].copy(), g.halo[k].copy(); g.edge[k] = e[0] * .3; g.halo[k] = e[1] * .3; m = su.brass(g, k, seed, .85, .45, .8); g.edge[k], g.halo[k] = e; m.c = mix(m.c, (.56, .275, .045), .60); m.r = np.clip(m.r, .24, .5); q = (p[:, 1] - y) / L
        gr = np.clip(1 - np.abs(q - .058) / .020, 0, 1); m.c = m.c * (1 - .68 * gr)[:, None]; m.h -= (.003 * gr).astype(f32); hot = np.clip(1 - np.abs(q - .69) / .07, 0, 1); m.c = mix(m.c, (.30, .155, .085), .40 * hot); return m
    return f
def base_rings(centres, r):
    """The bottom of every case: primer, its ring, a stamped line. centres: (x, z) of the rounds."""
    c = A(centres)
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; back = n[:, 1] < -.7
        if not back.any(): return
        d = np.min(np.hypot(p[:, None, 0] - c[None, :, 0], p[:, None, 2] - c[None, :, 1]), 1) / r; ring = np.clip(1 - np.abs(d - .42) / .10, 0, 1) * back; m.c = m.c * (1 - .72 * ring)[:, None]; m.h -= (.002 * ring).astype(f32); pr = (d < .36) & back; m.c[pr] = m.c[pr] * A((.95, .78, .62)); rim = np.clip((d - .80) / .12, 0, 1) * back; m.c = mix(m.c, (.78, .56, .25), .5 * rim)
    return f
def cloth(g, k, seed=70, colour=(.052, .062, .030), thread=.0085, wear=1.0, light=1.0, folds=1.0, patches=0.0):
    """Heavy woven nylon: threads one feels, soft folds, gray where it has rubbed, dust in it."""
    p, n = g.P[k], g.N[k]; c = A(colour) * light; q = p + .0025 * np.stack([nz(p, 9, 2, seed + i) for i in range(3)], 1); up = np.abs(n[:, 2]) > .7; u = np.where(np.abs(n[:, 0]) > np.abs(n[:, 1]), q[:, 1], q[:, 0]); v = np.where(up, q[:, 1], q[:, 2]); u = np.where(up, q[:, 0], u); a, b = u / thread, v / thread; ia, ib = np.floor(a), np.floor(b); over = (ia + ib) % 2 == 0; hh = np.where(over, np.cos(np.pi * (a - ia - .5)), np.cos(np.pi * (b - ib - .5)))
    m = su.Mat(len(p), r=.88); fold = nz(V(p[:, 0] * 5, p[:, 1] * 5, p[:, 2] * 2.2), 1, 3, seed + 9, gain=.42); crease = 1 - np.abs(nz(V(p[:, 0] * 7, p[:, 1] * 7, p[:, 2] * 3.4), 1, 2, seed + 21, gain=.35)) * 1.7; crease = S(crease, .15, 1.0) * S(nz(p, 2.6, 2, seed + 22), -.25, .55); m.h += (.0010 * hh + .0055 * folds * fold - .0050 * folds * crease).astype(f32); m.c = mix(c * .70, c * 1.24, np.clip(.5 + .30 * hh + .36 * nz(p, 6, 4, seed + 4), 0, 1)); e = S(g.edge[k] + .5 * g.halo[k] + .22 * nz(p, 16, 4, seed + 5), .10, .70) * wear; m.c = mix(m.c, c * 2.1 + .030, .55 * e * (.7 + .3 * hh)); d = np.clip((.86 - g.ao2[k]) * 1.1 + (.8 - g.ao[k]) * .5 + .20 * nz(p, 7, 4, seed + 6), 0, 1); m.c = mix(m.c, (.018, .016, .011), .50 * d); m.c = mix(m.c, (.115, .100, .070), .26 * S(nz(p, 4, 4, seed + 8), .0, 1.0) * wear); m.c = m.c * (1 - .10 * folds * crease)[:, None]; m.c = mix(m.c, m.c * .52, patches * S(nz(p, 3.1, 3, seed + 31), .05, .45)); return m
def stitches(lines, face, pitch=.018, colour=(.105, .115, .062), half=.0024, depth=.06):
    """Rows of thread along lines on a face: lines ((a, b), (a, b)) in the two axes left over; face: which way it looks."""
    n0 = A(face); i0 = int(np.argmax(np.abs(n0))); ax = [i for i in range(3) if i != i0]
    def f(m, g, k):
        p, w0 = g.P[k][:, ax], g.N[k] @ n0 > .6; w = np.zeros(len(p), f32); gr = w.copy()
        for a, b in lines: a, b = A(a), A(b); d = b - a; l = float(np.linalg.norm(d)); t = ((p - a) @ d) / l; e = np.abs((p - a) @ (A((-d[1], d[0])) / l)); on = (t > 0) & (t < l) & w0; w = np.maximum(w, on * (1 - S(e, half * .7, half * 1.4)) * (np.abs(su.frac(t / pitch) - .5) < .33)); gr = np.maximum(gr, on * (1 - S(e, half * 1.6, half * 3.6)))
        m.h -= (.0022 * gr).astype(f32); m.c = m.c * (1 - .35 * gr)[:, None]; m.h += (.0018 * w).astype(f32); m.c = mix(m.c, colour, .85 * w)
    return f
def common(s=0, L=.34, y=.77, r=.028, centres=((0, 0),)):
    """The looks of everything the belt guns share."""
    case = case_paint(s + 3, L, y); ends = base_rings(centres, r)
    def case_(g, k): m = case(g, k); ends(m, g, k); return m
    case_.colour = (.64, .415, .15)
    def tracer(g, k): m = su.sheet(g, k, s + 5, (.42, .022, .012), .35, .3, .4, 4); m.r = np.full(len(k), .42, f32); return m
    tracer.colour = (.42, .02, .012)
    return dict(case=case_, tip=su.look('copper', seed=s + 4, polish=.85, dirt=.4), tracer=tracer, link=calm(dark(s + 6, (.058, .060, .066), .36, 1.0, scratches=0, matte=.2, dirt=.3, then=[grooves(1, (y + L * .335, y + L * .415), .0042, .0045, .85), edgy(.2, .6, much=.8, seed=s + 62)]), .6), tray=dark(s + 7, (.085, .086, .090), .38, 1.1, then=[run_marks(0, -.30, .20, UP, .30, s + 8, fine=520), edgy(.2, .6, seed=s + 61)], along=RIGHT, scratches=40, matte=.1, plum=.2, dirt=.55), trayedge=dark(s + 9, (.18, .18, .18), .36, 1.0), rivet=dark(s + 11, (.075, .077, .082), .36, 1.1, scratches=0), spring=coil_paint(1, .0145, dark(s + 12, (.19, .19, .195), .30, .5, scratches=0, matte=0, dirt=.3)),
        void=su.look('dark'), inside=dark(s + 13, (.055, .055, .056), .52, .7, matte=.5, dirt=.6))

# ── from the shape to the files, and the pictures to judge them by ───────────
MOST = 9000
def whole(pieces, moves):
    """4 x 4 of every piece: its own way, and that of the piece it goes along with ("on")."""
    import firstperson as fp
    def one(n):
        q = pieces[n]; M = fp.moved({k: v for k, v in q.items() if k != 'on'}, moves.get(n, 0)) if (('slides' in q and 'far' in q) or 'turns' in q) else np.eye(4); return one(q['on']) @ M if q.get('on') in pieces else M
    return {n: one(n) for n in pieces}
def montage(files, out, wide=5):
    import subprocess, files as fi
    code = "import sys;from PIL import Image;f=sys.argv[3:];w=int(sys.argv[2]);i=[Image.open(q).convert('RGB') for q in f];a,b=i[0].size;s=Image.new('RGB',(a*w,b*((len(i)+w-1)//w)));[s.paste(q,(n%w*a,n//w*b)) for n,q in enumerate(i)];s.save(sys.argv[1])"
    subprocess.check_call([fi.PIL_PYTHON, '-I', '-c', code, out, str(wide), *files])
def main(path, gun, paint):
    """What a gun's build.py ends with.
    build.py clay right,hip,aim@phone moves=Cover:1 without=Mag   the shape in plain colours into work/, and its outline over the original's
    build.py all | paint | check                                  the files into final/
    build.py see hip,aim@phone,inside moves=...                   the finished file from any camera into work/
    build.py way Mag,Cover cams=wayside,waybelow [plain]          a moving piece on its whole way, one sheet for each
    build.py hits                                                 does a moving piece run through another one?
    build.py finals [names]                                       the pictures that are handed over, into pics/"""
    import subprocess, files as fi, firstperson as fp
    fi.NAMES = tuple(fi.NAMES) + ('Cover', 'Belt', 'Bipod')
    here = os.path.dirname(os.path.abspath(path)); final, work, pics = (os.path.join(here, q) for q in ('final', 'work', 'pics')); [os.makedirs(q, exist_ok=True) for q in (final, work, pics)]
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []; wh = lambda q: tuple(int(c) for c in q.split('x'))
    size, smp = wh(opt.get('size', '960x540')), int(opt.get('samples', 16)); moves = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else {}; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None; without = opt.get('without', '').split(','); tag = opt.get('tag', '')
    name, cams = gun.NAME, gun.CAMS; outline = lambda glb, out: subprocess.check_call([fi.PIL_PYTHON, '-I', '-B', os.path.join(REF, 'outline.py'), name, glb, out])
    def claymodel():
        import bpy, studio_bl as st; from mathutils import Matrix, Vector
        st.reset(2); gun.shape(final); G = sh.NOW; 'cull' in opt and sh.cull(); per = {n: sum(len(f) - 2 for f in o.f) for n, o in G.objs.items()}; print(sum(per.values()), 'triangles', per); 'parts' in opt and [print('  ', n, ' '.join(f'{k}:{v}' for k, v in sorted({sh.part_name(q): sum(len(f) - 2 for f, p in zip(o.f, o.pid) if p == q) for q in set(o.pid)}.items(), key=lambda t: -t[1]))) for n, o in G.objs.items()]; C = su.flat_colours(paint.LOOKS); mats = {}
        for o in G.objs.values(): o.met = o.uv
        objs = sh.to_blender(); about = {'name': name, 'class': gun.CLASS, 'points': gun.POINTS, 'pieces': {}, 'lights': []}
        for o in objs:
            q = G.objs[o.name]; me = o.data; pid = np.zeros(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); me.materials.clear(); used = np.unique(pid)
            for k in used:
                n = sh.part_name(k); fn = paint.LOOKS.get(n); c = getattr(paint, 'FLAT', {}).get(n) or C.get(n) or ((*fn.colour, 1, .4) if getattr(fn, 'colour', None) else (.4, .1, .4, 0, .4)); n not in paint.LOOKS and n not in su.ALWAYS and print('no look for', n)
                if k not in mats: m = mats[k] = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]
                me.materials.append(mats[k])
            me.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); p = Vector(q.at); me.transform(Matrix.Translation(-p)); o.location = p; about['pieces'][o.name] = {'from': list(q.at), **{k: list(w) if isinstance(w, (tuple, list)) else w for k, w in q.moves.items()}}
        [o.select_set(True) for o in objs]; f = os.path.join(work, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=True, export_yup=True, export_normals=True); json.dump(about, open(os.path.join(work, 'clay.json'), 'w')); outline(f, os.path.join(work, 'outline.png'))
    def draw(names, glb, about, plain, tag, size=size, smp=smp, moves=moves, out=None):
        """Studio and first person, from a file. A list of moves: every picture once for each."""
        import bpy, studio_bl as st; from mathutils import Matrix
        hands = [n for n in names if n.split('@')[0] in ('hip', 'aim')]; studio = [n for n in names if n not in hands]; ab = json.load(open(about)); many = moves if isinstance(moves, list) else [moves]; made = []
        put = lambda n, i: out(n) if out else os.path.join(work, tag + n.replace('@', '_') + (f'_{i}' if len(many) > 1 else '') + '.png')
        if studio:
            st.reset(2); bpy.ops.import_scene.gltf(filepath=glb); bpy.context.view_layer.update(); o = [q for q in bpy.context.scene.objects if q.type == 'MESH']; plain or su.material(o, final, name); f = sh.stage(o); st.lights(True, f.floor); r = bpy.context.scene.render; bpy.context.scene.cycles.adaptive_threshold = .03; B = Matrix(((f.k, 0, 0, f((0, 0, 0))[0]), (0, f.k, 0, f((0, 0, 0))[1]), (0, 0, f.k, f((0, 0, 0))[2]), (0, 0, 0, 1))); home = {q.name: q.matrix_world.copy() for q in o}
            for i, mv in enumerate(many):
                W = whole(ab['pieces'], mv)
                for q in o: q.hide_render = q.name in without; q.matrix_world = B @ Matrix(W[q.name].tolist()) @ B.inverted() @ home[q.name]
                for n in studio:
                    bpy.data.objects['ST_Floor'].hide_render = cams[n][0][2] < -.6; e, t, l = cams[n]; st.CAMS[n] = (f(e), f(t), l); r.use_border = r.use_crop_to_border = bool(crop)
                    if crop: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = crop
                    q, = st.shoot(os.path.join(work, 'x'), [n], size, smp); os.replace(q, put(n, i)); made.append(put(n, i)); print('drawn', put(n, i), flush=True)
        if hands:
            s = fp.Scene(final, name, glb=glb, about=ab, keep_materials=plain)
            for i, mv in enumerate(many):
                W = whole(ab['pieces'], mv); [setattr(o, 'hide_render', n in without) for n, o in s.gun.items()]
                for n in hands: h, _, z = n.partition('@'); s.draw(put(n, i), fp.SIZES.get(z) or (wh(z) if z else size), h == 'aim', None, W, smp, crop=crop, bigger=int(opt.get('bigger', 1)), hands='nohands' not in opt); made.append(put(n, i))
        return made
    clay = os.path.join(work, 'clay.glb'), os.path.join(work, 'clay.json'), True; done = os.path.join(final, name + '.glb'), os.path.join(final, 'gun.json'), False
    if what == 'clay':
        if 'old' not in opt: claymodel()
        if names: draw(names, *clay, 'c_' + tag)
    elif what == 'see': draw(names, *done, 'p_' + tag)
    elif what == 'way':
        for n in names:
            c = opt.get('cams', 'wayside,waybelow').split(','); fs = draw(c, *(clay if 'plain' in opt else done), f'way_{n}_', wh(opt.get('size', '480x360')), int(opt.get('samples', 6)), [{**moves, n: i / 4} for i in range(5)]); fs = [f for q in c for f in fs if f'way_{n}_{q}_' in f]; montage(fs, os.path.join(work, f'way_{n}.png'))
    elif what == 'hits':
        import studio_bl as st; from mathutils import Vector; from mathutils.bvhtree import BVHTree
        st.reset(2); gun.shape(final); G = sh.NOW; T = {}
        for n, o in G.objs.items(): t = [(q, sh.part_name(p)) for f, p in zip(o.f, o.pid) for q in sh.triangles(o.v, f)]; T[n] = (np.array(o.v), [q for q, _ in t], [p for _, p in t])
        tree = lambda V, F: BVHTree.FromPolygons([Vector(v) for v in V], F, all_triangles=True); P_ = {n: {'from': o.at, **o.moves} for n, o in G.objs.items()}
        for n in names or [n for n, o in G.objs.items() if o.moves]:
            said = {}; mates = [q for q in P_ if P_[q].get('on') == n]
            for i in range(21):
                W = whole(P_, {**moves, n: i / 20}); now = {q: T[q][0] @ W[q][:3, :3].T + W[q][:3, 3] for q in P_}; tr = {q: tree(now[q], T[q][1]) for q in P_}
                for w in [n] + mates:
                    for k in T:
                        if k not in [n] + mates and k not in without:
                            for a_, b_ in tr[w].overlap(tr[k]): said.setdefault((w + '.' + T[w][2][a_], k + '.' + T[k][2][b_]), {}).setdefault(i * 5, []).append(now[w][list(T[w][1][a_])].mean(0))
            print(n, 'on its way:'); [print('   %s in %s at %s percent, e.g. %s' % (a_, b_, ' '.join(map(str, d)), np.round(list(d.values())[0][0], 3))) for (a_, b_), d in said.items()]
    elif what == 'finals':
        for n in names or gun.PICS: draw([{'fp_hip': 'hip', 'fp_aim': 'aim'}.get(n, n)], *done, '', wh('1280x720'), 24, gun.FINAL_MOVES.get(n, {}), lambda q, n=n: os.path.join(pics, n + '.png'))
        outline(done[0], os.path.join(pics, 'outline.png'))
    else:
        old = fp.moved
        if what in ('all', 'check'):                                    # the kit's check moves each piece by itself: here one can go along with another
            def moved(q, part=1.0): M = old(q, part) if ('slides' in q and 'far' in q) or 'turns' in q else np.eye(4); return old(json.load(open(done[1]))['pieces'][q['on']], part) @ M if q.get('on') else M
            fp.moved = moved
        fi.main(os.path.join(final, 'build.py'), lambda: gun.shape(final), paint.LOOKS, gun.POINTS, hands=paint.HANDS, alone=gun.ALONE, cams=cams, name=name, tries=int(opt.get('tries', 60)), most=MOST)
        if what in ('all', 'paint'): outline(done[0], os.path.join(work, 'outline_done.png'))
