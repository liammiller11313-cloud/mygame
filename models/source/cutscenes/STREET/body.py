"""The shape of the car: a plain sedan of the nineties. Its own frame: y up, nose to -Z, wheels on the ground at 0."""
import numpy as np
from sheet import *

L = 7.1; WHEEL = 4.15; ARCH = 1.2; HUB = 1.03
# the outline from above, from the middle of the nose round the corner to the middle of the tail
def _outline():
    P = []
    for sgn, n in ((-1, 5.2), (1, 6.2)):
        t = np.linspace(0, np.pi / 2, 900); x = 2.8 * np.abs(np.sin(t)) ** (2 / n); z = sgn * L * np.abs(np.cos(t)) ** (2 / n); q = np.c_[x, z]; P.append(q if sgn < 0 else q[::-1][1:])
    P = np.concatenate(P); s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]; keep = np.r_[True, np.diff(s) > 1e-9]; P, s = P[keep], s[keep]
    a = np.linspace(0, s[-1], 1500); return a, np.c_[np.interp(a, s, P[:, 0]), np.interp(a, s, P[:, 1])]
_A, _O = _outline(); END = _A[-1]
_T = np.gradient(_O, axis=0)
for _ in range(14): _T[1:-1] = (_T[2:] + _T[:-2] + 2 * _T[1:-1]) / 4
_T /= np.linalg.norm(_T, axis=1)[:, None]; _N = np.c_[-_T[:, 1], _T[:, 0]] * -1     # outward
_N = np.where((_N * _O).sum(1)[:, None] < 0, -_N, _N); _N[0] = (0, -1); _N[-1] = (0, 1)
ox = lambda a: np.interp(a, _A, _O[:, 0]); oz = lambda a: np.interp(a, _A, _O[:, 1]); nx = lambda a: np.interp(a, _A, _N[:, 0]); nz = lambda a: np.interp(a, _A, _N[:, 1])
_side = (_O[:, 0] > 2.0)
def az(z, inset=0.):
    """Where along the outline the side has this z."""
    return np.interp(z, _O[_side, 1], _A[_side])
def ax(x, end=-1):
    """...and where the nose (or tail) has this x."""
    h = _A < END / 2 if end < 0 else _A > END / 2; i = h & (_O[:, 0] < 2.79); o = _O[i, 0]; a = _A[i]
    return np.interp(x, o, a) if end < 0 else np.interp(x, o[::-1], a[::-1])

_yb = np.polyfit([-7.2, -6, -4.5, -3, 0, 3, 5, 6.5, 7.2], [2.36, 2.48, 2.60, 2.70, 2.78, 2.86, 2.90, 2.88, 2.84], 5)
belt = lambda z: np.polyval(_yb, z)

def curve(knots):
    """A smooth line through (t, value) rows."""
    K = np.array(knots, float); t = K[:, 0]; V = K[:, 1:]; m = np.gradient(V, t, axis=0)
    # no overshooting
    d = np.diff(V, axis=0) / np.diff(t)[:, None]
    for i in range(1, len(t) - 1): m[i] = np.where(d[i - 1] * d[i] <= 0, 0, np.clip(m[i], -3 * np.minimum(abs(d[i - 1]), abs(d[i])), 3 * np.minimum(abs(d[i - 1]), abs(d[i]))))
    def f(x):
        x = np.clip(x, t[0], t[-1]); i = np.clip(np.searchsorted(t, x, side='right') - 1, 0, len(t) - 2); h = t[i + 1] - t[i]; u = ((x - t[i]) / h)[:, None]; h = h[:, None]
        return (2 * u ** 3 - 3 * u ** 2 + 1) * V[i] + (u ** 3 - 2 * u ** 2 + u) * h * m[i] + (-2 * u ** 3 + 3 * u ** 2) * V[i + 1] + (u ** 3 - u ** 2) * h * m[i + 1]
    return f

# the section: how far along it (studs), a share of the way up to the belt, what is over the belt, how far in
KN = [(0, .60, 0, .24), (.32, .88, 0, .07), (.90, 1.45, 0, -.02), (1.55, 0, -.66, .0), (2.12, 0, -.09, .05), (2.28, 0, .05, .15), (2.52, 0, .125, .36), (2.76, 0, .15, .58)]
def _sec():
    yb = 2.78; return curve([(t, a if a else yb + b, d) for t, a, b, d in KN])
_S = _sec(); TOP = 2.76; GLASS_AT = 2.44; ROWS = [.32, .90, 1.55, 2.12, 2.28, 2.52]
def section(t, z):
    """height and inset at t; the part over y = 1.45 stretches with the belt."""
    q = _S(t); y, d = q[:, 0], q[:, 1]; k = np.clip((y - 1.45) / (2.78 - 1.45), 0, None); return np.where(y > 1.45, 1.45 + k * (belt(z) - 1.45) if False else y + np.minimum(k, 1) * (belt(z) - 2.78), y), d
def W(p):
    p = np.asarray(p, float); a = np.clip(p[:, 0], 0, END); d = _S(p[:, 1])[:, 1]; x, z = ox(a) - d * nx(a), oz(a) - d * nz(a); x = x + (p[:, 0] - a) * 1.0; y, _ = section(p[:, 1], z); return np.c_[x, y, z]
def ty(y, z):
    """t of a height."""
    t = np.linspace(0, TOP, 400); h, _ = section(t, np.full(400, float(z))); return float(np.interp(y, h, t))
def wz(z, y=None, t=None):
    """A point of the side: by its place along the car, and its height or t."""
    t = ty(y, z) if t is None else t; d = _S(np.array([t]))[0, 1]; a = az(z)
    for _ in range(3): a = a + (z - (oz(a) - d * nz(a)))
    return (float(a), float(t))
def wx(x, y=None, t=None, end=-1):
    a = ax(x, end); t = ty(y, oz(a)) if t is None else t; return (float(a), float(t))
def on(fn, pts): return fn(np.array(pts, float))
def frame(z, y, out=0.):
    """A place on the side to screw something on: x along the car to the back, y up, z outward."""
    p = np.array([wz(z, y)]); X = W(p)[0]; e = 1e-3; a = W(p + (e, 0))[0] - W(p - (e, 0))[0]; b = W(p + (0, e))[0] - W(p - (0, e))[0]; a /= np.linalg.norm(a); n = np.cross(b, a); n /= np.linalg.norm(n)
    if n[0] < 0: n = -n
    b = np.cross(n, a); m = np.eye(4); m[:3, 0], m[:3, 1], m[:3, 2], m[:3, 3] = a, b, n, X + n * out
    return m

# ── the glass house ──
YTOP = lambda z: 4.0 - .05 * ((z - .9) / 2.1) ** 2
def GS(p):
    """Its side: (z, how far up in studs, 0 to 1.24)."""
    p = np.asarray(p, float); z = p[:, 0]; u = p[:, 1] / 1.24; a = az(z)
    b = W(np.c_[a, np.full(len(p), GLASS_AT)]); x = b[:, 0] - .50 * u + .10 * u * (1 - u); y = b[:, 1] + (YTOP(z) - b[:, 1]) * u; return np.c_[x, y, z]
GH = 1.24
A0, A1, C0, C1 = -2.75, -1.12, 4.42, 2.95      # the pillars, at their foot and top
def _ends(q, z0, z1): z = z0 + (z1 - z0) * q; return GS(np.c_[z, q * GH])
WSH, BLH = 2.0, 1.9
def WS(p):
    """The windscreen: (across -2..2, up 0..2.0)."""
    p = np.asarray(p, float); u = p[:, 0] / 2.; q = p[:, 1] / WSH; E = _ends(q, A0, A1); k = 1 - u * u; return np.c_[u * E[:, 0], E[:, 1] + k * (.03 + .08 * q), E[:, 2] - k * (.55 - .25 * q) - k * .06 * np.sin(np.pi * np.clip(q, 0, 1))]
def BL(p):
    p = np.asarray(p, float); u = p[:, 0] / 2.; q = p[:, 1] / BLH; E = _ends(q, C0, C1); k = 1 - u * u; return np.c_[u * E[:, 0], E[:, 1] + k * (.03 + .08 * q), E[:, 2] + k * (.50 - .22 * q) + k * .05 * np.sin(np.pi * np.clip(q, 0, 1))]
RL = C1 - A1
def R(p):
    """The roof: (across -2..2, back 0..4.07)."""
    p = np.asarray(p, float); u = p[:, 0] / 2.; r = p[:, 1] / RL; z = A1 + RL * r; E = GS(np.c_[z, np.full(len(p), GH)]); k = 1 - u * u; return np.c_[u * E[:, 0], E[:, 1] + k * (.11 + .28 * r * (1 - r)), z - k * .30 * (1 - r) + k * .28 * r]

# ── hood and lid ──
def _deck(x, z, front):
    a = np.clip(np.where(front, np.minimum(az(np.clip(z, -6.9, 6.9)), 99), 0), 0, END); xe = 2.8 - .58 - .012 * (z / 3) ** 2; y = belt(z) + .15; k = np.clip(1 - (x / xe) ** 2, 0, 1)
    return y, k
def H(p):
    p = np.asarray(p, float); x, z = p[:, 0], p[:, 1]; y, k = _deck(x, z, True); e = np.clip((z + 6.55 - .1 * (x / 2) ** 2 * 1.2) / 1.5, 0, 1); e = e * e * (3 - 2 * e); r = 1 / (1 + np.exp((np.abs(x) - 1.25) / .05)); return np.c_[x, y + e * (.13 * k + .035 * r * np.clip((z + 6.6) / 3, 0, 1)), z]
def T(p):
    p = np.asarray(p, float); x, z = p[:, 0], p[:, 1]; y, k = _deck(x, z, False); e = np.clip((6.5 - z) / 1.2, 0, 1); e = e * e * (3 - 2 * e); return np.c_[x, y + e * .10 * k, z]
HOODEND = lambda x: -3.12 - .42 * (1 - (x / 2.25) ** 2)      # the gap to the cowl
LIDEND = lambda x: 4.72 + .42 * (1 - (x / 2.25) ** 2)
