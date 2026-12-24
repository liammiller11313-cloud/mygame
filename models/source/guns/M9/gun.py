"""gun.py: the shape of the M9, the owner's old service pistol with its real parts on it. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 6.5 to a meter. Muzzle +Y, top +Z, right side +X. Everything below is written in the frame in which the old picture was measured (the box of the gun round 0, 1.57 long);
shape() brings it to its real length and puts it where (0, 0, 0) is the middle of the closed hand.
Body (frame, guard, catches, trigger bar) · Barrel (with its locking block, the recoil rod and spring) · Slide (safety on both sides, front sight) · SightRear · Hammer · Trigger · Grip (both panels) · Mag."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'M9', 'Pistol'

# ── the numbers everything hangs on ──────────────────────────────────────────
K, O = .898, np.array([0, -.510, -.130])             # how much smaller the real one is than the old picture's frame, and where the hand's middle lies in that
SW, SL, ST = .098, .262, .4200                       # the slide: half as wide, its lower edge, its top
FW, FT = .083, .2575                                 # the frame: half as wide, its top
BORE, RB, ROD = .3675, .0510, .226                   # heights of the barrel's and the rod's middle; the barrel
MUZZLE, FAR = .790, .325                             # the muzzle; how far the slide runs
BREECH = -.112
AIM = .4500
LEAN = math.radians(11.3); M0 = np.array([-.3895, .250]); D, F = np.array([-math.sin(LEAN), -math.cos(LEAN)]), np.array([math.cos(LEAN), -math.sin(LEAN)])
def mag_at(x, f, a): q = M0 + D * a + F * f; return np.array([x, q[0], q[1]])                    # across, toward the front, down the magazine
side = lambda s: (lambda a, b, h: np.array([s * h, a, b]))
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def arc(c, r, a0, a1, n): t = np.radians(np.linspace(a0, a1, n)); return np.stack([c[0] + r * np.cos(t), c[1] + r * np.sin(t)], 1)

# ── the frame ────────────────────────────────────────────────────────────────
STRAPS = np.array([(.170, -.310, -.660), (.050, -.2800, -.6310), (.0, -.2850, -.6370), (-.050, -.2935, -.6590), (-.100, -.3100, -.6820), (-.165, -.3270, -.7070), (-.250, -.3460, -.7390), (-.330, -.3600, -.7660), (-.4500, -.3700, -.7770), (-.4700, -.3700, -.7730), (-.4770, -.3750, -.7660)])
under = lambda y: -.055 * (y + .53)                  # the grip's lower end does not lie quite level
def well(t, more=0.0): sh.prism(t, sh.rect(.129 + more, .222 + more, .030, 3), mag_at, [(0, -.12), (0, .90)], 'well', dens=.35)
def body():
    b = sh.Obj('Body'); m = b.mark()
    P = [(-.766, .172), (-.738, .193), (-.700, .211), (-.672, FT), (.598, FT), (.598, .165), (.282, .165), (.240, .156), (.206, .142), (.182, .126), (.162, .102), (.143, .064), (.088, .064), (.071, .097), (.047, .1175), (.010, .127), (-.195, .127), (-.238, .115), (-.264, .086), (-.275, .042), (-.268, -.004), (-.245, -.040), (-.262, -.070), (-.345, -.076), (-.385, -.030), (-.600, -.030), (-.620, .000), (-.6180, .050), (-.6320, .098), (-.6670, .133), (-.7090, .156)][::-1]
    r = [.0085, .012, .02, .012, .010, .014, .03, .03, .03, .03, .03, .014, .014, .03, .03, .03, .03, .03, .03, .03, .03, .02, .012, .02, .014, .014, .02, .04, .04, .04, .03][::-1]
    sh.prism(b, sh.rounded(P, r, 3), sh.through('x'), sh.soft_edge(-FW, FW, .0070), 'frame', longest=.55, dens=1.1, side_dens=.9)
    cut = lambda *q: sh.carve(b, tool(*q), m)
    cut(lambda t: sh.box(t, (-.0575, -.300, .196), (.0575, .180, .40), 'inside', .003, 'z', seg=1, dens=.4)); cut(lambda t: sh.box(t, (-.0490, .150, ROD), (.0490, .70, .40), 'inside', .001, 'z', seg=1, dens=.4))
    cut(lambda t: sh.turned(t, [(.10, .0505), (.70, .0505)], 'inside', (0, 0, ROD), FRONT, 18, dens=.4)); cut(lambda t: well(t, .008)); cut(lambda t: sh.box(t, (-.0245, -.90, .1770), (.0245, -.555, .40), 'inside', .004, 'z', seg=1, dens=.5))
    m = b.mark(); G = []
    for z, f, q in STRAPS: L = sh.rect(.1585, f - q, .046, 3, (0, (f + q) / 2)); G.append([(x, y, z + (under(y) if z < -.40 else 0)) for x, y in L])
    n = len(G[0]); I = sh.grid(b, G, 'strap', dens=.95); sh.cap(b, I[-1], 'strap', DOWN, .7); sh.cap(b, I[0], 'strap', UP, .2); sh.carve(b, tool(well), m)
    # the guard: from the web in front down to its square corner, and back into the front strap
    p = [(.120, .098), (.1130, .058), (.1090, .015), (.1065, -.022), (.0960, -.0475), (.0660, -.0630), (.0100, -.0735), (-.050, -.0795), (-.100, -.0815), (-.150, -.0785), (-.190, -.0710), (-.232, -.0620), (-.278, -.0580), (-.335, -.0640)]; k = 20; t = sh.by_turn(p, k, .7); q = sh.spline(p, t=t)
    sh.sweep(b, q, np.interp(t, [0, .12, .3, .6, .9, 1], [.080, .050, .045, .045, .050, .055]), np.interp(t, [0, .12, .26, .36, .70, .88, 1], [.027, .0165, .0145, .0120, .0120, .0165, .024]), .0060, 'guard', dens=1.0, crown=.0015)
    for q in (1, -1):                                                                                                                  # the rails the slide runs on: without them one sees daylight between slide and frame
        for x0, x1, y0, y1, z0 in ((.0270, .0600, -.6465, -.4965, .2480), (.0405, .0600, -.270, .145, .2480), (.0435, .0530, .145, .592, .2545)):
            u, v = min(q * x0, q * x1), max(q * x0, q * x1); zt = .2617 if y1 > .5 else .2634;                       # in front they stay under the bridge that runs over them
            sh.prism(b, np.array([(u, z0), (v, z0), (v, zt), (u, zt)]), sh.through('y'), [(0, y0), (0, y1)], 'inside', dens=.5)
    fittings(b); return b

def fittings(b):
    # left: the slide catch, the takedown lever, the magazine's button
    f = side(-1); sh.prism(b, sh.rounded([(-.337, .2330), (-.243, .2290), (-.228, .2010), (-.100, .2000), (-.084, .2150), (-.084, .2560), (-.337, .2560)], (.006, .010, .012, .010, .014, .004, .006), 2), f, [(0, FW - .004), (0, FW + .0085), (.0030, FW + .0115)], 'lever', caps=(False, True), dens=1.4)
    sh.serrations(b, lambda a, z, h: np.array([-(FW + .0110 + h), -.3340 + a, .2350 + z]), .072, .0190, 5, 'lever', .0085, dens=1.2); sh.turned(b, [(.004, .0130), (.0140, .0130), (.0158, .0110)], 'pin', (-FW, -.107, .2290), LEFT, 12, caps=(False, True), dens=1.2)
    c = (.078, .2150); sh.turned(b, [(-.004, .0320), (.0085, .0320), (.0115, .0290)], 'lever', (-FW, *c), LEFT, 20, caps=(False, True), dens=1.3); sh.prism(b, sh.rounded([(-.032, .2235), (.085, .2185), (.085, .2470), (-.032, .2470)], (.006, .002, .002, .006), 2), f, [(0, FW - .004), (0, FW + .0100), (.003, FW + .0130)], 'lever', caps=(False, True), dens=1.4); sh.plate(b, sh.stadium((-.022, .2355), (.026, .2350), .0040, 3), f, [(0, FW + .0120), (.0014, FW + .0165)], 'steelbar', 1.2)
    sh.pin(b, (-FW, .1080, .1790), LEFT, .0135, .0085, seg=10, pid='steelbar')
    b_ = (-.2985, -.0170); sh.turned(b, [(-.006, .0400), (.0030, .0400), (.0055, .0370)], 'boss', (-FW, *b_), LEFT, 20, caps=(False, True), dens=1.2)                 # the ring the magazine's button stands in
    for s, r in ((-1, .0230), (1, .0165)): sh.turned(b, [(-.006, r), (.0135 if s < 0 else .0055, r), (.0165 if s < 0 else .0075, r - .004)], 'button', (s * FW, *b_), (s, 0, 0), 14, caps=(False, True), dens=1.3)
    # right: the takedown lever's button, the trigger bar that runs back outside the frame
    sh.turned(b, [(-.004, .0190), (.0030, .0190), (.0045, .0175)], 'lever', (FW, *c), RIGHT, 14, caps=(False, True)); sh.turned(b, [(.002, .0125), (.0095, .0125), (.0115, .0100)], 'button', (FW, *c), RIGHT, 12, caps=(False, True), dens=1.3)
    L = [(-.150, .1500), (-.128, .1580), (-.130, .1760), (-.185, .1880), (-.290, .2175), (-.560, .2210), (-.590, .2160), (-.590, .2020), (-.560, .1970), (-.440, .1965), (-.290, .1960), (-.200, .1660)][::-1]; sh.prism(b, sh.rounded(L, .006, 2), side(1), [(0, FW - .003), (0, FW + .0065), (.0022, FW + .0085)], 'bar', caps=(False, True), dens=1.2)
    T = sh.Twins()
    for s in (1, -1):
        for y, z, r in ((-.608, .2060 if s < 0 else .1790, .0125), (-.090, .1720, .0125)):
            if (s, y) != (1, -.090):
                with T: sh.pin(b, (s * FW, y, z), (s, 0, 0), r, .0045, seg=12)

# ── the barrel ───────────────────────────────────────────────────────────────
def barrel():
    r = sh.Obj('Barrel', at=(0, BREECH, BORE)); c = (0, 0, BORE)
    sh.turned(r, [(-.028, .0535), (-BREECH - .012, .0535), (-BREECH - .009, .0520)], 'chamber', c, BACK, 24, bore=[(-BREECH - .009, .0390), (-BREECH - .014, .0355), (-BREECH - .16, .0350)], bore_pid='chamberbore', dens=1.1, caps=(True, True), mouth_pid='breech')
    sh.turned(r, [(.028, .0500), (.034, RB), (MUZZLE - .005, RB), (MUZZLE, .0465)], 'barrel', c, FRONT, 28, bore=[(MUZZLE, .0365), (MUZZLE - .006, .0325), (MUZZLE - .20, .0320)], mouth_pid='crown', caps=(False, True), dens=1.0, split=1)
    sh.prism(r, sh.rounded([(BREECH + .010, .3290), (BREECH + .010, .300), (BREECH + .040, .262), (.060, .262), (.074, .300), (.074, .3290)], (0, .004, .01, .01, .008, 0), 1), sh.through('x'), sh.soft_edge(-.040, .040, .004, seg=1), 'block', dens=.8)
    sh.prism(r, sh.rounded([(-.050, .268), (.040, .268), (.052, .300), (.040, .3240), (-.050, .3240), (-.060, .300)], .006, 1), sh.through('x'), sh.soft_edge(-.0635, .0635, .004, seg=1), 'block', dens=1.0)          # the locking block with its two wings
    c = (0, 0, ROD); sh.turned(r, [(.050, .0400), (.058, .0400), (.060, .0215), (.727, .0215), (.7345, .0205), (.7385, .0165)], 'rod', c, FRONT, 12, bore=[(.7385, .0100), (.733, .0090)], bore_pid='slot', dens=.6, caps=(True, True)); sh.turned(r, [(.057, .0325), (.236, .0325)], 'spring', c, FRONT, 14, dens=.8); return r

# ── the slide ────────────────────────────────────────────────────────────────
def slide():
    s = sh.Obj('Slide', at=(0, BREECH, BORE), slides=BACK, far=FAR); m = s.mark(); P = [(-SW, SL), (SW, SL), (SW, .3500), (.0845, .3820), (.0620, .4090), (.0420, ST), (-.0420, ST), (-.0620, .4090), (-.0845, .3820), (-SW, .3500)]
    sh.prism(s, sh.rounded(P, (.006, .006, .022, .02, .02, .02, .02, .02, .02, .022), 2), sh.through('y'), [(.0025, -.6480), (0, -.6455), (0, .7230), (.0030, .7295), (.0090, .7325)], 'slide', longest=.30, side_dens=1.15, dens=.9)
    cut = lambda *q: sh.carve(s, tool(*q), m)
    cut(lambda t: sh.prism(t, sh.rounded([(-.720, .2860), (-.6480, .3220), (-.5430, .4190), (-.5390, .47), (-.720, .47)], (0, .010, 0, 0, 0), 3), sh.through('x'), [(0, -.2), (0, .2)], 'slide', dens=1.2))
    W = [(BREECH + .008, .47), (BREECH + .008, .392), (BREECH + .015, .356), (BREECH + .034, .3440), (.010, .3440), (.034, .3530), (.525, .3530), (.568, .3600), (.610, .3850), (.638, .47)]
    cut(lambda t: sh.prism(t, sh.rounded(W, (0, .02, .02, .02, .01, .01, .03, .03, .03, 0), 4), sh.through('x'), [(0, -.2), (0, .2)], 'slidecut', dens=1.0))
    cut(lambda t: sh.box(t, (-.0660, BREECH, .18), (.0660, .5990, .47), 'channel', .002, 'z', seg=1, dens=.6)); cut(lambda t: sh.turned(t, [(.50, .0560), (.724, .0560), (.7332, .0595)], 'channel', (0, 0, BORE), FRONT, 24, dens=.5)); cut(lambda t: sh.box(t, (-.0460, -.500, .18), (.0460, BREECH + .010, .3390), 'channel', .003, 'y', seg=1, dens=.4)); cut(lambda t: sh.box(t, (-.0245, -.80, .17), (.0245, -.538, .3480), 'channel', .003, 'y', seg=1, dens=.9)); cut(lambda t: sh.box(t, (-.0245, -.560, .17), (.0245, -.490, .2640), 'channel', .001, 'y', seg=1, dens=.4))
    cut(lambda t: sh.box(t, (-.0625, -.80, .16), (.0625, -.106, .2642), 'channel', .001, 'y', seg=1, dens=.4))                                   # room for the rails
    cut(lambda t: sh.box(t, (-.090, -.5040, .4085), (.090, -.4360, .47), 'dovetail', .001, 'x', seg=1, dens=1.2))                                  # the groove the rear sight is driven into
    def windows(t):                                                                                                                     # under the safety's wing: a pocket with the red dot in it
        for q in (1, -1): sh.prism(t, sh.rounded([(-.5050, .3560), (-.4980, .3300), (-.4660, .2880), (-.4300, .2880), (-.3950, .3300), (-.3850, .3560)], (.002, .010, .012, .012, .010, .002), 2), sh.through('x'), [(0, min(q * (SW - .0070), q * .14)), (0, max(q * (SW - .0070), q * .14))], 'recess', dens=1.1)
    cut(windows); sh.turned(s, [(-.002, .0125), (.0080, .0125), (.0100, .0100)], 'firingpin', (0, -.5380, .3290), BACK, 12, caps=(False, True), dens=1.4)
    # under the bridge: the round housing that closes the recoil spring in
    sh.turned(s, [(.5995, .0445), (.6020, .0475), (.7260, .0475), (.7310, .0435)], 'housing', (0, 0, ROD), FRONT, 20, bore=[(.7310, .0262), (.7250, .0245), (.640, .0245)], dens=.9); sh.box(s, (-.0400, .6010, ROD + .012), (.0400, .7285, SL + .006), 'housing', .002, 'z', seg=1, dens=.7)
    # the front sight, one with the slide, a white dot on its back
    sh.prism(s, sh.rounded([(.6240, .398), (.6490, .4510), (.7000, .4560), (.7200, .4440), (.7290, .398)], (0, .004, .012, .014, 0), 3), sh.through('x'), sh.soft_edge(-.0135, .0135, .0030, seg=1), 'sight', dens=1.1); n = np.array([0, -.053, .025]); n /= np.linalg.norm(n); sh.plate(s, sh.circle(.0092, 10), sh.look_frame((0, .6405, .4340), n), [(0, -.001), (.0006, .0010)], 'dot', 2.0)
    for q in (1, -1):
        sh.serrations(s, lambda a, z, h: np.array([q * (SW + h), -.3560 + a, .2680 + z]), .285, .0750 if q < 0 else .0450, 13, 'serr', .0058, lean=.012, dens=1.1)
        safety(s, q)
    sh.prism(s, sh.rounded([(-.300, .3215), (BREECH - .006, .3190), (BREECH - .006, .3390), (-.300, .3380)], (.006, .003, .003, .006), 2), side(1), [(0, SW - .004), (0, SW + .0020), (.0018, SW + .0038)], 'extractor', caps=(False, True), dens=1.3); sh.pin(s, (SW + .0035, -.262, .3297), RIGHT, .0055, .0016, seg=8); return s
def safety(s, q):
    """The lever: a drum through the slide's end, and a wing that points forward: up, and the red dot under it shows: ready."""
    y, z = -.5120, .3790; f = side(q); sh.turned(s, [(-.052, .0340), (.0085, .0340), (.0120, .0305)], 'safety', (q * SW, y, z), (q, 0, 0), 22, caps=(False, True), dens=1.3); sh.plate(s, sh.circle(.0120, 9), sh.look_frame((q * (SW + .0120), y, z), (q, 0, 0)), [(0, -.001), (.0012, .0016)], 'pin', 1.2)
    L = sh.rounded([(-.5120, .3470), (-.4600, .3610), (-.4100, .3560), (-.3760, .3580), (-.3760, .3860), (-.4100, .3920), (-.4600, .3950), (-.5120, .4100)], (.004, .02, .02, .011, .011, .02, .02, .004), 3); sh.prism(s, L, f, [(0, SW - .042), (0, SW + .0095), (.0036, SW + .0130)], 'safety', caps=(False, True), dens=1.4)
    sh.serrations(s, lambda a, b, h: f(-.4080 + a, .3600 + b, SW + .0125 + h), .027, .0230, 3, 'safety', .0055, dens=1.2)
    sh.plate(s, sh.circle(.0115, 13), sh.look_frame((q * (SW - .0070), -.4480, .3080), (q, 0, 0)), [(0, -.001), (.0008, .0012)], 'reddot', 2.0)

def sight_rear():
    s = sh.Obj('SightRear', at=(0, BREECH, BORE), slides=BACK, far=FAR); y0, y1 = -.4980, -.4420; L = [(-.0600, .4070), (.0600, .4070), (.0545, .4350), (.0480, .4445), (.0140, .4445), (.0140, .4245), (-.0140, .4245), (-.0140, .4445), (-.0480, .4445), (-.0545, .4350)]
    sh.prism(s, sh.rounded(L, (0, 0, .004, .006, .002, .002, .002, .002, .006, .004), 2), sh.through('y'), sh.soft_edge(y0, y1, .0028, seg=1), 'sight', dens=1.5)
    for x in (-.0330, .0330): sh.plate(s, sh.circle(.0092, 10), sh.look_frame((x, y0, .4325), BACK), [(0, -.001), (.0006, .0010)], 'dot', 2.0)
    return s

# ── the small moving ones ────────────────────────────────────────────────────
PIV, HC, HR = np.array([-.6100, .2050]), np.array([-.6740, .2590]), .0315
def hammer():
    o = sh.Obj('Hammer', at=(0, *PIV), turns=RIGHT, degrees=34, rest='down'); d = PIV - HC; a = math.degrees(math.atan2(d[1], d[0])); L = np.r_[arc(HC, HR, a + 30, a + 330, 23), arc(PIV, .0190, a - 90, a + 90, 5)]
    sh.prism(o, L, sh.through('x'), sh.soft_edge(-.0205, .0205, .0040), 'hammer', [sh.Hole(sh.circle(.0150, 14) + HC, .0025, dens=.8)], 1.4); return o
def trigger():
    o = sh.Obj('Trigger', at=(0, -.168, .160), turns=RIGHT, degrees=-13); p = [(-.173, .170), (-.1735, .115), (-.1660, .066), (-.1460, .0230), (-.1200, -.0050), (-.0920, -.0220), (-.0720, -.0290)]; k = 10; q = sh.spline(p, k); s = np.linspace(0, 1, k)
    sh.sweep(o, q, np.interp(s, [0, .4, .85, 1], [.0260, .0270, .0265, .0190]), np.interp(s, [0, .2, .55, .85, 1], [.0260, .0225, .0150, .0085, .0055]), .0050, 'trigger', dens=1.3, crown=.0022); return o

PANEL = [(-.2870, .1620), (-.3020, .1050), (-.3230, .0480), (-.3440, .0180), (-.3480, -.0350), (-.3440, -.0620), (-.3620, -.1100), (-.3830, -.2000), (-.4080, -.3050), (-.4320, -.4080), (-.6830, -.3980), (-.6480, -.3000), (-.6200, -.2150), (-.5850, -.1050), (-.5600, -.0250), (-.5430, .0500), (-.5380, .1050), (-.4700, .1700), (-.4200, .1890), (-.3400, .1880)]
ROUND = (.024, .05, .03, .024, .024, .024, .05, .1, .1, .024, .024, .1, .1, .1, .1, .05, .03, .03, .03, .024)
SCREWS = ((-.3830, .1480), (-.5270, -.3330)); DISC = (-.4540, -.0560)
def grip():
    o = sh.Obj('Grip', at=(0, -.52, -.13)); L = sh.rounded(PANEL, ROUND, 2); L = L[np.r_[True, np.linalg.norm(np.diff(L, axis=0), axis=1) > 1e-4]]
    for s in (1, -1): sh.prism(o, L, side(s), [(0, .0760), (.0005, .1000), (.0070, .1110), (.0220, .1165)], 'panel', [], 1.25, side_dens=.7); [sh.screw(o, (s * .1160, *q), (s, 0, 0), .0285, 55 if q[1] > 0 else 145, 'slot', .0050, .0032, .0040, seg=20) for q in SCREWS]
    return o

def magazine():
    g = sh.Obj('Mag', at=tuple(mag_at(0, 0, 0)), slides=(0, *D), far=.86); m = g.mark(); hw, hd = .0590, .1035; L = sh.rect(2 * hw, 2 * hd, .026, 4); P = lambda x, f, a: mag_at(x, f, a)
    sh.prism(g, L, P, [(0, .735), (0, .060), (.006, .030), (.020, -.002)], 'mag', caps=(True, True), longest=.5, dens=.75)
    sh.carve(g, tool(lambda t: sh.prism(t, sh.rounded([(-.0300, -.091), (.0300, -.091), (.0300, .150), (-.0300, .150)], .006, 2), P, [(0, .110), (0, -.10)], 'maginside', dens=.6)), m)          # its lips: open above and in front
    # the first round, and the shoulders of the second
    ax = np.array([0, .994, .110]); c = np.array([0, -.4930, .2700]); sh.turned(g, [(0, .0330), (.007, .0345), (.010, .0300), (.016, .0345), (.140, .0335), (.142, .0325)], 'case', c, ax, 10, caps=(True, False), dens=1.3); sh.turned(g, [(.140, .0320), (.165, .0300), (.190, .0235), (.206, .0140), (.212, .0040)], 'bullet', c, ax, 10, caps=(False, True), dens=1.3)
    sh.prism(g, sh.rounded([(-.0620, -.6720), (.0620, -.6720), (.0620, -.3560), (-.0620, -.3560)], (.026, .026, .030, .030), 2), lambda x, y, h: np.array([x, y, -.4735 + under(y) - h]), [(.005, -.002), (0, .003), (0, .0215), (.004, .0265)], 'magfoot', dens=.9)
    return g

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); slide(); sight_rear(); hammer(); trigger(); grip(); magazine()
    for o in G.objs.values():
        o.v = [tuple((np.array(p) - O) * K) for p in o.v]; o.at = at(*o.at)
        if 'far' in o.moves: o.moves['far'] = round(o.moves['far'] * K, 4)
    return G
at = lambda *p: tuple(float(a) for a in (np.array(p, float) - O) * K)
POINTS = dict(Grip=(0, 0, 0), Muzzle=at(0, MUZZLE + .01, BORE), Sight=at(0, -.4700, AIM), Support=at(0, -.33, -.33))
MORE = {}
EXTRA = {'SightRear': {'on': 'Slide'}}
