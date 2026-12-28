"""paint.py: what every part of the P90 is made of: charcoal plastic scuffed gray, a metal upper in worn gray, and the clear magazine, through whose wall the rounds are seen. Colors linear, heights in studs.
Nothing in this file is transparent: the picture of the magazine is drawn the way one would see the rounds through it, and the smooth gloss over them is the plastic's."""
import math, numpy as np, surface as su, marks as mk, gun
from gun import A, K, X, Z, WR, BORE, MUZ, AIM, MW, MAGX, MAGZ, RING, past, half
from poly import coat, molded, over, heads, around, pips, grooves, dusty, sooty, calm, words, blob, tell, S, nz, mix, f32
L = su.look; LEFT, RIGHT, UP, DOWN, BACK, FRONT = (-1, 0, 0), (1, 0, 0), (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0)
COAL, GRIPS, STEEL, ALU = (.0400, .0405, .0390), (.0290, .0292, .0285), (.215, .212, .205), (.175, .176, .172)
PALE = (.185, .180, .168); BLACK_ = (.010, .0095, .009); DULL = (.42, .41, .37); WHITE, RED = (.62, .61, .56), (.62, .035, .022)
x_, z_ = lambda v: float(X(v)), lambda v: float(Z(v))
HANDS = [((0, 0, 0), .19), ((0, x_(402), z_(58)), .17), ((0, x_(120), z_(160)), .16)]
ALONE = ('Bolt', 'Mag', 'Trigger')
place = lambda p: (p[:, 1] / K + 271, p[:, 2] / K + 64)          # studs -> millimeters of the side view

# ── the molded shell ─────────────────────────────────────────────────────────
def line(m, w, deep=.0040, pale=0.0):
    """A dark joint where w is 1."""
    w = w.astype(f32); m.c = mix(m.c, BLACK_, .86 * w); m.h -= deep * w; m.r = mix(m.r, .85, w)
def seams(m, g, k):
    """The line the mold left all round, and the joint where the back cap of the stock is set on."""
    p, n = g.P[k], g.N[k]; rim = 1 - S(np.abs(n[:, 0]), .35, .6); w = ((1 - S(np.abs(p[:, 0] + .0006 * nz(p, 30, 2, 5)), .0016, .0038)) * rim).astype(f32); m.h += .0016 * w; m.c = mix(m.c, np.asarray(COAL, f32) * 2.0 + .012, .60 * w)
    y, z = place(p); at = 141 + np.where(z < 58, 0, np.where(z < 72, (z - 58) * .9, 12.6)); d = np.abs(y - at) * K / np.where((z >= 58) & (z < 72), 1.35, 1); on = (np.abs(p[:, 0]) > .02) * (z > -5) * (z < 170); line(m, (1 - S(d, .0022, .0052)) * on); lit = ((1 - S(np.abs(d - .0078), .0012, .0040)) * on * (y > at)).astype(f32); m.c = mix(m.c, PALE, .30 * lit)
def ridge(m, g, k):
    """Where the wide half steps down to the grips the skin is rubbed."""
    y, z = place(g.P[k]); q = np.stack([y, z], 1); s = np.empty(len(q), f32)
    for i in range(0, len(q), 60000): s[i:i + 60000] = past(q[i:i + 60000])
    w = ((1 - S(np.abs(s - 7.5), .5, 3.0)) * S(np.abs(g.N[k][:, 0]), .5, .8) * S(nz(g.P[k], 26, 3, 61), -.5, .8) * S(z, 94, 101)).astype(f32); m.c = mix(m.c, PALE, .34 * w); m.r = mix(m.r, .5, .4 * w)
def rough_grips(m, g, k):
    """Small points where both hands close: on the pistol grip and on the front one."""
    p, n = g.P[k], g.N[k]; y, z = place(p); c1 = y - (269 - (62 - z) * .20); a = S(16.5 - np.abs(c1), 0, 2.5) * S(z, 17, 21) * (1 - S(z, 90, 94)); c2 = y - (401 + (z - 50) ** 2 * .008 - 2); b = S(10.0 - np.abs(c2), 0, 2) * S(z, 20, 24) * (1 - S(z, 88, 92)); w = np.maximum(a, b) * S(np.abs(n[:, 0]), .80, .92)
    u, v = p[:, 1], p[:, 2]; pitch = .0190; row = np.floor(v / (pitch * .866)); uu = u + (row % 2) * pitch / 2; d = np.hypot(uu - (np.floor(uu / pitch) + .5) * pitch, v - (row + .5) * pitch * .866); w = w.astype(f32); dot = (1 - S(d, .0030, .0068)) * w; hd = su.hand(g, k); m.h += (.0032 * (dot - .4 * w)).astype(f32); m.c *= (1 - .40 * w * (1 - dot))[:, None]; m.c = mix(m.c, m.c * 1.9 + .014, .60 * dot * (.5 + .7 * hd)); m.r = mix(m.r, .42, .55 * dot)
    # bars across the front and the back of both grips, for the fingers
    rim = S(np.hypot(n[:, 1], n[:, 2]), .55, .80); q = ((y > 232) & (y < 312) | (y > 366) & (y < 438)) * S(z, 20, 25) * (1 - S(z, 88, 93)) * rim * (1 - S(np.abs(p[:, 0]), .058, .068)); t = (q * (1 - S(su.near(v, .0245), .0024, .0056))).astype(f32); m.h -= .0040 * t; m.c *= (1 - .55 * t)[:, None]; m.r = mix(m.r, .75, .5 * t)
TAPE = (50, 79)
def tape(m, g, k):
    """A band of cloth tape round the stock, its edge frayed, with the number of whoever carried it."""
    p, n = g.P[k], g.N[k]; y, z = place(p); lean = .05 * (z - 90); fr = 1.0 * nz(p, 60, 3, 71); a, b = TAPE; t = y - lean; w = (S(t - a + fr, -.25, .25) * (1 - S(t - b + fr * .8, -.25, .25)) * (y < 100)).astype(f32); torn = S(nz(p, 9, 4, 72) + 1.4 * g.edge[k] * S(np.abs(p[:, 0]), .05, .10), 1.25, 1.40); w = w * (1 - torn)
    u, v = np.where(np.abs(n[:, 0]) > .5, p[:, 2], p[:, 0]), p[:, 1]; weave = .5 + .25 * np.sin(u * 620) + .25 * np.sin(v * 620); c = np.asarray((.205, .180, .118), f32) * (1 + .16 * nz(p, 10, 4, 73) + .10 * nz(p, 60, 2, 74) + .22 * (weave - .5))[:, None]; dirt = S(nz(p, 7, 4, 75) + .7 * (1 - g.ao[k]), .1, 1.1); c = mix(c, (.060, .052, .038), .55 * dirt)
    end = ((1 - S(np.abs(z - 66 - .1 * (y - 60)), .3, .9)) * (p[:, 0] < 0)).astype(f32); c = mix(c, (.03, .026, .02), .7 * end)
    m.c = mix(m.c, c, w); m.r = mix(m.r, .88, w); m.m *= 1 - w; m.h += .0026 * w + (.0007 * weave * w).astype(f32); e = ((1 - S(np.minimum(np.abs(t - a), np.abs(t - b)), .4, 1.5)) * (1 - w) * (y < 100)).astype(f32); m.c = mix(m.c, (.022, .020, .017), .6 * e)
def pen(s):
    cv = mk.Canvas(-.12, .12, -.14, .14); mk.text(cv, '16', (0, 0), .098, hand='brush', middle=True, w=.0085, unsteady=.3); return mk.penned(cv, mk.flat((s * .156, x_(66.0), z_(122)), (s, 0, 0), depth=.03))
face = lambda s, y, z, w, d=.006: mk.flat((s * w, x_(y), z_(z)), (s, 0, 0), depth=d)
def tick(m, g, k):
    """The mold's date wheel: a small ring with a pointer pressed into the plastic, below on the left."""
    p, n = g.P[k], g.N[k]; y, z = place(p); r = np.hypot(y - 166, z - 52) * K; a = np.arctan2(z - 52, y - 166); on = (p[:, 0] < 0) * S(np.abs(n[:, 0]), .8, .95); w = np.maximum(1 - S(np.abs(r - .034), .0016, .0042), (r < .034) * (1 - S(np.abs((y - 166) * K * .5 - (z - 52) * K * .866), .0015, .004)) * S(np.cos(a - .52), 0, .1)); w = np.maximum(w, S(r, .037, .039) * (1 - S(r, .045, .047)) * (1 - S(np.abs(su.frac(a / (2 * np.pi) * 12 + .5) - .5), .05, .12))); w = (w * on).astype(f32); m.h -= .0022 * w; m.c *= (1 - .5 * w)[:, None]
CRACK = A((194, 66), (187, 71), (182, 72.5), (175, 79), (168, 81), (163, 87.5), (156.5, 89))
def crack(m, g, k):
    """Where the stock was dropped once: a line that runs out of the thumb's hole and under the plate, white along its lips."""
    p = g.P[k]; i = np.flatnonzero((p[:, 0] < -.09) & (np.abs(p[:, 1] - x_(175)) < .16) & (np.abs(p[:, 2] - z_(78)) < .12))
    if not len(i): return
    y, z = place(p[i]); y = y + .5 * nz(p[i], 70, 2, 81); z = z + .5 * nz(p[i], 70, 2, 82); q = np.stack([y, z], 1); d = np.full(len(q), 99.0)
    for a, b in zip(CRACK, CRACK[1:]): e = b - a; t = np.clip(((q - a) @ e) / (e @ e), 0, 1); d = np.minimum(d, np.linalg.norm(q - a - t[:, None] * e, axis=1))
    lip = (S(d, .35, .6) * (1 - S(d, .7, 1.7))).astype(f32); m.c[i] = mix(m.c[i], (.21, .205, .19), .55 * lip); w = (1 - S(d, .22, .62)).astype(f32); m.c[i] = mix(m.c[i], BLACK_, .92 * w); m.h[i] -= .005 * w; m.r[i] = mix(m.r[i], .85, w)
body = over(molded(COAL, 11, 1.05, scratches=34, edge=PALE), seams, ridge, rough_grips, tick, words([('PA6 GF30', (0, 0), .0330)], face(-1, 111, 43.5, .1545, .02), None, 0, .0022), around, dusty(.42), crack, tape, pen(1), pen(-1))
stamp = [words([('NORTH 4', (0, .0290), .0460), ('LOT 0790', (0, -.0360), .0380)], face(1, 113.5, 108.5, .1425, .012), DULL, .45), words([('NORTH 4', (0, .0290), .0460), ('LOT 0790', (0, -.0360), .0380)], face(-1, 113.5, 108.5, .1425, .012), DULL, .55)]
recess = over(molded((.0270, .0272, .0262), 15, .8, grain=1.7, rough=.70, edge=PALE), *stamp, dusty(.5))

# ── metal ────────────────────────────────────────────────────────────────────
upper = over(coat(ALU, .78, .46, 31, wear=1.05, scratches=34, handled=[((.15, x_(345), z_(133)), (.05, .30, .05), .35), ((-.15, x_(345), z_(133)), (.05, .30, .05), .35)]), around, 
             words([('SN 07913', (0, 0), .0360)], face(-1, 431, 135, WR), DULL, .35), words([('57X28', (0, 0), .0330)], face(1, 277.5, 127.3, WR), DULL, .35), dusty(.25))
ledge = over(coat((.098, .097, .093), .76, .48, 32, wear=1.2), around, dusty(.3))
bed = over(coat((.070, .070, .068), .75, .50, 33, wear=.9), dusty(.3))
small = lambda seed, c=(.215, .212, .200), **kw: coat(c, .88, .42, seed, scratches=8, wear=kw.pop('wear', 1.2), **kw)
def cuts(m, g, k):
    """Two grooves and a knurl on the flash hider."""
    p = g.P[k]; r = np.hypot(p[:, 0], p[:, 2] - BORE); a = np.arctan2(p[:, 2] - BORE, p[:, 0]); on = r > .058; w = (np.max([1 - S(np.abs(p[:, 1] - x_(q)), .0030, .0055) for q in (481.6, 500.6)], 0) * on).astype(f32); m.h -= .006 * w; m.c *= (1 - .75 * w)[:, None]; m.r = mix(m.r, .7, w)
    q = on * S(p[:, 1], x_(476.4), x_(476.8)) * (1 - S(p[:, 1], x_(480.2), x_(480.6))); t = 1 - S(np.abs(su.frac(a / (2 * np.pi) * 30 + .5) - .5), .10, .24); m.h -= (.0024 * q * t).astype(f32); m.c *= (1 - .5 * q * t)[:, None]
hider = over(coat(STEEL, .90, .40, 41, brushed=1, wear=1.1), cuts, sooty(1, x_(486), x_(508), .70))
def dial_marks(m, g, k):
    """The selector: a red pointer across its button, and on the rim, where it stands out of the guard on both sides, a white mark between two red ones."""
    p, n = g.P[k], g.N[k]; u, v = p[:, 0], p[:, 1] - x_(322); r = np.hypot(u, v); a = np.degrees(np.arctan2(v, u)); h = p[:, 2] - z_(15); knob = S(h, .034, .036) * S(n[:, 2], .6, .9)
    w = (knob * (1 - S(np.abs(v), .0040, .0062)) * (1 - S(r, .026, .029))).astype(f32); m.c = mix(m.c, RED, .92 * w); m.m *= 1 - w; m.r = mix(m.r, .6, w); m.h -= .002 * w
    for at, c in ((0, WHITE), (180, WHITE), (24, RED), (156, RED), (-24, RED), (204, RED)): d = np.abs((a - at + 180) % 360 - 180) * math.pi / 180 * r; w = ((1 - S(d, .0055, .0080)) * S(r, .080, .084) * S(h, -.0200, -.0180) * (1 - S(h, .024, .026))).astype(f32); m.c = mix(m.c, c, .92 * w); m.m *= 1 - w; m.r = mix(m.r, .6, w)
dial = over(coat((.115, .113, .108), .82, .44, 84, wear=1.3), dial_marks, dusty(.3))

# ── the clear magazine ───────────────────────────────────────────────────────
TOP = z_(MAGZ[1]); RR = .0234; PITCH = .0531; YC = x_(MAGX[0]) + MW * .96; Y9 = x_(434.5)
SMOKE, GROUND = np.asarray((.105, .080, .048), f32), np.asarray((.0260, .0200, .0125), f32)
def case_r(u):
    """A round's radius at u studs from its base."""
    return np.interp(u, [-.002, 0, .008, .0085, .0145, .0155, .145, .163, .178, .1785, .200, .220, .234, .240, .2402], [0, .0230, .0234, .0190, .0190, .0234, .0226, .0186, .0184, .0176, .0158, .0112, .0055, .0010, 0]).astype(f32)
def metal_(u, v, r, deep):
    """Its color as one sees it from above: v across, r its radius there."""
    t = np.clip(v / np.maximum(r, 1e-5), -1, 1); lam = np.sqrt(np.maximum(1 - t * t, 0)); s = .16 + .84 * lam ** .9; spec = np.exp(-((t + .30) / .15) ** 2) * .75 + np.exp(-((t - .55) / .12) ** 2) * .18; brass, copper = np.asarray((.62, .40, .125), f32), np.asarray((.56, .235, .105), f32)
    c = np.where((u < .1782)[:, None], brass, copper); c = c * s[:, None] + spec[:, None] * np.asarray((.85, .70, .42), f32); c *= np.where((u > .0085) & (u < .0150), .35, 1.0)[:, None]; return c * (1 - deep)
ROWS = [(0.0, Y9 - i * PITCH, 0.0, .030, .0) for i in range(24)] + [(0.0, Y9 - (i + .5) * PITCH, 0.0, .068, .42) for i in range(24)]
back_ = Y9 - 24 * PITCH; TURN = [(0, back_ + .004, 7, .031, .02), (0, back_ - .038, 22, .034, .07), (0, back_ - .066, 40, .039, .14), (0, YC + .018, 58, .046, .24), (0, YC + .004, 76, .054, .36), (0, YC, 90, .062, .48)]
def through_top(p):
    """What lies under a place of the magazine's top: colour, and how much of it is metal."""
    n = len(p); best = np.full(n, -9.0, f32); c = np.tile(GROUND, (n, 1)); got = np.zeros(n, f32); r = np.hypot(p[:, 0], p[:, 1] - YC); a = np.arctan2(p[:, 1] - YC, p[:, 0])
    ramp = (1 - S(r, .098, .102)) * (p[:, 1] < YC + .10); step = 1 - S(np.abs(su.frac(r / .026 + a / (2 * np.pi)) - .5), .30, .42); c = mix(c, np.asarray((.105, .086, .056), f32) * (.55 + .45 * step)[:, None], .9 * ramp)          # the spiral they go down on
    for cx, cy, a, deep, dark in ROWS + TURN:
        dx, dy = p[:, 0] - cx, p[:, 1] - cy; near_ = np.flatnonzero(np.abs(dy) < (.030 if a == 0 else .135))
        if not len(near_): continue
        t = math.radians(a); d = (-math.cos(t), math.sin(t)); dx, dy = dx[near_], dy[near_]; u = dx * d[0] + dy * d[1] + .120; v = -dx * d[1] + dy * d[0]; r = case_r(u); on = np.abs(v) < r; h = np.where(on, -deep + np.sqrt(np.maximum(r * r - v * v, 0)), -9); hit = h > best[near_]; j = near_[hit]
        if len(j): c[j] = metal_(u[hit], v[hit], r[hit], dark); best[j] = h[hit]; got[j] = 1 - dark
    return c, got
def through_side(p, s):
    """The same from the side: the heads of the rounds on the right, their tips on the left."""
    n = len(p); c = np.tile(GROUND, (n, 1)); got = np.zeros(n, f32); a, z = p[:, 1], p[:, 2]
    for deep, off, dark in ((.069, .5, .22), (.030, 0, .10)):
        i = np.clip(np.round((Y9 - a) / PITCH - off), 0, 23); r = np.hypot(a - (Y9 - (i + off) * PITCH), z - (TOP - deep)); lit = .62 + .38 * np.clip((z - (TOP - deep)) / RR, -1, 1)
        if s > 0: q = np.asarray((.60, .39, .125), f32) * (lit * (1 - .55 * (np.exp(-((r - .0098) / .0016) ** 2)) + .22 * (r < .0088)))[:, None]; e = 1 - S(r, .0215, .0238)
        else: q = np.where((r < .0178)[:, None], np.asarray((.60, .255, .115), f32) * ((1.25 - r / .0178 * .85) * (.7 + .3 * lit))[:, None], np.asarray((.36, .235, .080), f32) * lit[:, None]); e = 1 - S(r, .0215, .0238)
        c = mix(c, q * (1 - dark), e); got = np.maximum(got, e * (1 - dark))
    return c, got
def clear(g, k):
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), SMOKE, 0.0, .15); top = S(n[:, 2], .60, .85); sd = np.abs(n[:, 0]) > .7; c = np.tile(SMOKE * .5, (len(p), 1)).astype(f32); got = np.zeros(len(p), f32)
    i = np.flatnonzero(n[:, 2] > .5); q = p[i] + (.0012 * nz(p[i], (9, 5, 9), 2, 401))[:, None] * np.asarray((.3, 1, 0), f32); c[i], got[i] = through_top(q)
    for s in (1, -1): i = np.flatnonzero(sd & (n[:, 0] * s > 0)); c[i], got[i] = through_side(p[i], s)
    # in front of the first round the pale follower, and the coils that push it
    y = p[:, 1]; f = (S(y, Y9 + .028, Y9 + .030) * (1 - S(y, Y9 + .060, Y9 + .062))).astype(f32); c = mix(c, np.asarray((.30, .29, .25), f32) * (1 - .3 * S(np.abs(p[:, 0]), .10, .13))[:, None], .85 * f); w = (S(y, Y9 + .062, Y9 + .064) * (1 - S(su.near(y + p[:, 0] * .06, .017), .0030, .0060))).astype(f32); c = mix(c, (.33, .32, .30), .7 * w)
    # the wall itself: smoke in it, thicker at its edges, a bar every ten rounds, dust and scratches on it
    cloud = nz(p, 5, 3, 402); rim = np.where(n[:, 2] > .5, S(np.abs(p[:, 0]), MW - .020, MW - .010), 0); rim = np.maximum(rim, np.where(sd, np.maximum(S(p[:, 2], TOP - .0110, TOP - .0060), 1 - S(p[:, 2], z_(MAGZ[0]) + .010, z_(MAGZ[0]) + .018)), 0)); rim = np.maximum(rim, 1 - np.maximum(top, sd.astype(f32))).astype(f32)
    tint = np.asarray((.66, .57, .43), f32); m.c = mix(c * tint, SMOKE, .24 + .07 * cloud); m.c = mix(m.c, SMOKE * 1.35, .85 * rim)
    haze = S(nz(p, 6, 4, 403) + .5 * nz(p, 40, 2, 404), .25, 1.5); m.c = mix(m.c, (.20, .185, .155), .16 * haze); m.r = (.13 + .22 * haze + .05 * rim).astype(f32); su.line_wear(m, g, k, 405, 46, (.33, .31, .27), .34, (.02, .16)); e = S(g.edge[k] * (.8 + .5 * nz(p, 40, 3, 406)), .35, .85); m.c = mix(m.c, (.24, .215, .17), .55 * e); m.r = mix(m.r, .42, .6 * e); su.grime(m, g, k, p, .5, (.050, .045, .036)); m.m[:] = 0
    return m
tell(clear, 'polymer', (.25, .16, .07))
magcap = over(molded((.0420, .0400, .0350), 53, 1.3, edge=PALE), dusty(.3))
def rib(g, k):
    """The same plastic where it is thick: amber gray, smooth, pale along its ridges."""
    p = g.P[k]; m = su.Mat(len(p), SMOKE * 1.7, 0.0, .20); m.c *= (1 + .22 * nz(p, 7, 3, 411))[:, None]; under = S(nz(p, (4, 38, 4), 2, 412), -.2, .9); m.c = mix(m.c, (.24, .155, .055), .30 * under); e = S(g.edge[k] * (.8 + .5 * nz(p, 40, 3, 413)), .25, .75); m.c = mix(m.c, (.34, .29, .20), .60 * e); m.r = mix(m.r, .36, .6 * e); su.line_wear(m, g, k, 414, 30, (.36, .32, .24), .4); su.grime(m, g, k, p, .5, (.050, .045, .036)); m.m[:] = 0; return m
tell(rib, 'polymer', (.25, .18, .09))
def ringmarks(m, g, k):
    """Notches round the ring the rounds turn under, and an arrow that says which way."""
    p = g.P[k]; a = np.arctan2(p[:, 1] - YC, p[:, 0]); w = (1 - S(np.abs(su.frac(a / (2 * np.pi) * 36 + .5) - .5), .10, .22)) * S(g.N[k][:, 2], .7, .9); m.h -= (.0025 * w).astype(f32); m.c *= (1 - .55 * w)[:, None]

# ── the ring ─────────────────────────────────────────────────────────────────
def band(m, g, k):
    """A knurl on the ring's middle, a groove at both its ends, a white line in front of it."""
    p, n = g.P[k], g.N[k]; r = np.hypot(p[:, 0], p[:, 2] - AIM); a = np.arctan2(p[:, 2] - AIM, p[:, 0]); y = p[:, 1] - x_(RING[0]); on = S(r, .1145, .1160); q = on * S(y, .180, .184) * (1 - S(y, .262, .266)); t = 1 - S(np.abs(su.frac(a / (2 * np.pi) * 56 + .5) - .5), .12, .26); m.h -= (.0026 * q * t).astype(f32); m.c *= (1 - .5 * q * t)[:, None]
    w = ((1 - S(np.abs(y - .322), .0020, .0045)) * (r > .1) + (1 - S(np.abs(y - .066), .0020, .0045)) * (r > .1)).astype(f32); line(m, np.clip(w, 0, 1), .003)
tube = over(coat((.066, .068, .072), .72, .46, 91, wear=1.15, scratches=30), band, words([('N4', (0, 0), .0340)], mk.flat((.1110, x_(RING[0]) + .108, AIM), RIGHT, depth=.02), DULL, .3), dusty(.2))
def saddle(m, g, k):
    """A pressed field on each leg of the arch, and the line of white paint that shows whether its screw has turned."""
    p, n = g.P[k], g.N[k]; y, z = place(p); on = S(np.abs(n[:, 0]), .6, .85); e = np.maximum(np.abs(y - 341.5) - (31 - (z - 153) * .75), np.abs(z - 156) - 6.5); hole = np.hypot(y - 341, z - 153) - 7; f = ((1 - S(np.abs(e), .3, .9)) * S(hole, 0, 1) * on).astype(f32); m.h -= .0030 * f; m.c *= (1 - .60 * f)[:, None]; lit = ((1 - S(np.abs(e + 1.5), .2, .8)) * S(hole, 0, 1) * on).astype(f32); m.c = mix(m.c, m.c * 1.9 + .02, .45 * lit)
    w = ((1 - S(np.abs((y - 341) * .5 - (z - 153) * .866), .5, .9)) * S(y, 345, 346) * (1 - S(y, 350, 351)) * on).astype(f32); m.c = mix(m.c, WHITE, .75 * w * S(nz(p, 60, 2, 98), -.9, -.2)); m.m *= 1 - .8 * w
mount = over(coat((.100, .100, .098), .76, .48, 92, wear=1.15, scratches=30), saddle, around, dusty(.25))
wood = L('birch', along=(0, 0, 1), seed=99)
LOOKS = dict(body=body, recess=recess, bed=bed, inside=L('dark', light=1.7), chute=over(coat((.034, .034, .036), .7, .55, 36, wear=.7), dusty(.3)), slot=L('dark', light=1.6),
    pad=over(L('rubber', seed=66, colour=(.0200, .0196, .0188)), grooves(2, [z_(34 + 6.4 * i) for i in range(18)], .0050, .0065, lambda p, n: S(-n[:, 1], .3, .6) * (1 - S(np.abs(p[:, 0]), .105, .115))), dusty(.4)),
    catch=over(small(85, (.150, .148, .140), wear=1.3), dusty(.2)), screw=over(small(81), heads), pushpin=over(small(82, wear=1.0), heads), dial=dial, chuteframe=over(coat((.120, .118, .112), .8, .46, 37, wear=1.3), around, dusty(.3)),
    patch=over(L('bright', seed=88, light=.55, dirt=.9, stain=1.3, along=(0, .3, 1)), around, dusty(.3)), upper=upper, ledge=ledge, portedge=coat((.050, .052, .058), .7, .5, 38), nosering=over(coat((.150, .148, .140), .80, .44, 39, wear=1.2), around, sooty(1, x_(440), x_(480), .35)), nose=coat((.030, .032, .036), .7, .55, 34, wear=.5),
    hider=hider, hiderin=over(coat((.030, .031, .034), .8, .55, 45, wear=.8), sooty(1, x_(480), x_(505), .4)), crown=over(L('cutout', seed=44), sooty(1, x_(490), x_(508), .5)),
    clear=clear, tower=L('polymer', seed=52, colour=(.10, .075, .045)), magring=over(molded((.0700, .0590, .0430), 54, 1.2, rough=.42, edge=(.24, .21, .16)), ringmarks), magcap=magcap, magrib=rib,
    bolt=L('bright', seed=71, light=.62, dirt=.6), handle=over(coat((.180, .178, .170), .88, .40, 75, wear=1.35, handled=[((.21, x_(383), z_(133)), (.05, .06, .06), .55), ((-.21, x_(383), z_(133)), (.05, .06, .06), .55)]), dusty(.15)),
    trigger=over(molded((.0520, .0500, .0460), 76, 1.3, polish=1.2, edge=PALE), grooves(2, [z_(48 + 5 * i) for i in range(9)], .0026, .0030, lambda p, n: S(n[:, 1], .5, .8) * (np.abs(p[:, 0]) < .034))),
    mount=mount, iron=over(coat((.060, .061, .064), .75, .5, 95, wear=1.2)), tube=tube, tubein=coat((.0135, .0140, .0150), .3, .72, 93, wear=.25, scratches=0, dirt=.2), reticle=coat((.42, .20, .045), .1, .55, 96, wear=0, scratches=0, dirt=0), knob=over(small(94, (.110, .110, .108)), dusty(.2)),
    loop=small(68, wear=1.3), cord=L('cord', seed=97), bead=wood)
CAMS = {'moved': ((-4.7, -4.6, 3.9), (0, -.42, .42), 66), 'movedr': ((4.9, 4.6, 3.3), (0, -.32, .42), 66), 'right': ((9, -.1, .20), (0, -.1, .20), 92), 'left': ((-9, -.1, .20), (0, -.1, .20), 92), 'hero': ((5.2, 5.6, 2.6), (0, -.12, .16), 88), 'heroleft': ((-5.2, 5.6, 2.6), (0, -.12, .16), 88), 'back34': ((-3.9, -5.0, 3.0), (0, -.1, .2), 80), 'back34r': ((3.9, -5.0, 3.0), (0, -.1, .2), 80), 'below': ((3.4, 1.4, -4.2), (0, -.2, .1), 78), 'above': ((0, -.1, 9), (0, -.099, 0), 92),
        'magc': ((1.2, -2.0, 2.3), (0, .05, .55), 62), 'ring': ((1.9, -1.4, 1.7), (0, .35, .62), 66), 'nosec': ((2.2, 3.2, 1.0), (0, .85, .35), 72), 'chutec': ((1.6, -1.0, -2.3), (0, -.55, -.1), 66), 'gripc': ((2.9, .4, .45), (0, .35, .0), 66), 'stockc': ((2.6, -2.2, .9), (0, -1.1, .25), 66)}
