"""The cars, piece by piece of metal. See body.py for the shape."""
import math
import numpy as np
from sheet import *
from body import *
from geo import C, A, look, rgb

BLACK, WHITE, TRIMK, RUB = rgb(30, 32, 38), rgb(206, 206, 200), rgb(20, 21, 24), rgb(17, 17, 18)
GREEN = rgb(74, 92, 88)
DFM, DB, DR = -2.42, .78, 3.42                      # where the doors begin, meet and end
S_LOW = 1.0
EF, ER = wz(-5.95, t=0)[0], wz(6.15, t=0)[0]            # where nose and tail end and the sides begin

def arch(z0, r, y0, front=True, n=13):
    """The wheel's opening, from its front foot over the top to its rear foot."""
    th = np.linspace(math.pi, 0, n - 2); return [(z0 - r * .985, y0)] + [(z0 + r * math.cos(t), HUB + r * math.sin(t)) for t in th] + [(z0 + r * .985, y0)]

def zy(pts): return [wz(z, y) for z, y in pts]
def up(z, ts): return [wz(z, t=t) for t in ts]

R_ALL = [0.] + ROWS + [TOP]

def quarter(p, mat, col, k):
    """Behind the rear door: over the wheel and round to the tail."""
    F = up(DR, [GLASS_AT, 2.28, 2.12]) + zy([(3.36, 2.35), (3.2, 2.12), (2.98, 1.86), (2.80, 1.5), (2.75, S_LOW), (2.75, .62)])
    A_ = arch(WHEEL, ARCH, .62); F += zy(A_) ; na = len(A_)
    za = 5.35; e = ER
    B = [wz(z, .62) for z in (5.6, 6.0)] + [(e, t) for t in [0, .32, .90, 1.55, 2.12, 2.28, 2.52]] + [(e, TOP)]
    a1 = wz(4.76, t=TOP)[0]; TOPL = [(e + (a1 - e) * i / 5, TOP) for i in range(1, 6)] + [wz(4.58, t=2.6), wz(4.42, t=GLASS_AT), wz(4.1, t=GLASS_AT), wz(3.75, t=GLASS_AT)]
    P = F + B + TOPL; kd = ['gap'] * 8 + ['none'] + ['lip'] * (na - 1) + ['none'] * 2 + ['gap'] * (len(B) - 2 - 0) + ['gap'] * 4 + ['none'] * 2 + ['round'] * 3
    kd = (kd + ['none'] * 99)[:len(P)]; kd[-1] = 'round'
    p.panel(W, P, kd, mat, col, lines=([wz(z, t=1.5)[0] for z in (3.6, 4.15, 4.7, 5.3, 5.9)], ROWS), k=k, mirror=True)

def fender(p, mat, col, k, **more):
    A_ = arch(-WHEEL, ARCH, .62); e = EF
    P = zy(A_)[::-1] + [(e + .55, t0) for t0 in (0,)] + [(e, t) for t in [0, .32, .90, 1.55, 2.12, 2.28, 2.52, TOP]]
    a1 = wz(-3.12, t=TOP)[0]; P += [(e + (a1 - e) * i / 7, TOP) for i in range(1, 8)] + [wz(-2.95, t=2.62), wz(A0, t=GLASS_AT)] + up(DFM, [GLASS_AT, 2.28, 2.12, 1.55, .90, .32]) + zy([(DFM, .62)])
    n = len(A_); kd = ['lip'] * (n - 1) + ['none'] * 2 + ['gap'] * 7 + ['gap'] * 7 + ['none', 'round'] + ['gap'] * 6 + ['none']
    kd = (kd + ['gap'] * 99)[:len(P) - 2] + ['gap', 'none']; kd[-3] = 'gap'
    if 'grid' in more: p.panel(W, P, kd, mat, col, k=k, **more)
    else: p.panel(W, P, kd, mat, col, lines=([wz(z, t=1.5)[0] for z in (-5.9, -5.3, -4.7, -4.15, -3.6, -3.0)], ROWS), k=k, mirror=True, **more)

def WB(D):
    """The nose from left to right: (a with a sign, t)."""
    D = np.asarray(D, float); a = np.abs(D[:, 0]); o = W(np.c_[a, D[:, 1]]); return o * np.c_[np.where(D[:, 0] < 0, -1, 1), np.ones((len(a), 2))]
LX = [ax(x) for x in (1.34, 1.7, 2.0, 2.26)] + [EF - .12]
def header(p, mat, col, k, **more):
    """Between the hood and the bumper: the grille's and the lamps' places."""
    e = EF; lo = ty(1.60, -7.0); right = [ax(x) for x in (.55, 1.1, 1.7, 2.1, 2.36)]; low = [0] + right + [e]
    P = [(-a, lo) for a in low[::-1][:-1]] + [(a, lo) for a in low]; n0 = len(P) - 1; sd = [t for t in (.90, 1.55, 2.12, 2.28, 2.52) if t > lo + .05]; P += [(e, t) for t in sd] + [(a, TOP) for a in low[::-1]] + [(-a, TOP) for a in low[1:]] + [(-e, t) for t in sd[::-1]]
    kd = ['none'] * n0 + ['gap'] * (len(P) - n0)
    gx = (-1.18, -.6, 0, .6, 1.18); h = lambda x, y: ((1 if x >= 0 else -1) * ax(abs(x)), ty(y, oz(ax(abs(x))))); g = [h(x, 1.76) for x in gx] + [h(x, 2.20 + .02 * (1 - abs(x))) for x in gx[::-1]]
    l = [(a, ty(1.76, oz(a))) for a in LX] + [(a, ty(2.21 + .02 * i, oz(a))) for i, a in enumerate(LX[::-1])]
    p.panel(WB, P, kd, mat, col, holes=[(g, 'seal'), (l, 'seal'), ([(-a, t) for a, t in l], 'seal')], lines=([s_ * a for a in low for s_ in (1, -1)], [2.12, 2.28, 2.52]) if 'grid' not in more else (None, None), k=k, ref=(0, 1.6, -4), **more)

def grille(p, fine=True, bars=7):
    """Black bars in a frame, a little before the metal."""
    out = lambda pt: W(np.array(pt)) if False else None
    f = lambda D: _offset(D, .035)
    xs = (0, .55, 1.12); P = [wx(x, 1.72) for x in xs] + [wx(1.14, 2.22)] + [wx(x, 2.24) for x in xs[::-1]][0:] ; H_ = [wx(x, 1.80) for x in (0, .5, 1.05)] + [wx(x, 2.16) for x in (1.05, .5, 0)]
    # frame as one band all round, both sides at once: domain (x, y)
    g = lambda D: np.array([W(np.array([wx(min(abs(x), 2.7), y)]))[0] * (1 if x >= 0 else -1, 1, 1) + (0, 0, -.04) for x, y in D])
    oc = [(-1.16, 1.72), (-.6, 1.72), (0, 1.72), (.6, 1.72), (1.16, 1.72), (1.16, 2.24), (.6, 2.25), (0, 2.26), (-.6, 2.25), (-1.16, 2.24)]; ic = [(-1.07, 1.80), (-.55, 1.80), (0, 1.80), (.55, 1.80), (1.07, 1.80), (1.07, 2.16), (.55, 2.17), (0, 2.18), (-.55, 2.17), (-1.07, 2.16)]
    p.panel(g, oc, 'none', 'chrome', rgb(60, 62, 66), holes=[(ic, 'seal')], normals='mesh', ref=(0, 2, 0))
    b = lambda D: g(D) + (0, 0, .12); p.panel(b, [(-1.1, 1.78), (-.55, 1.78), (0, 1.78), (.55, 1.78), (1.1, 1.78), (1.1, 2.2), (.55, 2.2), (0, 2.2), (-.55, 2.2), (-1.1, 2.2)], 'none', 'grille', rgb(26, 27, 30), ref=(0, 2, 0), normals='mesh')

def door_front(p, mat, col, k, soot=None):
    P = [wz(z, S_LOW) for z in (DFM, -1.6, -.8, 0, DB)] + up(DB, [.90, 1.55, 2.12, 2.28, GLASS_AT]) + [wz(z, t=GLASS_AT) for z in (0, -.8, -1.6)] + up(DFM, [GLASS_AT, 2.28, 2.12, 1.55, .90])
    kd = ['gap'] * 9 + ['seal'] * 4 + ['gap'] * 5
    p.panel(W, P, kd, mat, col, lines=([wz(z, t=1.5)[0] for z in (-1.6, -.8, 0)], ROWS), k=k, mirror=True, soot=soot)
def door(p, mat, col, k, pil):
    """The rear one's skin, the sills, and the frames of all the windows."""
    P = [wz(z, S_LOW) for z in (DB, 1.5, 2.2, 2.75)] + zy([(2.80, 1.5), (2.98, 1.81), (3.2, 2.12), (3.36, 2.35)]) + up(DR, [2.12, 2.28, GLASS_AT]) + [wz(z, t=GLASS_AT) for z in (2.9, 2.2, 1.5)] + up(DB, [GLASS_AT, 2.28, 2.12, 1.55, .90])
    kd = ['gap'] * 10 + ['seal'] * 4 + ['gap'] * 5
    p.panel(W, P, kd, mat, col, lines=([wz(z, t=1.5)[0] for z in (1.5, 2.2, 2.9)], ROWS), k=k, mirror=True)
    # the sill under them
    P = [wz(z, .62) for z in (DFM, -.6, 1.2, 2.75)] + [wz(2.75, S_LOW)] + [wz(z, S_LOW) for z in (1.8, DB, -.8, DFM)]
    p.panel(W, P, ['none'] * 4 + ['gap'] * 4 + ['none'], 'trim', RUB, lines=([wz(z, t=.3)[0] for z in (-.6, 1.2)], [.32]), k=k, mirror=True)
    # the frames of their windows
    d = lambda z, u: (z, u * GH)
    P = [d(DFM, .0), d(-1.6, 0), d(-.8, 0), d(0, 0), d(DB, 0), d(DB, .5), d(DB, .905), d(-.1, .905), d(-.98, .905), d(-1.70, .48)]; h = [d(-2.13, .06), d(DB - .13, .06), d(DB - .13, .81), d(-.93, .81)]
    p.panel(GS, P, ['none'] * 4 + ['gap'] * 6, *pil, holes=[(h, 'seal')], k=k, mirror=True, back=.07)
    P = [d(DB, 0), d(1.5, 0), d(2.2, 0), d(2.9, 0), d(DR, 0), d(3.02, .48), d(2.66, .905), d(1.7, .905), d(DB, .905), d(DB, .5)]; h = [d(DB + .13, .06), d(2.72, .06), d(2.62, .30), d(2.36, .81), d(DB + .13, .81)]
    h2 = [d(2.86, .06), d(3.16, .06), d(2.58, .79), d(2.50, .79), d(2.76, .30)]
    p.panel(GS, P, ['none'] * 4 + ['gap'] * 6, *pil, holes=[(h, 'seal'), (h2, 'seal')], k=k, mirror=True, back=.07)

def pillars(p, mat, col, k):
    d = lambda z, u: (z, u * GH); q = np.linspace(0, 1, 5)
    P = [d(A0, 0), d(DFM, 0), d(-1.70, .48), d(-.98, .905), d(-.1, .905), d(DB, .905), d(1.7, .905), d(2.66, .905), d(3.02, .48), d(DR, 0), d(3.75, 0), d(4.1, 0)] + [d(C0 + (C1 - C0) * t, t) for t in q] + [d(C1 + (A1 - C1) * i / 5, 1) for i in range(1, 5)] + [d(A0 + (A1 - A0) * t, t) for t in q[::-1]][:-1]
    kd = ['none'] + ['gap'] * 8 + ['round'] * 3 + ['round'] * 4 + ['round'] * 5 + ['round'] * 4
    p.panel(GS, P, kd, mat, col, lines=([3.5, 3.8], [.4, .8]), k=k, mirror=True)

def glasshouse(p, roof, col, k, pil, seams=True):
    q = np.linspace(0, 1, 5); xs = np.linspace(-2, 2, 9)
    for f, h, j in ((WS, WSH, 1), (BL, BLH, 1)):
        P = [(x, 0) for x in xs[:-1]] + [(2, h * t) for t in q[:-1]] + [(x, h) for x in xs[::-1][:-1]] + [(-2, h * t) for t in q[::-1][:-1]]
        i0, i1 = .10, h - .17; u0, u1 = -1.83, 1.83; xi = np.linspace(u0, u1, 7); hh = [(x, i0) for x in xi[:-1]] + [(u1, i0 + (i1 - i0) * t) for t in (0, .5)] + [(x, i1) for x in xi[::-1][:-1]] + [(u0, i1 - (i1 - i0) * t) for t in (0, .5)]
        p.panel(f, P, ['none'] * 8 + ['round'] * 20, *pil, holes=[(hh, 'seal')], k=k, ref=(0, 2, 0) if f is WS else (0, 2, 2))
    r = [RL * (1 - i / 5) for i in range(6)]
    P = [(x, 0) for x in xs[:-1]] + [(2, RL * i / 5) for i in range(5)] + [(x, RL) for x in xs[::-1][:-1]] + [(-2, RL * (1 - i / 5)) for i in range(5)]
    p.panel(R, P, 'round', roof, col, lines=((-1.2, 0, 1.2), [RL * i / 5 for i in range(1, 5)]), k=k, ref=(0, 0, 1))

GLASSES = {}
def glass(p, k=(0, 0, 0), which='wrsqb'):
    """The panes, a finger in from the metal. which: windscreen, rear, front doors' windows, rear doors', the small ones behind them."""
    d = lambda z, u: (z, u * GH); inn = lambda f, by: (lambda D: f(D))
    def pane(f, h, xi): u0, u1 = -1.87, 1.87; i0, i1 = .06, h - .12; x = np.linspace(u0, u1, 7); return [(a, i0) for a in x[:-1]] + [(u1, i0 + (i1 - i0) * t) for t in (0, .5)] + [(a, i1) for a in x[::-1][:-1]] + [(u0, i1 - (i1 - i0) * t) for t in (0, .5)]
    if 'w' in which: p.panel(WS, pane(WS, WSH, 0), 'none', 'pane', (.02, .03, .035), lines=((-1.2, -.4, .4, 1.2), (1.,)), off=-.05, ref=(0, 2, 0))
    if 'r' in which: p.panel(BL, pane(BL, BLH, 0), 'none', 'pane', (.02, .03, .035), lines=((-1.2, -.4, .4, 1.2), (.95,)), off=-.05, ref=(0, 2, 2))
    o = .03
    if 's' in which: p.panel(GS, [d(-2.17, .04), d(DB - .11, .04), d(DB - .11, .83), d(-.91, .83)], 'none', 'pane', (.02, .03, .035), off=-.05, mirror=True)
    if 'q' in which: p.panel(GS, [d(DB + .11, .04), d(2.74, .04), d(2.64, .30), d(2.38, .83), d(DB + .11, .83)], 'none', 'pane', (.02, .03, .035), off=-.05, mirror=True)
    if 'b' in which: p.panel(GS, [d(2.84, .04), d(3.18, .04), d(2.59, .81), d(2.48, .81), d(2.74, .30)], 'none', 'pane', (.02, .03, .035), off=-.05, mirror=True)

def hood_outline(n=7):
    a1 = wz(-3.12, t=TOP)[0]; a0 = [ax(x) for x in (0, .55, 1.1, 1.7, 2.1, 2.36)]; aa = a0 + list(np.linspace(EF, a1, 8)); E = W(np.array([(a, TOP) for a in aa]))[:, (0, 2)]
    right = [tuple(e) for e in E]; back = [(x, HOODEND(x)) for x in np.linspace(right[-1][0], -right[-1][0], 9)[1:-1]]
    return right + back + [(-x, z) for x, z in right[::-1][:-1]]
def hood(p, mat, col, k, **more):
    P = hood_outline(); p.panel(more.pop('f', H), P, more.pop('kinds', 'gap'), mat, col, lines=(None, None) if 'grid' in more else ((-1.8, -1.32, -1.18, -.6, 0, .6, 1.18, 1.32, 1.8), (-5.9, -5.1, -4.3, -3.6)), k=k, ref=more.pop('ref', (0, 0, -4)), **more)
def cowl(p, k):
    x = np.linspace(-2.18, 2.18, 9); A_ = [(a, belt(HOODEND(a)) + .13 * (1 - (a / 2.25) ** 2) + .10, HOODEND(a) + .01) for a in x]; B_ = on(WS, [(a / 2.18 * 1.98, .02) for a in x])
    p.stitch(A_, B_, 'trim', TRIMK, k, flip=True)
    for x0, s in ((-1.5, 1), (.35, 1)):                                     # wipers
        a, b = on(WS, [(x0, .14), (x0 + 1.55, .22)]); m = on(WS, [(x0 + .8, .20)])[0]; o = np.array([0, .035, -.035]); p.tube([a + o, m + o, b + o], .022, 'trim', TRIMK, seg=4)

def lid(p, mat, col, k):
    a1 = wz(4.76, t=TOP)[0]; e = ER; aa = list(np.linspace(a1, e, 6)) + [ax(x, 1) for x in (2.42, 2.1, 1.65, 1.18)]; right = [tuple(q) for q in W(np.array([(a, TOP) for a in aa]))[:, (0, 2)]]
    # over the tail the lid runs on downward between the lamps; here its top ends in a soft edge
    mid = [tuple(q) for q in W(np.array([(ax(x, 1), TOP) for x in (.6, 0)]))[:, (0, 2)]]
    front = [(x, LIDEND(x)) for x in np.linspace(-right[0][0], right[0][0], 9)[1:-1]]
    P = right + mid + [(-x, z) for x, z in mid[:1]] + [(-x, z) for x, z in right[::-1]] + front
    kd = ['gap'] * (len(right) - 1) + ['round'] * 4 + ['gap'] * (len(right) - 1) + ['gap'] * 8
    p.panel(T, P, kd, mat, col, lines=((-1.7, -.85, 0, .85, 1.7), (5.4, 5.9, 6.25)), k=k, ref=(0, 0, 5))
    # the shelf between glass and lid
    x = np.linspace(-2.2, 2.2, 9); A_ = on(BL, [(a / 2.2 * 1.99, .02) for a in x]); B_ = [(a, belt(LIDEND(a)) + .10 + .05 * (1 - (a / 2.25) ** 2), LIDEND(a) - .02) for a in x]; p.stitch(A_, B_, mat, col, k, flip=True)
    # the tail between the lamps, down to the bumper
    lo = ty(1.60, 7.0); w = 1.18; f = lambda D: _both(D, 1)
    xs = [-w, -.6, 0, .6, w]; P = [(x, lo) for x in xs] + [(w, t) for t in (1.55, 2.12, 2.28, 2.52)] + [(x, TOP) for x in xs[::-1]] + [(-w, t) for t in (2.52, 2.28, 2.12, 1.55)]
    h = [(-.62, ty(1.78, 7)), (.62, ty(1.78, 7)), (.62, ty(2.32, 7)), (-.62, ty(2.32, 7))]
    kd = ['none'] * 4 + ['gap'] * 5 + ['round'] * 4 + ['gap'] * 5
    p.panel(f, P, kd, mat, col, holes=[(h, 'lip')], lines=(None, None), k=k, ref=(0, 2, 5)); g = lambda D: f(D) - (0, 0, .09)
    p.panel(g, h, 'none', mat, col, k=k, ref=(0, 2, 5)); q = f(np.array([(0, ty(2.05, 7))]))[0]
    p.box((1.08, .5, .03), C(q[0], q[1] - .02, q[2] - .05), 'plate', rgb(214, 214, 204), bev=.01, skip='-z')

def _both(D, end):
    """The nose or the tail as one sheet from left to right: (x, t)."""
    D = np.asarray(D, float); a = ax(np.abs(D[:, 0]), end); o = W(np.c_[a, D[:, 1]]); d = _S_in(D[:, 1]); o[:, 0] = D[:, 0]; return o
def _S_in(t): from body import _S; return _S(t)[:, 1]

def tail(p, mat, col, k):
    """Between lid and quarter: the lamps' places."""
    e = ER; w = ax(1.18, 1); lo = ty(1.60, 7.0); am = [ax(2.42, 1), ax(2.1, 1), ax(1.65, 1)]
    P = [(e, lo)] + [(a, lo) for a in am] + [(w, lo)] + [(w, t) for t in (1.55, 2.12, 2.28, 2.52, TOP)] + [(a, TOP) for a in am[::-1]] + [(ax(2.55, 1), TOP)] * 0 + [(e, t) for t in (TOP, 2.52, 2.28, 2.12, 1.55, .90) if t > lo + .05]
    al = [e + .10, ax(2.40, 1), ax(2.1, 1), ax(1.65, 1), ax(1.32, 1)]; h = [(a, ty(1.86, oz(a))) for a in al] + [(a, ty(2.42, oz(a))) for a in al[::-1]]
    p.panel(W, P, ['none'] * 4 + ['gap'] * (len(P) - 4), mat, col, holes=[(h, 'seal')], lines=([ax(2.42, 1), ax(2.1, 1), ax(1.65, 1)], [2.28, 2.52]), k=k, mirror=True)
    p.panel(W, h, 'none', 'trim', TRIMK, off=-.1, mirror=True); return h

def lamps_tail(p, k=(0, 0, 0)):
    e = ER; al = [e + .12, ax(2.40, 1), ax(2.1, 1), ax(1.65, 1), ax(1.34, 1)]; h = [(a, ty(1.88, oz(a))) for a in al] + [(a, ty(2.40, oz(a))) for a in al[::-1]]
    p.panel(W, h, 'none', 'lens', rgb(150, 22, 18), k=k, off=.012, mirror=True)
def lamps_front(p, k=(0, 0, 0), amber=True, white=True, mirror=True, lens='lampglass'):
    """The lens of the headlight, and round the corner the yellow one."""
    e = EF; am = ax(2.26)
    def part(al, m, c): h = [(a, ty(1.78, oz(a))) for a in al] + [(a, ty(2.19 + .02 * (a - ax(1.36)) / 1.6, oz(a))) for a in al[::-1]]; p.panel(W, h, 'none', m, c, k=k, off=-.005, mirror=mirror)
    if white: part([ax(1.36), ax(1.7), ax(2.0), am - .02], lens, rgb(214, 216, 210))
    if amber: part([am + .02, ax(2.42), e - .14], 'lens', rgb(196, 104, 30))
def bucket(p):
    e = EF; al = [ax(1.34), ax(1.7), ax(2.0), ax(2.26), e - .12]; l = [(a, ty(1.76, oz(a))) for a in al] + [(a, ty(2.21 + .02 * i, oz(a))) for i, a in enumerate(al[::-1])]
    p.panel(W, l, 'none', 'chrome', rgb(120, 122, 124), off=-.10, mirror=True)

def bumper(p, end, mat, col, k, strip=True, **more):
    """Round the nose (or tail) to the wheel: a bar with a rubber face, and the lip under it."""
    prof = [(1.74, .20), (1.70, -.10), (1.52, -.19), (1.44, -.20), (1.20, -.20), (1.12, -.185), (.92, -.13), (.78, .02), (.60, .22)]
    s = np.r_[0, np.cumsum(np.hypot(*np.diff(np.array(prof), axis=0).T))]; ys, ds = np.array(prof).T
    def f(D):
        D = np.asarray(D, float); a = np.abs(D[:, 0]); aa = a if end < 0 else END - a; y = np.interp(D[:, 1], s, ys); d = np.interp(D[:, 1], s, ds); m = np.where(D[:, 0] < 0, -1, 1); return np.c_[(ox(aa) - d * nx(aa)) * m, y, oz(aa) - d * nz(aa)]
    ee = wz(-5.36, t=0)[0] if end < 0 else END - wz(5.38, t=0)[0]; co = [ax(x) for x in (.7, 1.4, 2.0, 2.3, 2.5)] if end < 0 else [END - ax(x, 1) for x in (.7, 1.4, 2.0, 2.3, 2.5)]
    aa = [0.] + co + [ee]; sym = [-a for a in aa[::-1][:-1]] + aa; n = len(sym)
    if 'grid' in more:
        P = line((sym[0], 0), (sym[-1], 0), 26) + line((sym[-1], 0), (sym[-1], s[-1]), 4) + line((sym[-1], s[-1]), (sym[0], s[-1]), 26) + line((sym[0], s[-1]), (sym[0], 0), 4); rows = s
        V = []; cols = 36; aa = np.linspace(sym[0], sym[-1], cols + 1)
    else: aa = np.array(sym)
    D = np.array([(a, b) for a in aa for b in s]); X = f(D); m = len(s); e = 1e-3; F, M = [], []
    for i in range(len(aa) - 1):
        for j in range(m - 1): F.append([i * m + j, (i + 1) * m + j, (i + 1) * m + j + 1, i * m + j + 1]); M.append('trim' if (strip and j in (3, 4)) or j >= 6 else mat)
    c = np.cross(X[F[len(F) // 2][1]] - X[F[len(F) // 2][0]], X[F[len(F) // 2][2]] - X[F[len(F) // 2][0]]); turn = c[2] * end < 0; us = -1 if turn else 1
    K = np.tile(np.asarray(k, float), (len(D), 1))
    if more.get('soot'): K[:, 0] = more['soot'](X)
    for i0, tn in ((0, 1), (len(aa) - 1, -1)): V = X[i0 * m:i0 * m + m]; q = list(range(m)); c = np.cross(V[3] - V[0], V[6] - V[0]); p.add(V, [q if c[2] * end * -1 > 0 else q[::-1]], 'dark', (.012, .012, .013))
    for w in sorted(set(M)):                                             # rubber and paint, each by itself
        idx = [i for i in range(len(F)) if M[i] == w]; d0 = p.dens; p.dens = d0 * (.6 if w == 'trim' else 1); p.add(X, [F[i][::-1] if turn else F[i] for i in idx], w, RUB if w == 'trim' else col, np.c_[D, D[:, 0] * 0], K, u=[[(D[v][0] * us, D[v][1] + (0 if M[i] != 'trim' or i % (m - 1) < 6 else 0)) for v in (F[i][::-1] if turn else F[i])] for i in idx]); p.dens = d0

def well(p, z0, front):
    """The dark round a wheel."""
    pts = arch(z0, ARCH + .04, .55, n=11); o = on(W, [wz(z, y) for z, y in pts]); o[:, 0] -= .05; i = o.copy(); i[:, 0] = 1.5
    for m in (1, -1): p.stitch(o * (m, 1, 1), i * (m, 1, 1), 'dark', (.012, .012, .013), flip=m < 0); q = i * (m, 1, 1); f = list(range(len(q))); p.add(q, [f if (np.cross(q[3] - q[0], q[7] - q[0])[0] * m > 0) else f[::-1]], 'dark', (.01, .01, .011))

def rubline(p, z0, z1, k):
    zs = np.linspace(z0, z1, 7)
    for m in (1, -1):
        rows = []
        for z in zs:
            f = frame(z, 1.62); rows.append([(f @ (0, b, o, 1))[:3] * (m, 1, 1) for b, o in ((-.10, 0), (-.075, .05), (.075, .05), (.10, 0))])
        V = np.array(rows).reshape(-1, 3); F, U = [], []
        for i in range(len(zs) - 1):
            for j in range(3): q = [i * 4 + j, i * 4 + j + 4, i * 4 + j + 5, i * 4 + j + 1][::m]; F.append(q); U.append([(zs[v // 4] * m, (v % 4) * .07) for v in q])
        F += [[0, 1, 2, 3][::m], [24, 25, 26, 27][::-m]]; U += [[(50 + V[v][2], V[v][1]) for v in q] for q in F[-2:]]; p.add(V, F, 'trim', RUB, np.c_[V[:, 2], V[:, 1], V[:, 0]], k, u=U)

def fittings(p, col, k, spot=True):
    for m in (1, -1):
        for z in (DB - .55, DR - .62):                                     # handles
            f = frame(z, 2.38, .012); f = np.diag([m, 1, 1, 1.]) @ f if m > 0 else np.diag([-1., 1, 1, 1]) @ f @ np.diag([-1., 1, 1, 1]); p.box((.46, .13, .07), f, 'trim', TRIMK, bev=.02, skip='-z')
        # the mirror on its foot
        at = GS(np.array([(-2.28, .16)]))[0] * (m, 1, 1); p.box((.30, .13, .16), C(at[0] + m * .10, at[1] + .0, at[2]), 'trim', TRIMK, bev=.03); c = C(at[0] + m * .46, at[1] + .06, at[2] + .0) @ A(0, m * -.12, 0)
        p.box((.52, .36, .26), c, 'trim', TRIMK, bev=.08); p.box((.42, .26, .02), c @ C(0, 0, .135), 'mirror', rgb(150, 156, 160), bev=.008, skip='-z')
    p.lathe([(.07, 0), (.05, .06), (.028, .09), (.024, 1.5), (0, 1.52)], C(-1.1, T(np.array([(-1.1, 5.35)]))[0, 1] - .01, 5.35) @ A(.10, 0, 0), 'trim', TRIMK, seg=5); p.tube([(1.5, .56, 6.0), (1.5, .55, 7.06)], .10, 'iron', rgb(90, 84, 78), seg=8)
    if spot:                                                                # the lamp at the driver's pillar
        at = GS(np.array([(-2.05, .62)]))[0] * (-1, 1, 1); s = C(at[0] - .16, at[1] + .06, at[2] - .22) @ A(math.pi / 2 - .12, 0, .10)
        p.tube([at + (.08, -.06, .1), at + (-.10, .0, -.08), s[:3, 3]], .05, 'chrome', rgb(150, 152, 154), seg=6); p.lathe([(0, -.20), (.10, -.19), (.18, -.12), (.225, .0), (.235, .12), (.215, .15)][::-1] if False else [(.0, -.22), (.11, -.20), (.19, -.11), (.23, .02), (.24, .14), (.21, .165)], s @ A(math.pi, 0, 0) if True else s, 'chrome', rgb(150, 152, 154), seg=14)
        p.lathe([(.21, 0), (.12, .03), (0, .04)], s @ A(math.pi, 0, 0) @ C(0, .15, 0), 'lampglass', rgb(200, 204, 200), seg=14)

BAR = (0, 4.32, .9)
def lightbar(p, k=(0, 0, 0)):
    """The bar without its red and blue: feet, tray, the black middle with a small lamp, the caps at the ends."""
    y = 4.24; K_ = TRIMK
    for m in (1, -1): p.box((.22, .16, .5), C(m * 1.35, 4.24, .9), 'trim', K_, bev=.03, skip='-y')
    p.box((3.72, .13, .74), C(0, 4.355, .9), 'trim', K_, bev=.035); p.box((.36, .40, .68), C(0, 4.61, .9), 'trim', K_, bev=.05, skip='-y')
    for m in (1, -1): p.box((.14, .42, .66), C(m * 1.79, 4.61, .9), 'trim', K_, bev=.06, skip='-y')
    p.box((3.5, .035, .16), C(0, 4.83, .9), 'trim', K_, bev=.012)
def barlens(p, m, col):
    x = m * .95; n = 9; pr = [(-.31, 0), (-.325, .10), (-.31, .26), (-.24, .37), (-.10, .405), (.10, .405), (.24, .37), (.31, .26), (.325, .10), (.31, 0)]
    xs = np.linspace(x - .77, x + .77, 3); V = [(a, 4.42 + b, .9 + c) for a in xs for c, b in pr]; w = len(pr); s = np.r_[0, np.cumsum(np.hypot(*np.diff(np.array(pr), axis=0).T))]; F, U = [], []
    for i in range(len(xs) - 1):
        for j in range(w - 1): q = [i * w + j, i * w + j + 1, (i + 1) * w + j + 1, (i + 1) * w + j]; F.append(q); U.append([(xs[v // w], s[v % w]) for v in q])
    p.add(V, F, 'barlens', col, [(a[0], a[1], a[2]) for a in V], u=U, jitter=0)

def own_(p): V = p.V[-1]; p.K[-1] = np.c_[V[:, 1], V[:, 2], np.hypot(V[:, 1], V[:, 2])]
def wheel(p, cap=False, flat=0.):
    """One wheel, its middle at 0, looking along +X."""
    r = HUB; t = A(0, 0, -math.pi / 2)              # +Y of the lathe runs to +X
    if cap: rim = [(.73, .30), (.675, .35), (.62, .29), (.42, .345), (.20, .36), (.17, .385), (0, .395)]
    else: rim = [(.72, .30), (.675, .345), (.63, .31), (.59, .18), (.40, .24), (.215, .20), (.20, .275), (0, .315)]
    seg = 13 if cap else 16; round_ = 17 if cap else 22; tire = [(r, -.30), (r, .24), (r - .06, .345), (.86, .375), (.72, .34), (.70, .30)]
    f = (lambda a, y: 0) ; p.lathe(tire, t, 'tire', rgb(24, 24, 25), seg=round_, k=(0, 0, 0)); own_(p); p.lathe(rim, t, 'cap' if cap else 'rim', rgb(150, 152, 152) if cap else rgb(34, 35, 38), seg=seg); own_(p)

def inside_(p, police=True):
    """What one sees through the glass: seats, dash, wheel, the cage; dark, and lined on the inside."""
    D = rgb(38, 38, 42); SEAT = rgb(44, 44, 50)
    p.box((4.6, .1, 7.2), C(0, .95, .9), 'cloth', rgb(24, 24, 26), bev=.02, skip='-y')
    p.box((4.7, .75, .9), C(0, 2.35, -2.35), 'trim', D, bev=.16, skip='-y -z'); p.box((1.0, .3, .7), C(-1.15, 2.75, -2.3), 'trim', D, bev=.10, skip='-y')
    c = C(-1.15, 2.62, -1.45) @ A(-1.05, 0, 0); a = np.linspace(0, math.tau, 13); p.tube([(c @ (.44 * math.cos(t), .0, .44 * math.sin(t), 1))[:3] for t in a], .035, 'trim', TRIMK, seg=5, ends=False); p.box((.8, .06, .16), c, 'trim', TRIMK, bev=.02)
    for x in (-1.15, 1.15):
        p.box((1.55, .5, 1.5), C(x, 1.55, -.35), 'cloth', SEAT, bev=.16, skip='-y'); p.box((1.5, 1.7, .42), C(x, 2.35, .52) @ A(.18, 0, 0), 'cloth', SEAT, bev=.16, skip='-y'); p.box((.85, .45, .28), C(x, 3.36, .72) @ A(.1, 0, 0), 'cloth', SEAT, bev=.12)
    p.box((4.2, .55, 1.5), C(0, 1.55, 2.75), 'cloth', SEAT, bev=.16, skip='-y -z'); p.box((4.2, 1.35, .42), C(0, 2.3, 3.6) @ A(.30, 0, 0), 'cloth', SEAT, bev=.16, skip='-y'); p.box((4.4, .06, 1.35), C(0, 2.92, 4.27), 'trim', D, bev=.02, skip='-y')
    if police:
        for x in (-2.0, 0, 2.0): p.box((.09, 1.55, .09), C(x, 3.05, 1.05), 'trim', TRIMK, bev=.02, skip='-y +y')
        for y in (2.35, 3.02, 3.82): p.box((4.1 - (y - 2.3) * .2, .08, .09), C(0, y, 1.05), 'trim', TRIMK, bev=.02)
        p.box((4.1, 1.2, .05), C(0, 1.75, 1.05), 'trim', TRIMK, bev=.01); p.box((.7, .5, .8), C(0, 2.0, -1.5), 'trim', TRIMK, bev=.05)
    for m in (1, -1):                                                       # the doors from within
        zs = (-2.7, .8, 2.85, 2.86, 4.3); t = [W(np.array([wz(z, t=GLASS_AT)]))[0] * (m, 1, 1) - (m * .015, .02, 0) for z in zs]; b = [(m * 2.45, 1.0 if z < 2.855 else 2.36, z) for z in zs]; p.stitch(t, b, 'dark', (.03, .03, .033), flip=m > 0)
    for q in ([(2.46, 1.0, 4.46), (-2.46, 1.0, 4.46), (-2.4, 2.93, 4.46), (2.4, 2.93, 4.46)], [(-2.42, 2.70, -2.4), (2.42, 2.70, -2.4), (2.42, 2.70, -3.34), (-2.42, 2.70, -3.34)]): p.add(q, [[0, 1, 2, 3]], 'dark', (.02, .02, .022))
    # the headliner
    xs = np.linspace(-1.9, 1.9, 5); f = R(np.array([(x, r) for r in (.1, RL / 2, RL - .1) for x in xs])) - (0, .09, 0); p.add(f, [[5 * j + i, 5 * j + i + 1, 5 * j + i + 6, 5 * j + i + 5] for j in range(2) for i in range(4)], 'dark', (.045, .045, .045))

def pushbar(p, k=(0, 0, 0)):
    z = -7.62; I = rgb(27, 28, 31)
    for m in (1, -1):
        L_ = [(-7.18, 1.0), (-7.62, .92), (-7.72, 1.10), (-7.74, 2.20), (-7.66, 2.46), (-7.56, 2.46), (-7.52, 2.2), (-7.50, 1.42), (-7.18, 1.34)]; at = C(m * 1.0, 0, 0) @ A(0, math.pi / 2, 0); p.slab([(-a, b) for a, b in L_], -.07, .07, at, 'iron', I, bev=.018, back=True, grain='y', k=k); p.box((.17, .95, .07), C(m * 1.0, 1.66, -7.76), 'trim', RUB, bev=.025, skip='+z')
    for y, r in ((2.30, .075), (1.30, .075)): p.tube([(-1.0, y, -7.60), (1.0, y, -7.60)], r, 'iron', I, seg=8, k=k, ends=False)
    for m in (1, -1): p.tube([(m * 1.0, 2.30, -7.60), (m * 1.75, 2.28, -7.56), (m * 2.02, 2.10, -7.48), (m * 2.08, 1.70, -7.42), (m * 2.02, 1.40, -7.42), (m * 1.75, 1.30, -7.50), (m * 1.0, 1.30, -7.60)], .06, 'iron', I, seg=7, k=k, ends=False)
