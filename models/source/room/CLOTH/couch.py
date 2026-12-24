"""couch.py: the couch, the throw on its arm, the two pillows. Numbers out of RoomFurniture.lua: seats 3.2 apart, 1.25 high, their front .65 before the hips (z = 3) and their back 1.1 behind."""
import numpy as np, soft as so
from soft import S, bump, PI, Frame, noise
from make import Grid
from stuff import *
TOP, Z0, STEP, EDGE, REACH = 1.25, 3.0, 3.2, .65, 1.1
INNER = STEP * 3 + .1; ARM = INNER / 2 + .42
ARM_LINE = [(-.41, .25), (-.42, .8), (-.41, 1.32), (-.43, 1.54), (-.475, 1.80), (-.46, 2.05), (-.35, 2.27), (-.17, 2.375), (0, 2.40), (.17, 2.375), (.35, 2.27), (.465, 2.05), (.48, 1.80), (.435, 1.54), (.41, 1.32), (.42, .8), (.41, .25)]
def arm_top(z, side):
    """where a hand lies the stuffing is down"""
    return -.055 * bump(z, .15, .55) - .03 * S(z, .2, -.6)

def couch(firsts):
    g = []; p = 'LR_Couch'; O = Frame((0, 0, Z0))
    # ── the seats: the one in the middle is the deepest, the left one has gone soft at its front edge, on the right somebody always sits to the outside
    ways = {-1: dict(at=.12, d=.085, w=.95, front=.03), 0: dict(at=0, d=.095, w=1.05, front=.015), 1: dict(at=.22, d=.08, w=.9, front=.01)}
    for i in (-1, 0, 1):
        q = ways[i]; sx, sy, sz = STEP - .045, .47, REACH + EDGE + .27
        def sag(x, z, q=q): c = q['at']; return q['d'] * np.maximum(bump(x, c - .42, .62), bump(x, c + .42, .62)) ** .8 * S(z, 1.05, .35) * (1 - .55 * S(z, -.55, -1.02)) + q['front'] * S(z, -.45, -1.) * bump(x, c, 1.1)
        def gu(x, z, q=q): return .05 + .05 * bump(x, q['at'], .9)
        def tension(a, b, rng, q=q):
            c = a / 2 + q['at'] * (1 if True else 0); m = b * .52; o = []
            for p in ((.06, .06), (a - .06, .06), (.06, b - .06), (a - .06, b - .06)): o += so.fan(p, (c, m), 4, .27, .85, .022, .06, rng)
            # where the legs lie the cloth is pushed to the front and to both sides
            for x in (c - .42, c + .42): o += so.fan((x, b * .78), (x, b), 4, .42, .42, .016, .05, rng, .2)
            o += so.fan((c - .95, m), (0, m), 4, .45, .50, .018, .06, rng) + so.fan((c + .95, m), (a, m), 4, .45, .50, .018, .06, rng) + so.fan((c, m + .1), (c, b), 2, .2, .8, .02, .07, rng)
            return o
        # its middle: the crown stands .05 over the number, the place of the hips .03 under it
        F = O * Frame((i * STEP, TOP - .10 - sy / 2, (REACH - EDGE + .43) / 2), (0, i * .012, 0)); F = Bent(F, lambda x, y, z, q=q: push(0 * x, -(.035 + q['front']) * bump(x, q['at'], 1.0) * S(z, -.1, -1.) * S(y, -.3, .2) + .018 * np.sin(x * 2.2 + i * 2), -.035 * bump(x, q['at'], .9) * S(z, -.4, -1.))); g += cushion(p, 'Seat%d' % i, F, sx, sy, sz, 'couch_seat', crown=.17, corner=.15, bulge=.06, low=(10, 15, 4), sag=sag, gu=gu, gv=.03, out=.06, inn=.022, tension=tension, seed=10 + i, firsts=firsts, pipe=.045, pipe_look='couch_cord', dens=1.25, sdens=.95, strip_look='couch_side', sides=.62, back_pipe=.12, edge_low=1)
    # ── the backs: leaned into in different places
    lean = {-1: (.25, .15, .06, .03), 0: (-.05, .17, -.02, -.02), 1: (-.2, .13, .04, -.05)}
    for i in (-1, 0, 1):
        c, d, low, roll = lean[i]; sx, sy, sz = STEP - .09, .52, 1.8
        def sag(x, z, c=c, d=d): return d * bump(x, c, .95) * bump(z, -.1, .75) + .10 * np.exp(-np.hypot(x, z) / .13) + .05 * S(z, .3, .9) * bump(x, c, 1.4)
        def tension(a, b, rng, c=c, i=i):
            m = (a / 2, b / 2); o = []
            if i != 1: o += so.fan(m, (a, b * .3), 9, 2 * PI / 9, .38, .015, .05, rng)
            for p in ((.08, .08), (a - .08, .08), (.08, b - .08), (a - .08, b - .08)): o += so.fan(p, m, 4, .26, .85, .022, .06, rng)
            # it hangs: long soft folds above its lower edge, where all of it has slid down to
            return o + [([(a * u + rng.normal(0, .05), .18 + .1 * rng.random()), (a * (u + .10), .11 + .06 * rng.random()), (a * (u + .2), .2 + .12 * rng.random())], .022, .07) for u in (.12, .34, .55, .7)]
        F = O * Frame((i * STEP, TOP + .93 - low * .5, REACH + .33), (.12, 0, roll * .6)) * Frame((0, 0, 0), R=np.array([[-1, 0, 0], [0, 0, -1], [0, -1, 0]], float).T); F = Bent(F, lambda x, y, z, c=c, low=low, i=i: push(.03 * x * S(z, -.2, .9), .05 * bump(x, c, 1.) * S(z, -.3, -.9), (.05 + abs(low)) * bump(x, c + .1, .95) * S(z, 0, -.9) + .02 * np.sin(x * 2 + i))); g += cushion(p, 'Back%d' % i, F, sx, sy, sz, 'couch_back', crown=.23, corner=.2, bulge=.075, low=(10, 14, 4), sag=sag, gu=.05, gv=.06, out=.07, inn=.03, tension=tension, seed=20 + i, firsts=firsts, pipe=.045, pipe_look='couch_cord', dens=1.05, sdens=.75, strip_look='couch_side', sides=.98, back_pipe=.1, power=2.6)
        # a covered button pulls it in at the middle
        k = next(q for q in g if q.name == 'Back%dFace' % i); at = k.P[k.P.shape[0] // 2, k.P.shape[1] // 2]
        if i != 1: g.append(button(p, 'Button%d' % i, Frame(at, R=F.R), .115, 'couch_cord', 'Button-1' if i == 0 else None, .06))
    # ── the arms
    for side in (-1, 1):
        L = so.path([(side * x, y) for x, y in ARM_LINE][::side], 120); z = np.linspace(2.12, -.57, 84); P = np.stack([np.stack([L[:, 0] + side * ARM, L[:, 1] + arm_top(a, side) * S(L[:, 1], 1.5, 2.3), np.full(120, a)], 1) for a in z]); up = S(L[:, 1], 1.5, 2.2)[None] * np.ones((84, 1)); far = np.linspace(0, 1, 84)[:, None]
        P = so.folds(P, .04, .04 + .04 * up, .03 + .02 * (1 - up), .014, seed=40 + side); rng = np.random.default_rng(40 + side); l = so.lengths(P)[0]; b = so.lengths(P)[1][-1]; o = []
        for j in (24, 95): o += so.pucker((l[j], .05), (l[j], b - .05), (1 if j < 60 else -1, 0), .26, .34, .018, .05, rng)   # gathered under the roll
        o += so.pucker((l[20], b), (l[100], b), (0, -1), .13, .26, .012, .032, rng) + so.pucker((l[3], b), (l[20], b), (0, -1), .3, .3, .01, .04, rng) + so.pucker((l[100], b), (l[116], b), (0, -1), .3, .3, .01, .04, rng) + [([(l[50], b * .45), (l[58], b * .5), (l[66], b * .44)], .014, .06), ([(l[48], b * .62), (l[57], b * .68), (l[69], b * .63)], .016, .06)]; P = so.creases(P, o, most=.03); g.append(Grid(p, 'Arm%d' % side, O(P), 7, [0, 6, 22, 30, 36, 42, 48, 54, 60, 66, 72, 78, 84, 90, 98, 113, 119], 'couch_arm', dens=1.05 if side < 0 else .8, soft=(2, 1.2), info=dict(side=side)))
        E = P[-1]; core = np.stack([np.full(120, side * ARM), np.clip(E[:, 1] - .05, .25, 1.9), np.full(120, z[-1])], 1); g.append(disc(p, 'ArmEnd%d' % side, O(E), O(core), 'couch_end', (0, 0, -1), puff=.055, cols=[0, 6, 22, 30, 36, 42, 48, 54, 60, 66, 72, 78, 84, 90, 98, 113, 119], dens=1.05, wr=.03, seed=3))
        t = chord(E, [0, 6, 22, 30, 36, 42, 48, 54, 60, 66, 72, 78, 84, 90, 98, 113, 119]) + (E - core) / np.maximum(np.linalg.norm(E - core, axis=1, keepdims=True), 1e-6) * .012; g += cord(p, 'ArmCord%d' % side, O(t + np.array([0, 0, -.012])), .045, 'couch_cord', firsts, away=(E - core) / np.maximum(np.linalg.norm(E - core, axis=1, keepdims=True), 1e-6) + np.array([0, 0, -1.]), step=.24)
        g.append(button(p, 'ArmButton%d' % side, O * Frame((side * ARM, 1.89, z[-1] - .06), (-PI / 2, 0, 0)), .115, 'couch_cord', 'Button-1'))
        E = P[0]; core = np.stack([np.full(120, side * ARM), np.clip(E[:, 1] - .05, .25, 1.9), np.full(120, z[0])], 1); g.append(disc(p, 'ArmBack%d' % side, O(E), O(core), 'couch_plain', (0, 0, 1), puff=.02, rings=3, low=[0, 23], cols=[0, 6, 22, 30, 36, 42, 48, 54, 60, 66, 72, 78, 84, 90, 98, 113, 119], dens=.4))
    # ── the back: over the roll and down behind
    L = so.path([(2.05, .25), (2.10, .9), (2.15, 1.7), (2.19, 2.4), (2.27, 2.68), (2.285, 2.92), (2.19, 3.11), (2.0, 3.19), (1.80, 3.13), (1.69, 2.95), (1.65, 2.7), (1.60, 2.2), (1.54, 1.5), (1.50, .70)], 110); X = np.linspace(-5.16, 5.16, 170); drop = .26 * (1 - np.sqrt(np.clip(1 - np.clip((np.abs(X) - 4.88) / .29, 0, 1) ** 2, 0, 1))) + .035 * so.line(X, .35, 4) + .03 * (bump(X, -3, .8) + bump(X, 3.1, .8))
    P = np.stack([np.stack([X, np.full(170, y) - drop * S(y, 2.2, 3.1), np.full(170, z)], 1) for z, y in L]); up = S(L[:, 1], 2.3, 3.)[:, None] * np.ones(170); P = so.folds(P, .02 + .03 * up, .03, .035, .015, step=.16, seed=50, spare=.35); g.append(Grid(p, 'Rear', O(P), [0, 22, 41, 49, 55, 60, 65, 70, 76, 88, 109], [0, 1, 3, 5, 8, 20, 35, 50, 67, 84, 102, 119, 134, 149, 161, 164, 166, 168, 169], 'couch_rear', dens=.62, soft=(1.2, 1)))
    for side in (-1, 1): E = P[:, 0 if side < 0 else -1]; core = np.stack([np.full(110, E[0, 0]), np.clip(E[:, 1] - .12, .7, 2.72), np.full(110, 1.97)], 1); g.append(disc(p, 'RearEnd%d' % side, O(E), O(core), 'couch_plain', (side, 0, 0), puff=.04, low=[0, 10, 23], cols=[0, 22, 41, 49, 55, 60, 65, 70, 76, 88, 109], dens=.5))
    E = P[int(np.argmin(np.abs(L[:60, 1] - 2.42)))]; g += cord(p, 'RearCord', O(E + np.array([0, 0, .012])), .04, 'couch_cord', firsts, away=np.tile([0, .1, 1.], (170, 1)), step=.8, n=2)
    # ── the rail under the seats, and the feet
    y = np.linspace(.79, .25, 20); X = np.linspace(-INNER / 2 - .02, INNER / 2 + .02, 160); P = np.stack([np.stack([X, np.full(160, a), np.full(160, -.50 - .035 * np.sin(PI * (a - .25) / .54) ** .7)], 1) for a in y]); P = facing(P, (0, 0, -1)); P = so.folds(P, .03, .02, .02, .01, seed=60); P = so.creases(P, so.pucker((0, .54), (INNER, .54), (0, -1), .3, .2, .012, .04, np.random.default_rng(6))); g.append(Grid(p, 'Rail', O(P), 4, 12, 'couch_side', dens=.8, soft=(1, 2)))
    for n, (x, z) in enumerate([(-1, -.32), (1, -.32), (-1, 1.86), (1, 1.86)]): g.append(turned(p, 'Foot%d' % n, O * Frame((x * (INNER / 2 + .42), 0, z)), [(.15, .30), (.165, .24), (.15, .17), (.115, .06), (.105, 0)], 'wood', n=9, rows=[0, 6, 14, 23], twin='Foot0' if n else None, dens=.9))
    return g
