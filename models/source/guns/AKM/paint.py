"""paint.py: what every part of the AKM is made of. Shared with its family: ak.steel, ak.wood, ak.receiver_paint ... Colours linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, ak, gun
from ak import steel, wood, L, A, S, nz, mix, UP, FRONT, BACK, RIGHT, LEFT, BARE, BORE
FLAT = dict(ak.FLAT, wood=(.20, .07, .012, 0, .4), woodtop=(.24, .09, .015, 0, .4), woodend=(.1, .03, .008, 0, .4), stock=(.25, .10, .023, 0, .4), stockend=(.1, .04, .01, 0, .4), grip=(.17, .045, .013, 0, .3), gripfoot=(.17, .045, .013, 0, .3), mag=(.1, .09, .07, .6, .4), swivel=(.15, .14, .11, .7, .4))
from ak import figured, bare_steel, through
HONEY = [(q, (c[0] * 1.03, c[1] * .95, c[2] * .78)) for q, c in ak.HONEY]
HANDS = [((0, 0, -.03), .19), ((0, 1.80, .40), .26), ((.22, .95, .57), .07), ((0, -.62, .48), .13), ((.105, .70, .42), .06)]
dark = lambda seed, c, rough=.40, wear=1.0, **kw: (lambda g, k: steel(g, k, seed, c, rough, wear, **kw))

LEAF_AT = (0, 1.330, gun.LEAF[3]); WHERE, NUM = ak.numbers(LEAF_AT)
def leaf(g, k): m = steel(g, k, 71, (.052, .054, .060), .42, .8, matte=.4, scratches=10); q = mk.on(NUM, WHERE)(g, k); su.engrave(m, g, k, q, .0014, .1); su.fill(m, g, k, q, (.66, .64, .57), .12); return m
def notch(g, k): m = steel(g, k, 72, (.058, .060, .066), .46, .95, matte=.5, scratches=6); return m
def slider(g, k):
    m = steel(g, k, 73, (.105, .108, .116), .34, 1.1, matte=.1, scratches=10); p, n = g.P[k], g.N[k]; r = S(np.abs(p[:, 0]), .072, .078); t = np.abs(su.frac(p[:, 1] / .0075) - .5) * 2; m.c = m.c * (1 - .5 * r * S(t, .55, .9))[:, None]; m.h -= (.0010 * r * S(t, .5, .95)).astype(np.float32); return m
FRONT_ = (.143, .134, .113)                              # the bare warm gray steel of everything before the wood
_tube, _gas, _brake = bare_steel(74, FRONT_, .22), bare_steel(76, FRONT_, .26, .46), bare_steel(78, (.165, .152, .125), .16, .44)
def tube(g, k): m = _tube(g, k); p = g.P[k]; d = np.min([np.hypot(p[:, 1] - y, 0 * p[:, 0]) for y in (2.390, 2.480, 2.570)], 0); su.soot(m, p, .50 * (1 - S(d, .012, .050)) * S(np.abs(p[:, 0]), .045, .062) * (.8 + .4 * nz(p, 18, 3, 75))); return m
def gasblock(g, k): m = _gas(g, k); p = g.P[k]; su.soot(m, p, .30 * (1 - S(p[:, 1], 2.66, 2.74)) * S(nz(p, 10, 4, 77), -.5, .7)); return m
def brake(g, k): m = _brake(g, k); p = g.P[k]; su.soot(m, p, .60 * S(p[:, 1], 3.565, 3.630) * (.75 + .5 * nz(p, 14, 4, 79))); return m
def post(g, k):
    """Its tip is rubbed: it has to stand out in the notch, aimed."""
    m = steel(g, k, 69, (.060, .058, .054), .5, .8, matte=.5, metal=.8); t = S(g.P[k][:, 2], .745, .775); m.c = mix(m.c, (.235, .222, .190), .85 * t); m.m = mix(m.m, .55, t); m.r = mix(m.r, .48, t); return m
def crown(g, k): m = su.cutout(g, k, 80); su.soot(m, g.P[k], .62 + .3 * nz(g.P[k], 22, 3, 81)); return m
def brakein(g, k): m = su.Mat(len(k), (.050, .046, .042), .7, .62); p = g.P[k]; m.c *= (1 + .3 * nz(p, 24, 4, 82))[:, None]; m.c *= (1 - .75 * S(3.60 - p[:, 1], .0, .10))[:, None]; return m
plate = bare_steel(83, (.150, .136, .104), .30, .42, (1, 0, .3), scratches=60, rusty=.35, plum=.4)
rod = bare_steel(84, (.170, .154, .118), .14, .36)
def stockend(g, k): m = su.end_grain(g, k, 24); m.c = m.c * A((.62, .46, .30)); return m
sm = lambda x, a, b: S(x, a, b)
def low_ends(p): return .95 * np.maximum(1 - S(p[:, 1], 1.345, 1.42), S(p[:, 1], 2.150, 2.235)) + .55 * (1 - S(p[:, 2], .318, .350)) * S(p[:, 1], 1.50, 1.60) + .60 * S(p[:, 2], .555, .590)
def top_ends(p): return .85 * np.maximum(1 - S(p[:, 1], 1.555, 1.62), S(p[:, 1], 2.135, 2.205)) + .55 * (1 - S(p[:, 2], .600, .640))
def bulge(p): return .85 * (1 - S(p[:, 1], 1.50, 1.62))                                              # behind its swelling the lower guard is redder
def butt_ends(p): return .80 * np.maximum(1 - S(p[:, 1], -1.522, -1.475), S(p[:, 1], -.330, -.262)) + .28 * (1 - S(p[:, 2] - (.020 + (p[:, 1] + 1.180) * -.0 ), .02, .10)) * (p[:, 1] < -1.0)
REDS = [(0.0, (.050, .0095, .0025)), (.24, (.112, .0240, .0055)), (.50, (.215, .0440, .0085)), (.76, (.300, .0740, .0140)), (1.05, (.370, .1350, .0400))]
def grip_ends(p): return .75 * S(p[:, 2], .245, .305) + .70 * (1 - S(p[:, 2], -.262, -.205))
# places where the receiver is rubbed through: before the magazine's well and over it, where it is carried; its lower back corner; round the pins
BARE_AT = [(1.100, .430, .330, .170, 1.12), (.800, .400, .240, .150, .98), (1.300, .400, .12, .24, .92), (.560, .345, .10, .075, .70), (.200, .455, .055, .050, .62), (.420, .385, .13, .040, .56), (-.110, .370, .110, .085, .68), (-.250, .420, .030, .200, .66), (.20, .312, .60, .022, .58), (.30, .522, .80, .016, .56)]
LOOKS = ak.looks(0, receiver=ak.receiver_paint(3, c=(.027, .0285, .031), wear=1.10, bare=BARE_AT, marks=(.66, .62, .52), metal=.85), cover=ak.cover_paint(5, (.046, .0475, .050), 1.0, number='0582', metal=.85, lines=1.0, bare=[(-.048, .712, .020, .022, .74), (.30, .727, .50, .008, .56)]),
    wood=figured(22, (0, 1, 0), [(q, (c[0], c[1] * .93, c[2] * .85)) for q, c in HONEY], light=1.04, bold=1.1, burnt=low_ends, red=bulge, stains=1.0), woodtop=figured(26, (0, 1, .02), HONEY, light=.95, burnt=top_ends, size=1.1), woodend=figured(22, FRONT, light=.45, pale=0), woodslot=figured(23, FRONT, light=.30, pale=0, dents=3), stock=figured(20, (0, 1, .16), HONEY, bold=1.0, size=1.3, burnt=butt_ends, dents=22, gloss=.43), stockend=stockend,
    grip=figured(31, (0, .25, .97), REDS, light=.88, bold=.8, stains=.9, burnt=grip_ends, gloss=.27, raw=(.330, .140, .055), dents=10), gripfoot=figured(31, (0, .25, .97), REDS, .72, bold=.6, gloss=.30, raw=(.330, .140, .055), dents=4),
    mag=ak.mag_paint(41, (.092, .0830, .0650), **{q: v for q, v in gun.MAG.items() if q != 'wide'}, metal=.62, rough=.45), lips=bare_steel(42, (.17, .155, .12), .2), magfoot=bare_steel(43, (.115, .103, .077), .30, .46),
    selector=bare_steel(14, (.170, .155, .122), .36, .38), pin=bare_steel(12, (.200, .184, .145), .12, .36, scratches=6), rivet=bare_steel(11, (.165, .150, .118), .28, .40, scratches=0), guardstrap=bare_steel(15, (.100, .092, .072), .58, .42), catch=bare_steel(16, (.120, .110, .086), .50, .42), trigger=bare_steel(18, (.180, .165, .130), .28, .36, UP), button=bare_steel(13, (.170, .155, .122), .25), trunnion=dark(17, (.030, .031, .033), .5, .6),
    block=bare_steel(61, (.092, .085, .070), .48, .46), barrel=bare_steel(62, FRONT_, .24, .38), lever=bare_steel(63, (.170, .155, .122), .26, .38), gastube=tube, vent=L('dark'), gasblock=gasblock, rod=rod, cap=bare_steel(64, (.165, .148, .112), .30, .40), loop=bare_steel(65, (.200, .184, .145), .14, .36), swivel=bare_steel(85, (.150, .136, .104), .42, .42), brake=brake, brakein=brakein, crown=crown,
    tang=bare_steel(66, (.108, .101, .085), .40, .42), screw=bare_steel(45, (.190, .174, .136), .2, .36, scratches=4), plate=plate, door=plate, leaf=leaf, notch=notch, slider=slider, fsight=bare_steel(67, FRONT_, .30, .45), ear=bare_steel(68, FRONT_, .32, .46), post=post)
