"""gun.py: the shape of the LeverAction, a ranch rifle that has hung over a door for sixty years. A prop for a video game: the outside, and what an opened action lets one see.

Studs, 5.9 to a meter (.15 to an inch). Muzzle +Y, top +Z, right side +X. Everything below is written with the middle of the bore at height 0; shape() lifts it by LIFT, so that (0, 0, 0) is the middle of the closed hand.
Body (brass receiver, both tangs, loading gate, saddle ring with its ear tag, what one sees inside) · Barrel (eight sides, both sights) · Tube (magazine tube, its band and plug) · Stock (walnut, butt plate, wire on the wrist, leather cuff with five rounds)
· Guard (the fore-end with its cap) · Lever (the big loop, cord wound round it) · Bolt · Hammer · Trigger · Shell (the round that goes in through the gate)."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', '..', 'kit'))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'LeverAction', 'Rifle'

# ── the numbers everything hangs on ──────────────────────────────────────────
LIFT = np.array([0, 0, .92])                         # the bore's height over the hand
W, TOP = .096, .090                                  # the receiver: half as wide, its top
REAR, FACE = .540, 1.520                             # its back and its front
BREECH = 1.270                                       # where the chamber begins, and the closed bolt ends
A0, A1 = .0690, .0640                                # the barrel: from its middle to a flat, at the receiver and at the muzzle
MUZZLE = 4.450
TUBE, RT = -.1200, .0465                             # the magazine tube: its middle, half as thick
NOSE = 3.055                                         # where the fore-end ends
AIM = .1720                                          # the eye's height over the bore: through the notch to the bead
REARSIGHT = 2.040
PIN = (1.160, -.226)                                 # what the lever turns about
HPIN = (.602, -.185)                                 # and the hammer
FAR, SWING, COCK = .385, 74, 51
GATE = (1.090, 1.360, -.118, .0500)                  # the loading gate: from, to (the middles of its round ends), height, half as high
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))        # a flank: along the gun, up, out
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def cut(o, m, *q): sh.carve(o, tool(*q), m)
def solid(o, L, frame, levels, pid, **kw): return sh.prism(o, L, frame, levels, pid, **kw)

# ── the lines of the wrist ───────────────────────────────────────────────────
#        y      comb    belly  half as wide, how square, how much slimmer above
ROWS = np.array([
    (.538, -.1120, -.2880, .0880, .40, .00), (.460, -.1290, -.3060, .0880, .50, .00), (.300, -.1590, -.3400, .0870, .66, .02), (.150, -.1850, -.3740, .0860, .80, .03), (.000, -.2000, -.4080, .0860, .86, .04), (-.150, -.2010, -.4420, .0875, .86, .06),
    (-.270, -.1820, -.4790, .0895, .84, .10), (-.355, -.1500, -.5080, .0915, .80, .15), (-.430, -.1260, -.5340, .0930, .76, .20), (-.530, -.1210, -.5680, .0950, .74, .24), (-.750, -.1450, -.6430, .0985, .72, .27), (-1.000, -.1780, -.7300, .1020, .70, .29), (-1.250, -.2100, -.8150, .1050, .68, .29), (-1.400, -.2290, -.8640, .1065, .67, .28), (-1.500, -.2420, -.8960, .1070, .66, .27)])
def row(y): return [float(y)] + [float(sh.pchip(-ROWS[:, 0], ROWS[:, i], [-y])[0]) for i in range(1, 6)]
comb = lambda y: row(y)[1]
belly = lambda y: row(y)[2]
def section(r, n=26, grow=0.0):
    """One ring of the stock, between its comb and its belly."""
    y, T, B, hw, sq, slim = r; t = np.arange(n) * 2 * np.pi / n; u, s = np.cos(t), np.sin(t); P = lambda q: np.sign(q) * np.abs(q) ** sq; v = (P(u) + 1) / 2
    return np.stack([P(s) * (hw * (1 - slim * v ** 1.6) + grow), np.full(n, y), B - grow + (T - B + 2 * grow) * v], 1)
def flank(y, z, s=1, grow=0.0):
    """Where the stock's side is at this place."""
    P = section(row(y), 180, grow); P = P[P[:, 0] * s > 0]; i = np.argsort(P[:, 2]); return np.array([np.interp(z, P[i, 2], P[i, 0]), y, z])

# ── the receiver ─────────────────────────────────────────────────────────────
def roof(y): return float(sh.pchip([.53, .545, .570, .605, .650, .700, .750, 1.6], [-.108, -.096, -.066, -.006, .050, .081, TOP, TOP], [y])[0])
def low(y): return float(np.interp(y, [REAR, 1.05, FACE], [-.2900, -.2700, -.2640]))
def receiver(b):
    m = b.mark()
    def ring(y, out=0.0): return [(x, y, z) for x, z in sh.rounded([(-W - out, low(y) - out), (W + out, low(y) - out), (W + out, roof(y) + out), (-W - out, roof(y) + out)], (.013, .013, .034, .034), 4)]
    G = [ring(REAR, -.004), ring(REAR + .004), ring(.570), ring(.605), ring(.650), ring(.700), ring(.750), ring(1.05), ring(FACE - .005), ring(FACE, -.005)]
    I = sh.grid(b, G, 'receiver', dens=1.35, parts=[(0, 8, 1.35), (8, 16, 1.35)]); sh.cap(b, I[0], 'receiver', BACK, .5); sh.cap(b, I[-1], 'receiver', FRONT, .8)
    y0, y1, gz, gr = GATE
    cut(b, m, lambda t: solid(t, sh.rounded([(-.0565, -.020), (.0565, -.020), (.0565, .30), (-.0565, .30)], 0), sh.through('y'), [(0, .30), (0, BREECH)], 'inside', dens=.8))                       # the way of the bolt, open above
    cut(b, m, lambda t: solid(t, sh.rect(.092, .30, 0, 2, (0, -.150)), sh.through('y'), [(0, .665), (0, BREECH + .100)], 'inside', dens=.6))                                                         # and the room under it, open below, where the lever goes up
    cut(b, m, lambda t: sh.box(t, (-.0300, .20, -.40), (.0300, .690, .40), 'inside', 0, 'x', dens=.5))                                                                                                # what the hammer swings in
    cut(b, m, lambda t: solid(t, sh.stadium((y0, gz), (y1, gz), gr, 7), side(1), [(.003, .0700), (0, .0900), (0, W - .003), (-.004, W + .001), (-.004, .12)], 'gateedge', dens=.9))
    # the ring of the chamber, that one sees when the bolt is back; the round goes in there
    sh.turned(b, [(-BREECH - .010, .0545), (-BREECH + .0020, .0545)], 'breech', (0, 0, .0), BACK, 18, bore=[(-BREECH + .0020, .0420), (-BREECH - .20, .0390)], caps=(False, True), dens=.9)
    gate(b)
def gate(b):
    """A leaf of spring steel: it lies flush behind and gives way in front, where a thumb pushes the rounds in."""
    y0, y1, gz, gr = GATE; r = gr - .0045; dip = lambda a, c: -.0135 * float(sh.smooth(a, y0 + .10, y1 + .02)) - .0060 * float(np.exp(-((a - y1 + .03) / .06) ** 2 - ((c - gz) / .032) ** 2))
    L = sh.stadium((y0, gz), (y1, gz), r, 7); xs = np.linspace(y0 - .5 * r, y1 + .45 * r, 6); f = sh.bent(side(1), dip); m = sh.inward_normals(L)
    I = sh.grid(b, [[f(a, c, h) for a, c in L + m * i] for i, h in ((0, W - .016), (0, W - .0010), (.004, W + .0020), (.022, W + .0022))], 'gate', dens=1.4, out=RIGHT, plane=((0, 1., 0), (0, 0, 1.))); sh.cap(b, I[-1], 'gate', RIGHT, 1.4)
    sh.screw(b, (W + .0010, y0 - .002, gz), RIGHT, .0165, 25, 'slot', .0050, .0030, .0030, 10)

SCREWS = ((1, PIN[0], PIN[1], .0230, 65), (-1, PIN[0], PIN[1], .0230, 20), (1, HPIN[0] + .028, HPIN[1] - .010, .0190, 100), (-1, HPIN[0] + .028, HPIN[1] - .010, .0190, 40), (1, 1.468, -.222, .0165, 10), (-1, 1.468, -.222, .0165, 80), (1, .805, -.232, .0150, 50), (-1, .905, -.236, .0150, 130), (1, .770, .038, .0135, 75))
def fittings(b):
    for s, y, z, r, a in SCREWS: sh.screw(b, (s * W, y, z), (s, 0, 0), r, a, 'slot', .0048, .0030, .0032, 10)
    # upper tang: brass, one with the receiver, on the wrist down to its screw; open where the hammer goes back
    T = lambda s, w: s * np.interp(w, [-.020, .10, .30, .56], [.0330, .0350, .0420, .0520]); m = b.mark(); ys = [-.020, -.012, .010, .10, .20, .30, .42, .555]; hw = [.012, .024, .0330, .0350, .0380, .0420, .0470, .0520]
    def ring(y, w): t = max(comb(y), -.1115 if y > .5 else -9) + .0065; return [(-w, y, t - .042), (w, y, t - .042), (w, y, t - .004), (w - .004, y, t), (-w + .004, y, t), (-w, y, t - .004)]
    I = sh.grid(b, [ring(y, w) for y, w in zip(ys, hw)], 'tang', dens=1.3, parts=[(0, 1, .2), (1, 6, 1.3)]); sh.cap(b, I[0], 'tang', BACK, .8); sh.cap(b, I[-1], 'tang', FRONT, .2)
    cut(b, m, lambda t: solid(t, sh.rounded([(.60, -.0290), (.60, .0290), (.395, .0290), (.368, .0200), (.368, -.0200), (.395, -.0290)], (0, 0, .01, .01, .01, .01), 2), lambda y, x, h: np.array([x, y, h]), [(0, -.40), (0, .2)], 'inside', dens=.6))
    sh.screw(b, (0, .055, comb(.055) + .0050), np.array([0, .13, 1]), .0215, 60, 'slot', .0040, .0030, .0032, 12)
    # lower tang, with the slot of the trigger and the little stud that holds the lever shut
    def ring(y, w): t = belly(y) - .0065; return [(w, y, t + .036), (-w, y, t + .036), (-w, y, t + .004), (-w + .004, y, t), (w - .004, y, t), (w, y, t + .004)]
    ys = [-.050, -.042, -.020, .10, .28, .45, .555]; I = sh.grid(b, [ring(y, w) for y, w in zip(ys, [.012, .022, .0310, .0330, .0360, .0400, .0440])], 'tang', dens=.9, parts=[(0, 1, .2), (1, 6, .9)]); sh.cap(b, I[0], 'tang', BACK, .8); sh.cap(b, I[-1], 'tang', FRONT, .2)
    sh.turned(b, [(-.004, .0095), (.0080, .0095), (.0110, .0060)], 'screw', (0, .330, belly(.330) - .0065), DOWN, 10, caps=(False, True)); sh.plate(b, sh.rect(.034, .105, .012, 3, (0, .455)), lambda a, y, h: np.array([-a, y, belly(y) - .0065 - h]), [(0, -.004), (0, .0032)], 'slot', .7)
    ring_and_tag(b); inside(b)
RINGAT = (.800, -.012)
def ring_and_tag(b):
    """The saddle ring on the left: a stud with an eye, the ring in it, and from the ring a calf's ear tag on a loop of wire."""
    y, z = RINGAT; sh.turned(b, [(-.004, .0300), (.0040, .0300), (.0075, .0260), (.0090, .0150), (.0160, .0130)], 'ringstud', (-W, y, z), LEFT, 12, caps=(False, False), dens=1.3)
    t = np.arange(10) * 2 * np.pi / 10; e = np.array([-W - .0270, y, z]); sh.tube(b, [e + np.array([.0160 * math.cos(a), 0, .0160 * math.sin(a)]) for a in t], .0062, 'ringstud', 5, True, up=FRONT, dens=1.0)
    r = .0820; c = e + np.array([-.0060, .012, -.0160 - r + .0140]); lean = np.array([-.10, .06, -1.0]); lean /= np.linalg.norm(lean); u = np.array([0, 1., .06]); u /= np.linalg.norm(u); t = np.arange(18) * 2 * np.pi / 18; top = e + np.array([-.0020, 0, -.0070]); c = top + lean * r
    sh.tube(b, [c + r * (math.cos(a) * u + math.sin(a) * lean) for a in t], .0098, 'saddlering', 5, True, up=RIGHT, dens=1.0)
    # the tag: a yellow leaf of plastic with a hole in its neck, a number on it
    q = c + r * lean + np.array([0, .004, 0]); w = np.array([0, .018, -1.0]); w /= np.linalg.norm(w); n = np.array([-1., 0, -.10]); n -= w * (n @ w); n /= np.linalg.norm(n); a_ = np.cross(n, -w) * -1; hole = q + w * .0250; hole[0] -= .0040
    f = lambda a, d, h: hole + np.cross(-w, n) * a - w * d + n * (h + .010 * math.sin(d * 14) - .010 * abs(a) / .07)
    L = sh.rounded([(-.0180, .0190), (.0180, .0190), (.0200, -.0200), (.0660, -.0480), (.0700, -.1580), (-.0700, -.1580), (-.0660, -.0480), (-.0200, -.0200)], (.012, .012, .010, .020, .016, .016, .020, .010), 2)
    sh.prism(b, L, f, [(.0015, -.0045), (0, -.0030), (0, .0030), (.0015, .0045)], 'eartag', [sh.Hole(sh.circle(.0085, 8), 0, dens=.3)], dens=1.6)
    k = .0190; m_ = (q + hole) / 2; sh.tube(b, [m_ + k * (math.cos(a) * n + math.sin(a) * np.array([0, 0, 1.0])) for a in np.arange(9) * 2 * np.pi / 9], .0036, 'wire', 4, True, up=FRONT, dens=.8)
    G_ = globals(); G_['TAG'] = (hole, w, n)
def inside(b):
    """What lies under the bolt: the carrier that lifts the next round, a trough of steel between its walls."""
    S_ = [(-.0440, -.2060), (.0440, -.2060), (.0440, -.1500), (.0360, -.1500), (.0270, -.1620), (0, -.1680), (-.0270, -.1620), (-.0360, -.1500), (-.0440, -.1500)]; sh.prism(b, S_, sh.through('y'), [(0, .880), (0, BREECH + .09)], 'carrier', dens=.7)
    for s in (1, -1): sh.box(b, (s * .0580, .775, .020), (s * .0770, .838, TOP + .0012), 'lug', .002, 'z', seg=1, dens=1.0)          # the two bars that lock the bolt, seen from above in the rails

def body():
    b = sh.Obj('Body'); receiver(b); fittings(b); return b

# ── the barrel ───────────────────────────────────────────────────────────────
def barrel():
    r = sh.Obj('Barrel'); oct_ = lambda a: sh.rounded(sh.circle(a / math.cos(math.pi / 8), 8, math.pi / 8), .0060, 2)
    ring = lambda y, i=0.0: [(x, y, z) for x, z in np.roll(oct_(np.interp(y, [FACE, MUZZLE], [A0, A1]) - i), 5, 0)]; ys = [(FACE - .02, 0), (2.520, 0), (3.500, 0), (MUZZLE - .006, 0), (MUZZLE, .0060)]; G = [ring(*q) for q in ys]
    I = sh.grid(r, G, 'barrel', parts=[(0, 16, .95, 0, 1), (0, 16, .95, 1, 2), (0, 16, .95, 2, 4)]); sh.cap(r, I[0], 'barrel', BACK, .2); n = 16; c = lambda y, q: [(q * math.cos(t), y, q * math.sin(t)) for t in np.arange(n) * 2 * np.pi / n + math.atan2(G[-1][0][2], G[-1][0][0])]
    B = np.array([c(MUZZLE, .0440), c(MUZZLE - .006, .0390), c(MUZZLE - .008, .0340), c(MUZZLE - .30, .0330)]); J = r.add(B.reshape(-1, 3)).reshape(4, n)
    sh.grid(r, [G[-1], B[0]], 'crown', idx=np.stack([I[-1], J[0]]), out=FRONT, plane=((1., 0, 0), (0, 0, 1.)), dens=1.0); sh.grid(r, B, ['crown', 'crown', 'bore'], idx=J, inward=True, dens=.6); sh.cap(r, J[-1], 'bore', FRONT, .2)
    sight_rear(r); sight_front(r); return r
def sight_rear(r):
    """A buckhorn on its spring leaf: the leaf is let into the barrel in front and rests on a stepped wedge behind."""
    y = REARSIGHT; top = lambda q: float(np.interp(q, [FACE, MUZZLE], [A0, A1])); y1 = y + .390
    sh.prism(r, sh.rounded([(y1 - .040, top(y1) - .010), (y1 + .034, top(y1) - .010), (y1 + .030, top(y1) + .0125), (y1 - .036, top(y1) + .0125)], (0, 0, .004, .004), 2), sh.through('x'), sh.soft_edge(-.0560, .0560, .0040, seg=1), 'sight', dens=1.1)
    p = np.array([(y1 - .010, top(y1) + .0130), (y1 - .080, top(y) + .0150), (y + .180, top(y) + .0235), (y + .040, top(y) + .0350), (y - .008, top(y) + .0385)]); s = np.linspace(0, 1, 6); sh.sweep(r, sh.spline(p, 6), np.interp(s, [0, .3, .8, 1], [.0440, .0340, .0310, .0460]), .0050, .0024, 'sight', dens=1.2)
    W_ = [(y + .012, top(y) - .003), (y + .190, top(y) - .003), (y + .190, top(y) + .0060)] + [q for i in range(4) for q in ((y + .150 - i * .042, top(y) + .0060 + i * .0065), (y + .150 - i * .042, top(y) + .0125 + i * .0065))] + [(y + .012, top(y) + .0315)]; sh.prism(r, W_, sh.through('x'), [(0, -.0115), (0, .0115)], 'elevator', dens=1.0)
    z = top(y) + .034; r_ = np.radians(np.linspace(12, -62, 8))          # its horns: round inside, drawn in at their tips; the notch between two shoulders, which stand as high as the bead in front
    h = [(.0440, z), *map(tuple, sh.spline([(.0600, z + .0065), (.0750, .1430), (.0835, .1640), (.0850, .1850), (.0805, .2070), (.0710, .2250), (.0605, .2345)], 8)), *[(.0560 * math.cos(q), .2220 + .0560 * math.sin(q)) for q in r_], (.0186, .1702), (.0172, .1580), (.0100, .1490)]
    L = np.array(h + [(-x, q) for x, q in h[::-1]]); sh.prism(r, L, lambda a, c, q: np.array([a, y + q - .10 * (c - z), c]), sh.soft_edge(-.0110, .0095, .0020, seg=1), 'sight', dens=1.8)
def sight_front(r):
    y = 4.245; t = A1 + .0004; sh.prism(r, sh.rounded([(-.0340, t - .008), (.0340, t - .008), (.0300, t + .0150), (-.0300, t + .0150)], (0, 0, .005, .005), 2), sh.through('y'), sh.soft_edge(y - .055, y + .062, .0040, seg=1), 'sight', dens=1.1)
    sh.prism(r, sh.rounded([(y - .040, t + .010), (y + .055, t + .010), (y + .050, t + .045), (y + .024, AIM + .0060), (y - .010, AIM + .0060), (y - .014, AIM - .030)], (0, 0, .02, .012, .003, .006), 3), sh.through('x'), sh.soft_edge(-.0095, .0095, .0024, seg=1), 'blade', dens=1.4)
    a = np.radians(np.linspace(-20, 90, 5)); sh.turned(r, [(.0060 + .0170 * math.sin(q), max(.0205 * math.cos(q), .0016)) for q in a], 'bead', (0, y - .0110, AIM - .0040), BACK, 12, caps=(True, True), dens=1.6)

def tube():
    o = sh.Obj('Tube'); c = (0, 0, TUBE); e = 4.300
    sh.turned(o, [(FACE - .02, RT), (NOSE - .02, RT)], 'tube', c, FRONT, 18, caps=(True, False), dens=.35); sh.turned(o, [(NOSE - .02, RT), (e, RT), (e + .0025, .0415)], 'tube', c, FRONT, 18, caps=(False, False), dens=1.0)
    sh.turned(o, [(e, .0420), (e + .008, .0420), (e + .010, .0445), (e + .032, .0445), (e + .042, .0360)], 'plug', c, FRONT, 18, caps=(False, True), dens=1.1); sh.plate(o, sh.stadium((-.024, 0), (.024, 0), .0040, 3), sh.look_frame((0, e + .042, TUBE), FRONT), [(0, -.001), (0, .0008)], 'slot', .8)
    # the band that hangs it from the barrel, and its screw
    a = np.radians(np.linspace(128, 412, 17)); R = .0580; L = [(R * math.cos(q), TUBE + R * math.sin(q)) for q in a] + [(.0330, -.0500), (-.0330, -.0500)]; sh.prism(o, L, sh.through('y'), sh.soft_edge(4.060, 4.128, .0060, seg=1), 'band', dens=1.1)
    sh.screw(o, (-.0560, 4.094, TUBE + .008), LEFT, .0130, 30, 'slot', .0062, .0026, .0030, 12); sh.turned(o, [(-.003, .0120), (.0060, .0120), (.0085, .0085)], 'screw', (.0560, 4.094, TUBE + .008), RIGHT, 10, caps=(False, True)); return o

# ── the wood ─────────────────────────────────────────────────────────────────
def arc(v):
    """The butt's hollow: how far along it is, from the toe (0) to the heel (1)."""
    q = (np.asarray(v, float) - .50) / .50; return -1.4560 - np.where(q > 0, .1240, .0860) * np.abs(q) ** 1.9
N = 26
def end(back=0.0, grow=0.0):
    r = row(-1.500); P = section(r, N, grow); v = np.clip((P[:, 2] - r[2]) / (r[1] - r[2]), -.02, 1.02); P[:, 1] = arc(v) - back; return P
def stock():
    s = sh.Obj('Stock'); m = s.mark(); h = N // 2; ys = [.538, .460, .300, .150, .000, -.150, -.270, -.350, -.420, -.500, -.620, -.800, -1.060, -1.280]; R = [section(row(y), N) for y in ys]; R[0] = section(row(.538), N, -.003); e = end(); q = section(row(-1.400), N); q[:, 1] = -1.372 + .45 * (e[:, 1] + 1.456); G = R + [q, e]; k = len(G)
    I = sh.grid(s, G, 'stock', parts=[(0, h, 1.0, 0, 9), (h, N, 1.0, 0, 9), (0, h, 1.12, 9, k - 1), (h, N, 1.12, 9, k - 1)]); sh.cap(s, I[0], 'stock', FRONT, .2)
    sh.grid(s, [[G[-1][i], G[-1][(N - i) % N]] for i in range(0, h + 1)], 'stock', closed=False, out=BACK, dens=.15)
    s_open = [f for f in s.f]                                                                                     # closed all round by welding the back: the slot under the hammer is cut with its own walls instead
    sh.moved(s, m, lambda p: p); weld(s, m); cut(s, m, lambda t: sh.box(t, (-.0300, .384, -.262), (.0300, .70, .10), 'inlet', 0, 'x', dens=.4))
    butt(s); wire(s); cuff(s)
    for y, z in REPAIR:
        for u in (1, -1):                                                                                          # two brass screws that go right through and hold the crack shut
            c = flank(y, z, u); n = np.cross(flank(y - .02, z, u) - flank(y + .02, z, u), flank(y, z + .02, u) - flank(y, z - .02, u)); n = n / np.linalg.norm(n) * np.sign(n[0] * u); sh.turned(s, [(-.004, .0290), (.0030, .0290), (.0042, .0262)], 'washer', c, n, 12, caps=(False, True), dens=1.3); sh.screw(s, c + n * .0038, n, .0185, 35 + 70 * u + 300 * y, 'slot', .0042, .0030, .0032, 10, pid='brassscrew')
    return s
REPAIR = ((-.445, -.335), (-.700, -.415))
def weld(o, m):
    """Points at the same place become one: a shell that was put together out of strips is closed then."""
    seen, to = {}, {}
    for i in range(m[0], len(o.v)): to[i] = seen.setdefault(tuple(np.round(o.v[i], 5)), i)
    for j in range(m[1], len(o.f)): o.f[j] = [to[i] for i in o.f[j]]
def butt(s):
    """The butt plate, hollowed like a new moon, with the tongue over the heel and its three screws."""
    J = sh.grid(s, [end(-.003, -.003), end(-.0010, .0030), end(.0120, .0030), end(.0170, -.0020)], 'buttrim', dens=1.0, parts=[(0, N // 2, 1.0), (N // 2, N, 1.0)]); P = end(.0170, -.0020); h = N // 2
    X = np.array([-1, -.5, 0, .5, 1]); F = [[P[i] * (1 + t) / 2 + P[(N - i) % N] * (1 - t) / 2 for t in X] for i in range(1, h)]; F = [[P[0]] * 5] + F + [[P[h]] * 5]; sh.grid(s, F, 'buttplate', closed=False, out=BACK, dens=1.15)
    # the tongue
    ys = [-1.592, -1.560, -1.460, -1.385, -1.350, -1.336]; w = [.0200, .0270, .0280, .0270, .0180, .0060]
    G = [[(-q, y, comb(max(y, -1.5)) - .022), (q, y, comb(max(y, -1.5)) - .022), (q, y, comb(max(y, -1.5)) + .0020), (q * .82, y, comb(max(y, -1.5)) + .0062), (-q * .82, y, comb(max(y, -1.5)) + .0062), (-q, y, comb(max(y, -1.5)) + .0020)] for y, q in zip(ys, w)]; I = sh.grid(s, G, 'buttrim', dens=1.0, parts=[(1, 6, 1.0)]); sh.cap(s, I[0], 'buttrim', BACK); sh.cap(s, I[-1], 'buttrim', FRONT, .5)
    sh.screw(s, (0, -1.450, comb(-1.45) + .0055), (0, -.13, 1), .0170, 20, 'slot', .0032, .0028, .0028, 12)
    for v, a in ((.80, 30), (.20, 75)): r = row(-1.5); z = r[2] + (r[1] - r[2]) * v; g = (arc(v + .01) - arc(v - .01)) / (.02 * (r[1] - r[2])); sh.screw(s, (0, float(arc(v)) - .0165, z), (0, -1, float(g)), .0235, a, 'slot', .0040, .0034, .0034, 12)
WIRE = (-.075, -.255)
def wire(s):
    """Fence wire wound round the wrist where it once broke: one skin, its turns are painted and stand up in the light; the twisted end is real."""
    y1, y0 = WIRE; Y = [y1 + .004, y1, y1 - .030, (y0 + y1) / 2, y0 + .030, y0, y0 - .004]; g = [-.002, .0055, .0070, .0070, .0070, .0055, -.002]; h = N // 2; sh.grid(s, [section(row(y), N, q) for y, q in zip(Y, g)], 'wrap', dens=1.35, parts=[(0, h, 1.35), (h, N, 1.35)])
    c = flank(-.200, -.300, -1, .008); d = np.array([0, -.80, .55]); d /= np.linalg.norm(d)
    for k in (0, 1): sh.tube(s, [c + d * t * .078 + (math.cos(t * 9 + math.pi * k) * np.array([-.0052, 0, 0]) + math.sin(t * 9 + math.pi * k) * np.array([0, .0042, .0060])) + np.array([-.0035, 0, 0]) for t in np.linspace(0, 1, 8)], .0046, 'wire', 4, dens=.9)
CUFF = (-.930, -1.330)
def cuff(s):
    """A cuff of saddle leather, laced under the stock, with five rounds in its loops on the right."""
    y1, y0 = CUFF; h = N // 2; Y = [y1 + .001, y1, y1 - .010, -1.13, y0 + .010, y0, y0 - .001]; g = [-.002, .0075, .0110, .0115, .0110, .0075, -.002]; sh.grid(s, [section(row(y), N, q) for y, q in zip(Y, g)], 'cuff', dens=1.0, parts=[(0, h, 1.0), (h, N, 1.0)])
    r, p, n = .0350, .0755, 5; mid = -1.130; slope = np.array([0, .985, .13]); up = np.array([0, -.13, .985]); T = sh.Twins(); C = []
    for i in range(n):
        y = mid + (i - (n - 1) / 2) * p; z0 = row(y)[1] - .150; foot = flank(y, z0, 1, .0115); toe = flank(y, z0 - .28, 1, .0115); d = toe - foot; d /= np.linalg.norm(d); base = foot + np.array([r * .92, 0, 0]) - d * 0; C.append((base, d))
        with T: sh.turned(s, [(0, r * 1.16), (.0130, r * 1.18), (.0145, r)], 'case', base, d, 10, caps=(True, False), dens=1.3); sh.turned(s, [(.0145, r), (.262, r * .97)], 'case', base, d, 10, caps=(False, False), dens=1.0); sh.turned(s, [(.262, r * .94), (.325, r * .80), (.352, r * .48)], 'lead', base, d, 10, caps=(False, True), dens=1.1); sh.plate(s, sh.circle(.0145, 8), sh.look_frame(base, -d), [(0, -.001), (.0010, .0012)], 'primer', 1.4)
    G = []
    for a, k in ((.076, -.012), (.078, .0075), (.200, .0075), (.202, -.012)):                                      # the loops: one strap that goes over each round and down between them
        L = []
        for i, (c, d) in enumerate(C):
            q = c + d * a
            for t in np.radians((0, 32, 62, 90, 118, 148, 180)): L.append(q + np.array([(r + max(k, -.004)) * math.sin(t) - r * .92 * (1 - math.sin(t)) * .85 + (k if k < 0 else 0), -(r + .004) * math.cos(t), 0]))
        G.append(L)
    sh.grid(s, G, 'loops', closed=False, out=RIGHT, dens=1.2)

HALF = [(.0600, -.0100), (.0900, -.0120), (.0985, -.0240), (.1010, -.0560), (.0995, -.0950), (.0925, -.1330), (.0790, -.1640), (.0590, -.1870), (.0310, -.2000), (.0, -.2040)]
def fore(y, grow=0.0):
    f = float(np.interp(y, [FACE, 1.75, 2.2, 2.7, NOSE], [.955, .985, 1.0, .965, .925])); D = sh.spline(HALF, t=np.linspace(0, 1, 13)); D[:, 0] = np.maximum(D[:, 0], 0); g = np.gradient(D, axis=0); n = np.stack([g[:, 1], -g[:, 0]], 1); n /= np.linalg.norm(n, axis=1)[:, None]; n = -n if n[4, 0] < 0 else n; D = D + n * grow; D[0] = (.0600, D[1][1] + .0003)
    D = D * [f, 1] + [0, (1 - f) * -.110]; return [(x, y, z) for x, z in D] + [(-x, y, z) for x, z in D[-2::-1]]
def guard():
    o = sh.Obj('Guard'); ys = [FACE + .003, FACE + .008, 1.80, 2.15, 2.50, NOSE - .125]; G = [fore(ys[0], -.004)] + [fore(y) for y in ys[1:]]; n = len(G[0]); h = n // 2; I = sh.grid(o, G, 'fore', dens=1.0, parts=[(0, h, 1.05), (h, n - 1, 1.05), (n - 1, n, .25)]); sh.cap(o, I[0], 'fore', BACK, .4); sh.cap(o, I[-1], 'fore', FRONT, .2)
    y1 = NOSE; Y = [(y1 - .130, -.004), (y1 - .1285, .0035), (y1 - .040, .0035), (y1 - .018, -.0010), (y1 - .004, -.0110), (y1, -.0220)]; I = sh.grid(o, [fore(*q) for q in Y], 'cap', dens=1.15, parts=[(0, h, 1.15), (h, n - 1, 1.15), (n - 1, n, .3)]); sh.cap(o, I[-1], 'cap', FRONT, .8)
    for s in (1, -1): sh.screw(o, (s * .0945, y1 - .080, -.080), (s, 0, -.06), .0150, 40 * s + 60, 'slot', .0050, .0028, .0030, 12)
    return o

# ── what moves ───────────────────────────────────────────────────────────────
LOOP = np.array([(.780, -.2880), (.710, -.2930), (.655, -.3170), (.622, -.3640), (.606, -.4300), (.580, -.5000), (.520, -.5640), (.420, -.6220), (.270, -.6970), (.080, -.7650), (-.110, -.7900), (-.262, -.7600), (-.352, -.6880), (-.376, -.6050), (-.326, -.5390), (-.210, -.4970), (-.060, -.4570), (.090, -.4220), (.225, -.3910), (.272, -.3940), (.290, -.4160)])
def lever():
    o = sh.Obj('Lever', at=(0, *PIN), turns=RIGHT, degrees=SWING); T_ = sh.by_turn(LOOP, 34, .85); q = sh.spline(LOOP, t=T_)
    wide = np.interp(T_, [0, .10, .25, .5, .8, 1], [.0380, .0400, .0440, .0480, .0430, .0340]); thick = np.interp(T_, [0, .08, .14, .30, .5, .72, 1], [.0250, .0235, .0215, .0195, .0195, .0185, .0150]); sh.sweep(o, q, wide, thick, .0062, 'lever', dens=1.1, crown=.0016)
    # the part that goes up into the receiver: round about the pin, with the arm that draws the bolt
    P = sh.rounded([(PIN[0] + .056, -.2100), (PIN[0] + .058, -.2700), (.700, -.3080), (.690, -.2820), (.900, -.2440), (1.030, -.1900), (1.180, -.1760)], (.03, .035, .008, .006, .04, .02, .03), 4); solid(o, P, sh.through('x'), sh.soft_edge(-.0364, .0364, .0040, seg=1), 'lever', dens=1.0)
    lace(o); return o
def lace(o):
    """A thong of leather wound round the loop so that it does not cut one's fingers; its two ends hang from a knot."""
    t0, t1 = .345, .735; turns = 14; n = 2 * turns + 1; T_ = np.linspace(t0, t1, n); q = sh.spline(LOOP, t=T_); up = np.arange(n) % 2 == 1; k = np.where(up, .0085, .0030); k[0] = k[-1] = -.001; a = np.interp(T_, [0, .10, .25, .5, .8, 1], [.0380, .0400, .0440, .0480, .0430, .0340]) + k; b = np.interp(T_, [0, .08, .14, .30, .5, .72, 1], [.0250, .0235, .0215, .0195, .0195, .0185, .0150]) + k
    sh.sweep(o, q, a, b, .0100, 'lace', dens=1.0, caps=(False, False), start=5)
    c = sh.spline(LOOP, t=[t0 + .004])[0]; at = np.array([-.0520, c[0], c[1] + .004]); sh.turned(o, [(-.010, .0120), (.0, .0195), (.0100, .0195), (.0190, .0100)], 'lace', at, LEFT, 8, caps=(False, True), dens=.9)
    for d, l in (((-.10, .30, -1.0), .185), ((-.16, -.16, -1.0), .150)): d = np.array(d) / np.linalg.norm(d); w = at + np.array([-.0060, 0, -.0100]); p = [w + d * t * l + np.array([0, .014 * math.sin(t * 5 + l * 20), 0]) for t in np.linspace(0, 1, 6)]; sh.tube(o, p, [.0078, .0074, .0070, .0070, .0066, .0050], 'lace', 5, flat=.6, dens=.9)

def bolt():
    y0, y1 = .634, BREECH - .003; o = sh.Obj('Bolt', at=(0, y1, 0), slides=BACK, far=FAR); m = o.mark(); L = sh.rounded([(-.0530, -.0130), (.0530, -.0130), (.0530, .0880), (-.0530, .0880)], (.005, .005, .032, .032), 5)
    D_ = np.array([(.0400 * math.cos(q), .0400 * math.sin(q)) for q in np.radians(np.linspace(-11, 191, 13))])          # the hollow the round's rim lies in: flat below, where the bolt ends
    sh.prism(o, L, sh.through('y'), [(.006, y0), (0, y0 + .006), (0, y1 - .004), (.004, y1)], 'bolt', [sh.Hole(D_, .001, .0070, floor='boltface')], 1.35, cap_pid='bolt')
    cut(o, m, lambda t: sh.prism(t, sh.stadium((0, y1 - .30), (0, y1 + .05), .0125, 4), sh.through('z'), [(0, .0790), (0, .12)], 'boltcut', dens=1.0), lambda t: [sh.box(t, (s * .0440, y0 + .070, -.05), (s * .080, y0 + .128, .12), 'boltcut', 0, 'z', dens=.8) for s in (1, -1)])
    sh.prism(o, sh.rounded([(-.0092, y1 - .292), (.0092, y1 - .292), (.0092, y1 + .0010), (-.0092, y1 + .0010)], (.008, .008, .001, .001), 3), sh.through('z'), sh.soft_edge(.0780, .0895, .0020, foot=0, seg=1), 'extractor', dens=1.4); sh.pin(o, (0, y1 - .215, .0892), UP, .0052, .0014, seg=8)
    sh.turned(o, [(-.004, .0150), (.0080, .0150), (.0110, .0110)], 'extractor', (0, y0, .022), BACK, 12, caps=(False, True), dens=1.2); sh.turned(o, [(-.004, .0060), (.0050, .0060), (.0070, .0030)], 'extractor', (0, y1 - .008, 0), FRONT, 8, caps=(False, True)); return o

def hammer():
    o = sh.Obj('Hammer', at=(0, *HPIN), turns=RIGHT, degrees=COCK, rest='down'); y, z = HPIN; a = np.radians(np.linspace(200, 380, 7)); foot = [(y + .0480 * math.cos(q), z + .0480 * math.sin(q)) for q in a]
    L = foot + [(.6440, -.1300), (.6230, -.0600), (.6220, -.0060), (.6225, .0420), (.6120, .0560), (.5850, .0600), (.5520, .0560), (.5400, .0300), (.5440, -.0200), (.5560, -.0800), (.5580, -.1400)]
    sh.prism(o, sh.rounded(L, [0] * 7 + [.02, .02, .01, .004, .006, .01, .012, .02, .03, .03, .02], 2), sh.through('x'), sh.soft_edge(-.0250, .0250, .0045, seg=1), 'hammer', dens=1.3)
    k = 9; q = sh.spline([(.590, .0340), (.560, .0480), (.525, .0600), (.485, .0800), (.452, .1040), (.432, .1130)], k); s = np.linspace(0, 1, k); sh.sweep(o, q, np.interp(s, [0, .3, .7, 1], [.0200, .0230, .0330, .0300]), np.interp(s, [0, .3, .7, 1], [.0200, .0150, .0085, .0060]), .0040, 'spur', dens=1.5, crown=.0016); return o

def trigger():
    o = sh.Obj('Trigger', at=(0, .455, -.300), turns=RIGHT, degrees=-9); q = sh.spline([(.462, -.3000), (.4520, -.3600), (.4440, -.4150), (.4440, -.4700), (.4600, -.5150), (.4800, -.5330)], 9); s = np.linspace(0, 1, 9)
    sh.sweep(o, q, np.interp(s, [0, .5, .9, 1], [.0160, .0190, .0190, .0140]), np.interp(s, [0, .3, .8, 1], [.0200, .0140, .0090, .0055]), .0045, 'trigger', dens=1.3, crown=.0020); return o

def shell():
    y0 = .905; r = .0355; o = sh.Obj('Shell', at=(0, y0 + .18, TUBE), slides=FRONT, far=.420); c = (0, y0, TUBE)
    sh.turned(o, [(0, r * 1.06), (.0030, r * 1.16), (.0130, r * 1.16), (.0150, r), (.262, r * .97)], 'case', c, FRONT, 12, caps=(True, False), dens=1.1); sh.turned(o, [(.262, r * .94), (.325, r * .80), (.352, r * .48)], 'lead', c, FRONT, 12, caps=(False, True), dens=1.1); sh.plate(o, sh.circle(.0145, 8), sh.look_frame(c, BACK), [(0, -.001), (.0010, .0012)], 'primer', 1.2); return o

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); tube(); stock(); guard(); lever(); bolt(); hammer(); trigger(); shell()
    for o in G.objs.values(): o.v = [tuple(np.array(p) + LIFT) for p in o.v]; o.at = tuple(float(a + b) for a, b in zip(o.at, LIFT)) if o.moves else (0., 0., 0.)
    return G
at = lambda *p: tuple(round(float(a), 4) for a in np.array(p, float) + LIFT)
POINTS = dict(Grip=(0, 0, 0), Muzzle=at(0, MUZZLE + .01, 0), Sight=at(0, REARSIGHT, AIM), Support=at(0, 2.18, -.204 - .40), Eject=at(0, 1.10, TOP))
MORE = dict(port=list(at(W, (GATE[0] + GATE[1]) / 2, GATE[2])))
EXTRA = {'Lever': {'handle': list(at(0, -.02, -.62))}}
