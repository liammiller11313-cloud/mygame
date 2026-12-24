"""ar15.py: what the rifles of this family share: receiver, grip, stock, magazine, guard, sights, muzzle, as functions with their measures as arguments.
Props for a video game: the outside only, and what a moved piece lets one see.

Studs. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. `m = measures(...)` holds the numbers that a gun of the family differs by; every place is told from
    m.B  the height of the bore        m.R  the upper half's back end        m.F  its front end (a longer receiver: a larger F, W1 and port)
A function builds into the piece it is given and never makes one itself, so that each gun decides what its pieces are."""
import math
from types import SimpleNamespace
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
side = lambda s, at=0.0: (lambda a, b, h: np.array([s * (at + h), a, b]))         # a flank: along the gun, up, out
A = lambda *q: np.asarray(q, float)

def measures(**kw):
    """The 5.56 receiver at 5.9 studs a meter. Give what is different."""
    m = dict(B=.585, R=-.060, F=1.205,                          # bore, back and front of the upper half
             UW=.112, LW=.098, WW=.116,                         # half widths: upper, lower, magazine well
             SPLIT=-.115, HUMP=.150, RAIL=.192,                 # above the bore: where the halves meet, the back's flat top, the top of the rail's teeth
             PORT=(.665, 1.030, -.052, .046),                   # the ejection port: from, to, low, high (above the bore)
             W0=.664, W1=1.146, WZ=.100,                        # the well: back, front, its mouth
             GT=.236, GB=.086, G0=.390,                         # trigger guard: the opening's top and foot, and where the grip begins
             PINS=(.045, 1.170), PINZ=-.168, SEL=(.205, -.200), CATCH=(.735, -.250), TAKE=(.600, -.262),
             MAG=(.896, .410, .166, 1.172, 0.0, 17.5),          # middle, deep, wide, long, lean, bend
             FAR=.400, TUBE=.115, TAIL=.150, GE=0.0, BOW=0.0, LIPS=.022, RING=.127)                         # TAIL: how deep the lower half's back reaches below the bore; GE: how much further back the guard's bar runs into the grip; BOW: how much its ends stand higher than its middle; LIPS: how far the magazine reaches above the seam; RING: the radius of the ring behind, which the charging handle has to clear
    m.update(kw); return SimpleNamespace(**m)

def cut(o, since, *build):
    """One tool after the other: tools that lie in one another leave walls behind."""
    for q in build: sh.carve(o, tool(q), since)
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t

def dome(o, c, n, r, h=.0045, seg=6, pid='pin', root=.003, dens=1.0):
    """A pin's end in few triangles; its hole or slot belongs to the paint."""
    sh.plate(o, sh.circle(r, seg, math.pi / seg), sh.look_frame(c, n), [(0, -root), (r * .22, h)], pid, dens)
def rail(o, place, long, w=.124, h=.044, pitch=.0625, slot=.030, deep=.022, foot=.049, pid='rail', dens=.9, ends=True):
    """The rail in few triangles: the bake rounds its edges. place(a along, b across, h up)."""
    n = max(1, int((long + slot) / pitch)); a0 = (long - (n * pitch - slot)) / 2; hw = w / 2; f = h - deep; out = A(*place(0, 0, 1)) - A(*place(0, 0, 0)); d = A(*place(1, 0, 0)) - A(*place(0, 0, 0)); pt = lambda a, sec: [place(a, b, z) for b, z in sec]
    I = sh.grid(o, [pt(0, q) for q in ([(-foot, -.002), (-hw * .985, f), (hw * .985, f), (foot, -.002)],)] + [pt(long, [(-foot, -.002), (-hw * .985, f), (hw * .985, f), (foot, -.002)])], pid, closed=False, out=out, dens=dens)
    if ends: sh.cap(o, I[0], pid, -d, dens); sh.cap(o, I[-1], pid, d, dens)
    sec = [(-hw, f - .003), (-hw + deep * .55, h), (hw - deep * .55, h), (hw, f - .003)]; T = [sh.Twins() for _ in range(3)]
    for i in range(n):
        a = a0 + i * pitch
        with T[i * 7 % 3]: J = sh.grid(o, [pt(a, sec), pt(a + pitch - slot, sec)], pid, closed=False, out=out, dens=dens); sh.cap(o, J[0], pid, -d, dens * .7); sh.cap(o, J[-1], pid, d, dens * .7)

# ── the upper half ───────────────────────────────────────────────────────────
def upper(b, m, railed=True, pitch=.0720, start=.006):
    """An extruded box with a rounded back, hollow where the bolt runs: port, rail, deflector, forward assist, the opened flap."""
    B, W = m.B, m.UW; s = B + m.SPLIT; h = B + m.HUMP; e = m.HUMP - .150              # e: how much higher its back is than the common one's
    P = [(-W + .010, s), (W - .010, s), (W, s + .026), (W, B + .042 + e * .6), (W - .020, B + .086 + e * .8), (.062, B + .122 + e), (.056, h), (-.056, h), (-.062, B + .122 + e), (-W + .020, B + .086 + e * .8), (-W, B + .042 + e * .6), (-W, s + .026)]
    L = sh.rounded(P, (0, 0, .012, .030, .030, .012, 0, 0, .012, .030, .030, .012), 3); k = b.mark()
    sh.prism(b, L, sh.through('y'), sh.soft_edge(m.R, m.F, .007, seg=1), 'upper', longest=.34, dens=1.05)
    y0, y1, z0, z1 = m.PORT; port = sh.rect(y1 - y0, z1 - z0, .020, 3, ((y0 + y1) / 2, B + (z0 + z1) / 2))
    cut(b, k, lambda t: sh.prism(t, sh.rounded([(-.086, s - .02), (.086, s - .02), (.086, B + .060), (.050, B + .092 + e * .8), (-.050, B + .092 + e * .8), (-.086, B + .060)], .012, 2), sh.through('y'), [(0, m.R + .030), (0, m.F - .045)], 'inside', dens=.25),
        lambda t: sh.prism(t, port, side(1), [(0, .060), (0, W - .006), (-.005, W + .0015)], 'portedge', dens=.8),
        lambda t: sh.box(t, (-.031, m.R - .02, B + .112 + e), (.031, m.R + .62, B + .1455 + e), 'inside', 0, 'y', dens=.3),                       # the charging handle's way
        lambda t: sh.turned(t, [(0, .062), (.30, .062)], 'inside', (0, m.F - .06, B), FRONT, 8, dens=.25))
    if railed: long = m.F - m.R - .006 - start; rail(b, lambda a, c, u: A(c, m.R + start + a, h - .002 + u), long, .124, m.RAIL - m.HUMP + .002, pitch)
    port_parts(b, m)

def port_parts(b, m):
    B, W = m.B, m.UW; y0, y1, z0, z1 = m.PORT
    # the flap, hanging open on its rod: a pressed sheet with its catch
    n = A(math.cos(math.radians(24)), 0, -math.sin(math.radians(24))); d = A(-math.sin(math.radians(24)), 0, -math.cos(math.radians(24))) * -1; hinge = A(W + .011, 0, B + z0 - .012)
    f = lambda a, c, u: hinge + A(0, a, 0) + A(math.sin(math.radians(16)), 0, -math.cos(math.radians(16))) * c + A(math.cos(math.radians(16)), 0, math.sin(math.radians(16))) * u
    sh.prism(b, sh.rounded([(y0 + .002, .004), (y1 - .002, .004), (y1 - .002, .112), (y0 + .002, .112)], (0, 0, .016, .016), 2), f, sh.soft_edge(-.0045, .0045, .0025, seg=1), 'flap', [sh.Hole(sh.rect(y1 - y0 - .050,   .058, .014, 2, ((y0 + y1) / 2, .060)), 0, .0050, 'flap', 'flap', 1.0)], 1.1)
    sh.box(b, f((y0 + y1) / 2 - .028, .050, .002) - A(0, 0, .010), f((y0 + y1) / 2 + .028, .050, .002) + A(.012, 0, .010), 'flapcatch', 0, 'y')
    sh.turned(b, [(y0 - .030, .0085), (y1 + .030, .0085)], 'rod', (hinge[0] - .003, 0, hinge[2]), FRONT, 6)
    for y in (y0 - .020, y1 + .008): sh.box(b, (W - .006, y, hinge[2] - .013), (W + .018, y + .014, hinge[2] + .012), 'upper', 0, 'y')
    # the deflector: a wedge behind the port
    G = [[A(W - .004, y, z) for y, z in ((y0 - .012, B - .042), (y0 - .012, B + .040), (y0 - .135, B + .040), (y0 - .135, B - .042))], [A(W + o_, y, z) for y, z, o_ in ((y0 - .018, B - .034, .044), (y0 - .018, B + .034, .040), (y0 - .118, B + .032, .003), (y0 - .118, B - .034, .003))]]
    I = sh.grid(b, G, 'upper'); sh.cap(b, I[1], 'upper', RIGHT)
    # the forward assist: a slanted barrel with a ribbed button
    ax = A(.34, -.93, .10); c = A(W + .008, y0 - .215, B + .022); ax = ax / np.linalg.norm(ax)
    sh.turned(b, [(-.045, .034), (.105, .044), (.112, .040)], 'upper', c, ax, 12, caps=(False, True)); sh.turned(b, [(.108, .031), (.123, .031), (.124, .038), (.146, .036)], 'assist', c, ax, 12, caps=(False, True))

# ── the lower half ───────────────────────────────────────────────────────────
def lower(b, m, thumb=True, bar=True):
    """Two solid halves in one: the box behind with its pins and levers, the well in front, the ring that holds the tube, the guard round the trigger."""
    B, W = m.B, m.LW; s = B + m.SPLIT; R = m.R
    P = [(R - .050, s + .0020), (R - .050, B - m.TAIL), (R + .020, min(s - .085, B - m.TAIL - .050)), (R + .085, m.GT + .012), (m.G0, m.GT - .004), (m.W0 + .006, m.GT - .004), (m.W0 + .006, s + .0020)]
    sh.prism(b, sh.rounded(P, (0, .03, .05, .05, 0, 0, 0), 3), sh.through('x'), sh.soft_edge(-W, W, .010, seg=1), 'lower', longest=.45, dens=1.45, side_dens=.7)
    # the well: broken edges, a mouth that opens a little, a fence round the catch's button
    c, L = (m.W0 + m.W1) / 2, m.W1 - m.W0; off = math.radians(m.MAG[5]) / m.MAG[3] * (s + .022 - m.WZ) ** 2 / 2; hw, hd = m.MAG[2] / 2 + .008, m.MAG[1] / 2 + .014 + off / 2              # the magazine already bends a little inside the well: the well leaves it room
    sh.prism(b, sh.rounded([(-m.WW, m.W0), (m.WW, m.W0), (m.WW, m.W1 - .022), (m.WW - .022, m.W1), (-m.WW + .022, m.W1), (-m.WW, m.W1 - .022)], (.010, .010, .012, .014, .014, .012), 2), sh.through('z'), [(.002, m.WZ), (-.005, m.WZ + .006), (-.005, m.WZ + .026), (0, m.WZ + .040), (0, s)], 'lower', [sh.Hole(sh.rect(2 * hw, 2 * hd, .020, 2, (0, m.MAG[0] + off / 2)), .004, pid='well', dens=.4)], 1.1, longest=.3)
    # in front of the well the lug of the first pin
    sh.prism(b, sh.rounded([(m.W1 - .02, s - .15), (m.W1 + .038, s - .105), (m.F - .006, s - .060), (m.F - .008, s + .002), (m.W1 - .02, s + .002)], (.0, .02, 0, 0, .0), 3), sh.through('x'), sh.soft_edge(-W + .012, W - .012, .008, seg=1), 'lower', dens=.7)
    # the ring behind, for the tube
    sh.prism(b, sh.circle(m.RING, 26) + (0, B), sh.through('y'), sh.soft_edge(R - .052, R + .004, .007, seg=1), 'lower', dens=.9)
    # the guard: one bar with a pin at each end
    z = m.GB - .018; p = A(*[(m.W0 + .012, max(z + .014 + 2.4 * m.BOW, m.WZ + .002)), (m.W0 - .06, z + m.BOW), ((m.W0 + m.G0) / 2, z - .006), (m.G0 + .05 - m.GE * .6, z + m.BOW), (m.G0 - .06 - m.GE, z + .020 + 2.4 * m.BOW)])
    if not bar: pass                                                                                                 # a gun with guard_frame() has its own
    elif m.BOW: q = sh.spline([tuple(v) for v in p], 9); sh.sweep(b, q, np.interp(np.linspace(0, 1, 9), (0, .25, .75, 1), (.040, .031, .031, .040)), .0155, .006, 'guardbar', dens=.9)
    else: sh.sweep(b, p, [.040, .031, .031, .031, .040], .0155, .006, 'guardbar', dens=.9)
    lugs(b, m, bar)

def lugs(b, m, bar=True):
    B, W = m.B, m.LW; T = sh.Twins(); U = sh.Twins()
    for i, y in enumerate(m.PINS):                                                                                     # the takedown pins: flat heads right, dimpled ends left (the dimple is painted)
        w = W - .012 if i else W; sh.turned(b, [(-.004, .0290), (.0085, .0280)], 'takepin', (w, y, B + m.PINZ), RIGHT, 12, caps=(False, True), dens=1.2); sh.turned(b, [(-.004, .0240), (.0070, .0230)], 'takepin', (-w, y, B + m.PINZ), LEFT, 12, caps=(False, True), dens=1.2)
    for s in (1, -1):
        for y, z in ((.360, -.205), (.500, -.172)):
            with T if s > 0 else U: dome(b, (s * W, y, B + z), (s, 0, 0), .0130, .0045)
        if bar: dome(b, (s * .031, m.W0 - .012, m.GB - .010 + 1.7 * m.BOW), (s, 0, 0), .0080, .003)
    # the release: a ribbed button inside its fence (right), the catch's end (left)
    y, z = m.TAKE; z += B; x = W
    fence = sh.stadium((y - .012, z - .006), (y + .060, z - .006), .046, 5); sh.prism(b, fence, side(1), [(0, W - .004), (0, W + .012), (.003, W + .015)], 'lower', [sh.Hole(sh.stadium((y, z), (y + .044, z), .0335, 4), 0, .0145, 'lower', 'lower', .8)], 1.0, caps=(False, True))
    sh.prism(b, sh.rect(.050, .038, 0, 2, (y + .010, z)), side(1), [(0, W - .002), (0, W + .017), (.003, W + .020)], 'button', caps=(False, True), dens=1.3)
    y, z = m.CATCH; z += B; sh.prism(b, sh.stadium((y - .040, z), (y + .040, z), .0200, 4), side(-1), [(0, m.WW - .003), (0, m.WW + .007), (.003, m.WW + .010)], 'catch', caps=(False, True), dens=1.1)
    # the bolt catch: a bent lever with a ribbed paddle above and a small foot
    y0 = m.W0 + .005; f = side(-1, m.WW if m.WW > W else W); zc = B + m.SPLIT - .012
    sh.prism(b, sh.rounded([(y0 - .020, zc - .112), (y0 + .020, zc - .112), (y0 + .016, zc - .060), (y0 + .040, zc - .030), (y0 + .040, zc + .036), (y0 - .034, zc + .036), (y0 - .034, zc - .030), (y0 - .014, zc - .060)], (.008, .008, 0, 0, .010, .010, 0, 0), 2), f, [(0, -.022), (0, .014), (.004, .018)], 'boltcatch', caps=(False, True), dens=1.2)
    for i in range(4): z = zc - .024 + i * .0145; sh.grid(b, [[f(q, z - .0045, .017), f(q, z, .0225), f(q, z + .0045, .017)] for q in (y0 - .027, y0 + .033)], 'boltcatch', closed=False, out=LEFT, dens=.9)
    dome(b, f(y0 + .002, zc - .078, .017), LEFT, .0085, .003)

def guard_frame(b, hole, outline, half=.0310, bev=.0060, pid='guardbar', dens=1.0):
    """The guard round the trigger as one closed frame: its opening and its outline, from the side (y, z). Its top reaches into the lower half, its back into the grip."""
    sh.prism(b, outline, sh.through('x'), sh.soft_edge(-half, half, bev, seg=1), pid, [sh.Hole(hole, .0050, dens=.8)], dens, longest=.5)
def smooth_upper(m, r=.062):
    """The upper half is one skin that turns over its shoulder, not a box with eight sides: its shading comes from a rounded outline inside it. Only the skin itself: what stands on it keeps its own."""
    W, s, B, e = m.UW, m.B + m.SPLIT, m.B, m.HUMP - .150; c = A(W - .020, B + .086 + e * .8); d = A(-.050, .080 + e * .4); d /= np.linalg.norm(d); n = A(d[1], -d[0]); q = c - n * r; t = (W - r - q[0]) / d[0]; k1 = q + d * t; k2 = q + d * ((.062 - r * .72 - q[0]) / d[0]); segs = ((A(W - r, s - .4), k1), (k1, k2))
    def f(x, y, z):
        p = np.stack([np.abs(x), z], 1); D = np.full(len(p), 9.0)
        for a, b_ in segs: v = b_ - a; u = np.clip(((p - a) @ v) / (v @ v), 0, 1); D = np.minimum(D, np.linalg.norm(p - a - u[:, None] * v, axis=1))
        return np.where((np.abs(x) < W + .0015) & (z > s + .020) & (z < B + m.HUMP - .004), D, 0.0)
    sh.shading('upper', f)
def boss(b, y, z, half=(.050, .030), up=.0070, s=-1, at=.112, pid='upper'):
    """A low forged pad on a flank."""
    sh.prism(b, sh.rounded([(y - half[0], z - half[1]), (y + half[0], z - half[1]), (y + half[0], z + half[1]), (y - half[0], z + half[1])], .012, 2), side(s, at), [(-.004, -.004), (.0045, up)], pid, caps=(False, True), dens=1.1)

def selector(b, m, turn=90, both=False):
    """The lever on its axle. turn: where it points: 180 back, 90 up, 0 toward the muzzle (seen from the right). Its marks belong to the paint: see selector_marks."""
    B, W = m.B, m.LW; y, z = m.SEL; z += B
    for s in ((-1, 1) if both else (-1,)):
        c = A(s * W, y, z); a = math.radians(turn); d = A(math.cos(a), math.sin(a)); n = A(-d[1], d[0]); pt = lambda u, v: A(y, z) + d * u + n * v
        sh.turned(b, [(-.003, .0310), (.0110, .0310), (.0140, .0280)], 'selector', c, (s, 0, 0), 14, caps=(False, True), dens=1.3)
        sh.prism(b, sh.rounded([pt(-.026, -.0125), pt(.070, -.0100), (pt(.094, -.0115)), pt(.094, .0115), pt(.070, .0100), pt(-.026, .0125)], 0), side(s, W), [(0, .008), (0, .0215), (.003, .0245)], 'selector', caps=(False, True), dens=1.3)
    if not both:
        sh.turned(b, [(-.003, .0250), (.0060, .0235)], 'selector', (W, y, z), RIGHT, 12, caps=(False, True)); a = math.radians(turn); d = A(math.cos(a), math.sin(a)) * .016; sh.plate(b, sh.stadium(A(y, z) - d * .1, A(y, z) + d, .0040, 2), side(1, W), [(0, .005), (.001, .0095)], 'selector', 1.0)

def tube(b, m, end, holes=4, nut=True, lug=.058):
    """What the stock slides on: the tube with its rail and the holes of its positions, the plate behind the receiver, the notched nut."""
    B, R, r = m.B, m.R - .052, m.TUBE
    sh.turned(b, [(end, r - .008), (end + .008, r), (R + .01, r)], 'tube', (0, 0, B), FRONT, 16, dens=.9, caps=(True, False))
    k = b.mark(); y1 = R - .055
    sh.prism(b, sh.rounded([(-.036, B - r - lug), (.036, B - r - lug), (.036, B - r + .03), (-.036, B - r + .03)], (.008, .008, 0, 0), 2), sh.through('y'), sh.soft_edge(end + .01, y1, .004, seg=1), 'tube', longest=.5, dens=.9)
    step = (y1 - end - .10) / max(holes - 1, 1); sh.carve(b, tool(*[(lambda t, y=y1 - .045 - i * step: sh.turned(t, [(0, .019), (.040, .019)], 'slot', (0, y, B - r - lug - .008), UP, 7, dens=.5)) for i in range(holes)]), k)
    if nut:
        q = m.RING / .127; sh.prism(b, sh.rounded([(-.070, B - .150), (.070, B - .150), (.128, B - .06), (.128, B + .07 * q), (.05, B + .127 * q), (-.05, B + .127 * q), (-.128, B + .07 * q), (-.128, B - .06)], 0, 2), sh.through('y'), sh.soft_edge(R - .018, R + .002, .004, seg=1), 'plate', longest=.6)
        sh.turned(b, [(0, .126 * q), (.032, .126 * q), (.044, .126 * q)], 'nut', (0, R - .058, B), FRONT, 26, caps=(True, False), dens=1.1)

# ── the grip, the trigger ────────────────────────────────────────────────────
def grip(o, rows, pid='grip', foot='grip', n=4):
    """Rings from inside the receiver down to the foot. rows: (back (y, z), front (y, z), half width, how round its back, how round its front)."""
    G = []
    for (yb, zb), (yf, zf), w, rb, rf in rows:
        a, f = A(yb, zb), A(yf, zf); d = np.linalg.norm(f - a); L = sh.rounded([(-w, 0), (w, 0), (w, d), (-w, d)], (min(rb, w * .96), min(rb, w * .96), min(rf, w * .96), min(rf, w * .96)), n); G.append([(x, *(a + (f - a) * (v / d))) for x, v in L])
    K = len(G[0]); I = sh.grid(o, G, pid, parts=[(0, K // 2, 1.15), (K // 2, K, 1.15)]); sh.cap(o, I[-1], foot, DOWN, .7); return I
def grip_a2():
    """The common one with its finger bump."""
    return [((.075, .345), (.390, .240), .070, .05, .05), ((.054, .250), (.362, .140), .074, .066, .055), ((-.008, .136), (.296, .040), .078, .070, .055), ((-.074, .008), (.264, -.054), .081, .074, .055), ((-.090, -.024), (.286, -.090), .081, .074, .046), ((-.102, -.048), (.282, -.118), .081, .074, .046),
            ((-.119, -.084), (.228, -.150), .081, .074, .055), ((-.162, -.166), (.186, -.226), .082, .074, .056), ((-.228, -.288), (.150, -.356), .084, .074, .056), ((-.233, -.300), (.151, -.372), .079, .070, .052)]
def trigger(o, m):
    y, z = .428, m.GT; p = sh.spline([(y + .006, z + .030), (y - .002, z - .030), (y - .010, z - .070), (y + .002, z - .112), (y + .024, z - .130)], 5); sh.sweep(o, p, .0215, [.024, .017, .0130, .0105, .0075], .006, 'trigger', dens=1.2)

def trigger_c(o, m, y=.428, reach=.128, n=7):
    """The same with a true curve: hollow in front, its tip forward."""
    z = m.GT; p = sh.spline([(y + .012, z + .030), (y + .006, z - .008), (y - .008, z - .048), (y - .009, z - .086), (y + .006, z - reach + .014), (y + .021, z - reach)], n); u = np.linspace(0, 1, n)
    sh.sweep(o, p, .0215, np.interp(u, (0, .25, .7, 1), (.026, .0200, .0135, .0085)), .006, 'trigger', dens=1.2)

# ── magazine and bolt ────────────────────────────────────────────────────────
def magazine(o, m, ribs=2, rib_wide=.030, rib_up=.006, foot_h=.026, spine=True, start=.40, end=.93):
    """Thirty rounds. The top runs straight into the well, then it bends. ribs: long pressed ones on each side."""
    y, deep, wide, long, lean, bend = m.MAG; top = m.B + m.SPLIT + m.LIPS; old = sh.rect; sh.rect = lambda w, h, r=0.0, n=3, at=(0, 0): old(w, h, r, 2, at)
    try: M = sh.magazine(o, (y, top), long, deep, wide, 'mag', lean, bend, r=.020, wall=.0085, open=.07, seg=7, foot=None, dens=.95)
    finally: sh.rect = old
    for i in range(ribs):
        c = ((i + .5) / ribs - .5) * deep * .86; q = np.linspace(start * long, end * long, 5)
        for s in (1, -1):
            f = M.side(s); w = rib_wide / 2; sh.grid(o, [[f(a_, c + k_ * w * (.55 if j in (0, 6) else 1), h if 0 < j < 6 else -.0012) for k_, h in ((-1, -.0012), (-.60, rib_up), (.60, rib_up), (1, -.0012))] for j, a_ in enumerate(np.r_[q[0], q[0] + .014, q[1:-1], q[-1] - .014, q[-1]])], 'mag', closed=False, out=A(*f(0, 0, 1)) - A(*f(0, 0, 0)), dens=.9)
    if spine:
        q = np.linspace(.44 * long, .985 * long, 5); f = M.front; sh.grid(o, [[f(a_, k_ * .030, h) for k_, h in ((-1, -.002), (-.6, .0075), (.6, .0075), (1, -.002))] for a_ in q], 'mag', closed=False, out=FRONT, dens=.8)
    L = sh.rect(wide + .018, deep + .020, .022, 2); sh.prism(o, L, lambda x, f, h: M.put(long - .008 + h, x, f), sh.soft_edge(0, foot_h, .005, seg=1), 'magfoot', dens=.9)
    # the lips and the two rounds one sees from above
    for s in (1, -1): sh.prism(o, sh.rounded([(-deep / 2 + .055, -.004), (deep / 2 - .120, -.004), (deep / 2 - .135, .030), (-deep / 2 + .070, .030)], .006, 2), lambda a, u, h, s=s: A(s * (wide / 2 - .004 - h * 1.0 - u * .75), y + a, top + u - .002), [(0, 0), (0, .0075)], 'mag', dens=.7)
    sh.cartridge(o, (.018, y - deep / 2 + .018, top - .012), (0, 1, .035), deep - .045, .0315, seg=7, dens=.8)
    return M

def bolt(o, m):
    """The bolt in its carrier, as the port shows it: rings, the notches of the forward assist, the lugs in front."""
    y0, y1, z0, z1 = m.PORT; B = m.B; e = y1 + .012; at = (0, 0, B)
    sh.turned(o, [(y0 - .055, .069), (y0 + .205, .069), (y0 + .207, .061), (y0 + .228, .061), (y0 + .230, .069), (e - .066, .069)], 'carrier', at, FRONT, 12, dens=1.0, split=2)
    lug = lambda a, y: 1.0 if y < e - .036 or (a % 45) < 20 else .78
    sh.turned(o, [(e - .068, .050), (e - .036, .052), (e - .034, .060), (e, .060)], 'bolt', at, FRONT, 16, bore=[(e, .040), (e - .014, .038)], bore_pid='slot', flute=lug, caps=(False, True))
def charge(o, m, latch=True):
    """The charging handle: a flat bar under the rail, its two wings behind, the latch on the left one."""
    B, R = m.B + m.HUMP - .150, m.R + .046; sh.box(o, (-.026, R - .012, B + .1300), (.026, R + .47, B + .1410), 'charge', 0, 'y', dens=.7)
    P = [(-.112, R - .052), (-.100, R - .070), (.100, R - .070), (.112, R - .052), (.112, R - .034), (.052, R - .004), (-.052, R - .004), (-.112, R - .034)]
    sh.prism(o, sh.rounded(P, (.010, .012, .012, .010, 0, .02, .02, 0), 2), sh.through('z'), sh.soft_edge(B + .1330, B + .1715, .006, seg=1), 'charge', dens=1.4)
    if latch:
        sh.prism(o, sh.rounded([(-.144, R - .066), (-.090, R - .074), (-.060, R - .060), (-.060, R - .030), (-.120, R - .022), (-.144, R - .038)], 0, 2), sh.through('z'), sh.soft_edge(B + .1360, B + .1770, .004, seg=1), 'latch', dens=1.4)
        dome(o, (-.075, R - .046, B + .177), UP, .0085, .003)

# ── barrels and what is on them ──────────────────────────────────────────────
def birdcage(o, m, y0, y1, r=.078, slots=(90, 38, 142, -14, 194), bore=.026, wide=.0135, rings=False, nut=True, seg=22):
    """The flash hider: long cuts all round but not below, a deep mouth, a washer behind."""
    B = m.B; k = o.mark(); at = (0, 0, B); L = y1 - y0
    line = [(y0, r * .95), (y0 + .004, r)] + ([(y0 + L * .13, r), (y0 + L * .14, r * .91), (y0 + L * .19, r * .91), (y0 + L * .20, r)] if rings else []) + [(y1 - .010, r), (y1, r * .90)]
    sh.turned(o, line, 'muzzle', at, FRONT, seg, bore=[(y1, r * .68), (y0 + L * .36, r * .60), (y0 + L * .35, bore)], bore_dens=.7, mouth_pid='crown', dens=1.2)
    def cut(t):
        for q in slots: a = math.radians(q); n = A(math.cos(a), 0, math.sin(a)); f = sh.look_frame((0, 0, B), n, FRONT); sh.prism(t, sh.stadium((0, y0 + L * .42), (0, y1 - L * .17), wide, 3), f, [(0, r * .30), (0, r + .001)], 'cutedge', dens=.8)
    sh.carve(o, tool(cut), k)
    if nut: sh.turned(o, [(y0 - .015, r * .88), (y0 + .001, r * .88)], 'washer', at, FRONT, 14, caps=(True, False))

def front_sight(o, m, y0, y1, top, r=.074, post=None, lug=True, loop=True):
    """The triangle on the barrel: two bands with their pins, two slanted legs, the post between its ears, the lug and the sling loop below. y0 its back, y1 its upright front, top the ears' tips, post the tip of the post."""
    B = m.B; f = sh.through('x'); z = B + r - .010; k = o.mark()
    P = [(y0, z), (y1, z), (y1, top - .052), (y1 - .100, top - .052), (y0 + .004, B + r + .066)]; H = [(y0 + .078, B + r + .072), (y1 - .038, B + r + .072), (y1 - .038, top - .150), (y1 - .058, top - .146)]
    sh.prism(o, sh.rounded(P, (0, 0, 0, 0, .018), 3), f, sh.soft_edge(-.030, .030, .007, seg=1), 'sightbase', [sh.Hole(sh.rounded(H, (.016, .016, .012, .010), 3), .005, dens=.8)], 1.0, longest=.5)
    for y, w in ((y0 + .032, .034), (y1 - .046, .044)):
        sh.turned(o, [(y - w, r - .004), (y - w + .007, r + .013), (y + w - .007, r + .013), (y + w, r - .004)], 'sightbase', (0, 0, B), FRONT, 14, caps=(False, False), dens=.9)
        for s in (1, -1): dome(o, (s * .046, y, B - r * .84), (s, 0, 0), .0125, .012)
    for s in (1, -1): sh.prism(o, sh.rounded([(y1 - .082, top - .058), (y1 - .002, top - .058), (y1 - .012, top + .006), (y1 - .054, top + .006)], 0, 2), lambda a, b_, h, s=s: A(s * (.0195 + (b_ - top + .055) * .22 + h), a, b_), [(0, 0), (0, .0135)], 'sightbase', dens=1.2)
    t = post or top - .02; c = y1 - .034; sh.turned(o, [(top - .060, .0150), (top - .046, .0150), (top - .043, .0095), (t, .0085)], 'post', (0, c, 0), UP, 6, caps=(False, True), dens=1.3)
    if lug: sh.prism(o, sh.rounded([(y1 - .080, B - r + .01), (y1 + .035, B - r + .01), (y1 + .052, B - r - .026), (y1 + .046, B - r - .060), (y1 - .045, B - r - .066), (y1 - .090, B - r - .034)], (0, 0, .012, .008, .010, .012), 2), f, sh.soft_edge(-.026, .026, .006, seg=1), 'sightbase', dens=.9)
    if loop:
        yl = y0 + .100; zl = B - r - .004; sh.prism(o, sh.rounded([(yl - .036, zl + .02), (yl + .036, zl + .02), (yl + .026, zl - .034), (yl - .018, zl - .034)], (0, 0, .012, .012), 2), f, sh.soft_edge(-.0145, .0145, .004, seg=1), 'sightbase')
        q = [(x, yl + .002 + u * .05, zl - .018 + u) for x, u in ((-.052, 0), (-.074, -.020), (-.074, -.152), (-.052, -.176), (.052, -.176), (.074, -.152), (.074, -.020), (.052, 0))]; sh.tube(o, q, .0125, 'loop', 4, closed=True, dens=.9)

# ── guards ───────────────────────────────────────────────────────────────────
def round_guard(o, m, y0, y1, w, h, ribs=10, holes=7, zc=0.0, up=.012, taper=.0):
    """The round polymer guard: two halves with their seam at the sides, ribs all round, a flat band with holes above and below, the metal shield behind them. w, h: half width and height."""
    B = m.B + zc; L = y1 - y0; band = 17.0; bw = w * math.sin(math.radians(band)) + .004
    ys, es = [y0, y0 + .006], [-.010, 0]; p = (L - .070) / ribs
    for i in range(ribs): a = y0 + .035 + i * p; ys += [a, a + p * .5]; es += [0, up]
    ys += [y1 - .035, y1 - .006, y1]; es += [0, 0, -.010]
    for s in (1, -1):
        for v in (1, -1):                                                                                              # four quarters: seam to band
            na = 8; ys_, es_ = (ys, es) if v > 0 else ((y0, y0 + .006, (y0 + y1) / 2, y1 - .006, y1), (-.010, 0, 0, 0, -.010))          # above the ribs stand out, below where nobody looks along them the paint does it
            an = np.radians(np.linspace(1.6, 90 - band, na)); G = [[A(s * (w * math.cos(a) + e_ * math.cos(a)), y, B + v * (h + e_) * math.sin(a)) for j, a in enumerate(an) for e_ in (e * (1 if 0 < j < na - 1 or e < 0 else 0),)] for y, e in zip(ys_, es_)]
            sh.grid(o, G, 'guard', closed=False, out=A(s, 0, v), dens=1.0)
        a = math.radians(1.6); G = [[A(s * ((w * math.cos(a) if j != 1 else w - .013) + min(e, 0)), y, B + z) for j, z in enumerate((h * math.sin(a), 0, -h * math.sin(a)))] for y, e in zip((y0, y0 + .006, y1 - .006, y1), (-.010, 0, 0, -.010))]; sh.grid(o, G, 'seam', closed=False, out=(s, 0, 0), dens=.6)
    sh.shading('guard', lambda x, y, z: (np.hypot(x / w, (z - B) / h) - 1) * w)                                          # round and straight: its ribs come out of the paint's heights and cannot look bent
    zb = h * math.cos(math.radians(band)); st_ = (L - .16) / (holes - 1)
    for v in (1, -1):
        f = (lambda x, y, u, v=v: A(x * v, y, B + v * (zb + u))); H = [sh.Hole(sh.circle(.0250, 7) + (0, y0 + .08 + i * st_), 0, dens=.7) for i in range(holes)]
        sh.prism(o, sh.rect(2 * bw, L - .004, 0, 2, (0, (y0 + y1) / 2)), f, [(0, -.028), (.0015, .0065)], 'guardband', H, 1.0, longest=1.2, caps=(False, True), side_dens=.6)
    # the shield inside, and both ends closed
    sh.turned(o, [(y0 + .002, w - .018), (y1 - .002, w - .018)], 'shield', (0, 0, B), FRONT, 12, caps=(False, False), dens=.45, flute=lambda a, y: 1 + (h - w) / w * abs(math.sin(math.radians(a))) * .9)
    n = 22
    for y, q, d, e_ in ((y0 + .005, y0 + .009, BACK, .0012), (y1 - .005, y1 - .009, FRONT, -.0020)):
        ring = lambda e, yy: [A((w + e) * math.cos(t), yy, B + (h + e) * math.sin(t)) for t in np.arange(n) * 2 * math.pi / n]; sh.grid(o, [ring(e_, y), ring(-.075, y)], 'guard', out=d, plane=(A(1, 0, 0), A(0, 0, 1)), dens=.5)
def delta_ring(b, m, y, r=.186, tail=.075):
    """The ring one draws back to take the guard off, its spring behind it."""
    at = (0, 0, m.B); sh.turned(b, [(y - tail - .02, .130), (y - tail + .004, .135), (y - .036, r), (y - .002, r)], 'delta', at, FRONT, 20, dens=.9, caps=(True, True))

# ── the carry handle with the rear sight in it ───────────────────────────────
def carry_handle(o, m, aim, y0=.075, y1=1.222, top=(1.064, .990), window=(.430, 1.085, .840, .908), ring=.037, wide=.064, block=.090, nuts=(.330, 1.010), hub=None):
    """It is clamped to the rail: a bar with a sighting groove, a window under it, behind it the block with the wheel, the knob and the leaf with its ring."""
    f = sh.through('x'); z0 = m.B + m.RAIL - .012; ty, tz = y0 + .112, top[0]; k = o.mark(); wy0, wy1, wz0, wz1 = window
    P = [(.392, z0 + .006), (y1, z0 + .006), (y1, z0 + .105), (y1 - .035, top[1] - .040), (y1 - .115, top[1]), (.392, tz - .014)]
    sh.prism(o, sh.rounded(P, (0, 0, .045, .045, .06, 0), 3), f, sh.soft_edge(-wide, wide, .010, seg=1), 'handle', [sh.Hole(sh.rounded([(wy0, wz0), (wy1 - .010, wz0), (wy1, wz1 - .012), (wy1 - .05, wz1 - .004), (wy0, wz1)], (.030, .020, .022, .02, .030), 3), .008, dens=.9)], 1.15, longest=.5)
    def groove(t): sh.box(t, (-.041, .380, aim - .050), (.041, y1 + .05, tz + .05), 'groove', 0, 'y', dens=.8)
    sh.carve(o, tool(groove), k)
    k = o.mark(); Q = [(y0, z0 + .004), (.455, z0 + .004), (.400, z0 + .075), (.425, tz - .060), (.395, tz - .012), (.350, tz - .001), (ty + .005, tz), (ty - .012, tz - .020), (y0, z0 + .055)]
    sh.prism(o, sh.rounded(Q, (0, 0, .03, .03, .02, 0, .030, .03, 0), 3), f, sh.soft_edge(-block, block, .010, seg=1), 'handle', dens=1.35, longest=.4)
    wy, wz = .262, aim - .098
    for q in (lambda t: sh.prism(t, sh.rect(.216, .056, .008, 3, (wy, wz)), f, [(0, -block - .02), (0, block + .02)], 'groove', dens=.6),
              lambda t: sh.box(t, (-.0585, ty + .022, aim - .068), (.0585, .387, tz + .05), 'groove', 0, 'y'),
              lambda t: sh.box(t, (-.0428, ty - .06, aim - .0465), (.0428, .52, tz + .06), 'groove', 0, 'y', dens=.9)): sh.carve(o, tool(q), k)
    # the wheel with its numbers, the knob, the leaf
    kn = lambda a, y: .955 if (a % 24) < 7 and .004 < y < .040 else 1.0
    sh.turned(o, [(0, .098), (.044, .098)], 'wheel', (0, wy, wz - .022), UP, 24, dens=1.5, split=2)
    sh.turned(o, [(.004, .0430), (.032, .0430), (.038, .0370)], 'knob', (block - .004, wy, aim - .012), RIGHT, 16, caps=(True, True), dens=1.4, flute=lambda a, y: .91 if y < .034 and (a % 45) < 20 else 1.0)
    if hub: sh.turned(o, [(-.002, hub), (.012, hub), (.017, hub * .86)], 'knobend', (-block, wy, aim - .012), LEFT, 12, caps=(False, True), dens=1.4)
    else: dome(o, (-block, wy, aim - .012), LEFT, .020, .009, 10, 'knobend', dens=1.2)
    R = ring + .0135; t = np.radians(np.linspace(-58, 238, 17)); L = np.r_[[(-.030, aim - .066), (.030, aim - .066)], np.stack([R * np.cos(t), aim + R * np.sin(t)], 1)]
    sh.prism(o, L, sh.through('y'), sh.soft_edge(wy - .012, wy + .010, .0035, seg=1), 'leaf', [sh.Hole(sh.circle(ring, 24) + (0, aim), 0, pid='ring', dens=1.2)], 1.9)
    sh.box(o, (-.056, wy - .030, aim - .0690), (.056, wy + .030, aim - .052), 'leaf', 0, 'x')
    # the clamp: jaws along the rail, two big nuts on the left
    for s in (1, -1): sh.prism(o, sh.rounded([(s * .052, z0 + .012), (s * .052, z0 - .030), (s * .084, z0 - .030), (s * (wide + .030), z0 - .010), (s * (wide + .030), z0 + .030), (s * .06, z0 + .046)][::s], 0, 2), sh.through('y'), sh.soft_edge(y0 + .045, y1 - .030, .006, seg=1), 'clamp', longest=.7, dens=.9)
    for y in nuts:
        sh.turned(o, [(.0, .049), (.036, .047)], 'knob', (-wide - .029, y, z0 + .010), LEFT, 14, caps=(False, True), dens=1.2, flute=lambda a, q: .93 if q < .034 and round(a / 25.714) % 2 else 1.0); dome(o, (wide + .029, y, z0 + .010), RIGHT, .020, .008)

# ── the sliding stock ────────────────────────────────────────────────────────
def sliding_stock(o, m, y0, y1, low=-.130):
    """Six positions: a sleeve round the tube, the wavy strut below it, the lever, the ribbed butt with its toe. y0 its front, y1 its back end."""
    B = m.B; r = m.TUBE + .012; zt = B + r; k = o.mark()
    L = sh.rounded([(-.048, B - r - .062), (.048, B - r - .062), (.070, B - .100), (r, B - .040), (r, zt - .001), (-r, zt - .001), (-r, B - .040), (-.070, B - .100)], (0, 0, 0, .05, .110, .110, .05, 0), 5)
    sh.prism(o, L, sh.through('y'), sh.soft_edge(y1 + .05, y0, .010, seg=1), 'stock', dens=1.05, longest=.30)
    P = [(y0 - .045, B - .10), (y0 - .045, .275), (y0 - .070, .236), (y0 - .160, .220), (y0 - .240, .190), (y0 - .340, .185), (y0 - .440, .150), (y0 - .505, .082), (y0 - .565, .066), (y0 - .615, .096), (y0 - .632, .160), (y0 - .665, .145), (y0 - .755, .010), (y0 - .710, -.065), (y0 - .650, low + .002), (y0 - .735, low - .014), (y1 + .05, low + .010), (y1 + .05, B - .10)][::-1]
    H = [sh.Hole(sh.stadium((y1 + .110, .400), (y1 + .245, .400), .0150, 3), 0, pid='stock', dens=.6), sh.Hole(sh.rounded([(y1 + .120, .345), (y1 + .120, .110), (y1 + .175, .110), (y1 + .285, .245), (y1 + .345, .225), (y1 + .400, .150), (y1 + .480, .235), (y1 + .600, .265), (y1 + .600, .345)], .020, 2), 0, .016, 'stock', 'stock', .9)]
    k = o.mark(); sh.prism(o, sh.rounded(P, (0, 0, .02, 0, 0, 0, 0, .03, .03, .03, 0, .02, .035, .03, .012, 0, 0, 0)[::-1], 2), side(1), [(0, 0), (0, .045), (.008, .053)], 'stock', H, 1.0, caps=(False, True), longest=.6, side_dens=.8)
    # the lever that lets it slide, in front below
    sh.prism(o, sh.rounded([(y0 - .036, .395), (y0 - .036, .330), (y0 - .066, .264), (y0 - .275, .250), (y0 - .300, .300), (y0 - .300, .395)], (0, .02, .02, .014, .02, 0), 2), side(1), [(0, 0), (0, .062), (.006, .068)], 'lever', caps=(False, True)); sh.mirror(o, k)
    for i in range(4): sh.box(o, (-.050, y0 - .130 - i * .030, .236 - i * .0032), (.050, y0 - .114 - i * .030, .262), 'lever', 0, 'x', dens=.7, caps=(True, True))
    for s in (1, -1): dome(o, (s * .067, y0 - .105, .345), (s, 0, 0), .0165, .005)
    # the butt: its foot stands a little further forward
    bow = lambda z: .008 * ((z - .4) / .3) ** 2 if z > .4 else .034 * ((.4 - z) / .53) ** 1.6
    Q = sh.rounded([(-.050, low), (.050, low), (.066, .10), (.094, .42), (.100, zt - .02), (.062, zt + .006), (-.062, zt + .006), (-.100, zt - .02), (-.094, .42), (-.066, .10)], (.022, .022, 0, 0, .06, .05, .05, .06, 0, 0), 3)
    sh.prism(o, Q, lambda a, b, h: A(a, y1 + .085 - h + bow(b), b), sh.soft_edge(0, .075, .012, seg=1), 'stock', longest=.8, dens=1.1)
    wz = lambda z: float(np.interp(z, (low, .10, .42, zt - .05, zt), (.040, .056, .082, .078, .05)))
    n = 10; p = (zt - low - .05) / n; G = []; h = bow
    for i in range(n):                                                                                                       # ridges, closed at both ends
        q = []
        for d, u in ((.03, .0125), (.16, 0), (.80, 0), (.96, .0125)): z = low + .025 + (i + d) * p; q.append([A(x * wz(z), y1 + .0002 + u + h(z), z) for x in (-1, 1)])
        I = sh.grid(o, q, 'butt', closed=False, out=BACK, dens=1.0); [sh.cap(o, [r_[c] for r_ in I], 'butt', (d_, 0, 0), .5) for c, d_ in ((0, -1), (1, 1))]

# ── a rail guard, a holo sight, a vertical grip, a stock with a big pad: the later rifles ────────────────────────────
def rail_guard(o, m, y0, y1, half=.150, low=.262, side_z=-.045, vents=5, top0=None, side=(.075, .135), bottom=(-.10, .05), pitch=.0625, side_w=.124, shoulder=.062, hip=.115, screws=False, block=1, pitch_low=None, through=(), hollow=.118, round=4, vent=None):
    """A box of aluminum round the barrel: teeth on all four sides, long oval vents between them, sloped off in front. low: how far its lower rail reaches below the bore; side_z: the middle of the side rails above the bore; side_w: how wide they are; shoulder, hip: from where to where above and below the bore its flanks stand upright; screws: one at both ends on the slope below the side rail, instead of the one in front."""
    B = m.B; zt = B + m.HUMP; zb = B - low + .030; k = o.mark(); s0, s1 = y0 + side[0], y1 - side[1]
    L = sh.rounded([(-.060, zb), (.060, zb), (half, B - hip), (half, B + shoulder), (.086, zt - .012), (.056, zt), (-.056, zt), (-.086, zt - .012), (-half, B + shoulder), (-half, B - hip)], 0, 2)
    H = sh.Hole(sh.circle(hollow, 14) + (0, B + .010), 0, pid='inside', dens=.35)
    sh.prism(o, L, sh.through('y'), sh.soft_edge(y0, y1, .010, seg=1), 'rguard', [H], 1.0, longest=.30)
    n = A(zt - .012 - B - shoulder, 0, half - .086); c = A((half + .086) / 2, 0, B + shoulder + (zt - .012 - B - shoulder) / 2); n = n / np.linalg.norm(n); step = (s1 - s0) / vents
    for s in (1, -1):
        f = sh.look_frame(c * (s, 1, 1), n * (s, 1, 1), FRONT); cut(o, k, lambda t: [sh.prism(t, vent(s0 + (i + .5) * step, step) * A(s, 1) if vent else sh.stadium((0, s0 + (i + .5) * step - step * .32), (0, s0 + (i + .5) * step + step * .32), .0225, round), f, [(0, -.075), (0, .010)], 'vent', dens=.7) for i in range(vents)])
    if through: cut(o, k, *[(lambda t, q=q: sh.prism(t, sh.stadium((q[0] + q[3], q[2]), (q[1] - q[3], q[2]), q[3], 3), sh.through('x'), [(0, -half - .05), (0, half + .05)], 'vent', dens=.7)) for q in through])          # openings right through both flanks: from, to, height, half high
    rail(o, lambda a, b, u: A(b, y0 + .002 + a, zt - .002 + u), y1 - y0 - .072, .124, m.RAIL - m.HUMP + .002, pitch, pid='rail')
    for s in (1, -1):
        rail(o, lambda a, b, u, s=s: A(s * (half - .002 + u), s0 + a + (0 if block > 0 else .10), B + side_z + b), s1 - s0 - .10, side_w, .052, pitch, foot=side_w * .403, pid='siderail', dens=.8)
        yb = s1 - .098 if block > 0 else s0; sh.box(o, (s * (half - .01), yb, B + side_z - side_w / 2), (s * (half + .050), yb + .098, B + side_z + side_w / 2), 'rguard', .010, 'x', seg=1)                    # the plain block in front of the teeth, or behind them
        if screws: d = A(hip - B + zb, 0, .060 - half) * (-1, 1, 1); d = d / np.linalg.norm(d); q = A(half, 0, B - hip) * .68 + A(.060, 0, zb) * .32 - d * .001; [dome(o, q * (s, 1, 1) + A(0, y, 0), d * (s, 1, 1), .0210, .006, 6, 'screw') for y in (y0 + .060, y1 - .070)]; continue
        dome(o, (s * (half - .001), y1 - .050, B - .068), (s, 0, 0), .0210, .006, 8, 'screw')
    rail(o, lambda a, b, u: A(b, y0 + bottom[0] + a, zb + .002 - u), y1 - bottom[1] - y0 - bottom[0], .124, zb - (B - low) + .002, pitch_low or pitch, pid='rail', dens=.6)

def gas_block(o, m, y0, y1, r=.066, up=.115):
    """What drives the piston, seen in front of the guard: a block round the barrel, over it the housing with two screws a side, the regulator in its nose."""
    B = m.B; f = sh.through('y')
    sh.prism(o, sh.rounded([(-.082, B - .070), (-.045, B - .095), (.045, B - .095), (.082, B - .070), (.082, B + .030), (.050, B + .075), (-.050, B + .075), (-.082, B + .030)], 0, 2), f, sh.soft_edge(y0, y0 + .175, .008, seg=1), 'gasblock')
    sh.prism(o, sh.rounded([(-.046, B + .060), (.046, B + .060), (.052, B + up + .028), (.036, B + up + .052), (-.036, B + up + .052), (-.052, B + up + .028)], 0, 2), f, sh.soft_edge(y0 - .02, y1 - .075, .008, seg=1), 'gasblock', longest=.4)
    sh.turned(o, [(y1 - .080, .036), (y1, .034)], 'regulator', (0, 0, B + up - .002), FRONT, 14, bore=[(y1, .017), (y1 - .030, .015)], bore_pid='slot', caps=(False, True), flute=lambda a, y: .84 if y > y1 - .045 and (a % 90) < 26 else 1.0, dens=1.1)
    for s in (1, -1):
        for y in (y0 + .040, y0 + .110): dome(o, (s * .049, y, B + up - .005), (s, 0, 0), .0165, .010, 7, 'screw')
    sh.prism(o, sh.rounded([(y0 + .040, B - .085), (y0 + .165, B - .085), (y0 + .150, B - .165), (y0 + .070, B - .165)], (0, 0, .02, .02), 2), sh.through('x'), sh.soft_edge(-.020, .020, .005, seg=1), 'gasblock', [sh.Hole(sh.circle(.0150, 8) + (y0 + .108, B - .128), 0, pid='slot')])

def holo(o, m, y0, y1, aim, base=.140, hood=.118, win=(.090, .062), nose=.245, rail_z=None, dials=None, caps=(-1,), peep=None):
    """The holo sight: a foot on the rail with two mount screws, the body with its buttons behind, a steel hood round an open window, the battery box in front. y0, y1: the body's back and front; win: half the window. dials: (y, z, radius) of big round screws on its right side, instead of the two small ones; caps: on which sides the battery box has its cap; peep: a small hole through the hood's sides (y0, y1, z0, z1)."""
    zr = m.B + m.RAIL if rail_z is None else rail_z; z1 = aim - win[1] - .024; f = sh.through('x'); g = sh.through('y')
    # the foot with its jaws
    sh.prism(o, sh.rounded([(-.088, zr - .036), (-.066, zr - .036), (-.066, zr - .004), (.066, zr - .004), (.066, zr - .036), (.088, zr - .036), (.096, zr - .010), (.096, zr + .040), (-.096, zr + .040), (-.096, zr - .010)], 0, 2), g, sh.soft_edge(y0 + .030, y1 + nose - .080, .007, seg=1), 'mount', longest=.5)
    # the body: its back leans, its shoulders are round
    P = [(y0, zr + .030), (y1, zr + .030), (y1, z1), (y0 + .044, z1), (y0 + .004, zr + .100)]; sh.prism(o, sh.rounded(P, (.012, 0, 0, .03, .03), 3), f, sh.soft_edge(-base, base, .016), 'holo', dens=1.3, longest=.4)
    # the hood: a frame with an open window, sides that slope down in front and behind
    k = o.mark(); h0, h1 = y0 + .092, y1 - .012; ht = aim + win[1] + .036; O = sh.rounded([(-hood, z1 - .02), (hood, z1 - .02), (hood, ht), (-hood, ht)], (0, 0, .034, .034), 4); W = sh.rounded([(-win[0], aim - win[1]), (win[0], aim - win[1]), (win[0], aim + win[1]), (-win[0], aim + win[1])], .020, 3)
    sh.prism(o, O, g, sh.soft_edge(h0, h1, .006, seg=1), 'hood', [sh.Hole(W, .004, pid='window', dens=1.0)], 1.4, longest=.5)
    for s in (1, -1): sh.prism(o, sh.rounded([(y0 + .036, z1 - .012), (y1 - .002, z1 - .012), (h1 - .008, ht - .055), (h0 + .012, ht - .055)], (0, 0, .015, .015), 2), lambda a, b, h, s=s: A(s * (hood - .012 + h), a, b), [(0, 0), (0, .020), (.005, .026)], 'hood', caps=(False, True))
    if peep: cut(o, k, *[(lambda t, s=s: sh.box(t, (min(s * (win[0] - .004), s * (hood + .03)), peep[0], peep[2]), (max(s * (win[0] - .004), s * (hood + .03)), peep[1], peep[3]), 'window', 0, 'x', dens=.7)) for s in (1, -1)])
    # the battery box: a round cross body with a cap on its left end and a latch
    zc = zr + .108; yb = y1 + nose - .092; sh.prism(o, sh.rounded([(y1 - .02, zr + .034), (yb + .02, zr + .034), (yb + .080, zc - .040), (yb + .080, zc + .040), (yb + .02, zc + .078), (y1 - .02, zc + .078)], (0, .02, .05, .05, .05, 0), 4), f, sh.soft_edge(-base + .012, base - .012, .012, seg=1), 'holo', dens=1.1, longest=.5)
    for s in caps: sh.turned(o, [(0, .054), (.016, .054), (.022, .047)], 'cap', (s * (base - .014), yb, zc), (s, 0, 0), 16 if len(caps) < 2 else 14, caps=(False, True), flute=(lambda a, y: .94 if (a % 45) < 20 and y < .018 else 1.0) if len(caps) < 2 else None)
    # what one sees from behind: two buttons, the window's lower lip; on the right the two mount screws and the two that set the dot
    for s in (1, -1): sh.prism(o, sh.stadium((s * .058 - .022, zr + .072), (s * .058 + .022, zr + .072), .0165, 4), lambda a, b, h: A(a, y0 + .006 - h, b), [(0, 0), (0, .010), (.003, .013)], 'button', caps=(False, True), dens=1.6)
    for y in (y0 + .085, y1 + .085): sh.turned(o, [(0, .030), (.024, .030), (.029, .025)], 'knob', (.094, y, zr + .010), RIGHT, 14, caps=(False, True), dens=1.2); dome(o, (-.095, y, zr + .010), LEFT, .020, .007, 8, 'screw')
    if not dials:
        for y in (y0 + .120, y0 + .200): sh.turned(o, [(-.003, .0195), (.0035, .0195)], 'screw', (base, y, zr + .120), RIGHT, 12, caps=(False, True), dens=1.2)
    for y, z, r in dials or (): sh.turned(o, [(-.003, r), (.0060, r), (.0095, r * .84)], 'dial', (base, y, z), RIGHT, 12, caps=(False, True), dens=1.3)

def foregrip(o, m, y, top, low, r=.082, n=14):
    """A vertical grip that clamps to the lower rail: flared above, a waist, a full belly, rings and a small cap at its foot."""
    L = top - low; q = lambda t: top - L * t
    G = [(0, .126, .096), (.050, .126, .096), (.115, .100, .080), (.190, .084, .072), (.40, .087, .077), (.700, .091, .081), (.712, .083, .073), (.730, .083, .073), (.742, .091, .081), (.780, .091, .081), (.792, .083, .073), (.810, .083, .073), (.822, .091, .081), (.900, .087, .078), (.906, .072, .066), (1.0, .066, .060)]
    a = np.arange(n) * 2 * math.pi / n; k = r / .081; I = sh.grid(o, [[(math.cos(t) * w * k, y + math.sin(t) * d * k, q(u)) for t in a] for u, d, w in G], ['foregrip'] * 13 + ['footcap'] * 2, parts=[(0, n // 2, 1.0), (n // 2, n, 1.0)]); sh.cap(o, I[-1], 'footcap', DOWN, .7); sh.cap(o, I[0], 'foregrip', UP, .3)
    for s in (1, -1): sh.box(o, (s * .058, y - .105, top - .030), (s * .086, y + .105, top + .040), 'foregrip', .006, 'x', seg=1)
    sh.turned(o, [(0, .024), (.010, .024), (.014, .019)], 'screw', (.085, y, top + .004), RIGHT, 12, caps=(False, True))

def padded_stock(o, m, y0, y1, top=.110, low=-.140, step=.405, foot=.245, tail=-.010, curve=.085):
    """A sleeve with two round boxes along its sides, a web that slopes down to the toe, and a big rounded rubber pad. y0 its front, y1 its back end; top above the bore."""
    B = m.B; zt = B + top; f = sh.through('x'); by = y1 + .165                                  # where the pad begins
    sh.prism(o, sh.rounded([(-.055, step), (.055, step), (.122, B - .120), (.126, B - .030), (.108, zt - .010), (.050, zt), (-.050, zt), (-.108, zt - .010), (-.126, B - .030), (-.122, B - .120)], (0, 0, .05, .06, .05, .04, .04, .05, .06, .05), 3), sh.through('y'), sh.soft_edge(by + tail, y0, .012, seg=1), 'stock', longest=.30, dens=1.05)
    P = [(y0 - .02, B - .09), (y0 - .03, step + .02), (y0 - .150, step + .004), (y0 - .170, foot + .04), (y0 - .170, foot), (y0 - .50, foot - .002), (y1 + .395, low + .030), (by, low + .015), (by, B - .09)][::-1]
    k = o.mark(); T = sh.Hole(sh.rounded([(by + .045, low + .080), (by + .150, low + .080), (by + .400, foot + .020), (by + .400, foot + .075), (by + .045, foot + .075)], .022, 2), 0, .014, 'stock', 'stock', .9)
    sh.prism(o, sh.rounded(P, (0, 0, .015, .03, 0, .012, .03, .03, 0)[::-1], 2), side(1), [(0, 0), (0, .066), (.010, .075)], 'stock', [T], 1.0, caps=(False, True), longest=.6, side_dens=.8); sh.mirror(o, k)
    # the lever below the tube
    sh.prism(o, sh.rounded([(y0 - .185, foot + .03), (y0 - .185, foot - .008), (y0 - .400, foot - .012), (y0 - .400, foot + .03)], 0, 2), f, sh.soft_edge(-.048, .048, .005, seg=1), 'lever')
    # the pad: round behind, thick, with grooves; a collar in front of it; the loop on top
    bow = lambda z: y1 + curve * ((z - (B - .24)) / .46) ** 2; zz = np.linspace(low + .010, zt + .012, 9); R = [(by + .035, low + .010)] + [(bow(z), z) for z in zz] + [(by + .035, zt + .012)]
    sh.prism(o, sh.rounded(R, (.032, .03, *([0] * 7), .03, .032), 3), f, sh.soft_edge(-.118, .118, .030, seg=3), 'pad', longest=.5, dens=1.15)
    sh.prism(o, sh.rounded([(by + .020, low + .014), (by + .058, low + .014), (by + .058, zt + .020), (by + .020, zt + .020)], .006, 2), f, sh.soft_edge(-.126, .126, .010, seg=1), 'collar', longest=.5)
    sh.prism(o, sh.rounded([(by - .055, zt - .005), (by + .085, zt - .005), (by + .050, zt + .070), (by - .010, zt + .070)], (0, 0, .02, .02), 3), f, sh.soft_edge(-.022, .022, .005, seg=1), 'collar', [sh.Hole(sh.circle(.0165, 8) + (by + .018, zt + .036), 0, pid='slot')])
    for s in (1, -1): dome(o, (s * .125, y0 - .060, B - .030), (s, 0, 0), .0150, .005, 8)
def grip_s():
    """The one that swings back below and forward at its foot, without a gap under the guard."""
    return [((.040, .400), (.355, .290), .070, .05, .05), ((.018, .300), (.330, .200), .073, .066, .055), ((.014, .215), (.290, .110), .077, .070, .055), ((-.018, .110), (.248, .040), .081, .074, .055), ((-.076, .020), (.230, -.040), .083, .076, .055), ((-.130, -.055), (.224, -.112), .084, .076, .050),
            ((-.174, -.130), (.172, -.180), .084, .076, .055), ((-.208, -.215), (.136, -.260), .085, .076, .056), ((-.232, -.375), (.114, -.402), .087, .076, .056), ((-.232, -.392), (.112, -.416), .081, .070, .052)]

# ── what the M16A4, the short rifle with the folding sights and the long slim one brought (24 Dec) ──────────────────────
def fixed_stock(o, m, y0, y1, top=.080, front=.360, toe=(-1.560, -.055), waist=(.108, .092), butt=(.112, .118, .088)):
    """The full stock: one hollow shape round the tube, wider and deeper to its end, a plate with a trapdoor on it. top: its upper edge above the bore; front: how low it begins; toe: where its lower edge ends;
    waist: half its width in front (middle, foot); butt: half its width behind (top, middle, foot)."""
    B = m.B; zt = B + top; ye = y1 + .058; back = lambda z: y1 + .010 * max(0, (z - .30) / .37) ** 3 + .075 * max(0, (.36 - z) / .42) ** 1.7          # the plate's bow, seen from the side
    def ring(y, ins=0.0, bowed=0.0):
        t = (y0 - y) / (y0 - ye); u = min(1, max(0, (y0 - .03 - y) / .30)); u = u * u * (3 - 2 * u); zb = float(np.interp(-y, (-y0, -toe[0] - .10, -toe[0]), (front, toe[1] + .020, toe[1]))) if y > toe[0] else toe[1] + .004
        wt = waist[0] * .80 * (1 - t) + butt[0] * .86 * t; wm = waist[0] * (1 - t) + butt[1] * t; wb = waist[1] * (1 - t) + butt[2] * t - .012 * math.sin(math.pi * t); zm = zt - .075 - .06 * t
        e = [(wb + (wm - wb) * v - ins, zb + (zm - zb) * v) for v in (.36, .68)]; L = sh.rounded([(-wb + ins, zb + ins), (wb - ins, zb + ins), *e, (wm - ins, zm), (wt - ins, zt - ins), (-wt + ins, zt - ins), (-wm + ins, zm), *[(-x, z) for x, z in e[::-1]]], (.050, .050, 0, 0, 0, .058, .058, 0, 0, 0), 4)
        return [(x, y + bowed * (back(z) + .056 - ye), z) for x, z in L]
    ys = [(y0, .012), (y0 - .010, 0), (-.36, 0), (-.88, 0), (toe[0] + .10, 0), (toe[0] + .02, 0), (ye, 0)]; G = [ring(y, i, 1.0 if y == ye else .55 if y == toe[0] + .02 else 0) for y, i in ys]; K = len(G[0]); q = K // 4
    I = sh.grid(o, G, 'stock', parts=[(0, K // 2, 1.0), (K // 2, K, 1.0)]); sh.cap(o, I[0], 'stock', FRONT, .7); sh.cap(o, I[-1], 'stock', BACK, .2)
    # the plate: rubber-hard, bowed, a groove between it and the stock
    r = ring(ye, .001); L = np.array([(x, z) for x, _, z in r]); sh.prism(o, L, lambda a, b, h: A(a, back(b) + .060 - h, b), sh.soft_edge(.004, .060, .012, seg=1), 'buttplate', dens=1.35, longest=.8)
    # the trapdoor with its hinge pin above and the latch's round button, two screws
    f = lambda a, b, h: A(a, back(b) - h, b)
    sh.prism(o, sh.rounded([(-.056, .115), (.056, .115), (.056, .220), (.056, .320), (.056, .430), (-.056, .430), (-.056, .320), (-.056, .220)], (.030, .030, 0, 0, .012, .012, 0, 0), 3), f, [(-.002, -.003), (0, .0030), (.003, .0060)], 'trapdoor', [sh.Hole(sh.circle(.0190, 8) + (0, .168), 0, .0055, 'slot', 'slot', 1.0)], caps=(False, True), dens=1.6)
    sh.turned(o, [(-.004, .0135), (.0035, .0125)], 'latchpin', f(0, .168, -.001), BACK, 8, caps=(False, True), dens=1.4)
    sh.turned(o, [(-.050, .0095), (.050, .0095)], 'latchpin', f(0, .440, .0015), RIGHT, 6, dens=1.2)
    for z in (.560, .040): sh.turned(o, [(-.004, .0215), (.0040, .0215), (.0065, .0180)], 'screw', f(0, z, 0), A(0, -1, -.05 if z > .3 else -.35), 10, caps=(False, True), dens=1.4)
    # the swivel in its bed under the toe, folded back
    zs = lambda y: float(np.interp(-y, (-y0, -toe[0] - .10, -toe[0]), (front, toe[1] + .020, toe[1]))); d = A(0, -1.0, (zs(-1.40) - zs(-1.10)) / .30); d /= np.linalg.norm(d); c = A(0, -1.290, zs(-1.290)); nn = A(0, d[2], -d[1]) * -1
    for x in (-.034, .034): sh.box(o, c + A(x - .010, 0, 0) - d * .014 - nn * .008, c + A(x + .010, 0, 0) + d * .014 + nn * .022, 'swivelbed', 0, 'x', dens=.8)
    q = [c + RIGHT * A(1, 1, 1) * x + d * u + nn * .0135 for x, u in ((-.030, .0), (-.058, .018), (-.058, .115), (-.040, .132), (.040, .132), (.058, .115), (.058, .018), (.030, .0))]; sh.tube(o, q, .0095, 'swivel', 4, closed=True, dens=.9)

def slotted_guard(o, m, y0, y1, n=11, half=.166, top=.142, low=-.162, flank=(-.036, .052), slot=(.0240, .0205), oval=(.0420, .0455), rail_h=.038, pitch=.0625, nose=.055, under=1.6):
    """A guard with a rail above and below and a smooth heat cover on each flank: over the cover a row of slots, under it a row of big slanted ovals, behind them the round shield. y0 its back, y1 its front end; all heights above the bore; nose: how far its lower front edge is cut back."""
    B = m.B; a, b = flank; t0, w0 = .076, .013; at = (0, 0, B); s0, s1 = y0 + .068, y1 - .080; p = (s1 - s0) / n; ys = [s0 + (i + .5) * p for i in range(n)]
    cutz = lambda z: nose * max(0, (B - .02 - z) / .14)                                                               # the front end slants back below
    for s in (1, -1):
        for (xa, za), (xb, zb), kind, w in (((half, b), (t0, top), 0, 'slotedge'), ((half, a), (t0, low), 1, 'ovaledge')):
            d = A(xb - xa, 0, zb - za); q = np.linalg.norm(d); d /= q; nn = A(abs(d[2]), 0, abs(d[0]) * (1 if zb > za else -1)); f = lambda u, v, h, s=s, d=d, nn=nn, xa=xa, za=za: (A(xa, u, B + za) + d * v + nn * h) * A(s, 1, 1)
            H = [sh.Hole((np.array([((oval[0] + .006) * math.cos(g) - .55 * oval[1] * math.sin(g), oval[1] * math.sin(g)) for g in np.arange(8) * math.pi / 4 + .39]) if kind else np.array([((slot[0] + slot[1] * .8) * math.cos(g), slot[1] * math.sin(g)) for g in np.arange(8) * math.pi / 4 + .39])) + (y, q * (.44 if kind else .50)), 0, pid=w, dens=.85) for y in ys]
            sh.prism(o, [(y0 + .004, 0), (y1 - .004 - cutz(B + za), 0), (y1 - .004 - cutz(B + zb), q), (y0 + .004, q)], f, [(0, -.030), (0, 0)], 'rguard', H, 1.1, caps=(False, True), side_dens=.3)
    L = [(t0, low), (half, a), (half, b), (t0, top), (-t0, top), (-half, b), (-half, a), (-t0, low)]
    for i, u in ((0, 0), (1, 1), (3, 3), (5, 5), (7, 7)):                                                            # the flat strips between: flanks, above, below
        if i == 0: continue
        (xa, za), (xb, zb) = L[i], L[(i + 1) % 8]; o_ = A(xa + xb, 0, za + zb) if i in (1, 5) else A(0, 0, za); sh.grid(o, [[A(xa, y0 + .004, B + za), A(xb, y0 + .004, B + zb)], [A(xa, y1 - .004 - cutz(B + za), B + za), A(xb, y1 - .004 - cutz(B + zb), B + zb)]], 'rguard', closed=False, out=o_ * A(1, 0, 1) if i not in (1, 5) else A(xa, 0, 0), dens=1.1)
    for y, d, e in ((y0 + .004, BACK, -.004), (y1 - .004, FRONT, .004)):                                              # both ends: a broken edge, a wall, the round opening
        g = lambda k, dy, y=y: [A(x * k, y + dy - (cutz(B + z) if d is FRONT else 0), B + z * k) for x, z in L]; r_ = .100; hole = lambda dy: [A(r_ * x / math.hypot(x, z), y + dy, B + r_ * z / math.hypot(x, z)) for x, z in L]
        sh.grid(o, [g(1, 0), g(.965, e), hole(e)], 'rguard', out=d, plane=(A(1, 0, 0), A(0, 0, 1)), dens=.8)
    sh.turned(o, [(y0 + .003, .124), (y1 - .062, .124)], 'shield', at, FRONT, 12, caps=(False, False), dens=.4); sh.grid(o, [[A(.108 * math.cos(q), y, B + .108 * math.sin(q)) for q in np.arange(8) * math.pi / 4] for y in (y0 + .010, y1 - .010)], 'inside', inward=True, dens=.25)
    for s in (1, -1):                                                                                                  # the cover: a long smooth shell that stands out a little, screwed on at both ends
        z = B + (a + b) / 2; g = lambda u, v, h, s=s: A(s * (half + h), u, v)
        sh.prism(o, sh.stadium((y0 + .10, z), (y1 - .10, z), (b - a) * .42, 3), g, [(0, -.004), (0, .0085), (.006, .0125)], 'cover', caps=(False, True), dens=1.05, longest=1.0)
        for y in (y0 + .040, y1 - .045): dome(o, (s * half, y, z), (s, 0, 0), .0185, .006, 7, 'screw', dens=1.3)
    rail(o, lambda u, v, h: A(v, y0 + .050 + u, B + top - .003 + h), y1 - y0 - .080, .124, rail_h, pitch, deep=.022, pid='rail', dens=.95)
    rail(o, lambda u, v, h: A(v, y0 + .055 + u, B + low + .003 - h), y1 - y0 - .190, .124, rail_h * .75, pitch * under, slot=.044 * under / 1.6, deep=.018, pid='rail', dens=.5)

def frame_sight(o, m, y0, y1, top, r=.050, post=None, beam=(.062, .100), lift=0.0):
    """The front sight as an open frame: a slender slanted leg, an upright one in front, a beam between them, a long window between beam and barrel, a band at each end. y0 its back, y1 its front, top the ears' tips, beam: from where to where above the bore."""
    B = m.B; f = sh.through('x'); zb, zt = B + beam[0], B + beam[1]; h = B + r - .010
    P = [(y0, h), (y1 - .002, h), (y1 - .014, top - .050), (y1 - .098, top - .058), (y1 - .118, top - .072 + lift), (y0 - .034, zt + .044 + lift), (y0 - .034, zt + .022), (y0, zt - .004)]
    H = [(y0 + .024, zt + .010), (y1 - .046, zt + .010), (y1 - .052, top - .118), (y1 - .070, top - .110), (y1 - .098, top - .092 + lift * .6)]; W = [(y0 + .040, h + .022), (y1 - .078, h + .022), (y1 - .078, zb), (y0 + .040, zb)]
    sh.prism(o, sh.rounded(P, (0, 0, .004, .01, .02, .008, .008, 0), 2), f, sh.soft_edge(-.031, .031, .007, seg=1), 'sightbase', [sh.Hole(sh.rounded(H, (.010, .012, .008, .010, .012), 2), .005, dens=.9), sh.Hole(sh.rounded(W, .010, 2), .004, dens=.8)], 1.15, longest=.5)
    for y, w in ((y0 + .020, .030), (y1 - .036, .036)):
        sh.turned(o, [(y - w, r - .003), (y - w + .006, r + .014), (y + w - .006, r + .014), (y + w, r - .003)], 'sightbase', (0, 0, B), FRONT, 12, caps=(False, False), dens=1.0)
        for s in (1, -1): dome(o, (s * (r * .70), y, B - r * .92), (s, 0, 0), .0115, .009)
    for s in (1, -1): sh.prism(o, sh.rounded([(y1 - .084, top - .062), (y1 - .012, top - .062), (y1 - .018, top - .012), (y1 - .034, top + .002), (y1 - .060, top)], (0, 0, .01, .01, .01), 2), lambda a, b_, h_, s=s: A(s * (.0195 + (b_ - top + .055) * .22 + h_), a, b_), [(0, 0), (0, .0135)], 'sightbase', dens=1.2)
    t = post or top - .02; c = y1 - .046; sh.turned(o, [(top - .066, .0160), (top - .050, .0160), (top - .047, .0095), (t, .0080)], 'post', (0, c, 0), UP, 6, caps=(False, True), dens=1.3)

def grip_waves():
    """A hand-filling one with waves for the fingers down its front."""
    return [((.098, .365), (.385, .262), .072, .05, .05), ((.088, .255), (.352, .152), .077, .066, .052), ((.050, .162), (.308, .062), .081, .070, .050), ((.018, .106), (.262, .018), .084, .074, .050), ((-.010, .060), (.250, -.024), .085, .076, .050), ((-.044, .004), (.264, -.080), .085, .076, .046), ((-.070, -.037), (.206, -.116), .084, .076, .052),
            ((-.100, -.088), (.180, -.158), .084, .076, .052), ((-.134, -.144), (.184, -.214), .085, .076, .046), ((-.160, -.184), (.138, -.250), .085, .076, .052), ((-.196, -.238), (.112, -.306), .086, .076, .054), ((-.246, -.264), (.086, -.348), .086, .074, .054), ((-.246, -.282), (.064, -.364), .079, .068, .050)]

def pull_loop(o, m, M, s0, over=.006, long=.245, loop=.215, th=.0290, legs=(.072, -.050), wide=.050, bow=7):
    """The rubber boot over a magazine's foot with a strap to pull it out by. M: what magazine() gave back; s0: where on the way down the boot begins; loop: how far the strap hangs below."""
    hw, hd = M.half; t = .013; L = sh.rect(2 * (hw + t), 2 * (hd + t), .030, 3)
    sh.prism(o, L, lambda x, f, h: M.put(s0 + h, x, f), [(t - .001, -.002), (.004, 0), (0, .006), (0, long - .014), (.005, long - .004), (.014, long)], 'boot', dens=1.15, longest=.6)
    for s in (1, -1):                                                                                                   # the D shaped field in its side, and a rim over it
        f = M.side(s); D = [(s0 + .020, -.130), (s0 + .020, .130)] + [(s0 + .062 + .118 * math.cos(q), .138 * math.sin(q)) for q in np.linspace(1.35, -1.35, bow)]; sh.prism(o, D, lambda a, b, h: f(a, b, h + t), [(-.004, -.003), (0, .0045), (.006, .0085)], 'bootfield', caps=(False, True), dens=1.15)
    e = s0 + long; a, b = legs                                                                      # a thick strap: from the side one sees its two legs and a narrow gap
    q = [(e - .012, a + .004), (e + loop * .55, a + .006), (e + loop - .061, a), (e + loop - .018, a - .018), (e + loop, (a + b) / 2), (e + loop - .018, b + .018), (e + loop - .061, b), (e - .012, b)]
    pts = np.array([M.put(u, 0, f)[1:] for u, f in q]); w = wide; tn = np.gradient(pts, axis=0); tn /= np.linalg.norm(tn, axis=1)[:, None]; nn = np.stack([-tn[:, 1], tn[:, 0]], 1); sec = [(w, 0), (w - .010, th), (-w + .010, th), (-w, 0), (-w + .010, -th), (w - .010, -th)]
    sh.grid(o, [[A(x, *(pts[i] + nn[i] * v)) for x, v in sec] for i in range(len(pts))], 'strap', dens=1.05)

def tube_stock(o, m, y0, y1, low=-.100, top=.087):
    """The sloping one with a round box along each flank, an open strut behind and the wavy lever below. y0 its front, y1 its back end; top above the bore."""
    B = m.B; zt = B + top; f = sh.through('x'); by = y1 + .150
    R = [(.050, .388), (.128, .398), (.166, .436), (.168, .496), (.140, .548), (.106, .582), (.100, zt - .040), (.062, zt)]; L = sh.rounded(R + [(-x, z) for x, z in R[::-1]], (0, .03, .035, .035, .035, .02, .04, .04) + (.04, .04, .02, .035, .035, .035, .03, 0), 2)
    sh.prism(o, L, sh.through('y'), sh.soft_edge(by - .01, y0, .016, seg=2), 'stock', longest=.34, dens=1.1)
    for s in (1, -1): sh.turned(o, [(-.02, .050), (.010, .050), (.016, .043)], 'tubecap', (s * .108, y0, .470), FRONT, 12, caps=(False, True), dens=1.1)
    # the strut: a web with three openings one can look through
    P = [(by, .40), (by, low + .012), (by + .050, low + .012), (-1.095, .122), (-1.040, .162), (-.985, .225), (-.905, .330), (-.440, .330), (-.400, .40)]
    H = [sh.Hole(sh.stadium((-1.295, .302), (-1.045, .302), .0200, 3), 0, pid='webhole', dens=.7), sh.Hole(sh.circle(.0440, 12) + (-1.232, .172), .004, pid='webhole', dens=.8), sh.Hole(sh.stadium((-1.352, .075), (-1.352, .235), .0165, 3), 0, pid='webhole', dens=.7)]
    sh.prism(o, sh.rounded(P, (0, 0, .02, .012, 0, 0, .02, .02, 0), 2), f, sh.soft_edge(-.046, .046, .008, seg=1), 'stock', H, 1.0, longest=.6, side_dens=.8)
    Q = [(-1.052, .160), (-1.048, .096), (-.998, .096), (-.812, .226), (-.752, .228), (-.748, .184), (-.688, .184), (-.680, .224), (-.605, .246), (-.500, .248), (-.436, .280), (-.408, .350), (-.56, .358), (-.838, .350)]
    sh.prism(o, sh.rounded(Q, (.012, .014, .014, .03, .01, .008, .008, .01, .02, .02, .015, .012, 0, .03), 2), f, sh.soft_edge(-.060, .060, .008, seg=1), 'lever', dens=1.0, longest=.5, side_dens=.8)
    for s in (1, -1):
        for y, z in ((-.486, .312), (-.722, .288)): dome(o, (s * .060, y, z), (s, 0, 0), .0145, .005, 7, 'pin')
    # the plate in front of the pad and the pad: thick, round at both ends
    S = [(.058, low), (.074, .16), (.118, .44), (.122, zt - .075), (.078, zt + .004)]; S = sh.rounded(S + [(-x, z) for x, z in S[::-1]], (.04, 0, .03, .055, .055, .055, .055, .03, 0, .04), 3)
    sh.prism(o, S, sh.through('y'), [(0, by + .038), (0, by - .044)], 'stock', caps=(True, False), dens=.9, longest=.6)
    sh.prism(o, S, lambda a, b, h: A(a, by - .038 - h, b), [(.002, 0), (0, .058), (.010, .086), (.030, .104), (.052, .1115)], 'pad', caps=(False, True), dens=1.25, longest=.7)

def grip_slim():
    """The straight one with a tang behind and a flat plate for its foot."""
    return [((-.050, .402), (.342, .300), .066, .05, .05), ((-.052, .372), (.336, .268), .070, .050, .050), ((-.006, .306), (.334, .204), .074, .060, .052), ((.018, .236), (.328, .140), .077, .066, .052), ((.010, .160), (.300, .080), .080, .070, .052),
            ((-.030, .072), (.262, .004), .082, .072, .052), ((-.086, -.018), (.206, -.122), .083, .072, .052), ((-.140, -.112), (.158, -.222), .084, .072, .052), ((-.188, -.192), (.122, -.304), .086, .072, .052), ((-.197, -.206), (.118, -.318), .092, .076, .056), ((-.196, -.220), (.112, -.336), .088, .070, .052)]

def ribbed_magazine(o, m, slope=.135, window=(.455, .880, -.058), rows=(.50, .635, .770, .905), gap=.016, edge=(.012, .014)):
    """The polymer one: inside the well as slim as the pressed one, below it a thicker shell with raised fields, notches down its back, a long narrow window on each side and a broad foot. slope: how the well's mouth runs; window: from, to, how far behind the middle."""
    M = magazine(o, m, ribs=0, spine=False, foot_h=.02); hw, hd = M.half; y, deep, wide, long, *_ = m.MAG; top = m.B + m.SPLIT + m.LIPS; t, tf = .012, .024; s0 = top - m.WZ + .012
    sec = sh.rect(2 * (hw + t), 2 * (hd + tf), .026, 3); ss = np.linspace(s0 + .02, long - .004, 6); G = [[M.put(s0 - slope * f, x * .93, f * .97) for x, f in sec]] + [[M.put(s - slope * f * max(0, 1 - i / 3), x, f) for x, f in sec] for i, s in enumerate(ss)]; K = len(sec); sh.grid(o, G, 'mag', parts=[(0, K // 2, 1.1), (K // 2, K, 1.1)])
    foot = sh.rect(2 * (hw + t) + .022, 2 * (hd + tf) + .034, .030, 3); sh.prism(o, foot, lambda x, f, h: M.put(long - .012 + h, x, f + .004), sh.soft_edge(0, .050, .008, seg=1), 'magfoot', dens=1.0)
    c = list(rows); a0, a1, wb = window
    for s in (1, -1):
        f = M.side(s); g = lambda a, b, h: f(a, b, h + t)
        for i in range(len(c) - 1): sh.prism(o, sh.rounded([(c[i], wb + .034), (c[i + 1] - gap, wb + .034), (c[i + 1] - gap, hd + tf - edge[1]), (c[i], hd + tf - edge[1])][::1], .010, 2), g, [(-.003, -.007), (.002, .0055)], 'magfield', caps=(False, True), dens=1.1)      # the fields in front
        for i in range(len(c) - 1): sh.prism(o, sh.rounded([(c[i], -hd - tf + edge[0]), (c[i + 1] - gap, -hd - tf + edge[0]), (c[i + 1] - gap, wb - .034), (c[i], wb - .034)], .008, 2), g, [(-.003, -.007), (.002, .0045)], 'magfield', caps=(False, True), dens=1.0)
        W = sh.stadium((a0, wb), (a1, wb), .0165, 4); sh.prism(o, sh.stadium((a0, wb), (a1, wb), .0255, 4), g, [(-.002, -.007), (.002, .0075)], 'magrim', [sh.Hole(W, 0, .0062, 'magwindow', 'magwindow', 1.2)], caps=(False, True), dens=1.1)
    return M

def folding_rear(o, m, y, aim, zr=None, ring=.0265, flat=False):
    """A small ring on a leaf that stands up out of its foot on the rail, the round wheel at its right side."""
    zr = m.B + m.RAIL if zr is None else zr; f = sh.through('x')
    P = [(y - .150, zr - .010), (y + .175, zr - .010), (y + .175, zr + .032), (y + .150, zr + .066), (y - .118, zr + .066), (y - .150, zr + .020)]
    if flat: sh.prism(o, sh.rounded(P, (0, 0, .02, .02, .02, .02), 2), f, sh.soft_edge(-.074, .074, .008, seg=1), 'foldbase', dens=1.4, longest=.5)
    else: sh.prism(o, sh.rounded([(y - .185, zr - .010), (y + .165, zr - .010), (y + .165, zr + .042), (y + .125, zr + .078), (y + .060, zr + .088), (y - .010, zr + .072), (y - .040, zr + .050), (y - .130, zr + .050), (y - .185, zr + .024)], (0, 0, .02, .03, .03, .02, .02, .02, .02), 2), f, sh.soft_edge(-.074, .074, .008, seg=1), 'foldbase', dens=1.4, longest=.5)
    for s in (1, -1): sh.prism(o, sh.rounded([(s * .050, zr + .004), (s * .050, zr - .040), (s * .078, zr - .040), (s * .092, zr - .020), (s * .092, zr + .012), (s * .07, zr + .026)][::s], 0, 2), sh.through('y'), sh.soft_edge(y - .165, y + .145, .005, seg=1), 'foldbase', dens=1.0)
    sh.turned(o, [(0, .0470), (.026, .0470), (.032, .0400)], 'foldknob', (.070, y + .080, zr + .044), RIGHT, 18, caps=(flat, True), dens=1.4, flute=lambda a, q: .94 if (a % 40) < 16 and q < .028 else 1.0); sh.turned(o, [(.030, .0175), (.037, .0165)], 'foldpin', (.070, y + .080, zr + .044), RIGHT, 8, caps=(False, True), dens=1.3); sh.turned(o, [(-.002, .0240), (.009, .0225)], 'foldpin', (-.074, y + .080, zr + .044), LEFT, 10, caps=(False, True), dens=1.3)
    dome(o, (-.092, y - .070, zr - .012), LEFT, .0190, .010, 7, 'foldpin')
    # the leaf: two cheeks that hold it, then the arm that widens into the ring
    for s in (1, -1): sh.prism(o, sh.rounded([(y - .034, zr + .040), (y + .038, zr + .040), (y + .034, aim - .062), (y + .010, aim - .046), (y - .022, aim - .050), (y - .034, aim - .074)], (0, 0, .015, .01, .01, .01), 2), side(s, .026), [(0, 0), (0, .016), (.003, .019)], 'foldleaf', caps=(True, True), dens=1.3)
    R = ring + .0125; t = np.radians(np.linspace(-62, 242, 17)); L = np.r_[[(-.028, zr + .050), (.028, zr + .050), (.024, aim - .050)], np.stack([R * np.cos(t), aim + R * np.sin(t)], 1), [(-.024, aim - .050)]]
    sh.prism(o, L, sh.through('y'), sh.soft_edge(y - .012, y + .012, .0035, seg=1), 'foldleaf', [sh.Hole(sh.circle(ring, 20) + (0, aim), 0, pid='ring', dens=1.2)], 1.8)

def folding_front(o, m, y, aim, top, y0, y1, zr=None):
    """The front one on a block of its own: a foot on the rail, the upright housing with two ears and the post between them. y: the housing's middle; y0, y1: the foot's ends."""
    zr = m.B + m.RAIL if zr is None else zr; f = sh.through('x')
    sh.prism(o, sh.rounded([(y0, zr - .010), (y1, zr - .010), (y1, zr + .034), (y1 - .040, zr + .056), (y + .045, zr + .062), (y - .10, zr + .054), (y0 + .030, zr + .050), (y0, zr + .028)], (0, 0, .015, .02, .02, .02, .015, .012), 2), f, sh.soft_edge(-.076, .076, .008, seg=1), 'foldbase', dens=1.2, longest=.5)
    for s in (1, -1): sh.prism(o, sh.rounded([(s * .050, zr + .004), (s * .050, zr - .040), (s * .078, zr - .040), (s * .092, zr - .020), (s * .092, zr + .012), (s * .07, zr + .026)][::s], 0, 2), sh.through('y'), sh.soft_edge(y0 + .020, y1 - .020, .005, seg=1), 'foldbase', dens=.9)
    sh.turned(o, [(-.050, .0165), (.090, .0165)], 'foldpin', (0, y + .010, zr + .038), RIGHT, 8, dens=1.0); dome(o, (.090, y0 + .075, zr - .010), RIGHT, .0190, .012, 7, 'foldpin'); dome(o, (-.092, y0 + .075, zr - .010), LEFT, .0190, .006, 7, 'foldpin')
    zb = aim - .075; sh.prism(o, sh.rounded([(-.040, zr + .040), (.040, zr + .040), (.036, zb), (-.036, zb)], (0, 0, .006, .006), 2), sh.through('y'), sh.soft_edge(y - .034, y + .036, .005, seg=1), 'foldleaf', dens=1.3)
    for s in (1, -1): sh.prism(o, sh.rounded([(y - .034, zb - .010), (y + .036, zb - .010), (y + .034, top - .008), (y + .024, top), (y - .022, top), (y - .032, top - .010)], (0, 0, .004, .004, .004, .004), 2), lambda a, b, h, s=s: A(s * (.0215 + (b - zb) * .16 + h), a, b), [(0, 0), (0, .0130)], 'foldleaf', dens=1.4)
    sh.turned(o, [(zb - .004, .0150), (zb + .012, .0150), (zb + .016, .0095), (aim, .0082)], 'post', (0, y, 0), UP, 8, caps=(False, True), dens=1.5)

def slim_gas(o, m, y0, y1, r=.049, up=.122):
    """The gas block before a slim guard: a collar round the barrel, over it the tube of the piston with its slotted end, below a lug with a hole."""
    B = m.B; sh.prism(o, sh.rounded([(-.066, B - .084), (.066, B - .084), (.070, B + .02), (.042, B + up + .030), (-.042, B + up + .030), (-.070, B + .02)], (.02, .02, .02, .025, .025, .02), 2), sh.through('y'), sh.soft_edge(y0, y0 + .092, .008, seg=1), 'gasblock', dens=1.0)
    sh.turned(o, [(y0 + .080, .0360), (y1 - .070, .0360), (y1 - .066, .0320), (y1, .0320)], 'regulator', (0, 0, B + up), FRONT, 14, bore=[(y1, .017), (y1 - .025, .015)], bore_pid='slot', caps=(False, True), flute=lambda a, y: .84 if y > y1 - .040 and (a % 90) < 26 else 1.0, dens=1.1)
    sh.turned(o, [(y0 + .086, r + .006), (y1 - .004, r + .006), (y1 + .004, r - .001)], 'gasblock', (0, 0, B), FRONT, 16, caps=(False, False), dens=1.0)
    sh.prism(o, sh.rounded([(y1 - .100, B - r + .006), (y1 - .008, B - r + .006), (y1 - .014, B - .116), (y1 - .064, B - .116)], (0, 0, .012, .012), 2), sh.through('x'), sh.soft_edge(-.020, .020, .005, seg=1), 'gasblock', [sh.Hole(sh.circle(.0120, 8) + (y1 - .040, B - .088), 0, pid='slot')])
    for s in (1, -1): dome(o, (s * .069, y0 + .046, B - .012), (s, 0, 0), .0165, .009, 7, 'screw')

def lone_post(o, m, y, aim, top, r=.049, splay=.20):
    """A front sight that stands alone on the barrel: a clamp round it, a drum it turns on, a tall slender upright that parts into two ears round the post."""
    B = m.B; zd = B + r + .042
    sh.turned(o, [(y - .050, r - .002), (y - .046, r + .013), (y + .046, r + .013), (y + .050, r - .002)], 'postclamp', (0, 0, B), FRONT, 16, caps=(False, False), dens=1.1)
    sh.prism(o, sh.rounded([(-.030, B + r - .004), (.030, B + r - .004), (.030, zd), (-.030, zd)], 0, 2), sh.through('y'), [(0, y - .036), (0, y + .036)], 'postclamp', dens=.9)
    sh.turned(o, [(-.042, .034), (-.036, .042), (.036, .042), (.042, .034)], 'postclamp', (0, y, zd), RIGHT, 16, dens=1.1); sh.turned(o, [(-.050, .017), (.050, .017)], 'foldpin', (0, y, zd), RIGHT, 8, dens=1.1); dome(o, (r + .010, y, B - .024), (.9, 0, -.4), .0150, .009, 7, 'screw')
    z0 = aim - .085; sh.prism(o, sh.rounded([(-.026, zd + .020), (.026, zd + .020), (.0215, zd + .10), (.0240, z0), (-.0240, z0), (-.0215, zd + .10)], (0, 0, .01, .004, .004, .01), 2), sh.through('y'), sh.soft_edge(y - .0220, y + .0220, .005, seg=1), 'postbody', dens=1.4)
    for s in (1, -1): sh.prism(o, sh.rounded([(y - .0215, z0 - .008), (y + .0215, z0 - .008), (y + .0190, top - .006), (y + .0100, top), (y - .0100, top), (y - .0190, top - .006)], 0, 2), lambda a, b, h, s=s: A(s * (.0150 + (b - z0) * splay + h), a, b), [(0, 0), (0, .0105)], 'postbody', dens=1.5)
    sh.turned(o, [(z0 - .004, .0120), (z0 + .012, .0120), (z0 + .016, .0085), (aim, .0074)], 'post', (0, y, 0), UP, 8, caps=(False, True), dens=1.5)

def grip_s2():
    """The later one: a deep hollow for the web of the hand, a full belly, a flat foot with a small lip in front."""
    return [((-.010, .405), (.312, .300), .068, .05, .05), ((.016, .348), (.304, .262), .072, .062, .052), ((.043, .286), (.292, .206), .076, .068, .054), ((.054, .226), (.286, .146), .079, .072, .054), ((.043, .150), (.265, .080), .081, .073, .055), ((.007, .060), (.238, .004), .083, .075, .055),
            ((-.046, -.030), (.210, -.080), .084, .076, .055), ((-.096, -.120), (.177, -.155), .085, .076, .055), ((-.130, -.200), (.153, -.222), .086, .076, .055), ((-.150, -.284), (.146, -.290), .088, .076, .056), ((-.143, -.314), (.136, -.320), .083, .070, .052)]

# ── the surface ──────────────────────────────────────────────────────────────
# What the parts are made of. A dark rifle needs its darks apart: gray-black aluminum (upper, lower, handle), warm phosphate (barrel, front sight, pins), blue-black steel (screws, rod), flat black polymer, rubber.
WHITE, RED = (.60, .59, .55), (.46, .028, .020)
def _su():
    import surface as su, marks as mk
    return su, mk
def dimple(points, r, floor=.010):
    """Dark round holes that are too small to be modeled: in pins, in knobs."""
    su, mk = _su()
    def f(m, g, k):
        p, n = g.P[k], g.N[k]
        for q in points: d = np.linalg.norm(p - np.asarray(q, np.float32), axis=1); w = 1 - su.S(d, r * .82, r * 1.05); ring = su.S(d, r * .9, r * 1.15) * (1 - su.S(d, r * 1.25, r * 1.6)); m.c = su.mix(m.c, (.012, .011, .010), .92 * w); m.m *= 1 - .5 * w; m.r = su.mix(m.r, .75, w); m.h -= floor * .35 * w; m.c = su.mix(m.c, su.SILVER * .7, .30 * ring)
    return f
def slits(at, n, along, half, wide=.0036, axis=1):
    """A screwdriver's slot across a head: at its middle, along: (y, z) direction for a head on a flank."""
    su, mk = _su(); a = np.asarray(along, float); a /= np.linalg.norm(a)
    def f(m, g, k):
        p = g.P[k] - np.asarray(at, np.float32); u = p[:, 1] * a[0] + p[:, 2] * a[1]; v = -p[:, 1] * a[1] + p[:, 2] * a[0]; w = (1 - su.S(np.abs(v), wide * .7, wide * 1.3)) * (1 - su.S(np.abs(u), half, half * 1.15)) * (np.sign(n[0]) * g.N[k][:, 0] > .6); m.c = su.mix(m.c, (.010, .010, .010), .95 * w); m.r = su.mix(m.r, .8, w); m.m *= 1 - .6 * w; m.h -= .003 * w
    return f
def waves(y0, pitch, n, deep=.0070, half=.019, dark=.55, light=.30, axis=1):
    """Sharpens the ribs of a guard: a narrow dark valley, a flat crest with a rubbed shoulder."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k]; t = (p[:, axis] - y0) / pitch; d = np.abs(t - np.round(t)) * pitch; on = (t > -.4) & (t < n + .4); v = (1 - su.S(d, half * .25, half)) * on; sh_ = su.S(d, half * .8, half * 1.1) * (1 - su.S(d, half * 1.25, half * 1.9)) * on
        m.h -= deep * v; m.c = m.c * (1 - dark * v)[:, None]; m.c = su.mix(m.c, m.c * 2.1 + .010, light * sh_ * (.7 + .6 * su.nz(p, 12, 3, 811))); m.r = su.mix(m.r, .46, .5 * sh_)
    return f
def lines(axis, at, half=.0030, deep=.0025, dark=.7, where=None):
    """Cut grooves at places along an axis."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k]; d = np.min([np.abs(p[:, axis] - q) for q in at], 0); w = 1 - su.S(d, half * .6, half * 1.4); w = w * where(p, g.N[k]) if where else w; m.h -= deep * w; m.c = m.c * (1 - dark * w)[:, None]; m.r = su.mix(m.r, .7, .5 * w)
    return f
def words(items, where, size=(1.0, .6), deep=.0022, filled=None, worn=.3):
    """Letters struck into a face. items: (text, (u, v), height)."""
    su, mk = _su(); cv = mk.Canvas(-size[0] / 2, size[0] / 2, -size[1] / 2, size[1] / 2)
    for t, at, h in items: mk.text(cv, t, at, h, middle=True, w=h * .115, unsteady=.35)
    return mk.cut(cv, where, deep, .10, filled, worn), cv
def rubbed(at, r, to=(.30, .30, .305), much=.6, rough=.34, seed=7):
    """Where something has struck or rubbed for years: brass on the deflector, a thumb on a lever."""
    su, mk = _su()
    def f(m, g, k): p = g.P[k]; d = np.linalg.norm((p - np.asarray(at, np.float32)) / np.asarray(r, np.float32), axis=1); w = np.clip(1.25 - d + .55 * su.nz(p, 24, 4, seed), 0, 1); su.rub(m, g, k, w, to, rough, much, seed + 1)
    return f
def sooty(axis, a, b, much=.8, seed=5):
    su, mk = _su()
    def f(m, g, k): p = g.P[k]; su.soot(m, p, su.S(p[:, axis], a, b) * much * (.6 + .5 * su.nz(p, 13, 4, seed)))
    return f
def dusty(much=.5, tint=(.115, .100, .078), seed=31):
    """Dust that has settled where no hand comes, on what looks up and in corners."""
    su, mk = _su()
    def f(m, g, k): p, n = g.P[k], g.N[k]; w = np.clip((.80 - g.ao2[k]) * 1.1 + .20 * np.clip(n[:, 2], 0, 1) + .26 * su.nz(p, 11, 4, seed) - .08, 0, 1) * much; m.c = su.mix(m.c, tint, .5 * w); m.r = su.mix(m.r, .82, .7 * w); m.m *= 1 - .5 * w
    return f
def grip_grain(m_, rows=11):
    """The grip's checkered cheeks and the bars down its back and front."""
    su, mk = _su()
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; a = np.asarray((-.42, -.91), np.float32); u = p[:, 1] * a[0] + p[:, 2] * a[1]; v = p[:, 1] * -a[1] + p[:, 2] * a[0]; side_ = su.S(np.abs(n[:, 0]), .86, .97) * su.S(u, -.03, .0) * (1 - su.S(u, .30, .33)) * (1 - su.S(np.abs(v - .115), .098, .108))
        q = su.checker(u, v, .0185, 45, .70); m.h -= (.0040 * (1 - q) * side_).astype(np.float32); m.c = m.c * (1 - .45 * (1 - su.S(q, .1, .7)) * side_)[:, None]; m.c = su.mix(m.c, m.c * 1.9 + .012, .35 * su.S(q, .8, 1) * side_)
        back = su.S(-n[:, 1], .50, .75) * su.S(u, -.02, .02) * (1 - su.S(u, .31, .33)); t = su.near(u, .0230) / .0115; w = (1 - su.S(t, .25, .60)) * back; m.h -= (.0034 * w).astype(np.float32); m.c = m.c * (1 - .55 * w)[:, None]
    return f
def grain_frame(half=.0032, deep=.0036):
    """A molded groove round the grip's checkered field, so that the field ends where somebody meant it to."""
    su, mk = _su()
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; a = np.asarray((-.42, -.91), np.float32); u = p[:, 1] * a[0] + p[:, 2] * a[1] - .150; v = p[:, 1] * -a[1] + p[:, 2] * a[0] - .115; q = np.maximum(np.abs(u) - .167 + .03, 0), np.maximum(np.abs(v) - .108 + .03, 0); d = np.hypot(*q) + np.minimum(np.maximum(np.abs(u) - .137, np.abs(v) - .078), 0) - .03; w = (1 - su.S(np.abs(d), half * .7, half * 1.5)) * su.S(np.abs(n[:, 0]), .60, .80); m.h -= deep * w; m.c = m.c * (1 - .50 * w)[:, None]
    return f
def notches(y0, y1, centre, n, wide, r0, turn=0.0, deep=.006):
    """Notches round a ring, for a hook wrench or a thumb: dark cuts at even angles between two places along the gun, from radius r0 outward."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k]; a = np.degrees(np.arctan2(p[:, 2] - centre[2], p[:, 0])) - turn; step = 360 / n; q = np.hypot(p[:, 0], p[:, 2] - centre[2]); d = np.abs((a / step) - np.round(a / step)) * np.radians(step) * q; w = (1 - su.S(d, wide * .42, wide * .58)) * (p[:, 1] > y0) * (p[:, 1] < y1) * (q > r0); rim = su.S(d, wide * .5, wide * .62) * (1 - su.S(d, wide * .7, wide * .95)) * (p[:, 1] > y0) * (p[:, 1] < y1) * (q > r0)
        m.h -= deep * w; m.c = m.c * (1 - .80 * w)[:, None]; m.r = su.mix(m.r, .75, .7 * w); m.c = su.mix(m.c, su.SILVER * .6, .4 * rim)
    return f
def mag_skin(m_, seed, dent=True, to=(.42, .42, .41)):
    """What the well, the hand and the floor do to a magazine: long scratches along its top half, scuffed corners and foot, two shallow pressed steps, dirt beside its ribs."""
    su, mk = _su(); top = m_.B + m_.SPLIT
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; rng = np.random.default_rng(seed); c = int(min(su.area(g, k), 4) * 46); q = np.flatnonzero(p[:, 2] > m_.WZ - .16)
        if len(q): su.scratch_steel(m, p, n, su.scatter(rng, p[q], n[q], c, (.06, .30), (.0010, .0019), (.0001, .0005), (0, .10, -1), .06, .01), to, .55)
        for z, h in ((m_.WZ - .060, .0045), (m_.WZ - .085, .0030)): d = np.abs(p[:, 2] - z - (p[:, 1] - m_.MAG[0]) * .06); w = (1 - su.S(d, .0030, .0075)) * (np.abs(n[:, 0]) > .7); m.h -= h * w; m.c = m.c * (1 - .38 * w)[:, None]
        low = su.S(-p[:, 2], .42, .72) * (.4 + .6 * su.nz(p, 15, 4, seed + 3)); su.rub(m, g, k, np.clip(low, 0, 1) * np.clip(.25 + 1.6 * g.halo[k], 0, 1), to, .34, .7, seed + 5)
    return f
def edgy(lo=.14, hi=.46, to=(.46, .455, .44), rough=.30, much=1.0, seed=61):
    """Edges that hands, slings and lockers have rubbed bright, so that a dark part shows its shape on a small screen."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k]; v = su.nz(p, 17, 4, seed); e = su.S(g.edge[k] * (1 + .55 * v), lo, hi) * su.S(g.ao2[k], .38, .72) * (.55 + .45 * su.S(su.nz(p, 5, 3, seed + 1), -.5, .4)) * much; m.c = su.mix(m.c, to, e); m.r = su.mix(m.r, rough, .8 * e); m.m = su.mix(m.m, 1, e * (1.0 if min(to) > .2 else 0))
    return f
def pad_ribs(y1, zs, half=.0045, deep=.006, front=None):
    """Grooves round a rubber pad, bowed like its back."""
    su, mk = _su()
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; bow = .045 * (p[:, 0] / .118) ** 2; d = np.min([np.abs(p[:, 2] + bow - z) for z in zs], 0); w = (1 - su.S(d, half * .7, half * 1.5)) * (p[:, 1] < (front if front is not None else 9)); m.h -= deep * w; m.c = m.c * (1 - .65 * w)[:, None]
    return f
def honeycomb(y1, cell=.052, wall=.0055, deep=.008, where=None):
    """The back of a rubber butt: six-sided pits with walls between them."""
    su, mk = _su()
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; u, v = p[:, 0] / cell, p[:, 2] / cell; r = 3 ** .5
        a = np.stack([u - np.round(u), v - np.round(v / r) * r], 1); b = np.stack([u - .5 - np.round(u - .5), v - r / 2 - np.round((v - r / 2) / r) * r], 1); q = np.where(((a ** 2).sum(1) < (b ** 2).sum(1))[:, None], a, b); q = np.abs(q); d = (.5 - np.maximum(q[:, 0], q[:, 0] * .5 + q[:, 1] * r / 2)) * cell            # how far from the nearest wall's middle
        pit = su.S(d, wall * .55, wall * 1.05) * (su.S(-n[:, 1], .55, .80) if where is None else where(p, n)); m.h -= deep * pit; m.c *= (1 - .72 * pit)[:, None]; m.c = su.mix(m.c, m.c * 2.2 + .012, (1 - su.S(d, wall * .3, wall * .55)) * .5 * (su.S(-n[:, 1], .55, .80) if where is None else where(p, n)))
    return f
def zigzag(ya, yb, z0, z1, pitch, wall=.0060, deep=.010, colour=(.007, .007, .007)):
    """A strip of black three-cornered holes on a flank, with bars in a zigzag between them, from ya to yb along the gun."""
    su, mk = _su()
    def f(m, g, k):
        p, n = g.P[k], g.N[k]; u = (p[:, 1] - ya) / (yb - ya); t = np.abs((p[:, 2] - z0) / pitch % 1 * 2 - 1); s = 2 * abs(yb - ya) / pitch; d = np.abs(u - t) * abs(yb - ya) / (1 + s * s) ** .5; e = np.minimum(np.minimum(u, 1 - u) * abs(yb - ya), np.minimum(p[:, 2] - z0, z1 - p[:, 2])); w = su.S(np.minimum(d - wall * .5, e), 0, .0028) * (np.abs(n[:, 0]) > .6); m.c = su.mix(m.c, colour, .97 * w); m.h -= deep * w; m.r = su.mix(m.r, .85, w); m.m *= 1 - w
    return f
def seams(pairs, half=.0032, deep=.0035, face=0):
    """Where a molded thing is put together or stiffened: a thin groove along a line on a flank. pairs: ((y, z), (y, z))."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k][:, 1:]; w = np.zeros(len(p), np.float32)
        for a, b in pairs: a, b = np.asarray(a, np.float32), np.asarray(b, np.float32); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1); w = np.maximum(w, 1 - su.S(np.linalg.norm(p - a - t[:, None] * d, axis=1), half * .6, half * 1.5))
        w = w * (np.abs(g.N[k][:, face]) > .55); m.h -= deep * w; m.c = m.c * (1 - .62 * w)[:, None]
    return f
def calm(look, much=.15, where=None):
    """A thin sheet or a small tooth is all edge to the renderer and would be rubbed white all over: its edges count only so much."""
    def f(g, k):
        e, h = g.edge[k].copy(), g.halo[k].copy(); w = 1.0 if where is None else where(g.P[k], g.N[k]); q = (1 - w * (1 - much)).astype(np.float32) if where is not None else much; g.edge[k], g.halo[k] = e * q, h * q; m = look(g, k); g.edge[k], g.halo[k] = e, h; return m
    f.kind = getattr(look, 'kind', None); f.colour = getattr(look, 'colour', None); return f

# ── colours after a picture, and years of use (24 Dec: the owner's own pictures of the originals) ────────────────────────
def rgb(*c):
    """What a picture says (0..255) as the linear colour the painter wants."""
    c = np.asarray(c, float) / 255; return tuple(np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4))
def toned(colour, metal=None, rough=None, blot=.10, tint=(1.06, 1.0, .90), seed=71, spread=1.0):
    """First in `then`: the middle of the part becomes this colour (0..255), its grain and wear stay. metal: how much of a metal the skin is where it is whole. blot: slow, warm patches of age. spread: how strong the old light and dark stay."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k]; mid = np.maximum(np.median(m.c, 0), 1e-4); c = np.asarray(rgb(*colour), np.float32); q = m.c / mid; m.c = (c * (1 + (q - 1) * spread) if spread != 1 else c * q).astype(np.float32); v = su.nz(p, 5, 4, seed); v2 = su.nz(p, 21, 4, seed + 1); m.c *= (1 + blot * v + blot * .55 * v2)[:, None]; m.c = su.mix(m.c, m.c * np.asarray(tint, np.float32), su.S(su.nz(p, 3.5, 3, seed + 2), -.1, .8))
        if metal is not None: b = np.median(m.m); m.m = np.where(m.m > b, metal + (m.m - b) / max(1 - b, 1e-3) * (1 - metal), m.m * metal / max(b, 1e-3)).astype(np.float32)
        if rough is not None: m.r = (m.r + (rough - np.median(m.r))).astype(np.float32)
        np.clip(m.c, .002, 1, out=m.c)
    return f
def outlines(to=(158, 154, 132), lo=.10, hi=.36, much=.85, wide=.25, metal=.45, rough=.46, seed=67, spots=.45, where=None):
    """A thin pale line round every shape: the skin is through at each edge and corner, beside it a soft rubbed band with small flecks."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k]; v = su.nz(p, 26, 4, seed); w0 = 1.0 if where is None else where(p, g.N[k]); e = su.S(g.edge[k] * (1 + .45 * v), lo, hi) * (.62 + .38 * su.S(su.nz(p, 6, 3, seed + 1), -.5, .3)) * much * w0; h = su.S(g.halo[k], .05, .45) * su.S(v + .5 * su.nz(p, 70, 2, seed + 2), -.1, .7) * wide * w0; q = np.maximum(e, h); fl = su.S(su.nz(p, 55, 3, seed + 3) + 1.4 * g.halo[k], .95, 1.2) * spots * w0; q = np.maximum(q, fl)
        m.c = su.mix(m.c, rgb(*to), q); m.r = su.mix(m.r, rough, .8 * q); m.m = su.mix(m.m, metal, q)
    return f
def framed(pairs, to=(150, 148, 126), half=.0032, much=.8, face=0, seed=69, deep=.0):
    """Thin rubbed lines on a flank, from place to place: ((y, z), (y, z))."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k][:, 1:]; w = np.zeros(len(p), np.float32)
        for a, b in pairs: a, b = np.asarray(a, np.float32), np.asarray(b, np.float32); d = b - a; t = np.clip(((p - a) @ d) / (d @ d), 0, 1); w = np.maximum(w, 1 - su.S(np.linalg.norm(p - a - t[:, None] * d, axis=1), half * .6, half * 1.4))
        w = w * (np.abs(g.N[k][:, face]) > .55) * much * (.55 + .45 * su.S(su.nz(g.P[k], 24, 3, seed), -.4, .2)); m.c = su.mix(m.c, rgb(*to), w); m.r = su.mix(m.r, .5, .6 * w); m.h += deep * w
    return f
def joints(much=.75, lo=.30, hi=.62, tint=(.012, .012, .012), seed=77):
    """A fine dark line where two shapes meet."""
    su, mk = _su()
    def f(m, g, k): w = (1 - su.S(g.ao2[k], lo, hi)) * much * (.85 + .3 * su.nz(g.P[k], 18, 3, seed)); m.c = su.mix(m.c, tint, w); m.r = su.mix(m.r, .72, .7 * w)
    return f
def patina(spots, seed=91, sharp=.55):
    """Stains and faded places where the original has them: spots: ((x or None, y, z), (rx, ry, rz), (r, g, b) 0..255, how much). Clouded by noise, never a clean blob."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k]
        for i, (c, r_, col, much) in enumerate(spots):
            q = [((p[:, j] - c[j]) / r_[j]) ** 2 for j in range(3) if c[j] is not None]; d = np.sqrt(np.sum(q, 0)); v = .7 * su.nz(p, 6.5, 5, seed + i * 7) + .7 * su.nz(p, 24, 5, seed + i * 7 + 1) + .35 * su.nz(p, 90, 3, seed + i * 7 + 2); w = su.S(1.1 - d + sharp * v, 0, .85) * much; m.c = su.mix(m.c, rgb(*col) * (np.asarray(m.c) / np.maximum(np.median(m.c, 0), 1e-4)).clip(.45, 1.9) if len(m.c) else m.c, w); m.r += .05 * w
    return f
def rusty(points, r=.030, much=.8, seed=93, colour=(98, 66, 46)):
    """Rust that has crept out from under a screw: a brown ring and a short run below it."""
    su, mk = _su()
    def f(m, g, k):
        p = g.P[k]
        for i, c in enumerate(points):
            q = p - np.asarray(c, np.float32); d = np.linalg.norm(q * (1, 1, np.where(True, 1, 1)), axis=1); run = np.hypot(np.hypot(q[:, 0], q[:, 1]) * 2.4, np.minimum(q[:, 2] + .3 * r, 0) * .55 + np.maximum(q[:, 2], 0)); v = su.nz(p, 70, 5, seed + i); w = np.maximum(su.S(1.15 - d / r + .8 * v, 0, .9), .6 * su.S(1.3 - run / r + .9 * v, 0, .9)) * much; m.c = su.mix(m.c, rgb(*colour), w * (.7 + .3 * v)); m.r = su.mix(m.r, .82, w); m.m *= 1 - .7 * w
    return f
def zone(q, *then):
    """What is laid on only where q(p, n) is (0..1)."""
    su, mk = _su()
    def f(m, g, k):
        w = np.asarray(q(g.P[k], g.N[k]), np.float32); c, r, me, h = m.c.copy(), m.r.copy(), m.m.copy(), m.h.copy(); [t(m, g, k) for t in then]; m.c = c + (m.c - c) * w[:, None]; m.r = r + (m.r - r) * w; m.m = me + (m.m - me) * w; m.h = h + (m.h - h) * w
    return f
