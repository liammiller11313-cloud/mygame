"""gun.py: the shape of the Shotgun, the owner's old pump gun with its real parts on it. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right side +X. Everything below is written in the frame in which the old picture was measured (the box of the gun round 0);
shape() puts it at the end where (0, 0, 0) is the middle of the closed hand.
Body (receiver, trigger plate and guard, magazine tube with its cap) · Barrel (with rib, bead and the ring on the tube) · Stock · Pump (with its action bars) · Bolt · Trigger · Shell."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'Shotgun', 'Shotgun'

# ── the numbers everything hangs on ──────────────────────────────────────────
SHIFT = np.array([0, 1.68, .42])                    # from the old picture's frame to the hand's
W, TOP, LOW = .104, .434, .066                       # the receiver: half as wide, its top, its bottom
FACE = -.298                                         # its front end
BORE, TUBE = .312, .150                              # heights of the barrel's and the magazine tube's middle
RT = .076                                            # the tube
MUZZLE = 2.998
AIM = .4385 + .170                                   # the eye's height: over the receiver, down along the rib to the bead
PORT = (-.668, -.345, .252, .392)                    # the ejection port: from, to, low, high
LOAD = (-.722, -.356, .060)                          # the loading port under it: from, to, half as wide
GAP = .460                                           # how far the pump goes
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))        # a flank: along the gun, up, out
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t

# ── the receiver ─────────────────────────────────────────────────────────────
def roof(y): return np.interp(y, [-1.262, -1.112, -1.092, -1.070, -1.045, -1.0], [.356, .4185, .4265, .4315, .4335, TOP])
def receiver(b):
    m = b.mark(); G = []
    def ring(y, lean=0.0, out=0.0, r=.052):
        t = roof(y); L = sh.rounded([(-W - out, LOW - out), (W + out, LOW - out), (W + out, t + out), (-W - out, t + out)], (.016, .016, r, r), 5); return [(x, y + lean * (t - z), z) for x, z in L]
    G = [ring(-1.262, .215, -.005), ring(-1.258, .213, -.0015), ring(-1.254, .211), ring(-1.180, .16), ring(-1.112, .10), ring(-1.092, .08), ring(-1.070, .06), ring(-1.045, .04), ring(-.90, 0), ring(-.60, 0), ring(FACE - .040, 0), ring(FACE - .036, 0, .0045), ring(FACE - .004, 0, .0045), ring(FACE, 0, .0005)]
    K = len(G[0]); I = sh.grid(b, G, 'receiver', dens=1.25); sh.cap(b, I[0], 'receiver', BACK, .5); sh.cap(b, I[-1], 'receiver', FRONT, .9)
    y0, y1, z0, z1 = PORT
    cut = lambda *q: sh.carve(b, tool(*q), m)                 # one after another: tools that lie in one another leave walls standing
    def pins(t):
        for s in (1, -1):
            for y, z in PINS: sh.turned(t, [(0, .0235), (W - .004 - .0905, .0235), (W + .0015 - .0905, .0275)], 'pinhole', (s * .0905, y, z), (s, 0, 0), 16, dens=1.0)
    def bars(t):
        for s in (1, -1): sh.box(t, (s * .0775, FACE - .080, TUBE - .028), (s * .0935, FACE + .020, TUBE + .028), 'inside', .001, 'y', seg=1, dens=.3)
    cut(lambda t: sh.prism(t, sh.rect(.179, .300, .040, 2, (0, .245)), sh.through('y'), [(0, -1.095), (0, FACE - .050)], 'inside', dens=.3))
    cut(lambda t: sh.prism(t, sh.rect(y1 - y0, z1 - z0, .020, 4, ((y0 + y1) / 2, (z0 + z1) / 2)), sh.through('x'), [(0, .050), (0, W - .005), (-.005, W + .0015)], 'cutedge', dens=.8))
    cut(lambda t: sh.prism(t, sh.rect(2 * LOAD[2], LOAD[1] - LOAD[0], .024, 4, (0, (LOAD[0] + LOAD[1]) / 2)), sh.through('z'), [(-.006, LOW - .0015), (0, LOW + .005), (0, .115)], 'cutedge', dens=.6))
    cut(lambda t: sh.turned(t, [(FACE - .080, .0870), (FACE + .020, .0870)], 'inside', (0, 0, BORE), FRONT, 18, dens=.3)); cut(bars); cut(pins)
    T = sh.Twins()
    for s in (1, -1):
        for y, z in PINS: sh.turned(b, [(0, .0195), (.0075, .0195), (.0096, .0150)], 'pin', (s * .0890, y, z), (s, 0, 0), 16, caps=(False, True), dens=1.3)
    for y in (-.985, -.905, -.475, -.395):                                                    # the holes for a mount on top, closed with small screws
        with T: sh.screw(b, (0, y, TOP - .0020), UP, .0135, 25, 'slot', .0036, .0022, .0022, 12)
PINS = ((-1.080, .150), (-.835, .150))

def plate(b):
    """The trigger plate with its guard: one part, held by the two pins."""
    P = [(-1.196, .092), (-1.194, .024), (-1.120, .027), (-.800, .048), (-.728, .056), (-.722, .092)]; sh.prism(b, sh.rounded(P, (.012, .012, .02, .02, .012, .012), 3), sh.through('x'), sh.soft_edge(-.0665, .0665, .010), 'guard', [], .8)
    p = [(-.735, .062), (-.742, .010), (-.752, -.040), (-.773, -.090), (-.815, -.126), (-.875, -.139), (-.945, -.141), (-1.015, -.139), (-1.070, -.122), (-1.108, -.084), (-1.130, -.030), (-1.146, .030)]
    q = sh.spline(p, t=sh.by_turn(p, 22, .8)); s = np.linspace(0, 1, 22); sh.sweep(b, q, np.interp(s, [0, .22, .5, .8, 1], [.040, .043, .046, .046, .050]), np.interp(s, [0, .10, .25, .5, .70, .82, 1], [.036, .0265, .0225, .0235, .0260, .0310, .042]), .0085, 'guard', dens=1.05, crown=.004, caps=(False, False))
    # the safety: a button through the rear of the guard, with a red ring where it stands out on the left
    c = (0, -1.1380, -.004); sh.turned(b, [(-.0600, .0135), (-.0575, .0160), (-.0535, .0165)], 'button', c, RIGHT, 10, caps=(True, False), dens=1.4); sh.turned(b, [(-.0535, .0165), (-.0465, .0165)], 'redring', c, RIGHT, 10, caps=(False, False), dens=1.4); sh.turned(b, [(.044, .0165), (.0515, .0165), (.0535, .0140)], 'button', c, RIGHT, 10, caps=(False, True), dens=1.4)

def lifter(b):
    """What lifts the next shell: a plate in the loading port, a little deeper than the receiver's bottom, with a fork at its front."""
    L = [(-.0500, -.716), (.0500, -.716), (.0500, -.396), (.0360, -.372), (.0185, -.372), (.0160, -.490), (-.0160, -.490), (-.0185, -.372), (-.0360, -.372), (-.0500, -.396)]
    sh.prism(b, sh.rounded(L, (.008, .008, .010, .008, .006, .014, .014, .006, .008, .010), 1), sh.through('z'), sh.soft_edge(LOW + .013, LOW + .024, .003, seg=1), 'lifter', [], 1.0, side_dens=.6)

def tube(b):
    """The magazine tube, its cap, the stud for the sling."""
    c = (0, 0, TUBE); sh.turned(b, [(-.475, RT), (.3485, RT), (.3495, RT - .001)], 'tube', c, BACK, 26, bore=[(.3495, .0690), (.343, .0675), (-.455, .0675)], mouth_pid='inside', caps=(False, True), dens=.9, cap_dens=.3); sh.turned(b, [(.474, RT), (1.330, RT)], 'tube', c, FRONT, 26, caps=(False, False), dens=.35)
    sh.turned(b, [(1.301, .0750), (1.322, .0750), (1.3325, .0625), (1.3345, .0660), (1.4115, .0660), (1.4145, .0625), (1.4270, .0560)], 'cap', c, FRONT, 24, bore=[(1.4270, .0370), (1.4200, .0350)], bore_pid='cap', caps=(False, True), dens=1.15, bore_dens=.7)
    sh.plate(b, sh.circle(.0130, 10), sh.look_frame((0, 1.4200, TUBE), FRONT), [(0, -.001), (.001, .0040), (.004, .0055)], 'pin', .8)
    stud(b, (0, 1.3130, TUBE - .0740), DOWN)

def stud(o, c, n, pid='stud'):
    """A sling stud: a waisted post with a hole through its head."""
    m = o.mark(); sh.turned(o, [(-.004, .0190), (.0030, .0190), (.0050, .0120), (.0110, .0120), (.0145, .0165), (.0300, .0165), (.0345, .0120)], pid, c, n, 8, caps=(False, True), dens=.9, flute=None)
    q = np.asarray(c, float) + np.asarray(n, float) * .0220
    for s in (1, -1): sh.plate(o, sh.circle(.0082, 8), sh.look_frame(q + np.array([s * .0150, 0, 0]), (s, 0, 0)), [(0, .0), (0, .0021)], 'slot', .5)

def body():
    b = sh.Obj('Body'); receiver(b); plate(b); lifter(b); tube(b); return b

# ── the barrel ───────────────────────────────────────────────────────────────
POSTS = [-.262 + .2904 * i for i in range(12)]
def barrel():
    r = sh.Obj('Barrel', at=(0, FACE, BORE)); c = (0, 0, BORE); rad = lambda y: float(np.interp(y, [-.42, .0, 1.2, 3.0], [.0855, .0850, .0820, .0800]))
    ys = [.3470, .3420, -.60, -1.180, -2.10, -MUZZLE + .006, -MUZZLE + .001, -MUZZLE]; rr = [.0800, .0852, rad(.6), rad(1.18), rad(2.1), .0800, .0775, .0745]; a = np.arange(30) * 2 * np.pi / 30 - np.pi / 2; ring = lambda y, q: [(q * math.cos(t), -y, BORE + q * math.sin(t)) for t in a]          # one skin, four islands: no seam
    I = sh.grid(r, [ring(y, q) for y, q in zip(ys, rr)], 'barrel', parts=[(0, 30, .85, 0, 2), (0, 30, .75, 2, 3), (0, 30, .72, 3, 4), (0, 30, .72, 4, 7)]); mouth = [ring(.3470, .0640), ring(.14, .0610)]; J = r.add(np.array(mouth).reshape(-1, 3)).reshape(2, 30)
    sh.grid(r, [ring(.3470, .0800), mouth[0]], 'breech', idx=np.stack([I[0], J[0]]), out=np.array([0, -1., 0]), plane=(np.array([1., 0, 0]), np.array([0, 0, 1.])), dens=.6); sh.grid(r, mouth, 'bore', idx=J, inward=True, dens=.45); sh.cap(r, J[-1], 'bore', BACK, .2); inner = [ring(-MUZZLE, .0590), ring(-MUZZLE + .005, .0550), ring(-MUZZLE + .30, .0545)]; J = r.add(np.array(inner).reshape(-1, 3)).reshape(3, 30)
    sh.grid(r, [ring(-MUZZLE, .0745), inner[0]], 'crown', idx=np.stack([I[-1], J[0]]), out=np.array([0, 1., 0]), plane=(np.array([1., 0, 0]), np.array([0, 0, 1.])), dens=.8); sh.grid(r, inner, 'bore', idx=J, inward=True, dens=.45); sh.cap(r, J[-1], 'bore', FRONT, .2)
    # the ventilated rib: a strip on little posts, one with the barrel
    zt = lambda y: BORE + rad(y); e, z0, z1 = .0310, .4265, .4385; S_ = [(-e, z0), (e, z0), (e, z1 - .0025), (e - .0025, z1), (-e + .0025, z1), (-e, z1 - .0025)]
    ys = [FACE + .001, .78, 1.90, 2.968, 2.972]; G = [[(x * (1 if y < 2.97 else .9), y, z - (0 if y < 2.97 or z < .43 else .002)) for x, z in S_] for y in ys]; I = sh.grid(r, G, 'rib', parts=[(0, 6, 1.0, 0, 1), (0, 6, .85, 1, 2), (0, 6, .85, 2, 4)]); sh.cap(r, I[0], 'rib', BACK, .5); sh.cap(r, I[-1], 'rib', FRONT, .8)
    T = sh.Twins()
    for i, y in enumerate(POSTS):
        with T:
            L = [(y - .052, zt(y) - .006), (y + .052, zt(y) - .006), (y + .037, zt(y) + .010), (y + .034, z0 + .002), (y - .034, z0 + .002), (y - .037, zt(y) + .010)]; h = .0150; s = [[(x, a, z) for a, z in L] for x in (-h, h)]
            J = sh.grid(r, s, 'post', parts=[(1, 3, .6), (4, 6, .6)]); [sh.cap(r, J[k], 'post', d, .6) for k, d in ((0, LEFT), (1, RIGHT))]
    sh.turned(r, [(-.004, .0165), (.0010, .0165), (.0030, .0110)], 'beadfoot', (0, 2.930, z1), UP, 14, caps=(False, False), dens=.8); t = np.radians(np.linspace(-40, 90, 5)); sh.turned(r, [(.0135 + .0155 * math.sin(a), max(.0155 * math.cos(a), .0015)) for a in t], 'bead', (0, 2.930, z1), UP, 14, caps=(False, True), dens=1.2)
    # the ring that sits on the magazine tube and is held by its cap, brazed to the barrel
    sh.turned(r, [(1.205, .0860), (1.209, .0905), (1.292, .0905), (1.297, .0860)], 'ring', (0, 0, TUBE), FRONT, 24, bore=[(1.297, .0775), (1.250, .0765)], bore_pid='ring', dens=.8)
    P = [(1.198, .262), (1.206, .205), (1.212, .180), (1.288, .180), (1.300, .205), (1.352, .240), (1.356, .262)]; sh.prism(r, sh.rounded(P, (0, .006, 0, 0, .02, .01, 0), 3), sh.through('x'), sh.soft_edge(-.034, .034, .007, seg=1), 'ring', dens=.7); return r

# ── the wood ─────────────────────────────────────────────────────────────────
PAIRS = np.array([   # top edge (along, up), bottom edge, half width, how square, how much slimmer above
    (-1.262, 0.3560, -1.196, .024, .1005, .36, .00), (-1.330, 0.3280, -1.262, .003, .0985, .46, .00), (-1.420, 0.2900, -1.355, -.022, .0930, .62, .02), (-1.520, 0.2420, -1.455, -.048, .0850, .74, .03), (-1.595, 0.2160, -1.535, -.076, .0800, .80, .03),
    (-1.652, 0.2190, -1.592, -.122, .0790, .82, .04), (-1.700, 0.2280, -1.627, -.200, .0800, .84, .06), (-1.745, 0.2360, -1.662, -.272, .0815, .84, .09), (-1.795, 0.2420, -1.720, -.316, .0835, .82, .14), (-1.850, 0.2360, -1.800, -.322, .0855, .80, .20), (-1.930, 0.2210, -1.900, -.306, .0880, .78, .25),
    (-2.030, 0.2020, -2.010, -.306, .0905, .76, .28), (-2.150, 0.1790, -2.130, -.346, .0930, .74, .30), (-2.400, 0.1310, -2.375, -.432, .0975, .72, .30), (-2.650, 0.0830, -2.625, -.521, .1010, .70, .28), (-2.872, 0.0400, -2.850, -.602, .1035, .68, .26)])
def section(row, n=24, grow=0.0):
    """One ring of the stock, between a place on its comb and one on its belly."""
    a, z, c, w_, hw, sq, slim = row; t = np.arange(n) * 2 * np.pi / n; u, s = np.cos(t), np.sin(t); P = lambda q: np.sign(q) * np.abs(q) ** sq; v = (P(u) + 1) / 2; T, B = np.array([a, z]), np.array([c, w_]); d = (T - B) / np.linalg.norm(T - B); T, B = T + d * grow, B - d * grow
    q = B + (T - B) * v[:, None]; x = P(s) * (hw + grow) * (1 - slim * v ** 1.6); return np.stack([x, q[:, 0], q[:, 1]], 1)
def rows(f0, f1, n):
    k = np.linspace(0, 1, len(PAIRS)); return [[sh.pchip(k, PAIRS[:, i], [f])[0] for i in range(7)] for f in np.linspace(f0, f1, n)]
def stock():
    s = sh.Obj('Stock', at=(0, -1.230, .187)); k = 24; R = rows(0, 1, 15); G = [section(R[0], grow=-.004)] + [section(q) for q in R]; G[0][:, 1] += .0015; h = k // 2
    I = sh.grid(s, G, 'stock', parts=[(0, h, 1.15, 0, 7), (h, k, 1.15, 0, 7), (0, h, 1.0, 7, 15), (h, k, 1.0, 7, 15)]); sh.cap(s, I[0], 'endgrain', FRONT, .5)
    e = PAIRS[-1]; back = np.array([e[0] - e[2] + .0, 0]); n = np.array([-(e[1] - e[3]), (e[0] - e[2])]); n /= np.linalg.norm(n); n = -n if n[0] > 0 else n                                   # the butt's own way out, in the middle plane
    def at(d, grow=0.0, bow=0.0):
        P = section(e, grow=grow); v = (P[:, 2] - e[3]) / (e[1] - e[3]); q = d + bow * (4 * (v - .5) ** 2 - 1); return np.stack([P[:, 0], P[:, 1] + n[0] * q, P[:, 2] + n[1] * q], 1)
    J = sh.grid(s, [at(-.002, -.002), at(-.0005, .0008), at(.0125, .0008), at(.0140, -.002)], 'spacer', dens=.9)
    m = s.mark(); K = sh.grid(s, [at(.0125, -.003), at(.0140, .0020), at(.0760, .0010, .000), at(.0950, -.0080, -.001), at(.1040, -.0240, -.004)], 'pad', dens=.8); sh.cap(s, K[-1], 'padface', (0, *n), 1.0); sh.cap(s, K[0], 'pad', (0, *-n), .3)
    d = (np.array(e[:2]) - e[2:4]) / np.linalg.norm(np.array(e[:2]) - e[2:4]); mid = (np.array(e[:2]) + e[2:4]) / 2
    def vents(t):                                                                                                    # the pad gives: five pockets in each of its sides
        for i in range(-2, 3): q = mid + n * .0470 + d * i * .098; [sh.prism(t, sh.stadium(q - d * .030, q + d * .030, .0115, 3), sh.through('x'), [(0, min(u * .060, u * .125)), (0, max(u * .060, u * .125))], 'ventinside', dens=.45) for u in (1, -1)]
    sh.carve(s, tool(vents), m)
    for i in (-1, 1): q = mid + n * .0995 - n * .004 + d * i * .205; sh.screw(s, (0, *q), (0, *n), .0190, 10, 'hex', .0050, deep=.004, seg=10, pid='padscrew')
    f = next(r for r in R if r[2] < -2.560); stud(s, (0, f[2], f[3] + .004), (0, -.33, -.94)); return s

def pump():
    """The fore-end: a trough of wood round the tube that reaches up beside the barrel; long grooves for the hand; the steel sleeve in it, and the two bars that work the bolt."""
    y0, y1 = .190, 1.168; o = sh.Obj('Pump', at=(0, y0, TUBE), slides=BACK, far=GAP)
    P = [(.1010, .2780), (.1100, .2560), (.1135, .2250), (.1145, .1900), (.1145, .1500), (.1125, .1150), (.1060, .0850), (.0930, .0610), (.0740, .0450), (.0480, .0370), (.0200, .0345)]; D = sh.spline(P, t=np.linspace(0, 1, 34)); L = np.linalg.norm(np.diff(D, axis=0), axis=1).sum()
    grooves = (.18, .31, .44, .57, .70, .83); u, deep = [0], [0]                                                 # where round the outline a groove runs
    for g in grooves: u += [g - .032, g, g + .032]; deep += [0, 1, 0]
    u += [.95, 1.0]; deep += [0, 0]; O = sh.spline(P, t=np.array(u)); nrm = np.gradient(sh.spline(P, t=np.linspace(0, 1, 400)), axis=0); nrm = np.stack([-nrm[:, 1], nrm[:, 0]], 1); nrm /= np.linalg.norm(nrm, axis=1)[:, None]; N_ = np.array([nrm[int(round(q * 399))] for q in u]); N_ = N_ * np.sign(((np.array([0, .17]) - O) * N_).sum(1))[:, None]; deep = np.array(deep, float)
    a = np.radians(np.linspace(-24.0, -60, 3)); ch = np.stack([(.0880) * np.cos(a), BORE + .0880 * np.sin(a)], 1); b_ = np.radians(np.linspace(18, -72, 5)); inn = np.stack([.0800 * np.cos(b_), TUBE + .0800 * np.sin(b_)], 1)
    ch = ch[ch[:, 1] > inn[0, 1] + .012]
    def ring(y, inset, g):
        q = O + N_ * (inset + .0085 * g * deep)[:, None]; top = np.array([[.0940, .2805 - inset * .6]]); half = np.r_[q[::-1], top, ch, inn]                                                        # from the bottom outside up, over the lip, down inside
        return [(x, y, z) for x, z in half] + [(-x, y, z) for x, z in half[::-1]]
    S_ = [(y0, .0230, 0), (y0 + .012, .0150, 0), (y0 + .050, .0055, 0), (y0 + .115, 0, 0), (y0 + .165, 0, 1), (y1 - .125, 0, 1), (y1 - .080, 0, 0), (y1 - .010, .0050, 0), (y1, .0130, 0)]
    G = [ring(*q) for q in S_]; H = len(G[0]); n = len(O); q = len(G[0]) // 2
    I = sh.grid(o, G, 'pump', out=None, parts=[(0, n, 1.25), (n, q, .45), (q, H - n, .45), (H - n, H, 1.25)])
    for i, w in ((0, BACK), (-1, FRONT)): sh.face_with_holes(o, [int(k) for k in I[i]], [], 'pumpend', np.array(w, float), (np.array([1., 0, 0]), np.array([0, 0, 1.])), .8)
    sh.turned(o, [(y0 - .014, .0770), (y0 - .014, .0860), (y0 - .011, .0885), (y0 + .030, .0885)], 'sleeve', (0, 0, TUBE), FRONT, 18, caps=(False, False), dens=.8); sh.turned(o, [(y1 - .02, .0890), (y1 + .010, .0890), (y1 + .0135, .0865), (y1 + .0135, .0770)], 'sleeve', (0, 0, TUBE), FRONT, 18, caps=(False, False), dens=.8)
    for s in (1, -1):
        L = sh.rounded([(-.710, TUBE - .023), (y0 + .010, TUBE - .023), (y0 + .010, TUBE + .023), (-.620, TUBE + .023), (-.650, TUBE + .008), (-.710, TUBE + .008)], (.006, 0, 0, .006, .006, .006), 2); m = o.mark(); sh.prism(o, L, sh.through('x'), sh.soft_edge(.0790, .0895, .0025, seg=1), 'bar', dens=.7)
        if s < 0: sh.moved(o, m, lambda p: p * np.array([-1, 1, 1])); o.f[m[1]:] = [f[::-1] for f in o.f[m[1]:]]; o.uv[m[1]:] = [f[::-1] for f in o.uv[m[1]:]]
    return o

# ── what moves inside ────────────────────────────────────────────────────────
def bolt():
    y0, y1 = -.690, PORT[1] + .001; o = sh.Obj('Bolt', at=(0, y1, BORE), slides=BACK, far=.336); m = o.mark(); L = sh.rounded([(-.082, .238), (.084, .238), (.0865, .262), (.0865, .340), (.060, .388), (-.060, .388), (-.0865, .340), (-.0865, .262)], (.006, .008, .012, .020, .016, .016, .020, .012), 3)
    sh.prism(o, L, sh.through('y'), [(.008, y0), (0, y0 + .012), (0, y1 - .005), (.005, y1)], 'bolt', [sh.Hole(sh.circle(.046, 12) + (0, BORE), .002, .008, floor='bolt')], 1.3)
    def cuts(t):
        sh.prism(t, sh.stadium((y1 - .185, .3125), (y1 + .05, .3125), .0205, 5), side(1), [(0, .0805), (0, .100)], 'boltcut', dens=1.0); sh.prism(t, sh.rect(.012, .30, .002, 2, (y0 + .070, .33)), side(1), [(0, .0830), (0, .110)], 'boltcut', dens=.8)
        sh.prism(t, sh.rect(.050, .034, .006, 2, (y0 + .150, .270)), side(1), [(0, .0825), (0, .110)], 'boltcut', dens=1.0)
    sh.carve(o, tool(cuts), m)
    sh.plate(o, sh.rounded([(y1 - .188, .300), (y1 - .020, .297), (y1 + .0005, .302), (y1 + .0005, .324), (y1 - .020, .328), (y1 - .188, .325)], (.012, .004, .003, .003, .004, .012), 3), side(1), [(0, .0800), (0, .0868), (.0020, .0886)], 'extractor', 1.4); sh.pin(o, (.0886, y1 - .135, .3125), RIGHT, .0070, .0016, seg=10)
    return o

def trigger():
    o = sh.Obj('Trigger', at=(0, -1.000, .080), turns=RIGHT, degrees=-9); p = [(-1.024, .085), (-1.030, .035), (-1.0375, -.010), (-1.040, -.050), (-1.031, -.085), (-1.013, -.112)]; q = sh.spline(p, 9); s = np.linspace(0, 1, 9); sh.sweep(o, q, np.interp(s, [0, .5, .9, 1], [.026, .0275, .0265, .020]), np.interp(s, [0, .3, .8, 1], [.0165, .0140, .0095, .0060]), .0060, 'trigger', dens=1.3, crown=.0025); return o

def shell_():
    o = sh.Obj('Shell', at=(0, -.120, TUBE), slides=FRONT, far=.380); c = (0, 0, TUBE); y = -.292
    sh.turned(o, [(y, .0560), (y + .0025, .0650), (y + .0095, .0650), (y + .0115, .0608), (y + .085, .0608), (y + .087, .0600)], 'brass', c, FRONT, 12, caps=(False, False), dens=1.3); f = sh.look_frame((0, y, TUBE), BACK); I = sh.plate(o, sh.circle(.0560, 12), f, [(0, 0), (.001, -.0002)], 'brass', 1.5); sh.plate(o, sh.circle(.0150, 10), f, [(0, -.001), (.0005, .0010)], 'primer', 1.5)
    crimp = lambda a, q: 1.0; sh.turned(o, [(y + .086, .0592), (y + .325, .0592), (y + .336, .0570), (y + .340, .0520), (y + .334, .0440), (y + .326, .0080)], 'hull', c, FRONT, 12, caps=(False, True), dens=1.3, flute=crimp); return o

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); stock(); pump(); bolt(); trigger(); shell_()
    for o in G.objs.values(): o.v = [tuple(np.array(p) + SHIFT) for p in o.v]; o.at = tuple(float(a + b) for a, b in zip(o.at, SHIFT))
    return G
at = lambda *p: tuple(float(a) for a in np.array(p, float) + SHIFT)
# Support: the game draws this long gun at a third, with the same big hands: the hand's back has to stay under the rib, or the bead is lost when one aims
POINTS = dict(Grip=(0, 0, 0), Muzzle=at(0, MUZZLE + .01, BORE), Sight=at(0, -1.0, AIM), Support=at(0, .66, .0345 - .39))
MORE = dict(port=[round(float(c), 4) for c in at(0, (LOAD[0] + LOAD[1]) / 2, LOW)])
