"""ar15_long.py: the rifles of the ar15 family that take the longer round: a longer port and well, a straight box of twenty, and what the HK417, the MK11 and the ScopedMk18 each have for themselves.
Props for a video game: the outside only, and what a moved piece lets one see. Studs, axes and measures as in ar15.py, which is only read here."""
import math
import numpy as np, shape as sh, ar15 as ar
from ar15 import UP, DOWN, BACK, FRONT, RIGHT, LEFT, A, side, cut, tool, dome, rail
S_ = lambda a, b, x: float(np.clip((x - a) / (b - a), 0, 1))

def measures(**kw):
    m = dict(UW=.116, LW=.101, WW=.126, LEAN=0.0, SLOPE=0.0, ROLLS=((.360, -.205), (.500, -.172)), TRIG=.428, MAG=(.90, .515, .186, .84, 0.0, 0.0)); m.update(kw); m = ar.measures(**m); m.LEAN = m.MAG[4]; return m

# ── receivers ────────────────────────────────────────────────────────────────
def upper(b, m, parts, **kw):
    """ar15's extruded box with other things on its flanks: parts(b, m)."""
    old = ar.port_parts; ar.port_parts = parts
    try: ar.upper(b, m, **kw)
    finally: ar.port_parts = old
def flap(b, m, long=.112, tilt=16, drop=.012, press=.058):
    """The port's cover, hanging open on its rod."""
    B, W = m.B, m.UW; y0, y1, z0, z1 = m.PORT; hinge = A(W + .011, 0, B + z0 - drop); t = math.radians(tilt)
    f = lambda a, c, u: hinge + A(0, a, 0) + A(math.sin(t), 0, -math.cos(t)) * c + A(math.cos(t), 0, math.sin(t)) * u
    sh.prism(b, sh.rounded([(y0 + .002, .004), (y1 - .002, .004), (y1 - .002, long), (y0 + .002, long)], (0, 0, .016, .016), 2), f, sh.soft_edge(-.0045, .0045, .0025, seg=1), 'flap', [sh.Hole(sh.rect(y1 - y0 - .050, press, .014, 2, ((y0 + y1) / 2, long * .54)), 0, .0050, 'flap', 'flap', 1.0)], 1.1)
    sh.box(b, f((y0 + y1) / 2 - .030, long * .46, .002) - A(0, 0, .010), f((y0 + y1) / 2 + .030, long * .46, .002) + A(.012, 0, .010), 'flapcatch', 0, 'y')
    sh.turned(b, [(y0 - .030, .0085), (y1 + .030, .0085)], 'rod', (hinge[0] - .003, 0, hinge[2]), FRONT, 6)
    for y in (y0 - .020, y1 + .008): sh.box(b, (W - .006, y, hinge[2] - .013), (W + .018, y + .014, hinge[2] + .012), 'upper', 0, 'y')
def deflector(b, m, y0, y1, z0, z1, out=.044):
    """The wedge behind the port that sends the cases forward: steep in front, sloping away behind, its edges broken all round."""
    W = m.UW; B = m.B; q = lambda x0, x1, e, ya, yb: [A(x1, yb, B + z0 + e), A(x1, yb, B + z1 - e), A(x0, ya, B + z1 - e), A(x0, ya, B + z0 + e)]
    G = [q(W - .024, W - .024, 0, y0, y1), q(W + .001, W + out * .80, 0, y0 + .010, y1 - .002), q(W + .006, W + out, .010, y0 + .024, y1 - .012)]; I = sh.grid(b, G, 'upper', dens=1.1); sh.cap(b, I[-1], 'upper', RIGHT, 1.2)
def assist(b, m, y, z, r=.040):
    """The slanted barrel with its ribbed button."""
    ax = A(.34, -.93, .10); ax = ax / np.linalg.norm(ax); c = A(m.UW + .008, y, m.B + z)
    sh.turned(b, [(-.026, r * .8), (.105, r), (.112, r * .92)], 'upper', c, ax, 12, caps=(True, True)); sh.turned(b, [(.108, r * .70), (.123, r * .70), (.124, r * .86), (.146, r * .82)], 'assist', c, ax, 12, caps=(False, True))

def lower(b, m, tail, lug=True, ring=True, soft=(0, .03, .05, .05), pid='lower'):
    """The lower half: the box behind (its outline from the seam's back end downward: tail), the well whose mouth runs up to the front, cut out along the lean of its magazine, the ring for the tube."""
    B, W = m.B, m.LW; s = B + m.SPLIT; n = len(tail)
    sh.prism(b, sh.rounded([(tail[0][0], s + .002), *tail, (m.W0 + .006, m.GT - .004), (m.W0 + .006, s + .002)], (0, *(list(soft) + [0] * n)[:n], 0, 0), 3), sh.through('x'), sh.soft_edge(-W, W, .010, seg=1), pid, longest=.45, dens=1.45, side_dens=.7)
    y, deep, wide, long, lean, _ = m.MAG; c = (m.W0 + m.W1) / 2; top = s + m.LIPS; tan = math.tan(math.radians(lean)); k = b.mark(); hw, hd = wide / 2 + .008, deep / 2 / math.cos(math.radians(lean)) + .011
    f = lambda a, q, h: A(a, q, h + m.SLOPE * (q - c) * float(np.clip((s - .05 - h) / (s - .05 - m.WZ), 0, 1)))
    sh.prism(b, sh.rounded([(-m.WW, m.W0), (m.WW, m.W0), (m.WW, m.W1 - .022), (m.WW - .022, m.W1), (-m.WW + .022, m.W1), (-m.WW, m.W1 - .022)], (.010, .010, .012, .014, .014, .012), 2), f, [(.002, m.WZ), (-.005, m.WZ + .006), (-.005, m.WZ + .026), (0, m.WZ + .040), (0, s)], pid, dens=1.1, longest=.3)
    cut(b, k, lambda t: sh.prism(t, sh.rect(2 * hw, 2 * hd, .020, 2), lambda a, q, h: A(a, y + q + tan * (top - h), h), [(0, m.WZ - .16), (0, s + .02)], 'well', dens=.4))
    if lug: sh.prism(b, sh.rounded([(m.W1 - .02, s - .15), (m.W1 + .038, s - .105), (m.F - .006, s - .060), (m.F - .008, s + .002), (m.W1 - .02, s + .002)], (.0, .02, 0, 0, .0), 3), sh.through('x'), sh.soft_edge(-W + .012, W - .012, .008, seg=1), pid, dens=.7)
    if ring: sh.prism(b, sh.circle(m.RING, 26) + (0, B), sh.through('y'), sh.soft_edge(m.R - .052, m.R + .004, .007, seg=1), pid, dens=.9)

def guard(b, outline, holes, half=.040, rs=.02, rh=.03, pid='guardbar'):
    """A trigger guard that is one with the frame: its outline and its openings, seen from the side."""
    sh.prism(b, sh.rounded(outline, rs, 3), sh.through('x'), sh.soft_edge(-half, half, .008, seg=1), pid, [sh.Hole(sh.rounded(h, r, 4), .006, dens=.8) for h, r in zip(holes, rh if isinstance(rh, (list, tuple)) else [rh] * len(holes))], 1.0, longest=.5, side_dens=.9)

def pins(b, m, spots, rolls=()):
    """Takedown pins: flat heads on the right, dimpled ends on the left: (y, height, half width there); and roll pins."""
    for y, z, w in spots: sh.turned(b, [(-.004, .0290), (.0085, .0280)], 'takepin', (w, y, z), RIGHT, 12, caps=(False, True), dens=1.2); sh.turned(b, [(-.004, .0240), (.0070, .0230)], 'takepin', (-w, y, z), LEFT, 12, caps=(False, True), dens=1.2)
    for s in (1, -1):
        for y, z, w in rolls: dome(b, (s * w, y, z), (s, 0, 0), .0130, .0045)
def release(b, m, y, z):
    """The magazine's button inside its fence, on the right."""
    x = m.LW; sh.prism(b, sh.stadium((y - .012, z - .006), (y + .060, z - .006), .046, 5), side(1), [(0, x - .004), (0, x + .013), (.003, x + .016)], 'lower', [sh.Hole(sh.stadium((y, z), (y + .044, z), .0335, 4), 0, .0155, 'lower', 'lower', .8)], 1.0, caps=(False, True))
    sh.prism(b, sh.rect(.050, .038, 0, 2, (y + .010, z)), side(1), [(0, x - .002), (0, x + .018), (.003, x + .021)], 'button', caps=(False, True), dens=1.3)
def catch(b, m, y, z):
    sh.prism(b, sh.stadium((y - .040, z), (y + .040, z), .0200, 4), side(-1), [(0, m.WW - .003), (0, m.WW + .007), (.003, m.WW + .010)], 'catch', caps=(False, True), dens=1.1)
def boltcatch(b, m, y0, zc, big=1.0):
    """The bent lever on the left: a ribbed paddle above and a small foot."""
    f = side(-1, m.WW if m.WW > m.LW else m.LW); q = big
    sh.prism(b, sh.rounded([(y0 - .020, zc - .112 * q), (y0 + .020, zc - .112 * q), (y0 + .016, zc - .060), (y0 + .040, zc - .030), (y0 + .040, zc + .036 * q), (y0 - .034, zc + .036 * q), (y0 - .034, zc - .030), (y0 - .014, zc - .060)], (.008, .008, 0, 0, .010, .010, 0, 0), 2), f, [(0, -.026), (0, .014), (.004, .018)], 'boltcatch', caps=(False, True), dens=1.2)
    for i in range(4): z = zc - .024 + i * .0145; sh.grid(b, [[f(p, z - .0045, .017), f(p, z, .0225), f(p, z + .0045, .017)] for p in (y0 - .027, y0 + .033)], 'boltcatch', closed=False, out=LEFT, dens=.9)
    dome(b, f(y0 + .002, zc - .078, .017), LEFT, .0085, .003)
def trigger(o, y, z, long=1.0):
    p = sh.spline([(y + .008, z + .052), (y - .002, z - .030 * long), (y - .010, z - .070 * long), (y + .002, z - .112 * long), (y + .024, z - .130 * long)], 5); sh.sweep(o, p, .0215, [.024, .017, .0130, .0105, .0075], .006, 'trigger', dens=1.2)

def trigger_bow(o, y, z, long=1.0, back=.026, n=6):
    """The broad one: a crescent, thick where it hangs, hollow for the finger, its tip coming forward."""
    p = sh.spline([(y + .004, z + .050), (y + .002, z + .004), (y - .008, z - .040 * long), (y - .009, z - .076 * long), (y + .004, z - .108 * long), (y + .022, z - .128 * long)], n); u = np.linspace(0, 1, n)
    sh.sweep(o, p, .0225, np.interp(u, (0, .30, .70, 1), (back, .0205, .0155, .0100)), .006, 'trigger', dens=1.2)

def bolt(o, m):
    """As ar15's bolt, longer: a bright carrier with rings and a dark long cut in its flank."""
    y0, y1, z0, z1 = m.PORT; B = m.B; e = y1 + .012; at = (0, 0, B); r = min(.080, m.UW - .038)
    sh.turned(o, [(y0 - .055, r), (y0 + .285, r), (y0 + .287, r * .88), (y0 + .312, r * .88), (y0 + .314, r), (e - .076, r)], 'carrier', at, FRONT, 14, dens=1.0, split=2)
    lug = lambda a, y: 1.0 if y < e - .040 or (a % 45) < 20 else .78
    sh.turned(o, [(e - .078, .058), (e - .040, .060), (e - .038, .070), (e, .070)], 'bolt', at, FRONT, 16, bore=[(e, .048), (e - .014, .046)], bore_pid='slot', flute=lug, caps=(False, True))

# ── the straight box ─────────────────────────────────────────────────────────
def box_mag(o, m, panels=(), up=.006, foot=None, foot_h=.026, r=.0385, shell=None, spine=False, floor=(.009, .010), fpid='magfoot'):
    """Twenty long rounds in a straight box that leans as the well does. panels: fields pressed out of its flanks (from, to along it; from, to across it, 0 = the middle, + front)."""
    y, deep, wide, long, lean, _ = m.MAG; top = m.B + m.SPLIT + m.LIPS; old = sh.rect; sh.rect = lambda w, h, r=0.0, n=3, at=(0, 0): old(w, h, r, 2, at)
    try: M = sh.magazine(o, (y, top), long, deep, wide, 'mag', lean, 0.0, r=.022, wall=.0085, open=.09, seg=2, foot=None, dens=1.0)
    finally: sh.rect = old
    M.lean, M.top = lean, top
    for a0, a1, f0, f1 in panels:
        for s in (1, -1): f = M.side(s); sh.prism(o, sh.rounded([(a0, f0), (a1, f0), (a1, f1), (a0, f1)], .012, 2), f, [(-.004, -.002), (.004, up)], 'mag', caps=(False, True), dens=.95)
    if spine: f = M.front; sh.grid(o, [[f(a_, k_ * .034, h) for k_, h in ((-1, -.002), (-.6, .0075), (.6, .0075), (1, -.002))] for a_ in (.42 * long, .97 * long)], 'mag', closed=False, out=FRONT, dens=.8)
    L = sh.rect(wide + 2 * floor[0], deep + 2 * floor[1], .022, 2); sh.prism(o, L, lambda x, f, h: M.put(long - .010 + h, x, f), sh.soft_edge(0, foot_h, .005, seg=1), fpid, dens=.95)
    for s in (1, -1): sh.prism(o, sh.rounded([(-deep / 2 + .055, -.004), (deep / 2 - .130, -.004), (deep / 2 - .145, .030), (-deep / 2 + .070, .030)], .006, 2), lambda a, u, h, s=s: A(s * (wide / 2 - .004 - h - u * .75), y + a, top + u - .002), [(0, 0), (0, .0075)], 'mag', dens=.7)
    sh.cartridge(o, (.022, y - deep / 2 + .020, top - .014), (0, 1, .03), deep - .050, r, seg=8, dens=.8)
    return M

# ══ the HK417 ════════════════════════════════════════════════════════════════
def parts_417(b, m):
    """The long rounded box of the assist along the back half of its right flank, the square deflector before the port, the flap."""
    flap(b, m, .118); B, W = m.B, m.UW
    deflector(b, m, .385, m.PORT[0] - .024, -.005, .098, .046)
    f = side(1); sh.prism(b, sh.stadium((.010, B - .018), (.310, B - .018), .054, 5), f, [(0, W - .004), (0, W + .010), (.008, W + .018)], 'upper', [sh.Hole(sh.stadium((.030, B - .018), (.250, B - .018), .030, 3), .004, .012, 'upper', 'upper', .9)], 1.2, caps=(False, True))
    sh.turned(b, [(-.02, .024), (.018, .024), (.022, .020)], 'assist', (W + .004, .312, B - .018), (.5, -.2, 0), 10, caps=(False, True))

def rail_guard(o, m, y0, y1, half=.146, low=.175, z=(-.080, .100), high=(), below=(), bolts=(), teeth=(.03, .27), pitch=.0625, nose=(.080, .070, .060, .045), hollow=.115):
    """The later square guard: teeth above, below and along its flanks, long slots where one asks for them (from, to) in the slope above and in the one below, its nose cut slanting above and below.
    z: from where to where above the bore its flank stands upright; teeth: how far from its back and from its front the flank's rail keeps."""
    B = m.B; zt = B + m.HUMP; zb = B - low + .030; k = o.mark(); f = sh.through('y'); lo, hi = z
    sh.prism(o, sh.rounded([(-.064, zb), (.064, zb), (half, B + lo), (half, B + hi), (.084, zt - .012), (.056, zt), (-.056, zt), (-.084, zt - .012), (-half, B + hi), (-half, B + lo)], 0, 2), f, sh.soft_edge(y0, y1, .008, seg=1), 'rguard', [sh.Hole(sh.circle(hollow, 16) + (0, B), 0, pid='inside', dens=.35)], 1.05, longest=.30)
    up, dn = A(half - .084, 0, zt - .012 - B - hi), A(half - .064, 0, B + lo - zb); nu = A(up[2], 0, up[0]); nd = A(dn[2], 0, -dn[0]); cu, cd = A((half + .084) / 2, 0, (B + hi + zt - .012) / 2), A((half + .064) / 2, 0, (B + lo + zb) / 2)
    for s in (1, -1):
        for spans, c, n, w in ((high, cu, nu, .0195), (below, cd, nd, .0205)):
            if spans: f_ = sh.look_frame(c * (s, 1, 1), n * (s, 1, 1), FRONT); cut(o, k, lambda t: [sh.prism(t, sh.stadium((0, a + w), (0, e - w), w, 4), f_, [(0, -.080), (0, .010)], 'vent', dens=.8) for a, e in spans])
    dt, ht, db, hb = nose; g = sh.through('x')
    for P in ([(y1 - dt, zt + .010), (y1 + .02, zt + .010), (y1 + .02, zt - ht - ht * .02 / dt + .010)], [(y1 + .02, zb - .010), (y1 - db, zb - .010), (y1 + .02, zb + hb + hb * .02 / db - .010)]): cut(o, k, lambda t: sh.prism(t, P, g, [(0, -.3), (0, .3)], 'rguard', dens=.9))
    rail(o, lambda a, b, u: A(b, y0 + .002 + a, zt - .002 + u), y1 - y0 - dt - .010, .124, m.RAIL - m.HUMP + .002, pitch)
    rail(o, lambda a, b, u: A(b, y0 + .05 + a, zb + .002 - u), y1 - y0 - db - .07, .124, .032, pitch * 2.4, slot=.046, deep=.017, dens=.55)
    zm, w = B + (lo + hi) / 2, hi - lo
    for s in (1, -1):
        rail(o, lambda a, b, u, s=s: A(s * (half - .002 + u), y0 + teeth[0] + a, zm + b), y1 - y0 - teeth[0] - teeth[1], w, .044, pitch, foot=w * .42, pid='siderail', dens=.8)
        yb = y1 - teeth[1] + .004; sh.prism(o, sh.rounded([(yb, zm - w / 2), (yb + .085, zm - w / 2), (yb + .112, zm - w / 2 + .030), (yb + .112, zm + w / 2 - .030), (yb + .085, zm + w / 2), (yb, zm + w / 2)], 0, 2), side(s), [(0, half - .004), (0, half + .036), (.006, half + .042)], 'rguard', caps=(False, True))
        d = nd / np.linalg.norm(nd) * (s, 1, 1)
        for y in bolts: sh.turned(o, [(-.004, .0250), (.0095, .0225)], 'boltw', cd * (s, 1, 1) + A(0, y, 0), d, 8, caps=(False, True), dens=1.3)

def gas_417(o, m, y0, y1, r=.043, up=.095):
    """In front of the guard: a square collar round the barrel, over it the thin tube of the piston with its slotted end."""
    B = m.B; f = sh.through('y')
    sh.prism(o, sh.rounded([(-.062, B - .108), (.062, B - .108), (.078, B - .06), (.078, B + .05), (.050, B + .128), (-.050, B + .128), (-.078, B + .05), (-.078, B - .06)], .012, 2), f, sh.soft_edge(y0, y0 + .105, .009, seg=1), 'gasblock')
    sh.turned(o, [(y0 + .10, r + .016), (y0 + .138, r + .012)], 'gasblock', (0, 0, B), FRONT, 14, caps=(False, True))
    sh.turned(o, [(y0 + .09, .030), (y0 + .135, .030), (y0 + .140, .0200), (y1 - .055, .0200), (y1 - .052, .0250), (y1, .0250)], 'regulator', (0, 0, B + up), FRONT, 12, bore=[(y1, .013), (y1 - .025, .012)], bore_pid='slot', caps=(False, True), flute=lambda a, y: .82 if y > y1 - .030 and (a % 90) < 26 else 1.0, dens=1.1)
    for s in (1, -1):
        for z in (.022, -.045): dome(o, (s * .077, y0 + .052, B + z), (s, 0, 0), .0155, .008, 8, 'screw')

def prism_sight(o, m, aim, y0=.020, y1=1.000, caps_at=(.185, .775), block=0.0):
    """The boxy prism sight on its high mount, open from end to end: a round rubber eyepiece, a body with flat flanks, its step in the middle, the round objective in front, below it the block that comes down to the rail; two small caps on top, two levers on the right."""
    zr = m.B + m.RAIL; k = o.mark(); g = sh.through('x'); R = .121
    ring = lambda y, w, lo, hi, r: [A(x, y, z) for x, z in sh.rounded([(-w, aim + lo), (w, aim + lo), (w, aim + hi), (-w, aim + hi)], r, 6)]
    E = [(y0, .1065, -.1065, .1065, .106), (y0 + .016, .1185, -.1185, .1185, .118), (y0 + .082, R, -R, R, .1205), (y0 + .092, .115, -.115, .115, .1145), (y0 + .110, .120, -.118, .118, .085), (.508, .120, -.112, .118, .070), (.514, .114, -.106, .112, .066), (.528, .126, -.125, .122, .060), (.770, .126, -.125, .122, .060), (.800, .112, -.111, .112, .100), (y1 - .046, .1085, -.1085, .1085, .108), (y1 - .038, .1135, -.1135, .1135, .1130), (y1, .1100, -.1100, .1100, .1095)]
    I = sh.grid(o, [ring(*e) for e in E], ['eyepiece'] * 4 + ['scope'] * 5 + ['objective'] * 3, dens=1.25, parts=[(0, 12, 1.0), (12, 24, 1.0)]); sh.cap(o, I[0], 'eyepiece', BACK, 1.2); sh.cap(o, I[-1], 'objective', FRONT)
    cut(o, k, lambda t: sh.turned(t, [(y0 - .05, .1005), (y1 + .05, .0985)], 'scopebore', (0, 0, aim), FRONT, 28, dens=.6, split=2))
    # the block below its front end, the bridge between body and foot
    sh.prism(o, sh.rounded([(.570, aim - .1285), (.700 + block, aim - .158), (.800 + block, zr - .006), (1.058 + block, zr - .006), (1.056 + block, zr + .062), (1.030 + block, zr + .128), (.990 + block, aim - .1035), (.570, aim - .1035)], (0, .03, .02, 0, .02, .02, 0, 0), 3), g, sh.soft_edge(-.092, .092, .009, seg=1), 'scope', dens=1.1, longest=.4)
    sh.prism(o, sh.rounded([(.300, zr + .040), (.640, zr + .040), (.600, aim - .106), (.310, aim - .106)], (.02, .02, 0, 0), 2), g, sh.soft_edge(-.052, .052, .008, seg=1), 'mount', dens=1.0)
    # the foot with its jaws, the levers and what they turn on
    sh.prism(o, sh.rounded([(-.088, zr - .036), (-.066, zr - .036), (-.066, zr - .004), (.066, zr - .004), (.066, zr - .036), (.088, zr - .036), (.098, zr - .010), (.098, zr + .034), (.080, zr + .052), (-.080, zr + .052), (-.098, zr + .034), (-.098, zr - .010)], 0, 2), sh.through('y'), sh.soft_edge(.255, .765, .007, seg=1), 'mount', longest=.5)
    for y, d in ((.330, 1), (.700, -1)):
        sh.turned(o, [(-.01, .030), (.024, .029)], 'knob', (.096, y, zr + .012), RIGHT, 12, caps=(False, True), dens=1.2)
        sh.prism(o, sh.rounded([(y - .020 * d, zr - .006), (y + .060 * d, zr - .012), (y + .172 * d, zr - .020), (y + .180 * d, zr + .004), (y + .060 * d, zr + .030), (y - .020 * d, zr + .030)][::d], 0, 2), side(1), [(0, .100), (0, .112), (.004, .116)], 'swing', caps=(True, True), dens=1.2); dome(o, (-.096, y, zr + .012), LEFT, .020, .008, 8, 'screw')
    sh.turned(o, [(-.075, .040), (.075, .040)], 'knob', (0, .455, zr + .085), RIGHT, 12, dens=1.1)
    for s in (1, -1): dome(o, (s * .075, .455, zr + .085), (s, 0, 0), .022, .007, 8, 'screw')
    # the two caps: a foot each, behind a leaf with a hole, in front a post between ears
    zt = aim + .114
    for y in caps_at: sh.prism(o, sh.rounded([(y - .092, zt - .006), (y + .088, zt - .006), (y + .072, zt + .020), (y + .030, zt + .044), (y - .034, zt + .044), (y - .076, zt + .020)], 0, 2), g, sh.soft_edge(-.036, .036, .006, seg=1), 'cap', dens=1.3); dome(o, (.036, y - .035, zt + .014), RIGHT, .011, .005, 7, 'screw'); dome(o, (-.036, y - .035, zt + .014), LEFT, .011, .005, 7, 'screw')
    sh.prism(o, sh.rounded([(-.026, zt + .020), (.026, zt + .020), (.024, zt + .072), (.012, zt + .082), (-.012, zt + .082), (-.024, zt + .072)], 0, 2), sh.through('y'), sh.soft_edge(caps_at[0] - .007, caps_at[0] + .009, .003, seg=1), 'cap', [sh.Hole(sh.circle(.0105, 10) + (0, zt + .058), 0, pid='slot')], 1.5)
    for s in (1, -1): sh.prism(o, sh.rounded([(caps_at[1] + d_, zt + h_) for d_, h_ in ((-.023, .020), (.025, .020), (.011, .070), (-.007, .070))], 0, 2), side(s, .012), [(0, 0), (0, .009)], 'cap', dens=1.3)
    sh.turned(o, [(zt + .020, .0070), (zt + .064, .0055)], 'post', (0, caps_at[1] + .001, 0), UP, 6, caps=(False, True), dens=1.3)

PAD = lambda z, y1, c=.36: y1 + (.62 if z > c else .55) * (z - c) ** 2            # the pad's bow, seen from the side
def stock_417(o, m, y0, y1, top=.100, low=-.045, step=.405, foot=.300, thick=.175):
    """The sliding one with a slanted lower edge, a slot one looks through, and the big round pad that bows in both directions."""
    B = m.B; zt = B + top; by = y1 + thick; g = sh.through('x'); bow = lambda z: PAD(z, y1)
    sh.prism(o, sh.rounded([(-.058, step), (.058, step), (.124, B - .105), (.130, B - .030), (.112, zt - .012), (.052, zt), (-.052, zt), (-.112, zt - .012), (-.130, B - .030), (-.124, B - .105)], (0, 0, .05, .06, .05, .04, .04, .05, .06, .05), 3), sh.through('y'), sh.soft_edge(by - .01, y0, .012, seg=1), 'stock', longest=.30, dens=1.1)
    P = [(y0 - .010, B - .09), (y0 - .020, step + .035), (y0 - .095, step + .002), (y0 - .115, foot + .035), (y0 - .100, foot), (y0 - .410, foot - .002), (y0 - .690, .012), (y0 - .800, low), (bow(low) + thick - .02, low), (by + .02, low + .15), (by - .01, B - .09)][::-1]
    H = [sh.Hole(sh.stadium((by + .165, .383), (by + .412, .383), .0200, 4), .004, pid='stockslot', dens=.8),
         sh.Hole(sh.rounded([(by + .115, .060), (by + .200, .045), (by + .270, .070), (by + .440, .270), (by + .400, .290), (by + .115, .290)], .020, 2), 0, .013, 'stock', 'stock', .9)]
    k = o.mark(); sh.prism(o, sh.rounded(P, (0, .03, .012, .012, .012, .03, .02, .02, .03, .02, 0)[::-1], 2), side(1), [(0, 0), (0, .068), (.010, .078)], 'stock', H, 1.05, caps=(False, True), longest=.6, side_dens=.8)
    sh.mirror(o, k)
    sh.prism(o, sh.rounded([(y0 - .110, foot + .03), (y0 - .110, foot - .010), (y0 - .360, foot - .012), (y0 - .360, foot + .03)], 0, 2), g, sh.soft_edge(-.050, .050, .005, seg=1), 'lever')
    zz = np.linspace(low - .008, zt + .014, 7); front = lambda z: bow(z) * .86 + y1 * .14 + thick - .010
    R = [(front(z), z) for z in zz[::-1]] + [(bow(z), z) for z in zz]; sh.prism(o, sh.rounded(R, (.030, *([0] * 5), .034, .034, *([0] * 5), .030), 3), g, sh.soft_edge(-.120, .120, .030, seg=2), 'pad', longest=.5, dens=1.15)
    C = [(front(z) + .046, z) for z in np.linspace(low - .002, zt + .022, 6)[::-1]] + [(front(z) - .006, z) for z in np.linspace(low - .002, zt + .022, 6)]; sh.prism(o, C, g, sh.soft_edge(-.130, .130, .010, seg=1), 'collar', longest=.5)
    yl = y1 + .262; sh.prism(o, sh.rounded([(yl - .110, zt - .005), (yl + .110, zt - .005), (yl + .095, zt + .018), (yl + .040, zt + .028), (yl + .022, zt + .072), (yl - .030, zt + .072), (yl - .050, zt + .024)], (0, 0, .01, .02, .02, .02, .01), 3), g, sh.soft_edge(-.022, .022, .005, seg=1), 'collar', [sh.Hole(sh.circle(.0165, 8) + (yl - .006, zt + .042), 0, pid='slot')], 1.1)
    for s in (1, -1): dome(o, (s * .128, y0 - .060, B - .030), (s, 0, 0), .0150, .005, 8)
def grip_417():
    """Straight back below, one swelling for the fingers in front, a flat foot."""
    return [((.082, .372), (.300, .345), .072, .05, .05), ((.078, .290), (.268, .262), .075, .060, .05), ((.054, .185), (.262, .150), .079, .072, .052), ((.002, .100), (.270, .052), .083, .076, .050), ((-.040, .036), (.284, -.018), .085, .077, .046), ((-.056, .008), (.282, -.048), .085, .077, .046), ((-.078, -.036), (.246, -.082), .085, .077, .052),
            ((-.106, -.100), (.232, -.128), .085, .077, .054), ((-.130, -.190), (.212, -.198), .087, .077, .056), ((-.147, -.322), (.196, -.330), .089, .077, .056), ((-.140, -.346), (.188, -.351), .084, .072, .052)]

# ══ the MK11 ═════════════════════════════════════════════════════════════════
def parts_mk11(b, m):
    flap(b, m, .112); deflector(b, m, m.PORT[0] - .175, m.PORT[0] - .024, -.045, .050, .044); assist(b, m, m.PORT[0] - .235, .022, .044)

def club_stock(o, m, y0, line, top=.137, w0=(.098, .094), w1=(.104, .118, .092), end=(-1.925, -1.840), plate=.055):
    """The full fixed stock: straight above, its lower edge falling to the toe, its back end slanted. line: (y, z) of the lower edge; w0, w1: half its width in front (above, below) and behind (above, middle, below); end: where its top and its toe end, before the plate."""
    B = m.B; zt = B + top; ly, lz = [-q[0] for q in line], [q[1] for q in line]; toe = line[-1][1]; back = lambda z: end[0] + (end[1] - end[0]) * (zt - z) / (zt - toe) - .012 * math.sin(math.pi * float(np.clip((zt - z) / (zt - toe), 0, 1)))
    def ring(y, ins=0.0, s=0.0):
        t = (y0 - y) / (y0 - end[1]); zb = float(np.interp(-y, ly, lz)); wt = w0[0] * (1 - t) + w1[0] * t; wb = w0[1] * (1 - t) + w1[2] * t; wm = max(wt, wb) * (1 - t) + w1[1] * t; zm = zt - .070 - .30 * t * (zt - zb)
        L = sh.rounded([(-wb + ins, zb + ins), (wb - ins, zb + ins), (wm - ins, zm), (wt - ins, zt - ins), (-wt + ins, zt - ins), (-wm + ins, zm)], (.060, .060, 0, .055, .055, 0), 4); return [(x, y * (1 - s) + s * back(z), z) for x, z in L]
    G = [ring(y0, .012), ring(y0 - .012), *[ring(-y) for y in ly[1:-1]], ring(end[1], 0, 1.0)]; K = len(G[0]); I = sh.grid(o, G, 'stock', parts=[(0, K // 2, 1.0), (K // 2, K, 1.0)]); sh.cap(o, I[0], 'stock', FRONT, .7); sh.cap(o, I[-1], 'stock', BACK, .2)
    L = np.array([(x, z) for x, _, z in ring(end[1], 0, 1.0)]); f = lambda a, b, h: A(a, back(b) - h, b); sh.prism(o, L, f, sh.soft_edge(.003, plate, .012, seg=2), 'buttplate', dens=1.3, longest=.8); g = lambda a, b, h: f(a, b, plate + h)
    sh.prism(o, sh.rounded([(-.056, .150), (.056, .150), (.056, .455), (-.056, .455)], (.030, .030, .012, .012), 3), g, [(-.002, -.003), (0, .0030), (.003, .0060)], 'trapdoor', [sh.Hole(sh.circle(.0190, 8) + (0, .200), 0, .0055, 'slot', 'slot', 1.0)], caps=(False, True), dens=1.6)
    sh.turned(o, [(-.004, .0135), (.0035, .0125)], 'latchpin', g(0, .200, -.001), BACK, 8, caps=(False, True), dens=1.4); sh.turned(o, [(-.050, .0095), (.050, .0095)], 'latchpin', g(0, .465, .0015), RIGHT, 6, dens=1.2)
    for z in (.620, -.030): sh.turned(o, [(-.004, .0215), (.0040, .0215), (.0065, .0180)], 'screw', g(0, z, 0), A(0, -1, -.09), 10, caps=(False, True), dens=1.4)
    # the swivel in its bed under the toe
    y = -1.50; zs = lambda y: float(np.interp(-y, ly, lz)); d = A(0, -1.0, (zs(y - .05) - zs(y + .05)) / .1); d /= np.linalg.norm(d); nn = A(0, -d[2], d[1]); c = A(0, y, zs(y))
    for x in (-.034, .034): sh.box(o, c + A(x - .010, 0, 0) - d * .016 - nn * .022, c + A(x + .010, 0, 0) + d * .016 + nn * .010, 'swivel', 0, 'x', dens=.8)
    q = [c + A(x, 0, 0) + d * u - nn * .0135 for x, u in ((-.030, .0), (-.058, .018), (-.058, .115), (-.040, .132), (.040, .132), (.058, .115), (.058, .018), (.030, .0))]; sh.tube(o, q, .0095, 'swivel', 4, closed=True, dens=.9)

def float_guard(o, m, y0, y1, yc, half=.138, low=.150, pitch=.0700):
    """The free one with rails: behind it a wide ring with grips for a wrench; over the flanks' rails a long ribbed cover from the ring to yc, below another; in front of yc the bare teeth."""
    B = m.B; zt = B + m.HUMP - .004; zb = B - low + .026; k = o.mark(); f = sh.through('y'); hi, lo = .110, -.085; r1 = y0 + .150
    sh.turned(o, [(y0, .172), (y0 + .010, .1825), (r1 - .012, .1825), (r1, .172)], 'nutring', (0, 0, B), FRONT, 28, caps=(True, True), dens=1.1)
    sh.prism(o, sh.rounded([(-.066, zb), (.066, zb), (half, B + lo), (half, B + hi), (.086, zt - .008), (.056, zt), (-.056, zt), (-.086, zt - .008), (-half, B + hi), (-half, B + lo)], 0, 2), f, sh.soft_edge(r1 - .006, y1, .008, seg=1), 'rguard', [sh.Hole(sh.circle(.110, 16) + (0, B), 0, pid='inside', dens=.35)], 1.05, longest=.30)
    rail(o, lambda a, b, u: A(b, r1 + .008 + a, zt - .002 + u), y1 - r1 - .110, .124, m.RAIL - m.HUMP + .006, pitch)
    rail(o, lambda a, b, u: A(b, yc + .02 + a, zb + .002 - u), y1 - yc - .060, .124, .028, pitch * 1.6, slot=.040, deep=.015, dens=.6)
    zm, w = B + (hi + lo) / 2 + .018, (hi - lo) * .92
    for s in (1, -1):
        rail(o, lambda a, b, u, s=s: A(s * (half - .002 + u), yc + .015 + a, zm + b), y1 - yc - .100, w, .040, pitch, foot=w * .42, pid='siderail', dens=.9)
        # the cover: a pale shell with eleven grooves across, a latch at its back end
        a0, a1 = r1 + .012, yc; n = 11; p = (a1 - a0 - .13) / n; ys = [a0 + .095]; hs = [0]
        for i in range(n): c = a0 + .100 + (i + .5) * p; ys += [c - .0145, c - .0085, c + .0085, c + .0145]; hs += [0, -.010, -.010, 0]
        ys, hs, es = [a0, a0 + .008, *ys, a1 - .020, a1], [0, 0, *hs, 0, 0], [-.010, *[0] * (len(hs) + 2), -.016]; H = half + .040; sec = [(half - .012, zm - w / 2 - .010, 0), (H - .012, zm - w / 2 - .010, 0), (H, zm - w / 2 + .010, 0), (H, zm - w / 2 + .020, 1), (H, zm + w / 2 - .020, 1), (H, zm + w / 2 - .010, 0), (H - .012, zm + w / 2 + .010, 0), (half - .046, zm + w / 2 + .010, 0)]
        G = [[A(s * (x + h * q + (e_ if x > half else 0)), y, z) for x, z, q in sec] for y, h, e_ in zip(ys, hs, es)]; I = sh.grid(o, G, 'cover', closed=False, out=(s, 0, 0), dens=1.15); sh.cap(o, I[0], 'cover', BACK, .7); sh.cap(o, I[-1], 'cover', FRONT, .7)
        sh.prism(o, sh.rect(.016, w * .80, .004, 2, (a0 + .058, zm)), side(s), [(0, H - .003), (0, H + .006)], 'coverlatch', caps=(False, True))
    G = [[A(x, y, z + q) for x, z in ((-.072, zb + .012), (-.072, zb - .030), (-.056, zb - .046), (.056, zb - .046), (.072, zb - .030), (.072, zb + .012))] for y, q in ((r1 + .012, .010), (r1 + .022, 0), (yc - .070, 0), (yc - .045, .012))]; I = sh.grid(o, G, 'cover', closed=False, out=DOWN, dens=.8); sh.cap(o, I[0], 'cover', BACK, .5); sh.cap(o, I[-1], 'cover', FRONT, .6)

def end_collar(o, m, y0, y1, y2, r=.056):
    """What closes the guard in front: a square collar with a railed lug on top, a sleeve on the barrel before it."""
    B = m.B; zt = B + m.RAIL; f = sh.through('y')
    sh.prism(o, sh.rounded([(-.070, B - .138), (.070, B - .138), (.118, B - .085), (.118, B + .070), (.080, B + .120), (.074, zt - .022), (.050, zt), (-.050, zt), (-.074, zt - .022), (-.080, B + .120), (-.118, B + .070), (-.118, B - .085)], 0, 2), f, sh.soft_edge(y0, y1, .010, seg=1), 'endblock', dens=1.0, longest=.5)
    sh.turned(o, [(y1 - .01, .080), (y2 - .016, .080), (y2, .068), (y2, r)], 'sleeve', (0, 0, B), FRONT, 18, caps=(False, False))
    for s in (1, -1): dome(o, (s * .117, (y0 + y1) / 2, B - .030), (s, 0, 0), .0195, .008, 8, 'screw'); dome(o, (s * .072, (y0 + y1) / 2, zt - .040), (s, 0, 0), .0140, .007, 7, 'screw')

def flip_rear(o, y, zr, aim, ring=.0350, foot=(-.120, .165), wall=.0130, tube=0.0):
    """The folding rear one: a foot on the rail, high in front where its spring sits, a post that stands up behind it and carries a small round ring; a wheel on the right."""
    g = sh.through('x'); a, b = y + foot[0], y + foot[1]
    sh.prism(o, sh.rounded([(a, zr - .008), (b, zr - .008), (b, zr + .040), (b - .035, zr + .080), (b - .085, zr + .086), (y + .040, zr + .062), (y - .050, zr + .058), (a, zr + .024)], (0, 0, .015, .02, .02, .02, .02, .012), 2), g, sh.soft_edge(-.070, .070, .008, seg=1), 'foldbase', dens=1.4, longest=.5)
    for s in (1, -1): sh.prism(o, sh.rounded([(s * .050, zr + .004), (s * .050, zr - .038), (s * .076, zr - .038), (s * .088, zr - .020), (s * .088, zr + .012), (s * .066, zr + .026)][::s], 0, 2), sh.through('y'), sh.soft_edge(a + .02, b - .02, .005, seg=1), 'foldbase', dens=1.0)
    sh.turned(o, [(-.002, .0420), (.022, .0420), (.028, .0360)], 'foldknob', (.069, b - .062, zr + .040), RIGHT, 16, caps=(False, True), dens=1.4); sh.turned(o, [(-.081, .0165), (.081, .0165)], 'foldpin', (0, y, zr + .040), RIGHT, 8, dens=1.2); dome(o, (-.088, a + .06, zr - .012), LEFT, .0185, .009, 7, 'foldpin')
    for s in (1, -1): sh.prism(o, sh.rounded([(y - .034, zr + .030), (y + .034, zr + .030), (y + .030, zr + .110), (y + .024, aim - ring - (.008 if tube else .026)), (y - .024, aim - ring - (.008 if tube else .026)), (y - .036, zr + .110)], (0, 0, .01, .01, .01, .01), 2), side(s, .015), [(0, 0), (0, .021), (.003, .024)], 'foldleaf', caps=(True, True), dens=1.3)
    R = ring + wall; t = np.radians(np.linspace(-60, 240, 17)); L = np.r_[[(-.026, zr + .040), (.026, zr + .040), (.022, aim - R + .010)], np.stack([R * np.cos(t), aim + R * np.sin(t)], 1), [(-.022, aim - R + .010)]]
    sh.prism(o, L, sh.through('y'), sh.soft_edge(y - (.021 if tube else .034), y + (.021 if tube else .034), .006, seg=1), 'foldleaf', [sh.Hole(sh.circle(ring + (.005 if tube else 0), 20) + (0, aim), 0, pid='ring', dens=1.2)], 1.8)
    if tube: sh.prism(o, sh.circle(R + .0020, 24) + (0, aim), sh.through('y'), sh.soft_edge(y - tube, y + tube, .004, seg=1), 'foldleaf', [sh.Hole(sh.circle(ring, 24) + (0, aim), 0, pid='ring', dens=1.2)], 1.5)
def flip_front(o, y, zr, aim, top, foot=(-.090, .150), ears=True, tip=.0088):
    """The folding front one: the same foot turned round, a slender upright that parts into two ears round the post."""
    g = sh.through('x'); a, b = y + foot[0], y + foot[1]
    sh.prism(o, sh.rounded([(a, zr - .008), (b, zr - .008), (b, zr + .034), (b - .035, zr + .080), (y + .055, zr + .086), (y + .025, zr + .066), (y - .035, zr + .060), (a, zr + .022)], (0, 0, .015, .02, .02, .02, .02, .012), 2), g, sh.soft_edge(-.070, .070, .008, seg=1), 'foldbase', dens=1.3, longest=.5)
    for s in (1, -1): sh.prism(o, sh.rounded([(s * .050, zr + .004), (s * .050, zr - .038), (s * .076, zr - .038), (s * .088, zr - .020), (s * .088, zr + .012), (s * .066, zr + .026)][::s], 0, 2), sh.through('y'), sh.soft_edge(a + .02, b - .02, .005, seg=1), 'foldbase', dens=.9)
    sh.turned(o, [(-.080, .0165), (.080, .0165)], 'foldpin', (0, y, zr + .040), RIGHT, 8); dome(o, (.088, b - .06, zr - .012), RIGHT, .0185, .012, 7, 'foldpin'); dome(o, (-.088, b - .06, zr - .012), LEFT, .0185, .007, 7, 'foldpin')
    zb = aim - .075; sh.prism(o, sh.rounded([(-.034, zr + .040), (.034, zr + .040), (.030, zb), (-.030, zb)], (0, 0, .006, .006), 2), sh.through('y'), sh.soft_edge(y - .036, y + .032, .005, seg=1), 'foldleaf', dens=1.3)
    for s in (1, -1): sh.prism(o, sh.rounded([(y - .036, zb - .010), (y + .032, zb - .010), (y + .030, top - .014), (y + .016, top), (y - .020, top), (y - .034, top - .014)], 0, 2), lambda q, c, h, s=s: A(s * (.0215 + (c - zb) * .05 + h), q, c), [(0, 0), (0, .0190)], 'foldleaf', dens=1.4)
    sh.turned(o, [(zb - .004, .0150), (zb + .012, .0150), (zb + .016, tip + .0012), (aim, tip)], 'post', (0, y, 0), UP, 8, caps=(False, True), dens=1.6)
def grip_mk11():
    """The common one, but leaning far back: a finger bump, a foot whose heel stands out."""
    return [((-.012, .345), (.262, .262), .070, .05, .05), ((-.030, .238), (.214, .150), .075, .066, .055), ((-.066, .125), (.182, .035), .079, .070, .055), ((-.110, .040), (.156, -.052), .081, .074, .055), ((-.134, .000), (.166, -.092), .081, .074, .046), ((-.150, -.026), (.158, -.122), .081, .074, .046),
            ((-.170, -.060), (.106, -.156), .081, .074, .055), ((-.236, -.155), (.056, -.256), .082, .074, .056), ((-.318, -.262), (.004, -.372), .084, .074, .056), ((-.366, -.318), (-.010, -.418), .088, .074, .056), ((-.360, -.334), (-.008, -.432), .083, .070, .052)]

# ══ the ScopedMk18 ═══════════════════════════════════════════════════════════
chamf = lambda w, h, c, at=(0, 0): sh.rounded([(at[0] - w / 2, at[1] - h / 2), (at[0] + w / 2, at[1] - h / 2), (at[0] + w / 2, at[1] + h / 2), (at[0] - w / 2, at[1] + h / 2)], c, 2)
def billet_upper(b, m, slot, back=(.105, .115), pitch=.0660):
    """Cut from one block: flat flanks, a back that is broken off slanting above, on the left the long slot its handle runs in, a low fine rail all along."""
    B, W = m.B, m.UW; s = B + m.SPLIT; h = B + m.HUMP; k = b.mark()
    P = [(W - .008, s), (W, s + .010), (W, B + .085), (W - .012, B + .100), (.066, h - .012), (.058, h)]; L = [(-x, z) for x, z in P[::-1]][::-1]; L = P + [(-x, z) for x, z in P[::-1]]
    sh.prism(b, L, sh.through('y'), sh.soft_edge(m.R, m.F, .008, seg=1), 'upper', longest=.34, dens=1.05)
    y0, y1, z0, z1 = m.PORT; port = sh.rect(y1 - y0, z1 - z0, .022, 3, ((y0 + y1) / 2, B + (z0 + z1) / 2)); d, u = back
    cut(b, k, lambda t: sh.prism(t, sh.rounded([(-.090, s - .02), (.090, s - .02), (.090, B + .062), (.052, B + .100), (-.052, B + .100), (-.090, B + .062)], .012, 2), sh.through('y'), [(0, m.R + .040), (0, m.F - .045)], 'inside', dens=.25),
        lambda t: sh.prism(t, port, side(1), [(0, .060), (0, W - .006), (-.005, W + .0015)], 'portedge', dens=.8),
        lambda t: sh.prism(t, sh.stadium((slot[0], slot[2]), (slot[1], slot[2]), .0165, 4), side(-1), [(0, .070), (0, W + .01)], 'slotwall', dens=.8),
        lambda t: sh.turned(t, [(0, .062), (.30, .062)], 'inside', (0, m.F - .06, B), FRONT, 8, dens=.25),
        lambda t: sh.prism(t, [(m.R - .02, h - u - .02 * u / d), (m.R - .02, h + .02), (m.R + d + .02 * d / u, h + .02)], sh.through('x'), [(0, -.3), (0, .3)], 'upper', dens=1.2))
    sh.box(b, (-W + .012, slot[0] - .02, slot[2] - .022), (-W + .020, slot[1] + .02, slot[2] + .022), 'slotbar', 0, 'x', caps=(True, True), dens=.8)
    y = m.R + d + .012; rail(b, lambda a, c, q: A(c, y + a, h - .002 + q), m.F - y - .002, .118, m.RAIL - m.HUMP + .002, pitch, deep=.017)
    flap(b, m, .108, press=.050); deflector(b, m, y0 - .140, y0 - .024, -.040, .048, .036)
    # a relief along each flank: a thin raised step, and a screw
    for q in (1, -1): dome(b, (q * W, m.R + .120, B + .060), (q, 0, 0), .0170, .005, 8, 'screw')

def billet_lower(b, m, tail, well, back=()):
    """The lower half in slabs: a well whose front is hollowed and flares to a lip, a raised field on each flank, a block behind that holds the tube. well: its outline from the side."""
    B, W = m.B, m.LW; s = B + m.SPLIT; y, deep, wide, long, lean, _ = m.MAG; top = s + m.LIPS; tan = math.tan(math.radians(lean)); hw, hd = wide / 2 + .0120, deep / 2 / math.cos(math.radians(lean)) + .010; g = sh.through('x')
    hole = lambda t: sh.prism(t, sh.rect(2 * hw, 2 * hd, .020, 2), lambda a, q, h: A(a, y + q + tan * (top - h), h), [(0, -.02), (0, s + .02)], 'well', dens=.4)
    k = b.mark(); sh.prism(b, sh.rounded([(tail[0][0], s + .002), *tail, (m.W0 + .010, m.GT - .004), (m.W0 + .010, s + .002)], (0, 0, *([.03] * (len(tail) - 1)), 0, 0), 3), g, sh.soft_edge(-W, W, .010, seg=1), 'lower', longest=.45, dens=1.4, side_dens=.7); hw += .002; cut(b, k, hole); hw -= .002
    k = b.mark(); sh.prism(b, sh.rounded(well, (0, .015, .010, .05, .045, 0), 4), g, sh.soft_edge(-m.WW, m.WW, .010, seg=1), 'lower', longest=.45, dens=1.3, side_dens=.8); cut(b, k, hole)
    sh.prism(b, sh.rounded(back, (.0, .02, .03, .02), 3), g, sh.soft_edge(-m.UW - .002, m.UW + .002, .012, seg=1), 'lower', dens=1.2, longest=.4)
def slim_guard(o, m, y0, y1, high, below, half=.120, low=.130, nose=(), pitch=.0660):
    """The long slim one: a low rail along its whole top, long slots cut through the slopes above and below, its nose cut back below. high, below: the slots (from, to)."""
    B = m.B; zt = B + m.HUMP; zb = B - low; k = o.mark(); hi, lo = .070, -.030; f = sh.through('y')
    sh.prism(o, sh.rounded([(-.058, zb), (.058, zb), (half, B + lo), (half, B + hi), (.066, zt - .008), (.058, zt), (-.058, zt), (-.066, zt - .008), (-half, B + hi), (-half, B + lo)], 0, 2), f, sh.soft_edge(y0, y1, .007, seg=1), 'rguard', [sh.Hole(sh.circle(.092, 16) + (0, B), 0, pid='inside', dens=.35)], 1.0, longest=.30)
    up, dn = A(half - .066, 0, zt - .008 - B - hi), A(half - .058, 0, B + lo - zb); nu, nd = A(up[2], 0, up[0]), A(dn[2], 0, -dn[0]); cu, cd = A(half, 0, B + hi) * .62 + A(.066, 0, zt - .008) * .38, A(half, 0, B + lo) * .60 + A(.058, 0, zb) * .40
    for s in (1, -1):
        for spans, c, n in ((high, cu, nu), (below, cd, nd)): f_ = sh.look_frame(c * (s, 1, 1), n * (s, 1, 1), FRONT); cut(o, k, lambda t: [sh.prism(t, chamf(q[2] if len(q) > 2 else .030, q[1] - q[0], .0095, (0, (q[0] + q[1]) / 2)), f_, [(0, -.080), (0, .010)], 'vent', dens=.8) for q in spans])
    cut(o, k, lambda t: sh.prism(t, nose, sh.through('x'), [(0, -.3), (0, .3)], 'rguard', dens=1.0))
    rail(o, lambda a, b, u: A(b, y0 + .002 + a, zt - .002 + u), y1 - y0 - .050, .118, m.RAIL - m.HUMP + .002, pitch, deep=.017)
def clamp_block(o, m, y0, y1, half=.120):
    """What holds the guard to the receiver: a block on each flank low behind, two screws in it, its front end broken off slanting."""
    B = m.B
    for s in (1, -1):
        sh.prism(o, sh.rounded([(y0, B - .138), (y1 - .050, B - .138), (y1, B - .085), (y1 - .012, B - .032), (y0, B - .032)], (.012, .01, .012, .012, .01), 2), side(s), [(0, .055), (0, half + .012), (.007, half + .019)], 'clampblock', caps=(True, True), dens=1.1)
        for y in (y0 + .060, y0 + .170): sh.turned(o, [(-.004, .0190), (.006, .0180)], 'screw', (s * (half + .019), y, B - .085), (s, 0, 0), 8, caps=(False, True), dens=1.3)

def brake(o, m, y0, y1, yc, cuts, r=.063, bore=.025):
    """The muzzle brake: rings and a lock nut behind, then a tube with three windows right through it."""
    B = m.B; at = (0, 0, B); k = o.mark()
    sh.turned(o, [(yc - .01, r * .97), (y1 - .012, r), (y1, r * .90)], 'muzzle', at, FRONT, 20, bore=[(y1, .044), (yc + .012, .044), (yc + .010, bore)], bore_dens=.7, mouth_pid='crown', dens=1.2)
    cut(o, k, lambda t: [sh.prism(t, chamf(.040, .084, .013, (y, B)), lambda a, b, h: A(h, a + (b - B) * -.16, b), [(0, -.2), (0, .2)], 'cutedge', dens=.8) for y in cuts])
    sh.turned(o, [(y0, .067), (y0 + .042, .071), (y0 + .046, .063), (y0 + .058, .063), (y0 + .062, .083), (y0 + .108, .083), (y0 + .113, .066), (y0 + .126, .075), (yc + .004, .075), (yc + .010, .062)], 'locknut', at, FRONT, 14, caps=(True, False), dens=1.1, flute=lambda a, y: .93 if y0 + .060 < y < y0 + .110 and (a % 90) < 24 else 1.0)

def strut_rear(o, y, zr, aim, top, ring=.0340):
    """The folding rear one with three-cornered cheeks: a long low foot, a ring on an upright leaf, a slanted strut before it, a thumb wheel behind."""
    g = sh.through('x'); a, b = y - .150, y + .200
    sh.prism(o, sh.rounded([(a, zr - .008), (b, zr - .008), (b, zr + .030), (b - .045, zr + .076), (y + .060, zr + .082), (y + .020, zr + .052), (y - .070, zr + .050), (a + .030, zr + .068), (a, zr + .050)], (0, 0, .012, .02, .02, .02, .02, .015, .015), 2), g, sh.soft_edge(-.066, .066, .008, seg=1), 'foldbase', dens=1.4, longest=.5)
    for s in (1, -1):
        sh.prism(o, sh.rounded([(s * .048, zr + .004), (s * .048, zr - .034), (s * .072, zr - .034), (s * .083, zr - .018), (s * .083, zr + .012), (s * .062, zr + .026)][::s], 0, 2), sh.through('y'), sh.soft_edge(a + .03, b - .02, .005, seg=1), 'foldbase', dens=1.0)
        P = [(y - .020, zr + .040), (y + .130, zr + .062), (y + .125, aim - .050), (y + .085, aim - .020), (y + .016, top), (y - .012, top - .004)]; H = [(y + .008, zr + .092), (y + .092, zr + .096), (y + .088, aim - .060), (y + .010, aim - .008)]
        sh.prism(o, sh.rounded(P, (0, 0, .012, .012, .008, .006), 2), side(s, .050), [(0, 0), (0, .012), (.002, .014)], 'foldleaf', [sh.Hole(sh.rounded(H, .008, 2), 0, dens=.8)], 1.3)
    sh.turned(o, [(-.074, .0150), (.074, .0150)], 'foldpin', (0, y - .002, zr + .046), RIGHT, 8, dens=1.2); sh.turned(o, [(-.044, .0230), (.044, .0230)], 'foldknob', (0, a + .058, zr + .070), RIGHT, 12, dens=1.3, flute=lambda q, h: .90 if (q % 60) < 20 else 1.0); dome(o, (-.083, b - .07, zr - .010), LEFT, .0175, .009, 7, 'foldpin')
    R = ring + .0125; t = np.radians(np.linspace(-60, 240, 17)); L = np.r_[[(-.046, zr + .036), (.046, zr + .036), (.046, zr + .074), (.024, zr + .096), (.021, aim - R + .010)], np.stack([R * np.cos(t), aim + R * np.sin(t)], 1), [(-.021, aim - R + .010), (-.024, zr + .096), (-.046, zr + .074)]]
    sh.prism(o, L, sh.through('y'), sh.soft_edge(y - .010, y + .012, .0035, seg=1), 'foldleaf', [sh.Hole(sh.circle(ring, 20) + (0, aim), 0, pid='ring', dens=1.2)], 1.8)
def strut_front(o, y, zr, aim, top, foot=(-.150, .170), tip=.0086):
    """The front one of the same make: its cheeks stand as ears beside the post."""
    g = sh.through('x'); a, b = y + foot[0], y + foot[1]
    sh.prism(o, sh.rounded([(a, zr - .008), (b, zr - .008), (b, zr + .026), (b - .040, zr + .072), (y + .070, zr + .076), (y + .030, zr + .052), (y - .050, zr + .052), (a + .060, zr + .070), (a + .010, zr + .050)], (0, 0, .012, .02, .02, .02, .02, .02, .015), 2), g, sh.soft_edge(-.066, .066, .008, seg=1), 'foldbase', dens=1.2, longest=.5)
    for s in (1, -1):
        sh.prism(o, sh.rounded([(s * .048, zr + .004), (s * .048, zr - .034), (s * .072, zr - .034), (s * .083, zr - .018), (s * .083, zr + .012), (s * .062, zr + .026)][::s], 0, 2), sh.through('y'), sh.soft_edge(a + .03, b - .02, .005, seg=1), 'foldbase', dens=.9)
        P = [(y - .022, zr + .040), (y + .100, zr + .050), (y + .030, top - .030), (y + .012, top), (y - .012, top), (y - .022, top - .014)]; H = [(y + .004, zr + .078), (y + .056, zr + .080), (y + .016, aim - .040), (y + .002, aim - .040)]
        sh.prism(o, sh.rounded(P, (0, 0, .006, .004, .004, .004), 2), lambda q, c, h, s=s: A(s * (.0235 + max(0, c - aim + .03) * .15 + h), q, c), [(0, 0), (0, .0120), (.002, .0140)], 'foldleaf', [sh.Hole(sh.rounded(H, .005, 2), 0, dens=.8)], 1.3)
    zb = aim - .072; sh.prism(o, sh.rounded([(-.026, zr + .036), (.026, zr + .036), (.025, zb), (-.025, zb)], 0, 2), sh.through('y'), sh.soft_edge(y - .016, y + .016, .004, seg=1), 'foldleaf', dens=1.2)
    sh.turned(o, [(zb - .004, .0140), (zb + .010, .0140), (zb + .014, tip + .0012), (aim, tip)], 'post', (0, y, 0), UP, 8, caps=(False, True), dens=1.6); sh.turned(o, [(-.052, .0150), (.052, .0150)], 'foldpin', (0, y, zr + .048), RIGHT, 8); dome(o, (.083, b - .07, zr - .010), RIGHT, .0175, .011, 7, 'foldpin')

def heavy_stock(o, m, y0, outline, top=.105, step=-.030, cheek=(-.680, -1.320), end=-1.445):
    """The chunky adjustable one: a thick slab with a straight foot, a round sleeve above it, on that a cheek piece with its posts, in its flank the windows of its two wheels, behind it a grooved pad. outline: the slab, from the side."""
    B = m.B; zt = B + top; g = sh.through('x'); k = o.mark(); w = .082
    H = [sh.Hole(sh.rounded([(-1.030, .305), (-.800, .305), (-.800, .402), (-1.030, .402)], .018, 2), .003, .034, 'stock', 'stockdark', .9), sh.Hole(sh.stadium((-1.150, .325), (-1.150, .470), .0310, 3), .003, .030, 'stock', 'stockdark', .9), sh.Hole(sh.rounded([(-.600, .288), (-.460, .288), (-.460, .392), (-.600, .392)], .014, 2), .003, .012, 'stock', 'stock', .8)]
    sh.prism(o, outline, side(1), [(0, 0), (0, w - .013), (.013, w)], 'stock', H, 1.1, caps=(False, True), longest=.6, side_dens=.9)
    sh.turned(o, [(-.040, .046), (.040, .046)], 'wheel', (w - .034, -.915, .354), UP, 14, dens=1.2)
    for i in range(3): sh.prism(o, sh.rect(.050, .0170, 0, 2, (-1.150, .350 + i * .048)), side(1), [(0, w - .032), (0, w - .010)], 'stockdark', caps=(False, True), dens=.8)
    sh.turned(o, [(-.004, .040), (.012, .040), (.018, .034)], 'stockknob', (w, -1.145, .205), RIGHT, 14, caps=(False, True), dens=1.2)
    sh.mirror(o, k)
    L = sh.rounded([(-.096, B + step), (.096, B + step), (.108, B + .010), (.104, zt - .034), (.052, zt), (-.052, zt), (-.104, zt - .034), (-.108, B + .010)], (.012, .012, .03, .045, .04, .04, .045, .03), 3); sh.prism(o, L, sh.through('y'), sh.soft_edge(end + .010, y0, .012, seg=1), 'stock', longest=.34, dens=1.1)
    c0, c1 = cheek; L = sh.rounded([(-.112, B + .026), (.112, B + .026), (.116, zt - .020), (.060, zt + .030), (-.060, zt + .030), (-.116, zt - .020)], (.008, .008, .05, .05, .05, .05), 3); sh.prism(o, L, sh.through('y'), sh.soft_edge(c1, c0, .012, seg=1), 'cheek', longest=.34, dens=1.25)
    for s in (1, -1): dome(o, (s * .1125, c0 - .080, B + .050), (s, 0, 0), .0150, .005, 8, 'screw')
    # the pad with its grooves, leaning as the slab ends
    ye = lambda z: -1.370 + (end + 1.370) * (z - .17) / .47; Q = sh.rounded([(-.070, .138), (.070, .138), (.092, B + step), (.092, zt - .020), (.060, zt + .004), (-.060, zt + .004), (-.092, zt - .020), (-.092, B + step)], (.03, .03, 0, .03, .03, .03, .03, 0), 3)
    sh.prism(o, Q, lambda a, b, h: A(a, ye(b) + .030 - h, b), sh.soft_edge(0, .058, .010, seg=1), 'pad', longest=.6, dens=1.25)
def grip_s3():
    """The S curved one with three waves for the fingers."""
    return [((-.040, .400), (.158, .345), .066, .05, .05), ((-.034, .325), (.166, .285), .069, .055, .05), ((-.044, .235), (.160, .190), .073, .060, .048), ((-.084, .150), (.132, .105), .076, .064, .046), ((-.120, .088), (.148, .042), .078, .068, .040), ((-.156, .018), (.098, -.024), .078, .068, .048),
            ((-.178, -.022), (.118, -.068), .079, .068, .040), ((-.208, -.080), (.072, -.126), .079, .068, .048), ((-.226, -.112), (.088, -.176), .080, .068, .042), ((-.238, -.134), (.082, -.208), .081, .068, .048), ((-.230, -.150), (.078, -.222), .076, .062, .046)]
def grip_waves(amp=.026):
    """The S curved one with rounded waves: its back hollow under the receiver and full below, three crests between the fingers in front, a foot that slants."""
    u = np.linspace(0, 1, 60); back = np.array(sh.spline([(-.044, .440), (-.032, .335), (-.050, .240), (-.104, .140), (-.158, .035), (-.206, -.062), (-.240, -.140)], 60)); front = np.array(sh.spline([(.158, .385), (.160, .290), (.146, .200), (.126, .110), (.112, .020), (.092, -.080), (.070, -.206)], 60)); R = []
    for t in [0, .16, .31, *[.31 + .675 * (i + q) / 3 for i in range(3) for q in (.28, .50, .72, 1.0)], 1.0]:
        b, f = np.array([np.interp(t, u, back[:, i]) for i in (0, 1)]), np.array([np.interp(t, u, front[:, i]) for i in (0, 1)]); q = (t - .31) / .675 * 3
        if 0 < q < 3: v = (.5 - .5 * math.cos(2 * math.pi * q)) ** .7; f += np.array([.94, -.34]) * (amp * (v - .35))
        e = .006 if t == 1.0 else 0; w = float(np.interp(t, (0, .25, .6, 1), (.066, .073, .079, .081))) - e; d = f - b; d /= np.linalg.norm(d); R.append((tuple(b + d * e), tuple(f - d * e), w, .058 if t > .2 else .05, .050))
    return R
def side_handle(o, m, y, z0=.045, z1=.205):
    """The charging handle on the left flank: a block with slanted ribs that stands out, a thin plate before it."""
    B, W = m.B, m.UW; f = side(-1); a, b = y, y + .200
    sh.prism(o, sh.rounded([(a + .050, B + z0), (b - .010, B + z0), (b, B + z0 + .020), (b, B + z1 - .050), (b - .020, B + z1 - .010), (a, B + z1 - .010), (a, B + z0 + .075)], .010, 2), f, [(0, W + .002), (0, W + .038), (.008, W + .048)], 'handle', caps=(True, True), dens=1.4)
    for i in range(6):                                                                                                    # the ribs run out flat at both ends
        c = a + .020 + i * .0258; p0, p1 = f(c + .040, B + z0 + .010, W + .0465), f(c + .013, B + z1 - .018, W + .0465); d = A(0, .0062, 0)
        sh.grid(o, [[p - d, p + A(-.0085 * q, 0, 0), p + d] for p, q in ((p0, 0), (p0 * .92 + p1 * .08, 1), (p0 * .08 + p1 * .92, 1), (p1, 0))], 'handle', closed=False, out=LEFT, dens=1.1)
    sh.prism(o, sh.rounded([(b - .02, B + z1 - .070), (b + .170, B + z1 - .070), (b + .180, B + z1 - .060), (b + .180, B + z1 - .008), (b - .02, B + z1 - .008)], 0, 2), f, [(0, W + .006), (0, W + .018), (.004, W + .022)], 'handle', caps=(True, True), dens=1.1)
    sh.box(o, (-W + .013, a + .070, B + .070), (-W - .004, a + .150, B + .100), 'handle', 0, 'x', dens=.7)
