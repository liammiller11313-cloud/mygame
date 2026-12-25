"""The same car after the pole: the front half of it, bent."""
from car import *

XP = -.6; DEEP = 2.35            # where across the nose the pole stood, and how far it came in
POLE = (XP, -5.42)               # its middle in the car's frame, radius .31
WALL = -2.9                      # behind this nothing moves
def crush(x): return DEEP / (1 + ((x - XP) / 1.35) ** 2) ** .9
def wav(a, s=0.): return np.sin(a + s) * .7 + np.sin(a * 2.3 + 1.7 + s) * .3
def bend(X):
    X = np.array(X, float); x, y, z = X[:, 0].copy(), X[:, 1].copy(), X[:, 2].copy()
    g = np.clip((WALL - z) / 4.2, 0, 1.2); m = np.clip((WALL - .3 - z) / 1.6, 0, 1); c = crush(x); lf = np.where(x < 0, 1., .62)
    side = np.clip((np.abs(x) - 1.6) / 1., 0, 1) * np.sign(x)
    # sides fold: out, in, out; the nose is drawn toward the pole
    x2 = x + side * m * lf * (.17 * wav(z * 4.6, .8) + .10) * (1 - .5 * np.clip(1.2 - y, 0, 1)) + (XP - x) * .11 * g * np.exp(-((x - XP) / 2.6) ** 2)
    y2 = y + m * lf * .09 * wav(z * 5.2 + x * 1.7) * np.clip(y - .7, 0, 1) + .22 * g * g * c / DEEP * np.clip(y - 1.0, 0, 1.2) - .10 * g
    z2 = z + c * g + m * .07 * wav(y * 4.1 + x * 2.3, .4)
    return np.c_[x2, y2, z2]
def heat(X):
    """How burnt: round the engine, rising."""
    d = np.sqrt((X[:, 0] * .8) ** 2 + ((X[:, 1] - 2.7) * np.where(X[:, 1] > 2.7, .45, 1.)) ** 2 + (X[:, 2] + 4.3) ** 2); return np.clip(1.12 - d / 2.75, 0, 1)

S1, S2 = 2.15, 1.75
def HB(D):
    """The hood, thrown up and folded across its middle: (across, how far forward of its hinge)."""
    D = np.asarray(D, float); x, s = D[:, 0], D[:, 1]; k = 1 - np.clip(np.abs(x) / 2.3, 0, 1) ** 2
    th = lambda s: np.interp(s, [0, S1 - .28, S1 + .25, S1 + S2], [math.radians(a) for a in (66, 62, 4, -16)]); n = 40; u = np.linspace(0, 1, n)[None] * s[:, None]; t = th(u); z = -np.trapz(np.cos(t), u, axis=1); y = np.trapz(np.sin(t), u, axis=1); tt = th(s)
    far = np.clip((s - S1) / S2, 0, 1); bite = far ** 1.6 * 1.25 / (1 + ((x - XP) / .8) ** 2)
    lift = .13 * k + .06 * wav(x * 2.6 + s * 1.2) * np.clip(s, 0, 1) + .05 * wav(s * 5 + x * 3, 2.) * far + .30 * far * (1 - k) * np.where(x > 0, -1, .2)
    hinge = HOODEND(x) + .16; roll = .05 * x
    return np.c_[x + (XP - x) * .10 * far, belt(-3.) + .20 + y + lift * np.cos(tt) + roll * np.clip(s, 0, 1), hinge + z + lift * np.sin(tt) + bite - .0 * far]

def hood_up(p, k):
    n = 7; w = lambda s: 2.18 - .05 * s - .35 * np.clip((s - 3.1) / .75, 0, 1) ** 2; e = S1 + S2; ss = list(np.linspace(0, e, 11)); xs = np.linspace(-1, 1, 9)
    P = [(w(0) * x, 0) for x in xs[:-1]] + [(w(s), s) for s in ss[:-1]] + [(w(e) * x, e) for x in xs[::-1][:-1]] + [(-w(s), s) for s in ss[::-1][:-1]]
    ys = [.45, .95, 1.45, S1 - .22, S1 + .02, S1 + .26, 2.8, 3.3]
    a = dict(lines=((-1.7, -1.1, -.6, 0, .6, 1.2, 1.75), ys), soot=heat, normals='mesh', ref=(0, 1, -2.))
    p.panel(HB, P, 'none', 'wreck', BLACK, k=(0, 0, 1), **a); n0 = len(p.F); p.panel(HB, P, 'none', 'wreck', rgb(30, 31, 35), k=(0, 0, .4), flip=True, off=.07, **a)
    p.unseen_ += list(range(n0, len(p.F))); E = HB(np.array(P)); q = np.r_[np.arange(len(P)), 0]; o = HB(np.array(P)); 
    # its turned edge
    c = E.mean(0); inn = E + (c - E) / np.linalg.norm(c - E, axis=1)[:, None] * .05 - (0, .08, 0); p.stitch(E[q], inn[q], 'wreck', BLACK, (.5, 0, 1)); p.stitch(E[q], inn[q], 'wreck', BLACK, (.5, 0, 1), flip=True)

def bay(p):
    """What lies open under the hood."""
    I = rgb(74, 74, 76); kk = (.45, 0, 0); s = lambda V: None
    p.box((4.7, 1.75, .1), C(0, 2.02, WALL + .12), 'engine', rgb(40, 41, 45), bev=.02, k=(.5, 0, 0)); p.box((4.4, .1, 2.6), C(0, 1.05, -4.1), 'dark', (.012, .012, .012), bev=.01, skip='-y')
    p.box((1.5, 1.0, 1.55), C(.1, 1.75, -3.85), 'engine', I, bev=.06, k=kk, skip='-y')
    for x in (-.52, .72): p.box((.46, .34, 1.5), C(x, 2.32, -3.85) @ A(0, 0, .35 if x < 0 else -.35), 'engine', rgb(58, 60, 66), bev=.07, k=kk, skip='-y')
    p.lathe([(.50, 0), (.56, .05), (.56, .20), (.48, .26), (.14, .27), (.10, .33), (0, .33)], C(.12, 2.42, -3.8) @ A(.10, 0, .12), 'engine', rgb(44, 46, 50), seg=14, k=kk)
    p.box((.75, .72, .55), C(1.62, 2.0, -3.55) @ A(0, .15, 0), 'trim', TRIMK, bev=.04, k=(.3, 0, 0), skip='-y')
    for x in (1.42, 1.80): p.lathe([(.07, 0), (.07, .09), (0, .1)], C(x, 2.36, -3.5), 'engine', rgb(150, 146, 140), seg=8, k=(.2, 0, 0))
    p.box((.6, .62, .8), C(-1.65, 1.95, -3.5) @ A(.06, .1, .05), 'cloth', rgb(150, 146, 132), bev=.10, k=(.5, 0, 0), skip='-y')
    # the radiator, wrapped round where the pole was
    f = lambda D: np.c_[D[:, 0] * .96, D[:, 1], -6.45 + crush(D[:, 0]) * .93 + .05 * wav(D[:, 0] * 5 + D[:, 1] * 3)]
    xs = np.linspace(-1.75, 1.75, 11); P = [(x, .95) for x in xs[:-1]] + [(1.75, .95), (1.75, 1.75)] + [(x, 2.36) for x in xs[::-1]] + [(-1.75, 1.75)]
    for fl in (0, 1): p.panel(f, P, 'none', 'fins', rgb(70, 72, 72), lines=(xs[1:-1], (1.65,)), k=(.35, 0, 0), flip=bool(fl), off=.05, normals='mesh', ref=(0, 1.6, -1))
    for Q, r in (([(.6, 2.55, -3.3), (1.0, 2.75, -3.9), (1.1, 2.55, -4.5), (.9, 2.2, -4.95)], .075), ([(-.4, 2.5, -3.2), (-1.0, 2.72, -3.35), (-1.35, 2.45, -3.9), (-1.2, 2.0, -4.3)], .05), ([(1.6, 2.35, -3.3), (1.2, 2.62, -3.05), (.5, 2.68, -3.05), (-.3, 2.62, -3.1)], .035)): p.tube(Q, r, 'trim', TRIMK, seg=6, k=(.35, 0, 0))
    # the walls of the bay
    zs = np.linspace(-3.0, -5.9, 7)
    for m in (1, -1):
        t = np.array([W(np.array([wz(z, t=TOP)]))[0] * (m, 1, 1) for z in zs]); b = t * (0, 0, 1) + np.c_[np.full(7, m * 1.95), np.full(7, 1.1), np.zeros(7)]; p.stitch(bend(t) - (0, .02, 0), bend(b), 'engine', rgb(36, 38, 43), (.5, 0, 0), flip=m < 0)

def fender_w(p):
    k = (0, 0, 1)
    fender(p, 'wreck', BLACK, k, grid=.40, soot=None, normals='mesh', mirror=True)
def nose_w(p): header(p, 'wreck', BLACK, (0, 0, 1), grid=.42, normals='mesh', back=.05)
def lamp_hanging(p):
    """The right one, out of its hole, on its wires."""
    h = bend(W(np.array([(ax(1.85), ty(2.0, -6.6))])))[0]; c = C(h[0] + .22, h[1] - .78, h[2] - .30) @ A(.55, -.35, -.30)
    p.box((1.0, .46, .10), c @ C(0, 0, -.13), 'lampglass', rgb(214, 216, 210), bev=.05, bend=False) if False else None
    p.lathe([(.50, 0), (.50, .10), (.34, .30), (.16, .42), (.13, .52), (0, .53)], c @ A(math.pi / 2, 0, 0) @ C(0, -.02, 0), 'chrome', rgb(120, 122, 124), seg=12, squash=(1., .5), k=(.12, 0, 0)); p.lathe([(.50, 0), (.42, .06), (0, .09)], c @ A(-math.pi / 2, 0, 0) @ C(0, .02, 0), 'lamp', rgb(206, 208, 202), seg=12, squash=(1., .5))
    b = (c @ (0, 0, .50, 1))[:3]
    for o in (-.06, .06): p.tube([h + (o, .05, .35), h + (o * 2 + .05, -.02, -.02), h + (.14 + o, -.35, -.12), b + (o, .12, .16), b], .028, 'trim', TRIMK if o < 0 else rgb(120, 40, 34), seg=4)

def front_wreck():
    """Everything of the wreck before the doors, as two sheets: what the pole bent, and what it did not."""
    p = Sheet('BentA', bend=bend); fender_w(p); nose_w(p); bumper(p, -1, 'wreck', BLACK, (.0, 0, 1), grid=True); bucket(p); pushbar(p, (.05, 0, 0))
    for m in (1, -1): p.stitch([(m * 1.2, 1.7, -6.3), (m * 2.3, 1.7, -6.0)], [(m * 1.2, 2.3, -6.3), (m * 2.3, 2.3, -6.0)], 'dark', (.012, .012, .012), flip=m > 0)
    for i in range(len(p.V)): p.K[i][:, 0] = np.maximum(p.K[i][:, 0], heat(p.V[i]))
    for i in range(len(p.V)): p.N[i][:] = np.nan
    q = Sheet('BentB'); hood_up(q, None); bay(q); lamp_hanging(q); cowl(q, (.45, 0, 0)); door_front(q, 'wreck', WHITE, (0, 0, .0), soot=lambda X: np.clip(heat(X) * 1.0 + .42 * np.clip((-1.45 - X[:, 2]) / .95, 0, 1) * np.clip((X[:, 1] - .8) / 1.2, .35, 1), 0, 1))
    for fl in (False, True):                                             # from within as well: the doors' windows are gone
        n0 = len(q.F); q.panel(WS, [(x, .06) for x in np.linspace(-1.87, 1.87, 9)] + [(1.87, 1.0)] + [(x, WSH - .12) for x in np.linspace(1.87, -1.87, 9)] + [(-1.87, 1.0)], 'none', 'crazed', (.6, .62, .63), lines=(np.linspace(-1.87, 1.87, 9)[1:-1], (.5, 1., 1.5)), off=.06 if fl else -.05, flip=fl, ref=(0, 2, 0))
        if fl: q.unseen_ += list(range(n0, len(q.F)))
    D = q.G[-1]; V = q.V[-1]; 
    return p, q

LEFT_WHEEL = C(-2.22, HUB - .03, -WHEEL + .55) @ A(0, math.radians(-27), 0) @ A(0, 0, math.radians(-9)) @ A(0, math.pi, 0)
RIGHT_WHEEL = C(2.32, HUB, -WHEEL + .12) @ A(0, math.radians(-9), 0)
