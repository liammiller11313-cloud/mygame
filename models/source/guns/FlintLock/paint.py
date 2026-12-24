"""paint.py: what every part of the flintlock is made of: figured walnut, bright steel cut with a graver, silver wire let into the wood. Somebody's treasure: old, and looked after every evening."""
import math, numpy as np, surface as su, marks as mk
import gun as g_
from surface import S, V, nz, mix, f32
L = su.look; LEFT, RIGHT, BACK, FRONT = (-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 1, 0)
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return kind(f, getattr(f0, 'kind', 'bright'), getattr(f0, 'colour', None))
def blob(p, c, r): return np.exp(-(((p - np.asarray(c, f32)) / np.asarray(r, f32)) ** 2).sum(1))

# ── the line of the stock: how far along it, how far above it ────────────────
_M = np.array([(np.array(g_.Q(*w[0])) + np.array(g_.Q(*w[1]))) / 2 for w in g_.WOOD if w[0][0] not in (737,)]); _M[:9, 1] = np.linspace(_M[7, 1] - .0, _M[8, 1], 9); LINE = g_.sh.spline(_M[[0, 7, *range(9, len(_M))]], 160); LINE = np.r_[LINE, LINE[-1:] + (LINE[-1:] - LINE[-2:-1]) * 14]
_D = np.diff(LINE, axis=0); _L = np.linalg.norm(_D, axis=1); _D = _D / _L[:, None]; _S = np.r_[0, np.cumsum(_L)]
def along(p):
    """A place -> (along the stock from the front, across, above its middle line): the wood grew round the bend."""
    q = np.asarray(p)[:, 1:].astype(float); best = np.full(len(q), 9.); s = np.zeros(len(q)); h = np.zeros(len(q))
    for i in range(len(_L)):
        d = q - LINE[i]; t = np.clip(d @ _D[i], 0, _L[i]); e = d - t[:, None] * _D[i]; r = np.hypot(*e.T); w = r < best; best[w] = r[w]; s[w] = _S[i] + t[w]; h[w] = (r * np.sign(_D[i][1] * d[:, 0] - _D[i][0] * d[:, 1]))[w]
    return s.astype(f32), np.asarray(p)[:, 0].astype(f32), h.astype(f32)
def where(px, py): s, _, h = along(np.array([[0, *g_.Q(px, py)]])); return float(s[0]), float(h[0])
BEND, END = where(840, 210)[0], where(1140, 420)[0]

# ── wood ─────────────────────────────────────────────────────────────────────
TONES = [(0.0, (.030, .0140, .0068)), (.26, (.112, .060, .030)), (.52, (.240, .143, .079)), (.78, (.360, .232, .138)), (1.05, (.450, .305, .190))]
def wood(g, k):
    p, n = g.P[k], g.N[k]; m, a, x, h = su._wood(g, k, 37, along, TONES, 1.15, .75, 16, [], 1.35, (.330, .200, .110), 1.25, .8, .45)
    grip = S(a, BEND - .10, BEND + .25); wave = a * 23 + 1.5 * nz(V(a * 2.2, x * 2.5, h * 3.0), 1, 3, 51) + h * 5.5 * np.sin(a * 3 + 1); fl = nz(V(wave, x * 1.2, h * 1.6), 1, 2, 52) + .45 * nz(V(wave * 2.3, x * 2.0, h * 2.6), 1, 2, 53)          # the flames that lie across the grain, strongest round the bend
    m.c *= (1 + (.16 + .34 * grip) * fl)[:, None]; m.r -= (.05 * fl * (.4 + grip)).astype(f32); m.h += (.00022 * fl).astype(f32); line = np.abs(nz(V(a * 1.1 + 3, x * 3.5, h * 13 + .9 * np.sin(a * 6.5)), 1, 2, 54)); m.c *= (1 - .52 * (1 - S(line, .015, .075)) * (1 - .55 * grip))[:, None]          # dark wavy veins down the fore-end
    c = CARVE.at(p[:, 1], p[:, 2]) * S(np.abs(n[:, 0]), .55, .80); m.h += (.0045 * c).astype(f32); m.c = mix(m.c, m.c * 1.28, .7 * c); d = GROOVE.at(p[:, 1], p[:, 2]) * S(np.abs(n[:, 0]), .55, .80); m.c = mix(m.c, m.c * .30, .85 * d); m.h -= (.0025 * d).astype(f32)
    q = WIRE.at(a, h) * S(np.abs(n[:, 0]), .22, .42); near = su.soft(g, q, 2.6, k); m.c *= (1 - .42 * S(near, .03, .30) * (1 - S(q, .3, .6)))[:, None]; w = S(q, .24, .52); m.c = mix(m.c, np.array((.600, .590, .560), f32) * (1 + .10 * nz(p, 40, 3, 55))[:, None], w); m.m = np.maximum(m.m, w); m.r = mix(m.r, .24, w); m.h += (.0009 * w).astype(f32); return m
wood = kind(wood, 'walnut', (.17, .092, .048))
OUT = np.array(g_.sh.rounded(g_.QS(*g_.PLATE), g_.PR, 3)); lo, hi = OUT.min(0) - .06, OUT.max(0) + .06
CARVE = mk.Canvas(lo[0], hi[0], lo[1], hi[1], 1100); mk.bordered(CARVE, OUT, -.0225, .0085)                        # a carved bead round the plates
GROOVE = mk.Canvas(lo[0], hi[0], lo[1], hi[1], 1100); mk.bordered(GROOVE, OUT, -.0110, .0045); mk.bordered(GROOVE, OUT, -.0345, .0040)
# silver wire, drawn in the stock's own (along, above): scrolls down the grip on one stem, a line with a curl down the fore-end
WIRE = mk.Canvas(-.05, float(_S[-1]), -.22, .22, 1000)
def _wire():
    a, b = where(925, 222)[0], where(1140, 400)[0]; n = 5; c = [a + .030 + (b - a - .05) * i / (n - 1) for i in range(n)]; R = [.036, .047, .054, .052, .040]; w = .0068
    mk.running(WIRE, [((c[i], (.036 if i % 2 else -.036) * (.8 + .06 * i)), R[i], -1 if i % 2 else 1) for i in range(n)], w=w, n=3, turns=1.12, size=.95, head=[(a - .030, .0)], tail=[(b + .016, .012)])
    for i in range(n - 1): s = -1 if i % 2 else 1; [WIRE.dot((c[i] + dx, s * dy), .0085, flat=True) for dx, dy in ((-.030, .078), (.0, .092), (.030, .078))]
    s0, h0 = where(196, 262); s1, h1 = where(560, 218); h = lambda s: h0 + (h1 - h0) * (s - s0) / (s1 - s0)
    for dy in (.0,): WIRE.stroke([(s, h(s) + dy) for s in np.linspace(s0, s1 - .03, 40)], w * .85)
    mk.scroll(WIRE, (s1 - .030, h1 - .026), .026, math.pi / 2, -1, turns=1.05, w=w * .85, n=2, size=1.0); mk.scroll(WIRE, (s0 + .004, h0 - .022), .022, math.pi / 2, 1, turns=1.05, w=w * .85, n=2, size=1.0)
    for t in np.linspace(.10, .88, 9): s = s0 + (s1 - s0) * t; mk.leaf(WIRE, (s, h(s)), -math.pi / 2 - .75, .040, .4, w=.0044, vein=False)
_wire()

# ── steel, polished every evening ────────────────────────────────────────────
def steel(seed, light=1.0, wear=.7, dirt=1.0, way=(0, 1, 0), stain=.30, scratches=22, clouds=1.0, run=None):
    """Bright steel gone a little gray: brushed one way, thin gray clouds of age, darker where a cloth never gets to. run: p -> how far across the brush marks a place lies, for parts that bend or whose ends one looks at (straight lines seen from their end are only specks)."""
    f0 = L('bright', seed=seed, light=light, wear=wear, dirt=dirt, along=way, stain=stain, scratches=scratches)
    def f0_run(g, k):
        p = g.P[k]; a = run(p).astype(f32); q = nz(p, 6, 2, seed + 41); line = .6 * nz(V(a * 120, q * .8, 0), 1, 2, seed) + .6 * nz(V(a * 45, q * .8, 7), 1, 2, seed + 42); cl = nz(p, 7, 4, seed + 1); m = su.Mat(len(p), np.asarray((.455, .440, .415)) * light, 1.0, .30); m.c *= (1 + .10 * cl + .13 * line)[:, None]; m.r += (.05 * cl + .06 * line).astype(f32); m.h += (.00010 * line).astype(f32)
        m.c = mix(m.c, (.235, .195, .155), stain * .55 * S(nz(p, 13, 4, seed + 2), .15, 1.0)); su.line_wear(m, g, k, seed + 7, scratches // 2, (.62, .60, .57), .35); su.worn_edges(m, g, k, p, 'bright', wear); su.grime(m, g, k, p, dirt); return m
    if run: f0 = f0_run
    def f(g, k):
        m = f0(g, k); p = g.P[k]; c = S(nz(p, 12, 4, seed + 31, gain=.6), .05, .95); m.c = mix(m.c, m.c * [.62, .63, .66], .50 * clouds * c); m.r = (m.r + .10 * clouds * c).astype(f32); d = np.clip(1.02 - g.ao2[k], 0, 1); m.c *= (1 - .55 * d)[:, None]; m.r = mix(m.r, .5, .7 * d); e = S(g.edge[k], .25, .75); m.c = mix(m.c, (.62, .61, .59), .75 * e); m.r = mix(m.r, .20, e); return m
    return kind(f, 'bright')
def cut_yz(cv, deep=.0020, s=0):
    """Lines cut into a flat part of the lock: the canvas lies in (along the gun, up)."""
    def f(m, g, k): p, n = g.P[k], g.N[k]; q = cv.at(p[:, 1], p[:, 2]) * S(np.abs(n[:, 0]), .80, .95); su.engrave(m, g, k, q, deep, .25)
    return f
PL = mk.Canvas(lo[0], hi[0], lo[1], hi[1], 1500); mk.bordered(PL, OUT, .0085, .0036)
SP = mk.Canvas(lo[0], hi[0], lo[1], hi[1], 1500); mk.bordered(SP, OUT, .0085, .0036)
q = g_.Q
def row(cv, a, b, n, R, seed=0):
    a, b = np.array(q(*a)), np.array(q(*b)); C = [a + (b - a) * i / (n - 1) for i in range(n)]; mk.running(cv, [((c[0], c[1] + (.004 if i % 2 else -.004)), R, -1 if i % 2 else 1) for i, c in enumerate(C)], w=.0036, n=3, turns=1.05)
row(SP, (668, 238), (742, 232), 4, .0165); row(SP, (814, 231), (832, 232), 2, .0125); [mk.comma(SP, q(777, 206) + .030 * mk.e_(a), a, .014, .7, .0034) for a in np.arange(6) * math.pi / 3 + .3]
row(PL, (820, 231), (842, 232), 2, .0125); [mk.leaf(PL, q(*c), a, .034, .5, .0032) for c, a in (((742, 238), .15), ((742, 228), .35), ((720, 246), .10))]
def cockcut(m, g, k):
    """A line that follows the cock's round foot, short leaves in it."""
    p, n = g.P[k], g.N[k]; c = g_.Q(*g_.COCK); r = np.hypot(p[:, 1] - c[0], p[:, 2] - c[1]); a = np.arctan2(p[:, 2] - c[1], p[:, 1] - c[0]); t = S(n[:, 0], .75, .92); d = np.abs(su.frac(a / (2 * np.pi) * 14) - .5) / 14 * 2 * np.pi * r; w = np.clip(1 - np.abs(r - .0415) / .0030, 0, 1) + np.clip(1 - d / .0030, 0, 1) * (r > .0275) * (r < .0375); su.engrave(m, g, k, np.clip(w, 0, 1) * t, .0018, .2)
_u, _l = np.array(g_.Q(1231, 414.5)), np.array(g_.Q(1113, 504.5)); _n = (_u - _l) / np.linalg.norm(_u - _l); _n = np.array([_n[1], -_n[0]])
def buttrun(p): return p[:, 1] * _n[0] + p[:, 2] * _n[1]
def rodface(m, g, k):
    """The ramrod's cup, turned on a lathe: rings, a dark line inside its rim."""
    p, n = g.P[k], g.N[k]; a = np.array(g_.rodaxis()); c = np.array([0, *g_.Q(51, g_.ROD(51))]); t = p - c; e = S(np.abs(n @ a.astype(f32)), .75, .92); r = np.linalg.norm(t - np.outer(t @ a, a), axis=1); e = e * (r > .024); line = nz(V(r * 130, np.zeros(len(r)), np.zeros(len(r))), 1, 2, 131); m.c = mix(m.c, np.array((.43, .42, .40), f32) * (1 + .12 * line)[:, None], e); m.r = mix(m.r, .32, e); su.engrave(m, g, k, np.clip(1 - np.abs(r - .0385) / .0026, 0, 1) * e, .0014, .25)
def nosecut(m, g, k):
    """The nose cap: a line inside its rim and a small star of eight leaves in the middle of its front."""
    p, n = g.P[k], g.N[k]; (u, l), w = g_.WOOD[0][:2], g_.WOOD[0][2]; zu, zl = g_.Q(138, u[1])[1], g_.Q(138, l[1])[1]; c, hh = (zu + zl) / 2, (zu - zl) / 2; x, z = p[:, 0], p[:, 2] - c; e = S(n[:, 1], .55, .85); d = np.minimum(w - np.abs(x), hh - np.abs(z)); r = np.hypot(x, z); t = np.arctan2(z, x); q = np.clip(1 - np.abs(d - .0150) / .0028, 0, 1) * (np.hypot(np.maximum(np.abs(x) - w + .03, 0), np.maximum(np.abs(z) - hh + .03, 0)) < .022)
    f = np.abs(su.frac(t / (2 * np.pi) * 8) - .5) / 8 * 2 * np.pi * r; half = .0058 * np.clip(np.sin(np.clip((r - .006) / .021, 0, 1) * np.pi), 0, 1); q = np.maximum(q, (np.clip(1 - np.abs(f - half) / .0024, 0, 1)) * (r > .006) * (r < .027)); su.engrave(m, g, k, np.clip(q, 0, 1) * e, .0018, .22)
def buttcut(m, g, k):
    """The butt cap: a sun of cuts round the boss, a line along its rim."""
    p = g.P[k]; u, l = g_.WOOD[-1][:2]; a_, b_ = np.array(g_.Q(1231, 414.5)), np.array(g_.Q(1113, 504.5)); c = (a_ + b_) / 2; up = (a_ - b_) / np.linalg.norm(a_ - b_); n = np.array([up[1], -up[0]]); n = n if n[1] < 0 else -n; v = p[:, 1:] - c; h, d = v @ up, v @ n; x = p[:, 0]; r = np.hypot(x / g_.WOOD[-1][2], h / (np.linalg.norm(a_ - b_) / 2)); t = np.arctan2(h, x); face = S(np.abs(g.N[k][:, 1] * n[0] + g.N[k][:, 2] * n[1]), .45, .75)
    w = np.abs(su.frac(t / (2 * np.pi) * 24) - .5) / 24 * 2 * np.pi * r * .115; q_ = np.clip(1 - w / (.0030 + .0035 * np.clip((r - .30) / .5, 0, 1)), 0, 1) * (r > .36) * (r < .74) + np.clip(1 - np.abs(r - .80) / .030, 0, 1); su.engrave(m, g, k, np.clip(q_, 0, 1) * face, .0024, .22)
def barrelcut(m, g, k):
    """Leaves round the breech, a row of small arches behind every ring, soot over the touch hole."""
    p, n = g.P[k], g.N[k]; y = p[:, 1] - g_.BREECH; Lb = g_.MUZ - g_.BREECH; a = np.arctan2(p[:, 0], p[:, 2] - g_.AXIS) * g_.RB; out = S(np.hypot(p[:, 0], p[:, 2] - g_.AXIS), g_.RM - .008, g_.RM - .003); w = np.zeros(len(p))
    for k0, sgn, N in ((.40, 1, 12), (.345, -1, 12), (.108, 1, 12), (.925, -1, 12)):
        per = 2 * np.pi * g_.RB / N; u = (su.frac(a / per) - .5) * per; v = (y - k0 * Lb) * sgn - .016; r = np.hypot(u, v * .62); w = np.maximum(w, np.clip(1 - np.abs(r - .0145) / .0032, 0, 1) * (v > 0)); w = np.maximum(w, np.clip(1 - np.hypot(u, (v - .011) * .7) / .0045, 0, 1) * .9)
    w = np.maximum(w, TOP.at(p[:, 1], p[:, 0]) * S(n[:, 2], .35, .6)); su.engrave(m, g, k, np.clip(w, 0, 1) * out, .0020, .22); c = np.array([g_.RB * .92, (g_.Q(730, 0)[0] + g_.Q(686, 0)[0]) / 2, g_.AXIS + .035]); su.soot(m, p, .62 * blob(p, c, (.05, .055, .045)) * (.7 + .5 * nz(p, 18, 4, 71)))
    su.soot(m, p, .50 * S(p[:, 1], g_.MUZ - .035, g_.MUZ) * (.6 + .5 * nz(p, 20, 4, 72)))
TOP = mk.Canvas(g_.BREECH, g_.BREECH + .62, -.07, .07, 1500); y_ = g_.BREECH + .195; mk.running(TOP, [((y_ + .058 * i, .010 if i % 2 else -.010), .0280, -1 if i % 2 else 1) for i in range(4)], w=.0042, n=4, turns=1.15, head=[(y_ - .045, 0)], tail=[(y_ + .232, .0)])
def pansoot(m, g, k): p = g.P[k]; c = np.array([.11, (g_.Q(730, 0)[0] + g_.Q(686, 0)[0]) / 2, g_.AXIS]); su.soot(m, p, .55 * blob(p, c, (.05, .045, .035)) * (.7 + .5 * nz(p, 18, 4, 73)))
def strike(m, g, k):
    """The face the flint has scraped: long bright scores down, sparks' black at its foot."""
    p, n = g.P[k], g.N[k]; b = S(-n[:, 1], .3, .7); z = p[:, 2]; s = nz(V(p[:, 0] * 260, z * 5, 0), 1, 2, 81); s = s * S(nz(p, 9, 3, 83) + .35, -.2, .7); m.c = mix(m.c, (.62, .61, .59), .45 * b * S(s, .1, .7)); m.c *= (1 - .20 * b * S(-s, .25, .8))[:, None]; m.h -= (.0006 * b * S(-s, .2, .8)).astype(f32); su.soot(m, p, .55 * b * (1 - S(z, g_.AXIS + .02, g_.AXIS + .13)) * (.7 + .5 * nz(p, 16, 4, 82)))
def flint(g, k):
    """A knapped stone: smoky gray-brown, chipped in shells, thin and paler at its edge."""
    p = g.P[k]; f1, f2, id_ = su.cells(p * np.asarray([1, .8, 2.2], f32), 58, 91); m = su.Mat(len(p), (.075, .064, .054), 0.0, .30); m.c *= (.75 + .75 * id_ + .25 * nz(p, 30, 3, 92))[:, None]; e = S(p[:, 1], g_.Q(715, 0)[0], g_.Q(703, 0)[0]); m.c = mix(m.c, (.235, .205, .165), .55 * e); m.h += (.0040 * f1).astype(f32); m.c = mix(m.c, m.c * 1.9, .6 * S(g.edge[k], .3, .8)); return m
flint = kind(flint, 'dark', (.10, .09, .08))
def leather(g, k): m = su.polymer(g, k, seed=95, colour=(.125, .044, .021), grain_=1.6, scratches=10, dirt=1.2); m.r = np.maximum(m.r, .55); return m
leather = kind(leather, 'polymer', (.115, .038, .018))
def black(seed): return L('blued', seed=seed, deep=1.25, wear=1.35, dirt=.6, scratches=10, rusty=0)
def ringed(m, g, k): d = np.clip(1.0 - g.ao[k], 0, 1); m.c *= (1 - .35 * d)[:, None]

LOOKS = dict(wood=wood, nosecap=over(steel(101, light=1.05, clouds=.5, run=lambda p: p[:, 2] + .3 * p[:, 1]), nosecut), buttcap=over(steel(102, light=1.06, clouds=.35, dirt=.6, stain=.12, run=buttrun), buttcut), boss=steel(103, run=buttrun), lockplate=over(steel(104), cut_yz(PL), pansoot), sideplate=over(steel(105, light=1.18, clouds=.45, stain=.10, dirt=.7, run=lambda p: p[:, 2]), cut_yz(SP)), spring=kind(L('blued', seed=106, deep=.55, wear=.9, rusty=0), 'blued'), guard=steel(107, clouds=.6, run=lambda p: p[:, 0]), strap=steel(108, clouds=.6, run=lambda p: p[:, 0]), thimble=steel(109),
             pan=over(steel(110), pansoot), panin=over(L('brass', seed=111, polish=.95, dirt=.8), pansoot), barrel=over(steel(112, light=1.0), barrelcut), crown=over(steel(113, light=.95, clouds=.5, run=lambda p: np.hypot(p[:, 0], p[:, 2] - g_.AXIS)), barrelcut), bore=L('bore'), tang=steel(114), sight=steel(115, dirt=1.2), blade=L('stainless', seed=116, light=1.15, wear=.6), touch=L('brass', seed=117, polish=1.0, dirt=.4),
             rod=over(steel(118), rodface), rodcup=L('dark', light=3), cock=over(steel(119, way=(0, 0, 1)), cockcut), jaw=steel(120), jawscrew=steel(121, way=(1, 0, 0)), leather=leather, flint=flint, frizzen=steel(122), steel=over(steel(123, way=(0, 0, 1)), strike), trigger=steel(124, way=(0, 0, 1)), screw=black(125), slot=L('dark'))
HANDS = [((0, 0, 0), .17), ((0, .85, -.05), .15)]
ALONE = ('Hammer', 'Frizzen', 'Trigger', 'Ramrod')
CAMS = {'close': ((1.95, 1.25, .75), (.06, .53, .24), 80), 'hero': ((3.05, 4.55, 1.55), (0, .74, .07), 70), 'right': ((6.6, .70, .05), (0, .70, .03), 72), 'left': ((-6.6, .70, .05), (0, .70, .03), 72), 'back34': ((-1.7, -2.2, 1.3), (0, .3, .05), 58), 'lock': ((1.95, 1.25, .75), (.06, .53, .24), 80), 'locktop': ((1.0, -.5, 1.2), (.06, .50, .16), 80), 'butt': ((1.3, -1.5, -.1), (0, -.12, -.10), 75), 'under': ((1.4, 1.2, -1.2), (0, .35, .0), 62), 'nose': ((.9, 3.0, .35), (0, 1.55, .05), 80), 'mside': ((3.2, .55, .2), (0, .55, .17), 80), 'gripl': ((-2.2, -.5, .5), (0, .05, .0), 80)}
