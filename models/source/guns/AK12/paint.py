"""paint.py: what every part of the AK-12 is made of: gray-green blackened steel and gray plastic that have seen years, pale at every edge. Shared with its family: ak.steel, ak.through. Colours linear, heights in studs."""
import math, numpy as np, surface as su, marks as mk, ak, gun
from ak import steel, through, L, A, S, nz, mix, UP, FRONT, BACK, RIGHT, LEFT, BORE, HW
f32 = np.float32; _s = ak._st
FLAT = dict(ak.FLAT, **{n: _s(q) for n, q in dict(coverfield=.03, plate=.07, block=.08, rail=.09, ring=.2, socketin=.01, catchbar=.1, plug=.12, collar=.05, brakecut=.03, nut=.1, tube=.05, butt=.02, guard=.045, guardcut=.01, gripdisc=.05, sightbase=.07, knob=.12, windowcut=.03, lever=.1, bolt=.15).items()}, stock=(.05, .052, .045, 0, .5), grip=(.028, .026, .026, 0, .6), gripfoot=(.028, .026, .026, 0, .6), mag=(.075, .075, .07, .2, .5), magfoot=(.07, .07, .066, .2, .5))
HANDS = [((0, 0, -.05), .19), ((0, 2.05, .36), .24), ((.22, .95, .57), .07), ((.105, .45, .47), .10), ((0, -1.00, .50), .16)]
PALE, WARM = A((.400, .380, .305)), A((.215, .200, .152))                # what shows at an edge, and where a flat is rubbed through

def nicks(m, g, k, seed, amount=1.0, to=PALE, rough=.42, metal=None, along=FRONT):
    """Hundreds of fine pale scratches and nicks, thickest where an edge is near: what makes the owner's gun look used."""
    p = g.P[k]; near = np.clip(g.halo[k] * 1.5, 0, 1) * S(g.ao2[k], .45, .80); a, x, h = su.frame_of(p, along); f = .62 * nz(su.V(a * 13, x * 120, h * 120), 1, 3, seed + 60, gain=.6) + .55 * nz(su.V(x * 9, a * 105, h * 60), 1, 3, seed + 64, gain=.6) + .30 * nz(p, 90, 2, seed + 65); w = nz(p, 7, 4, seed + 61); q = S(f + 1.15 * near + .30 * w, .88, 1.22) * amount; m.c = mix(m.c, to * (.78 + .3 * S(w, -.6, .6))[:, None], .72 * q); m.r = mix(m.r, rough, .6 * q)
    if metal is not None: m.m = mix(m.m, metal, q)
    shut = 1 - S(g.ao[k] + .10 * nz(p, 16, 3, seed + 66), .34, .84); m.c = mix(m.c, m.c * A((.42, .43, .36)), .80 * shut); m.r = mix(m.r, .66, .5 * shut)          # old oil and dust where nobody wipes
    e = S(g.edge[k] * (1 + .9 * nz(p, 24, 4, seed + 62)), .20, .52) * S(g.ao2[k], .40, .78) * amount; m.c = mix(m.c, to, .80 * e); m.r = mix(m.r, rough, .7 * e)
    su.line_wear(m, g, k, seed + 63, int(46 * amount), to * .85, .50, (.012, .07)); return m
def worn(seed, c, rough=.54, metal=.45, amount=1.0, bare=(), along=FRONT, dirt=.8, extra=None, flat=0, stain=.35, **kw):
    """Blackened once, now gray-green: dull, clouded with olive and with brown, rubbed through in places (bare: along, up, how long, how high, how much)."""
    c = A(c)
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = steel(g, k, seed, c, rough, .8, **{**dict(matte=.55, metal=metal, scratches=14, plum=.10, rusty=.10, dirt=dirt, clouds=0, hand=.25, along=along, to=c * 2.1, edge=.5), **kw}); cl = nz(p, (4.5, 3.0, 4.5), 4, seed + 70)
        m.c = mix(m.c, m.c * A((1.03, 1.045, .90)), S(cl, -.2, .7)); m.c = mix(m.c, m.c * A((1.22, 1.06, .86)), stain * S(-cl, .1, .8)); m.c *= (1 + .14 * nz(p, 13, 4, seed + 71))[:, None]
        if len(bare): w = np.max([a * np.exp(-(((p[:, 1] - y) / ly) ** 2 + ((p[:, 2] - z) / lz) ** 2) ** 1.4) for y, z, ly, lz, a in bare], 0); through(m, g, k, w, WARM, .46, seed + 50, 13, .85, .55, along, .5)
        if flat: through(m, g, k, flat * S(g.ao[k], .5, .9) + 0 * p[:, 0], WARM, .46, seed + 55, 11, .8, .55, along, .6)
        nicks(m, g, k, seed, amount); extra and extra(m, g, k); m.r = np.maximum(m.r, .36); return m
    return f
def plastic(seed, c, rough=.56, amount=.8, grain=.6, extra=None, dust=.5):
    """Molded, gray, a fine grain, clouded; pale nicks and scuffs at its edges, dust in its corners."""
    c = A(c)
    def f(g, k):
        p = g.P[k]; m = su.polymer(g, k, seed, tuple(c), .8, dust, grain, 14); cl = nz(p, 5, 4, seed + 80); m.c *= (1 + .16 * cl + .07 * nz(p, 26, 3, seed + 81))[:, None]; m.c = mix(m.c, c * A((1.35, 1.25, 1.02)) + .006, .45 * S(nz(p, 8, 5, seed + 82), .15, .9)); m.r = (m.r - .60 + rough).astype(f32); nicks(m, g, k, seed, amount, c * .9 + A((.150, .140, .108)), .55); extra and extra(m, g, k); m.r = np.clip(m.r, .34, 1); return m
    return f

# ── writing ──────────────────────────────────────────────────────────────────
NUM = mk.Canvas(-.20, .20, -.03, .03); mk.text(NUM, '12 04719', (0, 0), .0340, middle=True, w=.0036, unsteady=.4)
RM, LM = mk.Canvas(-.09, .09, -.13, .07), mk.Canvas(-.07, .07, -.09, .06)
def _tick(cv, c, r, deg, word, size, off, at): t = math.radians(deg); q = lambda r_: (c[0] + r_ * math.cos(t) - at[0], c[1] + r_ * math.sin(t) - at[1]); cv.stroke([q(r + .006), q(r + .022)], .0036, None, 1, True); x, y = q(r + off); mk.text(cv, word, (x, y), size, middle=True, w=.0036, unsteady=.3)
RAT, LAT = (.790, .440), (.400, .455)
for d, w in ((1.6, 'A'), (-5.6, '1')): _tick(RM, gun.SEL, .600, d, w, .036, .048, RAT)
for d, w in ((2.0, 'A'), (-11.5, '1')): _tick(LM, (0, gun.SEL[1]), .222, 180 - d, w, .034, .046, (gun.SEL[0] - LAT[0], LAT[1]))          # seen from the left the gun points the other way
def marks(m, g, k):
    q = mk.on(NUM, mk.flat((-HW, .700, .4150), LEFT))(g, k); su.engrave(m, g, k, q, .0020, .15); su.fill(m, g, k, q, (.40, .385, .32), .25)
    for cv, w in ((RM, mk.flat((HW, *RAT), RIGHT)), (LM, mk.flat((-HW, *LAT), LEFT))): q = mk.on(cv, w)(g, k); su.engrave(m, g, k, q, .0018, .1); su.fill(m, g, k, q, (.62, .60, .53), .25)
    p, n = g.P[k], g.N[k]; r, t = np.hypot(p[:, 1] - gun.SEL[0], p[:, 2] - gun.SEL[1]), np.degrees(np.arctan2(p[:, 2] - gun.SEL[1], p[:, 1] - gun.SEL[0])); arc = S(n[:, 0], .8, .95) * S(t, -9.5, -7.5) * (1 - S(t, 0, 2)) * np.clip(1.3 - np.abs(r - .565) / .020, 0, 1); line = .5 + .5 * np.sin(r * 1700 + 2 * nz(p, 9, 2, 341)); a = np.clip(arc, 0, 1) * (.4 + .6 * line); m.c = mix(m.c, WARM * 1.2, .7 * a); m.h -= (.0004 * a).astype(f32)          # what the lever has scratched on its way
    ak.welds(m, g, k, [(y, .5095) for y in (.40, .52, .64)] + [(y, .3300) for y in (.02, .155, .30, .46, .72, .84)])
    low = S(-n[:, 2], .7, .9) * S(p[:, 1], .60, .68) * (1 - S(p[:, 1], 1.17, 1.24)); through(m, g, k, .62 * low, WARM, .46, 365, 14, .85, .55)          # where magazines go in and out
LEAFCV = mk.Canvas(-.05, .05, -.16, .16)
for w, y in zip('12345', (.122, .168, .266, .312, .358)):          # one row, each with its two notches: two rows ran into each other
    mk.text(LEAFCV, w, (0, y - .22), .0340, middle=True, w=.0040, unsteady=.1)
    for q in (1, -1): LEAFCV.stroke([(q * .0215, y - .22), (q * .0330, y - .22)], .0034, None, 1, True)
def leaf(g, k): m = worn(471, (.040, .039, .032), .52, .4, .7)(g, k); q = mk.on(LEAFCV, mk.flat((0, .22, .818), UP, (0, 1, 0), depth=.004))(g, k); su.engrave(m, g, k, q, .0014, .1); su.fill(m, g, k, q, (.46, .44, .38), .12); return m
def notch(g, k): m = worn(472, (.036, .035, .030), .58, .35, .8)(g, k); return m
def post(g, k):
    """Its tip is pale: it has to be found in the notch, aimed."""
    m = worn(473, (.060, .056, .044), .5, .5, .6)(g, k); t = S(g.P[k][:, 2], .800, .826); m.c = mix(m.c, (.86, .83, .70), .95 * t); m.m *= 1 - t; m.r = mix(m.r, .55, t); return m

# ── the parts ────────────────────────────────────────────────────────────────
def spots(at, r, deep=.0022, rim=0.0, dark=(.010, .009, .008)):
    """Round things only the picture carries: a rim that stands up, a dark hollow. at: [(along, up)]."""
    def f(m, g, k):
        p, n = g.P[k], S(np.abs(g.N[k][:, 0]), .8, .95)
        for y, z in at:
            d = np.hypot(p[:, 1] - y, p[:, 2] - z)
            if rim: q = np.clip(1.25 - np.abs(d - r - rim / 2) / (rim / 2), 0, 1) * n; m.h += (deep * q).astype(f32); t = np.clip(1.2 - np.abs(d - r - rim * .5) / (rim * .45), 0, 1) * n; m.c = mix(m.c, m.c * 1.5 + .02, .5 * t); o = np.clip(1 - np.abs(d - r - rim * 1.25) / .005, 0, 1) * n; m.c *= (1 - .4 * o)[:, None]
            else: q = (1 - S(d, r * .75, r)) * n; m.h -= (deep * q).astype(f32); m.c = mix(m.c, dark, .92 * q); m.m *= 1 - q; m.r = mix(m.r, .7, q)
    return f
def guard_extra(m, g, k):
    """A seam between its halves, a dark hollow in front, two thin grooves that run along the lower one."""
    p, n = g.P[k], g.N[k]; side_ = S(np.abs(n[:, 0]), .8, .95); spots([(gun.P(1200, 0)[0], .634)], .022)(m, g, k)
    for z, a in ((.5185, 1.0), (.690, .35)): d = np.abs(p[:, 2] - z); q = np.clip(1.2 - d / .0045, 0, 1) * side_ * a; m.c *= (1 - .75 * q)[:, None]; m.h -= (.0018 * q).astype(f32)
    soot = S(p[:, 1], 2.50, 2.62); su.soot(m, p, .30 * soot * S(nz(p, 9, 4, 388), -.4, .8))
def mag_extra(m, g, k):
    """Rims round its windows, a pressed line down its front, scratches where it goes into its well."""
    p, n = g.P[k], g.N[k]; spots(gun.WINDOWS, .0335, .0026, .0125)(m, g, k); s_, q = ak.along_mag(p, gun.MAG['top'], gun.MAG['long'], gun.MAG['lean'], gun.MAG['bend']); fl = S(np.abs(n[:, 0]), .6, .9); fine = nz(su.V(s_ * 4, q * 110, p[:, 0] * 110), 1, 3, 421)
    d = np.abs(q - gun.MAG['deep'] / 2 + .030); t = np.clip(1.2 - d / .004, 0, 1) * fl * S(s_, .10, .13); m.h -= (.0018 * t).astype(f32); m.c *= (1 - .45 * t)[:, None]
    r = S(p[:, 2], .235, .305) * fl * S(fine, .10, .55); m.c = mix(m.c, (.26, .25, .22), .55 * r); m.r = mix(m.r, .42, .5 * r); m.c *= (1 + .10 * fine * fl)[:, None]
    foul = S(nz(p, (6, 4, 6), 5, 423), .25, 1.0); m.c = mix(m.c, m.c * A((.62, .58, .52)), .7 * foul)
def grip_extra(m, g, k):
    """Fine lines pressed across its flanks and its back, worn flat where the palm lies."""
    p, n = g.P[k], g.N[k]; z = p[:, 2] + .18 * p[:, 1]; w = S(np.abs(n[:, 0]), .55, .85) * S(z, -.300, -.285) * (1 - S(z, .110, .125)) * S(np.hypot(p[:, 1] - gun.P(463, 0)[0], p[:, 2] - gun.P(0, 305)[1]), .044, .050); q = np.abs(su.frac(z / .0195) - .5) * 2; t = S(q, .55, .85) * w * (1 - .6 * su.hand(g, k)); m.h -= (.0016 * t).astype(f32); m.c *= (1 - .45 * t)[:, None]
def butt_extra(m, g, k):
    """The rubber seen from behind: two grooves run down it, dust lies in every valley, its ridges are rubbed smooth and paler."""
    p, n = g.P[k], g.N[k]; back = S(-n[:, 1], .55, .85); d = np.abs(np.abs(p[:, 0]) - .036); q = np.clip(1.25 - d / .0050, 0, 1) * back; m.h -= (.0024 * q).astype(f32); m.c *= (1 - .60 * q)[:, None]
    y = np.interp(p[:, 2], (-.247, .20, .535), [gun.P(c, 0)[0] for c in (47, 37, 35)]) - p[:, 1]; low = back * (1 - S(y, -.001, .004)); high = back * S(y, .0045, .0075) * S(nz(p, 18, 4, 611), -.7, .3); m.c = mix(m.c, m.c * .62, .75 * low); m.c = mix(m.c, m.c * 1.75 + .006, .55 * high); m.r = mix(m.r, .56, .5 * high)
def sleeve(m, g, k):
    """The seam of its mold along both sides, and a scuffed top where a cheek and a sling have lain."""
    p = g.P[k]; t = S(p[:, 2], .500, .526) * S(nz(su.V(p[:, 0] * 30, p[:, 1] * 6, p[:, 2] * 30), 1, 4, 612), -.1, .7); m.c = mix(m.c, m.c * 1.45 + .004, .5 * t); m.r = mix(m.r, .46, .5 * t)
    q = np.clip(1.2 - np.abs(p[:, 2] - gun.TUBE) / .0036, 0, 1) * S(np.abs(g.N[k][:, 0]), .85, .95) * S(np.abs(p[:, 0]), .092, .095); m.h -= (.0012 * q).astype(f32); m.c *= (1 - .45 * q)[:, None]
def crown(g, k): m = su.cutout(g, k, 480); su.soot(m, g.P[k], .55 + .3 * nz(g.P[k], 22, 3, 481)); return m
def brakein(g, k): m = su.Mat(len(k), (.050, .046, .042), .6, .62); p = g.P[k]; m.c *= (1 + .3 * nz(p, 24, 4, 482))[:, None]; m.c *= (1 - .75 * S(gun.MUZ - .05 - p[:, 1], .0, .22))[:, None]; return m
def turned_lines(m, p, at, wide=.0042, deep=.0022, dark=.7):
    for y in at: q = np.clip(1.25 - np.abs(p[:, 1] - y) / wide, 0, 1); m.c *= (1 - dark * q)[:, None]; m.h -= (deep * q).astype(f32); q = np.clip(1.1 - np.abs(np.abs(p[:, 1] - y) - wide * 1.9) / (wide * .7), 0, 1); m.c = mix(m.c, m.c * 1.5 + .02, .5 * q)
def knurl(m, g, k):
    """The lock ring is cut all round for the fingers."""
    p = g.P[k]; a = np.arctan2(p[:, 0], p[:, 2] - BORE); q = S(np.abs(np.sin(a * 16)), .55, .88) * S(p[:, 1], 3.152, 3.157) * (1 - S(p[:, 1], 3.224, 3.229)); m.h -= (.0024 * (1 - q)).astype(f32) * ((p[:, 1] > 3.150) & (p[:, 1] < 3.230)); m.c = mix(m.c, m.c * 1.7 + .012, .55 * q)
def brake(m, g, k): p = g.P[k]; turned_lines(m, p, (gun.MUZ - .328, gun.MUZ - .140, gun.MUZ - .118)); su.soot(m, p, .50 * S(p[:, 1], gun.MUZ - .30, gun.MUZ) * (.55 + .7 * nz(p, 12, 4, 483)))
def dull(seed, c, r=.7):
    def f(g, k): p = g.P[k]; m = su.Mat(len(k), c, .2, r); m.c *= (1 + .3 * nz(p, 20, 4, seed))[:, None]; su.grime(m, g, k, p, .6); return m
    return f
def brass(g, k): m = su.brass(g, k, 444, .85, .25, .8); m.c *= 1.05; m.r = np.maximum(m.r, .34); m.m *= .75; return m
def nose(g, k): m = su.copper(g, k, 445, .85, .25, .8); m.r = np.maximum(m.r, .34); m.m *= .75; return m
SPOT = [(.500, .470, .09, .03, .66), (.880, .470, .05, .07, .75), (.480, .345, .22, .025, .58), (-.02, .400, .05, .09, .62), (.300, .500, .10, .03, .62)]
STEEL = (.0730, .0715, .0575)
LOOKS = ak.looks(300, receiver=worn(303, STEEL, .55, .42, 1.0, SPOT, extra=marks), cover=worn(305, (.0580, .0570, .0440), .53, .42, .95, [(.42, .637, .60, .010, .70), (-.10, .640, .08, .04, .60), (.95, .628, .22, .008, .72)]), coverfield=worn(306, (.0330, .0315, .0255), .60, .35, .5),
    plate=worn(307, (.0700, .0690, .0520), .56, .42, 1.1, [(1.16, .47, .20, .03, .60)], stain=.5), block=worn(308, (.0640, .0610, .0440), .54, .45, 1.25, stain=.6), trunnion=worn(317, (.0660, .0640, .0500), .55, .42, 1.15, stain=.5), rail=worn(309, (.0760, .0735, .0580), .54, .45, 1.45), rivet=worn(311, (.150, .140, .108), .46, .6, 1.0, scratches=0), pin=worn(312, (.175, .165, .128), .42, .65, .9, scratches=4), ring=worn(320, (.180, .168, .128), .44, .6, 1.0), socketin=dull(321, (.012, .011, .010)), catchbar=worn(322, (.120, .112, .085), .46, .55, 1.0, along=RIGHT), button=worn(313, (.160, .150, .115), .44, .6, 1.0),
    selector=worn(314, (.1180, .1130, .0820), .48, .50, 1.3, [(.115, .455, .075, .075, 1.0), (.300, .50, .12, .06, .62), (.60, .47, .10, .03, .66)]), guardstrap=worn(315, (.0660, .0640, .0480), .52, .45, 1.0), catch=worn(316, (.0880, .0840, .0620), .50, .5, 1.1), trigger=worn(318, (.120, .114, .086), .44, .55, .9, along=UP), inside=lambda g, k: ak._inside(g, k, 300),
    barrel=worn(362, (.0500, .0470, .0365), .50, .5, .9), gastube=worn(363, (.0420, .0400, .0320), .52, .5, .9), gasblock=worn(364, (.0640, .0570, .0380), .55, .42, 1.2, stain=.7), plug=worn(365, (.110, .102, .076), .46, .55, 1.0), loop=worn(366, (.170, .160, .124), .42, .65, .8), collar=worn(367, (.0420, .0400, .0310), .54, .42, 1.1, extra=knurl), brake=worn(368, (.0700, .0640, .0450), .54, .45, 1.1, extra=brake), brakecut=dull(369, (.030, .027, .023)), brakein=brakein, crown=crown, bore=L('bore'),
    nut=worn(370, (.0900, .0860, .0660), .48, .5, 1.2), tube=worn(371, (.0440, .0420, .0350), .50, .45, .9, along=FRONT), stock=plastic(372, (.0500, .0480, .0375), .56, 1.0, extra=sleeve), lever=plastic(373, (.0740, .0700, .0530), .54, 1.1), butt=plastic(374, (.0400, .0375, .0295), .74, 1.1, .3, butt_extra, dust=.9),
    grip=plastic(331, (.0370, .0330, .0300), .60, .75, .9, grip_extra), gripfoot=plastic(332, (.0370, .0330, .0300), .60, .8), gripdisc=plastic(333, (.0520, .0470, .0430), .50, .9, .2),
    guard=plastic(334, (.0455, .0445, .0340), .55, .95, .5, guard_extra), guardcut=dull(335, (.010, .0095, .0085)), bolt=worn(336, (.150, .142, .110), .45, .6, 1.0),
    mag=plastic(341, (.0800, .0775, .0700), .55, 1.0, .5, mag_extra), magfoot=plastic(343, (.0720, .0690, .0610), .56, 1.1, .5), lips=plastic(342, (.0820, .0780, .0700), .5, 1.0, .2), maginside=dull(345, (.022, .020, .018)), windowcut=dull(346, (.040, .038, .033)), case=brass, bullet=nose,
    sightbase=worn(351, (.0600, .0580, .0450), .55, .42, 1.2), ear=worn(352, (.0640, .0610, .0460), .54, .42, 1.3), knob=worn(353, (.150, .142, .110), .44, .6, 1.0), slider=worn(354, (.110, .105, .082), .46, .55, 1.1), leaf=leaf, notch=notch, fsight=worn(355, (.0600, .0560, .0410), .55, .42, 1.2), post=post)
