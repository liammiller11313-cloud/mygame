"""The airframe's skin as one smooth shape: a section for every z. Hull (z < SEAM) and boom (z > SEAM) are cut from the same."""
import math, numpy as np
from geo import *
SEAM = 5.30; W = 3.6
WIND_N = V(0, .8585433, -.5127411)
def _line():
    """The middle line seen from the side, front half: (z, y), roof first, round the nose, along the belly."""
    a, b = V(-7.6, 9.6), V(-12.3, 6.6); n = V(-.5380, .8429); mid = [a + (b - a) * t + n * .20 * 4 * t * (1 - t) for t in np.linspace(0, 1, 9)[1:-1]]
    P = [V(-3, 9.6), a] + mid + [b, V(-11.12, 3.62), V(-7.5, 2.5), V(-3, 2.5)]; r = [0, .55] + [0] * 7 + [.42, .95, 1.6, 0]
    return P, r
def _round_open(P, r, n=7):
    out = []
    for i, p in enumerate(P):
        if r[i] < 1e-6: out.append(p); continue
        a, b = unit(P[i - 1] - p), unit(P[i + 1] - p); w = math.acos(np.dot(a, b)); d = r[i] / math.tan(w / 2); c = p + unit(a + b) * r[i] / math.sin(w / 2); s0, s1 = p + a * d - c, p + b * d - c
        t0 = math.atan2(s0[1], s0[0]); dt = (math.atan2(s1[1], s1[0]) - t0 + math.pi) % (2 * math.pi) - math.pi; out += [c + r[i] * V(math.cos(t0 + dt * k / n), math.sin(t0 + dt * k / n)) for k in range(n + 1)]
    return np.array(out)
P_, r_ = _line(); LINE = _round_open(P_, r_); TIP = int(LINE[:, 0].argmin()); ZTIP = LINE[TIP, 0]
_top, _bot = LINE[:TIP + 1][::-1], LINE[TIP:]
def smax(a, b, k): h = np.clip(.5 + .5 * (a - b) / k, 0, 1); return b + (a - b) * h + k * h * (1 - h)
S_ = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def soft(z, at, slope, half):
    """0 before `at`, slope * (z - at) after it, round between."""
    t = z - at; return 0. if t < -half else slope * t if t > half else slope * (t + half) ** 2 / (4 * half)
boom_y = lambda z: 8.2 + .018 * (z - 8.0)
def boom_r(z): return float(np.interp(z, [12.9, 14.6, 16.6, 18.6, 20.6, 22.8, 25], [1.4, 1.312, 1.298, 1.208, 1.13, 1.045, .96]))
def top(z):
    if z < -3: return float(np.interp(z, _top[:, 0], _top[:, 1]))
    return 9.6 if z < 8 else 9.6 + (boom_y(z) + boom_r(z) - 9.6) * float(S_(z, 8, 12.6))
def bot(z):
    if z < -3: return float(np.interp(z, _bot[:, 0], _bot[:, 1]))
    if z < 3: return 2.5
    up = 2.5 + soft(z, 5.0, .58553, .9); return -float(smax(-up, -(boom_y(z) - boom_r(z)), .5))
def wide(z):
    if z > 0: return float(smax(W - soft(z, 5.0, .342105, .25), boom_r(z), .5)) if z > 9 else W - soft(z, 5.0, .342105, .25)
    w = W - soft(-z, 7.45, .2, .5); R = 1.25; d = (ZTIP + R) - z
    return w - R + math.sqrt(max(R * R - d * d, 0)) if d > 0 else w
def radii(z):
    if z > 0: t = float(S_(z, 5.0, 12.2)); r = boom_r(z); return .8 + (r - .8) * t, .55 + (r - .55) * t
    t = float(S_(-z, 7.0, 9.5)); return .8 + .0 * t, .55 + .35 * t
NB, NR, NS, NT = 3, 6, 5, 3
def section(z, din=0., floor=None, y0=None, y1=None):
    """The ring at z, counter-clockwise seen from the tail (looking forward): from the middle of the belly over the right side. din: that much further in."""
    w, yt, yb = wide(z) - din, top(z) if y1 is None else y1, bot(z) if y0 is None else y0
    if floor is not None: yb = max(yb, floor)
    h = max(yt - yb, .02); rt, rb = radii(z); k = min(1, (h - .01) / (rt + rb)); rt, rb = min(rt * k, w * .999), min(rb * k, w * .999); 
    if floor is not None: rb = min(rb, max(.06, rb - .1) if z < -7.8 else .06)
    q = [(w - rb) * i / NB for i in range(NB)]; P = [(x, yb) for x in q]
    P += [(w - rb + rb * math.sin(a), yb + rb - rb * math.cos(a)) for a in np.linspace(0, math.pi / 2, NR + 1)]; a0, a1 = yb + rb, yt - rt
    P += [(w, a0 + (a1 - a0) * i / NS) for i in range(1, NS)]
    P += [(w - rt + rt * math.cos(a), yt - rt + rt * math.sin(a)) for a in np.linspace(0, math.pi / 2, NR + 1)]; P += [((w - rt) * (1 - i / NT), yt) for i in range(1, NT + 1)]
    crown = .10 * float(S_(-z, 7.6, 9.0)) * min(1, h / 2); P = [(x, y - crown * (x / max(w, 1e-6)) ** 2 * (y - yb) / h) for x, y in P]
    full = P + [(-x, y) for x, y in P[-2:0:-1]]; return [V(x, y, z) for x, y in full]
ZS_NOSE = [ZTIP + d for d in (.004, .03, .09, .19, .32, .50, .72, .95, 1.2, 1.5, 1.9, 2.4, 2.9, 3.4, 3.9, 4.35)] + [-7.62, -7.4, -7.1, -6.8, -6.4, -3.62]
