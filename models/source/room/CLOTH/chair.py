"""chair.py: the old leather armchair and the two cushions on the floor."""
import numpy as np, soft as so
from soft import S, bump, PI, Frame, noise
from make import Grid
from stuff import *
from couch import ARM_LINE, TOP, EDGE, REACH, arm_top
AT = Frame((-9, 0, 4.4)) * Frame((0, 0, 0), (0, -.55, 0)); AX = 1.68

def armchair(firsts):
    g = []; p = 'LR_Armchair'; O = AT; cordl = 'leather_cord'
    # the seat: worn into a bowl
    sx, sy, sz = 2.62, .46, REACH + EDGE + .22
    def sag(x, z): return .12 * np.maximum(bump(x, -.36, .6), bump(x, .30, .6)) * S(z, 1.0, .3) * (1 - .5 * S(z, -.5, -1)) + .02 * S(z, -.4, -1.) * bump(x, 0, .9)
    def tension(a, b, rng):
        o = []; m = (a / 2, b * .52)
        for q in ((.06, .06), (a - .06, .06), (.06, b - .06), (a - .06, b - .06)): o += so.fan(q, m, 5, .26, .95, .026, .055, rng)
        o += so.fan((a * .36, b * .76), (a * .34, b), 5, .38, .45, .016, .045, rng, .2) + so.fan((a * .64, b * .76), (a * .66, b), 5, .38, .45, .016, .045, rng, .2) + so.fan((a * .15, b * .5), (0, b * .5), 5, .4, .4, .016, .045, rng) + so.fan((a * .85, b * .5), (a, b * .5), 5, .4, .4, .016, .045, rng)
        return o + [([(a * .28, b * .62), (a * .5, b * .70), (a * .7, b * .6)], .012, .05), ([(a * .34, b * .42), (a * .52, b * .46), (a * .74, b * .40)], .010, .045)]
    F = Bent(O * Frame((0, TOP - .085 - sy / 2, (REACH - EDGE + .38) / 2)), lambda x, y, z: push(0 * x, -.06 * bump(x, .05, .85) * S(z, -.1, -1.) * S(y, -.3, .2), -.03 * bump(x, 0, .8) * S(z, -.4, -1)))
    g += cushion(p, 'CSeat', F, sx, sy, sz, 'leather_seat', crown=.18, corner=.17, bulge=.07, low=(10, 12, 4), sag=sag, gu=.06, gv=.04, out=.06, inn=.025, tension=tension, seed=71, firsts=firsts, pipe=.045, pipe_look=cordl, dens=1.0, sdens=.8, strip_look='leather', sides=.62, back_pipe=.12, edge_low=1)
    # the back, leaned into on its left
    sx, sy, sz = 2.56, .52, 1.95
    def sag2(x, z): return .19 * bump(x, .22, .8) * bump(z, -.15, .75) + .06 * S(z, .35, .95) * bump(x, 0, 1.2)
    def tension2(a, b, rng):
        o = []; m = (a * .45, b * .5)
        for q in ((.08, .08), (a - .08, .08), (.08, b - .08), (a - .08, b - .08)): o += so.fan(q, m, 5, .25, .95, .026, .055, rng)
        return o + so.fan((a * .45, b * .22), (a * .45, 0), 5, .5, .4, .014, .05, rng, .25) + [([(a * u, b * v), (a * (u + .16), b * (v + .05)), (a * (u + .32), b * (v - .01))], h, .055) for u, v, h in ((.25, .20, .022), (.34, .30, .014), (.2, .12, .02), (.5, .13, .018))]
    F = O * Frame((0, TOP + 1.0, REACH + .33), (.14, 0, .008)) * Frame((0, 0, 0), R=np.array([[-1, 0, 0], [0, 0, -1], [0, -1, 0]], float).T); F = Bent(F, lambda x, y, z: push(.04 * x * S(z, -.2, .9), 0 * x, .09 * bump(x, .15, .8) * S(z, 0, -.9))); g += cushion(p, 'CBack', F, sx, sy, sz, 'leather_back', crown=.25, corner=.24, bulge=.085, low=(10, 12, 4), sag=sag2, gu=.06, gv=.07, out=.07, inn=.03, tension=tension2, seed=72, firsts=firsts, pipe=.045, pipe_look=cordl, dens=.95, sdens=.7, strip_look='leather', sides=.98, back_pipe=.1, power=2.6)
    # the arms
    grids = {}
    for side in (-1, 1):
        L = so.path([(side * x * .86, y if y < 1 else 1 + (y - 1) * 1.285 / 1.4) for x, y in ARM_LINE][::side], 120); z = np.linspace(2.0, -.55, 80); P = np.stack([np.stack([L[:, 0] + side * AX, L[:, 1] + 1.3 * arm_top(a, side) * S(L[:, 1], 1.4, 2.2), np.full(120, a)], 1) for a in z]); up = S(L[:, 1], 1.4, 2.1)[None] * np.ones((80, 1)); P = so.folds(P, .05, .05 + .04 * up, .035, .014, seed=80 + side); rng = np.random.default_rng(80 + side); l, b = so.lengths(P)[0], so.lengths(P)[1][-1]; o = []
        for j in (24, 95): o += so.pucker((l[j], .05), (l[j], b - .05), (1 if j < 60 else -1, 0), .22, .36, .02, .045, rng)
        o += so.pucker((l[20], b), (l[100], b), (0, -1), .11, .28, .012, .03, rng) + [([(l[44], b * v), (l[56], b * (v + .05)), (l[72], b * (v + .01))], .015, .05) for v in (.38, .52, .66)]; P = so.creases(P, o, most=.03); grids[side] = P
        g.append(Grid(p, 'CArm%d' % side, O(P), 6, [0, 6, 24, 34, 41, 48, 55, 62, 69, 76, 83, 90, 98, 113, 119], 'leather_arm', dens=1.0 if side > 0 else .85, soft=(2, 1.2), info=dict(side=side)))
        E = P[-1]; core = np.stack([np.full(120, side * AX), np.clip(E[:, 1] - .05, .25, 1.86), np.full(120, z[-1])], 1); g.append(disc(p, 'CArmEnd%d' % side, O(E), O(core), 'leather_end', AT.R @ np.array([0, 0, -1.]), puff=.05, cols=[0, 6, 24, 34, 41, 48, 55, 62, 69, 76, 83, 90, 98, 113, 119], dens=1.0, wr=.04, seed=5))
        w = (E - core) / np.maximum(np.linalg.norm(E - core, axis=1, keepdims=True), 1e-6); g += cord(p, 'CArmCord%d' % side, O(chord(E, [0, 6, 24, 34, 41, 48, 55, 62, 69, 76, 83, 90, 98, 113, 119]) + w * .012 + np.array([0, 0, -.012])), .042, cordl, firsts, away=(w + np.array([0, 0, -1.])) @ O.R.T, step=.24)
        g.append(button(p, 'CArmButton%d' % side, O * Frame((side * AX, 1.83, z[-1] - .055), (-PI / 2, 0, 0)), .11, 'leather_cord', 'CArmButton-1' if side > 0 else None))
        E = P[0]; core = np.stack([np.full(120, side * AX), np.clip(E[:, 1] - .05, .25, 1.86), np.full(120, z[0])], 1); g.append(disc(p, 'CArmBack%d' % side, O(E), O(core), 'leather_dark', AT.R @ np.array([0, 0, 1.]), puff=.02, low=[0, 23], cols=[0, 6, 24, 34, 41, 48, 55, 62, 69, 76, 83, 90, 98, 113, 119], dens=.35))
    # the back, high and a little winged
    L = so.path([(1.98, .25), (2.03, .9), (2.08, 1.7), (2.16, 2.6), (2.27, 3.1), (2.33, 3.38), (2.25, 3.60), (2.03, 3.70), (1.79, 3.63), (1.66, 3.42), (1.62, 3.1), (1.55, 2.4), (1.48, 1.5), (1.44, .7)], 110); X = np.linspace(-1.52, 1.52, 80); drop = .42 * (1 - np.sqrt(np.clip(1 - np.clip((np.abs(X) - 1.02) / .505, 0, 1) ** 2, 0, 1))) + .02 * so.line(X, .8, 4); P = np.stack([np.stack([X, np.full(80, y) - drop * S(y, 2.2, 3.6), np.full(80, z)], 1) for z, y in L]); up = S(L[:, 1], 2.4, 3.4)[:, None] * np.ones(80); P = so.folds(P, .03 + .04 * up, .04, .035, .015, step=.14, seed=90, spare=.5); rng = np.random.default_rng(4); l, b = so.lengths(P)[0][-1], so.lengths(P)[1]; P = so.creases(P, so.pucker((.3, b[58]), (l - .3, b[58]), (0, 1), .22, .34, .014, .045, rng), most=.03); g.append(Grid(p, 'CRear', O(P), [0, 22, 42, 50, 56, 61, 66, 71, 77, 88, 109], [0, 6, 13, 22, 32, 40, 48, 58, 67, 74, 79], 'leather_rear', dens=.55, soft=(1.2, 1.4)))
    for side in (-1, 1): E = P[:, 0 if side < 0 else -1]; core = np.stack([np.full(110, E[0, 0]), np.clip(E[:, 1] - .12, .7, 3.0), np.full(110, 1.93)], 1); g.append(disc(p, 'CRearEnd%d' % side, O(E), O(core), 'leather_dark', AT.R @ np.array([side, 0, 0.]), puff=.05, low=[0, 10, 23], cols=[0, 22, 42, 50, 56, 61, 66, 71, 77, 88, 109], dens=.5))
    y = np.linspace(.8, .25, 20); X = np.linspace(-1.36, 1.36, 60); P = np.stack([np.stack([X, np.full(60, a), np.full(60, -.49 - .035 * np.sin(PI * (a - .25) / .55) ** .7)], 1) for a in y]); P = so.folds(facing(P, (0, 0, -1)), .03, .02, .02, .01, seed=61); g.append(Grid(p, 'CRail', O(P), 4, 7, 'leather', dens=.8, soft=(1, 2)))
    for n, (x, fz) in enumerate([(-1, -.30), (1, -.30), (-1, 1.76), (1, 1.76)]): g.append(turned(p, "CFoot%d" % n, O * Frame((x * AX, 0, fz)), [(.15, .30), (.165, .24), (.15, .17), (.115, .06), (.105, 0)], 'wood', n=8, rows=[0, 6, 14, 23], twin='CFoot0' if n else 'Foot0', dens=.9))
    # the tear on the right arm, taped over twice: the tape lies on the leather as it is
    P = grids[1]; N = so.normals(P); H, W = P.shape[:2]; lu, lv = so.lengths(P); c0, r0 = np.interp(1.72, P[40, 40:80, 0], np.arange(40, 80)), np.interp(-.08, -z, np.arange(80))
    for i, (w, long, dz, up_) in enumerate(((.50, .84, .0, .012), (-.62, .74, -.07, .020))):
        a, b = np.linspace(-long / 2, long / 2, 26), np.linspace(-.115, .115, 9); A_, B_ = np.meshgrid(a, b); x, y = A_ * np.cos(w) - B_ * np.sin(w), A_ * np.sin(w) + B_ * np.cos(w); du, dv = lu[int(c0) + 1] - lu[int(c0)], lv[int(r0) + 1] - lv[int(r0)]; cc, rr = np.clip(c0 + x / du, 0, W - 1.001), np.clip(r0 - (y + dz) / dv, 0, H - 1.001); ci, ri = cc.astype(int), rr.astype(int); fc, fr = (cc - ci)[..., None], (rr - ri)[..., None]; g_ = lambda G: (G[ri, ci] * (1 - fc) + G[ri, ci + 1] * fc) * (1 - fr) + (G[ri + 1, ci] * (1 - fc) + G[ri + 1, ci + 1] * fc) * fr; edge = np.minimum(1, np.minimum(long / 2 - np.abs(A_), .115 - np.abs(B_)) / .02); T = g_(P) + g_(N) * (up_ * (.3 + .7 * edge) + .006 * noise2_(A_, B_, i))[..., None]; T = facing(T, (0, 1, 0)); g.append(Grid(p, 'Tape%d' % i, O(T), 3, 7, 'tape', dens=1.1, soft=(.6, 1)))
    return g
def noise2_(a, b, s): return so.noise2(a, b, 6, s)

def floor_cushion(piece, at, turn, seed, look, squash, firsts, side):
    """A round thing one sits on: pulled in at the middle, gathered all round, sat flat."""
    rng = np.random.default_rng(seed); n = 150; a = np.linspace(0, 2 * PI, n + 1); F = Frame(at) * Frame((0, 0, 0), (0, turn, 0)); L = so.path([(.10, .445), (.16, .50), (.42, .60), (.85, .625), (1.17, .60), (1.37, .525), (1.46, .42), (1.475, .34)], 60); M = so.path([(1.475, .34), (1.475, .24), (1.43, .15), (1.33, .098)], 24); g = []
    # not quite round, and lower where the hips have been
    form = 1 + .02 * np.cos(2 * a + seed) + .012 * np.cos(3 * a); flute = lambda k, s: so.noise(np.stack([np.cos(a) * k, np.sin(a) * k, 0 * a + s], -1), 1.)
    def ring(Q, top):
        P = []
        for r, y in Q:
            k = r / 1.475; x, z = r * np.cos(a) * form, r * np.sin(a) * form * .97; f = (.026 * flute(7, 1) * S(k, .6, .2) + .020 * flute(11, 2) * S(k, .75, 1.)) if top else .018 * flute(11, 2); d = squash * bump(np.hypot((np.abs(x) - .4) / 1.3, z - .05), 0, .75) if top else 0; P.append(np.stack([x, y + f - d, z], 1))
        P = np.stack(P); P[:, -1] = P[:, 0]; return P
    T = ring(L, True); T = outward(T, (0, -.5, 0)); T = so.folds(T, .05, .04, .03 * S(np.linspace(0, 1, 60), 0, .1)[:, None] * S(np.linspace(0, 1, 60), 1, .9)[:, None], .015, wrap=True, seed=seed, step=.14); lu, lv = so.lengths(T); ls = so.pucker((0, lv[-1]), (lu[-1], lv[-1]), (0, -1), .16, .28, .016, .04, rng) + so.pucker((.05, .02), (lu[-1] - .05, .02), (0, 1), .34, .45, .02, .10, rng); T = so.creases(T, ls, most=.03); T[:, -1] = T[:, 0]
    B = ring(M, False); B = outward(B, (0, .3, 0)); B = so.creases(B, so.pucker((0, 0), (so.lengths(B)[0][-1], 0), (0, 1), .18, .25, .014, .04, rng), most=.03); B[:, -1] = B[:, 0]
    nm = piece[3:]; g.append(Grid(piece, nm + 'Top', F(T), [0, 6, 18, 30, 40, 48, 54, 59], 27, look, dens=.9, soft=(1.2, 1.6), wrap=True, info=dict(rad=np.hypot(T[..., 0], T[..., 2]), way=np.arctan2(T[..., 2], T[..., 0])))); g.append(Grid(piece, nm + 'Low', F(B), 4, 27, look + '_low', dens=.6, soft=(.8, 1.6), wrap=True))
    E = T[-1]; g += cord(piece, nm + 'Cord', F(E * (1.008, 1, 1.008)), .045, look + '_cord', firsts, away=(E * (1, 0, 1)) @ F.R.T, closed=True, step=.34, strip=3.)
    r = np.array([.012, .06, .105, .125, .12]); h = np.array([.055, .048, .028, 0, -.05]); b = a[::6]; P = np.stack([np.stack([x * np.cos(b), np.full(len(b), .455 + e - squash * .3), x * np.sin(b)], 1) for x, e in zip(r, h)]); P = outward(P, (0, .2, 0)); g.append(Grid(piece, nm + 'Button', F(P), [0, 2, 3, 4], 9, look + '_cord', dens=.9, soft=0, wrap=True)); return g
def floor_cushions(firsts): return floor_cushion('LR_FloorCushionA', (-5, 0, -.9), .15, 41, 'floor_a', .06, firsts, -1) + floor_cushion('LR_FloorCushionB', (5, 0, -.9), -.15, 43, 'floor_b', .085, firsts, 1)
