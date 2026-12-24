"""gun.py: the shape of the KrissVector, the owner's submachine gun with the slanted belly. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 5.9 to a meter, muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. Every place was read off the owner's picture (work/meas.py).
Body (upper and lower half, rail, grip, guard, catches) · Barrel · Muzzle · Stock (folds to the right) · SightRear · SightFront · Mag (its own slanted line) · Bolt · Charge · Trigger."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__))
import numpy as np, shape as sh, ar15 as ar
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'KrissVector', 'SMG'; A = lambda *q: np.asarray(q, float); side = ar.side; cut = ar.cut; R = sh.rounded; edge = sh.soft_edge

# ── the numbers everything hangs on ──────────────────────────────────────────
B = .222                                             # the bore: low, in line with the hand
WU, WL = .132, .122                                  # half widths: upper half, lower half
Y0, Y1 = -.046, 1.845                                # back and front of the upper half
ZT, RAIL = .505, .553                                # its shoulder, the top of the rail's teeth
PORT = (.972, 1.222, .338, .478)                     # the ejection port
LEAN = math.radians(18.9); D, F = A(-math.sin(LEAN), -math.cos(LEAN)), A(math.cos(LEAN), -math.sin(LEAN)); M0 = A(.9041, -.4291)          # the magazine's line: down it, toward the front, its middle at the well's mouth
MW, MD = .083, .1165                                 # the magazine: half as wide, half as deep
def mag_at(x, f, a): q = M0 + D * a + F * f; return A(x, q[0], q[1])
MUZ, AIM = 2.310, .745
PIV = (.158, -.0760)                                 # the stock's hinge: x, y
BOLT, CHG, CZ = .255, .300, .418                     # how far the bolt and its handle run; the height of the handle's slot
SAFE, SEL = (.075, .392), (.430, .392)               # the safety's and the selector's axle

SEAM = [(.566, .326), (.600, .300), (1.010, .300), (1.095, .135), (1.268, .080)]
UPPER = [(Y0, .326), *SEAM, (1.302, .090), (1.374, .108), (1.400, .114), (Y1, .114), (Y1, ZT), (Y0, ZT)]
LOWER = [(.510, .324), (.540, .280), (.494, .139), (.470, .085), (.383, -.180), (.268, -.336), (.262, -.412), (.358, -.447), (.735, -.447), (.762, -.4300), (1.078, -.3350), (1.168, -.148), (1.249, .040), (1.263, .0870), (1.0925, .1300), (1.0080, .2970), (.600, .2970), (.568, .324)]

from poly import nub, flat_pin, plate, pocket, bars, NUBS

def upper(b):
    k = b.mark(); sh.prism(b, R(UPPER, (.012, 0, 0, 0, .012, 0, .02, .02, .008, .014, .014, .012), 3), sh.through('x'), edge(-WU, WU, .012, seg=1), 'upper', longest=.7, dens=1.15, side_dens=.9)
    y0, y1, z0, z1 = PORT; T = []
    T += [lambda t: sh.box(t, (-.104, .640, .29), (.104, 1.330, .487), 'inside', 0, 'y', seg=1, dens=.35)]                      # where the bolt runs
    T += [lambda t: sh.prism(t, sh.rect(2 * MW + .012, 2 * MD + .012, .022, 2), mag_at, [(0, -.30), (0, -.82)], 'well', dens=.5)]
    T += [lambda t: sh.prism(t, sh.rect(y1 - y0, z1 - z0, .014, 3, ((y0 + y1) / 2, (z0 + z1) / 2)), side(1), [(0, .098), (0, WU - .004), (-.005, WU + .002)], 'portedge', dens=.9)]
    T += [lambda t: sh.prism(t, sh.stadium((.985, CZ), (1.485, CZ), .0165, 3), side(-1), [(0, .1100), (0, WU - .003), (-.003, WU + .002)], 'slot', dens=.6)]                    # the handle's way
    T += [lambda t: sh.turned(t, [(1.30, .062), (1.835, .062), (1.8455, .070), (1.86, .070)], 'nose', (0, 0, B), FRONT, 18, dens=.7)]                                          # round the barrel
    T += [lambda t: sh.turned(t, [(1.50, .055), (1.836, .055), (1.8455, .063), (1.86, .063)], 'tunnel', (0, 0, .404), FRONT, 16, dens=.6)]                                     # the tunnel over it, for a lamp
    T += [pocket(1, [(.030, .4530), (.900, .4530), (.900, .3700), (.030, .3700)], WU, .0065, 'recess', .014)]
    T += [pocket(-1, [(.590, .4530), (.930, .4530), (.930, .3700), (.590, .3700)], WU, .0065, 'recess', .014)]
    cut(b, k, *T)
    # low on both flanks in front: a flat rail of eight square blocks
    for s in (1, -1): plate(b, s, [(1.302, .134), (1.834, .134), (1.834, .270), (1.302, .270)], WU, .0065, 'siderail', .003, dens=.9); bars(b, lambda a, c, h, s=s: A(s * (WU + .0060 + h), a, c), [1.342 + .0645 * i for i in range(8)], .0215, .143, .261, .0165, 'blocks', 1.0, .80)
    # the shoulder and the rail on it
    k = b.mark(); sh.prism(b, [(-.1215, ZT - .004), (.1215, ZT - .004), (.1215, ZT + .0005), (.0660, .5270), (-.0660, .5270), (-.1215, ZT + .0005)], sh.through('y'), edge(Y0 + .004, Y1 - .004, .003, seg=1), 'shoulder', longest=.4, dens=.95)
    ar.rail(b, lambda a, c, u: A(c, Y0 + .010 + a, .5255 + u), Y1 - Y0 - .020, .124, RAIL - .5255, .0590, .0265, .0225, .054, 'rail', .95)
    ar.rail(b, lambda a, c, u: A(c, 1.405 + a, .1155 - u), .430, .124, .0290, .0590, .0265, .0205, .054, 'rail', .7)
    # its front: a plate with four screws round both holes
    f = sh.look_frame((0, Y1, 0), FRONT); sh.prism(b, R([(-.108, .1455), (.108, .1455), (.108, .486), (-.108, .486)], .018, 2), lambda a, c, h: A(a, Y1 + h, c), [(0, -.003), (0, .0050), (.004, .0080)], 'nosering', [sh.Hole(sh.circle(.0730, 18) + (0, B), 0, dens=.5), sh.Hole(sh.circle(.0660, 16) + (0, .404), 0, dens=.5)], .9, caps=(False, True))
    [nub(b, (x, Y1 + .0075, z), FRONT, .0125, .0040, 8) for i, (x, z) in enumerate(((-.088, .468), (.088, .468), (-.088, .310), (.088, .310)))]

def lower(b):
    k = b.mark(); sh.prism(b, R(LOWER, (0, .018, .06, 0, .04, .02, .02, .10, .012, .006, .012, .10, .012, .004, 0, 0, 0, 0), 2), sh.through('x'), edge(-WL, WL, .015, seg=1), 'lower', longest=.8, dens=1.15, side_dens=.8)
    T = [lambda t: sh.prism(t, sh.rect(2 * MW + .012, 2 * MD + .012, .022, 2), mag_at, [(-.006, .06), (-.006, -.012), (0, -.022), (0, -.86)], 'well', dens=.5)]
    for s in (1, -1):
        T += [lambda t, s=s: sh.prism(t, sh.stadium((1.050, .030), (.946, -.275), .0430, 3), side(s, WL), [(.006, -.0100), (0, -.002), (-.004, .004)], 'panel', dens=1.0)]                   # the long pressed field over the well
        T += [lambda t, s=s: sh.prism(t, sh.stadium((.578, -.125), (.512, -.318), .0190, 3), side(s, WL), [(.002, -.0110), (0, -.002), (-.004, .004)], 'panel', dens=1.0)]                # the slanted slot behind it
    cut(b, k, *T)
    # the lip round the well's mouth
    sh.prism(b, sh.rect(2 * WL + .010, 2 * MD + .030, .020, 3), lambda x, f, a: mag_at(x, f, -.0492 - .717 * f + a), edge(-.034, .010, .005, seg=1), 'collar', [sh.Hole(sh.rect(2 * MW + .0095, 2 * MD + .0095, .020, 2), 0, dens=.8)], .95)

def grip(b):
    """The handle is one with the lower half; its panels carry small points."""
    rows = [((-.030, .345), (.222, .345), .102), ((-.038, .235), (.212, .235), .098), ((-.076, .178), (.194, .182), .095), ((-.120, .115), (.172, .122), .096), ((-.1640, .015), (.139, .020), .102), ((-.2060, -.095), (.0990, -.105), .104), ((-.2260, -.185), (.0660, -.215), .102), ((-.2220, -.2020), (.0570, -.262), .100), ((-.2080, -.2140), (.0500, -.3130), .093)]
    G = []; n = 12; a = np.arange(n) * 2 * np.pi / n; p = .66
    for r, f, w in rows:
        r, f = A(*r), A(*f); c, u = (r + f) / 2, (f - r) / 2; e = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** p; x = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** p * w * (1 - .10 * e); G.append([A(q, *(c + u * v)) for q, v in zip(x, e)])
    I = sh.grid(b, G, 'grip', dens=1.25, parts=[(0, n // 2, 1.25), (n // 2, n, 1.25)]); sh.cap(b, I[-1], 'grip', (0, -.35, -.94), .8); sh.cap(b, I[0], 'grip', UP, .1)
    # the bar that closes the big ring, and the thin guard above it
    sh.sweep(b, [(-.020, -.250), (.060, -.297), (.135, -.336), (.205, -.366), (.290, -.392), (.360, -.405)], [.080, .082, .084, .088, .096, .100], [.028, .0215, .0240, .0280, .040, .040], .010, 'grip', dens=.9)
    p = sh.spline([(.120, .186), (.180, .171), (.262, .137), (.352, .1140), (.440, .1080), (.520, .1110)], 7); sh.sweep(b, p, .036, .0125, .005, 'guard', dens=1.0, crown=.002)
    # a plug in the grip's foot
    f = sh.look_frame((0, -.080, -.2620), (0, -.383, -.924), (0, -.924, .383)); sh.prism(b, sh.rect(.120, .165, .030, 2), f, [(0, -.010), (.003, .008)], 'plug', dens=.7, caps=(False, True)); nub(b, f(0, 0, .0075), (0, -.383, -.924), .0150, .003, kind='slot', turn=30)

def lever(b, s, c, turn, long, pid='lever', wide=.0165, r=.0265):
    """A wing on an axle: it points toward `turn` (0 the muzzle, 90 up), with two ridges at its end."""
    y, z = c; t = math.radians(turn); d = A(math.cos(t), math.sin(t)); n = A(-d[1], d[0]); pt = lambda u, v: A(y, z) + d * u + n * v; sh.turned(b, [(-.003, r), (.0100, r), (.0135, r - .0035)], pid, (s * WU, y, z), (s, 0, 0), 12, caps=(False, True), dens=1.4)
    sh.prism(b, R([pt(-.012, -wide * .85), pt(long - .02, -wide * .72), pt(long, -wide), pt(long, wide), pt(long - .02, wide * .72), pt(-.012, wide * .85)], (0, 0, .006, .006, 0, 0), 2), side(s, WU), [(0, .004), (0, .0180), (.004, .0215)], pid, caps=(False, True), dens=1.5)
    for u in (long - .011, long - .022, long - .033): q = [side(s, WU)(*pt(u + e, v), h) for e, h in ((-.0036, .0205), (0, .0250), (.0036, .0205)) for v in (-wide * .62, wide * .62)]; sh.grid(b, [q[0:2], q[2:4], q[4:6]], pid, closed=False, out=(s, 0, 0), dens=1.2)
    nub(b, (s * (WU + .0130), y, z), (s, 0, 0), .0110, .003, 8, kind='slot', turn=65)

def controls(b):
    for s in (1, -1):
        lever(b, s, SAFE, 0, .098)
        for y, z, q in ((1.610, .404, .0320), (1.300, .4730, .0200), (.930, .3340, .0200), (.548, .4120, .0290), (1.180, .1900, .0300)): (s < 0 and y == 1.180) or (s > 0 and y == .548) or nub(b, (s * WU, y, z), (s, 0, 0), q, .0070, 10, 'pushpin')            # the big round screws that hold it together
        for y, z, q in ((.880, .060, .0320), (.800, -.290, .0270), (.686, -.372, .0320), (.312, -.375, .0320)): nub(b, (s * WL, y, z), (s, 0, 0), q, .0070, 10, 'pushpin')
        for y, z in ((1.400, .410), (1.452, .410)) if s > 0 else (): nub(b, (s * WU, y, z), (s, 0, 0), .0150, .0050)
    # left: the selector, the bolt's catch, the magazine's button in its fence
    [flat_pin((s * WU, y, z), (s, 0, 0), .0115) for s in (1, -1) for y, z in ((.350, .346), (.215, .346))]; lever(b, -1, SEL, 180, .072, r=.0240, wide=.0135)
    # the bolt's catch: a paddle with an arm in a field of fins, over the seam of the halves; the magazine's round button in front of the well
    plate(b, -1, [(.896, .136), (1.288, .136), (1.288, .290), (.896, .290)], WL, .0150, 'finbase', .003, root=.004, dens=.9); bars(b, lambda a, c, h: A(-(WL + .0145 + h), c, a), [.156 + .0285 * i for i in range(5)], .0062, .906, 1.278, .0090, 'finbase', .9, .6)
    plate(b, -1, R([(1.040, .152), (1.166, .152), (1.166, .276), (1.040, .276)], .010, 2), WL + .015, .0240, 'catch', .005, dens=1.4); plate(b, -1, R([(.950, .194), (1.044, .194), (1.044, .234), (.950, .234)], (.008, 0, 0, .008), 2), WL + .015, .0190, 'catch', .004, dens=1.3)
    y, z = 1.156, -.030; plate(b, -1, sh.circle(.0360, 14) + (y, z), WL, .0060, 'fence', .003); sh.turned(b, [(.002, .0250), (.0150, .0250), (.0185, .0215)], 'button', (-WL, y, z), LEFT, 12, caps=(False, True), dens=1.5)
    # right: the port's frame, and a slot with the serial plate below
    y0, y1, z0, z1 = PORT; L = sh.rect(y1 - y0 + .036, z1 - z0 + .034, .024, 2, ((y0 + y1) / 2, (z0 + z1) / 2)); plate(b, 1, L, WU, .0060, 'portframe', .003, holes=[sh.Hole(sh.rect(y1 - y0 + .008, z1 - z0 + .008, .017, 3, ((y0 + y1) / 2, (z0 + z1) / 2)), 0, dens=.9)], dens=1.1)
    # behind: the plate the stock hangs on, with two knuckles
    x, y = PIV; sh.prism(b, R([(-.110, .345), (.118, .345), (.118, .498), (-.110, .498)], .016, 2), lambda a, c, h: A(a, Y0 - h, c), [(0, -.003), (0, .0190), (.005, .0240)], 'hinge', dens=.9, caps=(False, True))
    for z0, z1 in ((.352, .386), (.462, .496)):
        sh.turned(b, [(z0, .0245), (z1 - .003, .0245), (z1, .0215)], 'hinge', (x, y, 0), UP, 10, dens=1.0); sh.box(b, (.098, y - .013, z0 + .002), (x, Y0 + .012, z1 - .002), 'hinge', .002, 'z', seg=1, dens=.8)
    sh.turned(b, [(.346, .0120), (.507, .0120)], 'hinge', (x, y, 0), UP, 8, dens=1.0)

def body():
    b = sh.Obj('Body'); upper(b); lower(b); grip(b); controls(b); return b

# ── barrel and muzzle ────────────────────────────────────────────────────────
def barrel():
    o = sh.Obj('Barrel', at=(0, 1.36, B)); c = (0, 0, B)
    sh.turned(o, [(1.250, .0460), (2.004, .0460), (2.008, .0360), (2.075, .0360)], 'barrel', c, FRONT, 18, bore=[(2.075, .0220), (1.90, .0220)], mouth_pid='crown', dens=1.0)
def muzzle():
    """Three steps: a collar with flats, a thick ring with two grooves, a thin nose with six slots."""
    o = sh.Obj('Muzzle', at=(0, 2.010, B)); c = (0, 0, B); k = o.mark()
    sh.turned(o, [(2.004, .0500), (2.022, .0600), (2.036, .0880), (2.136, .0880), (2.150, .0655), (MUZ - .008, .0655), (MUZ, .0590)], 'hider', c, FRONT, 18, bore=[(MUZ, .0440), (MUZ - .012, .0385), (2.160, .0385), (2.155, .0230), (2.080, .0230)], bore_pid='hiderin', mouth_pid='crown', dens=1.1, bore_dens=.7)
    for i in range(2): a = math.radians(45 + 90 * i); u = A(math.cos(a), 0, math.sin(a)); v = A(-math.sin(a), 0, math.cos(a)); cut(o, k, lambda t: sh.prism(t, sh.stadium((2.194, 0), (2.272, 0), .0125, 3), lambda p, q, h: A(0, p, B) + v * q + u * h, [(0, -.09), (0, .09)], 'hiderin', dens=.6))

# ── the stock ────────────────────────────────────────────────────────────────
def stock():
    x, y = PIV; o = sh.Obj('Stock', at=(x, y, .424), turns=UP, degrees=178); Y = -.0850
    # its knuckle and the block that carries the arm
    sh.turned(o, [(.389, .0215), (.392, .0245), (.456, .0245), (.459, .0215)], 'hinge2', (x, y, 0), UP, 10, dens=1.0); sh.box(o, (.075, Y - .038, .391), (x + .004, y - .010, .457), 'hinge2', .002, 'z', seg=1, dens=.8)
    H = [(Y, .342), (Y, .553), (-.104, .568), (-.226, .558), (-.318, .525), (-.352, .470), (-.418, .392), (-.418, .336), (-.205, .350), (-.170, .3420)]; k = o.mark(); sh.prism(o, R(H, (0, 0, .012, .03, .03, .03, .03, .010, .02, .02), 2), sh.through('x'), edge(-.088, .088, .012, seg=1), 'hinge2', dens=1.15)
    cut(o, k, *[pocket(s, [(-.118, .395), (-.300, .395), (-.300, .425), (-.262, .490), (-.118, .490)], .088, .009, 'hingein', .012) for s in (1, -1)])
    for s in (1, -1): nub(o, (s * .0790, -.150, .442), (s, 0, 0), .0170); nub(o, (s * .0790, -.225, .442), (s, 0, 0), .0170)
    sh.turned(o, [(-.004, .0200), (.0120, .0200), (.0155, .0165)], 'button', (-.0880, -.1000, .3720), LEFT, 10, caps=(False, True), dens=1.2)          # the latch that lets it fold
    # the arm: a square tube that bends down over the frame
    P = [(-.330, .330), (-.330, .5080), (-.985, .5080), (-1.036, .474), (-1.060, .420), (-1.110, .215), (-.925, .180), (-.887, .312), (-.846, .326)]; k = o.mark(); sh.prism(o, R(P, (0, 0, .045, .02, .02, .012, .012, .03, .03), 3), sh.through('x'), edge(-.060, .060, .014, seg=1), 'arm', dens=1.05, side_dens=.95)
    cut(o, k, *[pocket(s, L, .060, .0300, 'armin', 0, .005) for s in (1, -1) for L in ([(-.418, .372), (-.530, .372), (-.600, .466), (-.488, .466)], [(-.572, .372), (-.684, .372), (-.754, .466), (-.642, .466)])])
    sh.tube(o, [(0, -.622, .340), (0, -.612, .300), (0, -.575, .2830), (0, -.480, .2830), (0, -.443, .300), (0, -.433, .340)], .0110, 'loop', 5, dens=.8, caps=(False, False))          # a sling loop hanging under it
    # the frame: one plate with a slanted window, round bars over it
    O = [(-1.440, .270), (-1.090, .270), (-.910, .228), (-.978, .001), (-1.055, -.245), (-1.085, -.305), (-1.165, -.366), (-1.400, -.408), (-1.440, -.400)]; W = [(-1.2720, .122), (-1.146, .122), (-1.175, .020), (-1.2280, -.145), (-1.2580, -.145)]
    k2 = o.mark(); sh.prism(o, R(O, (0, 0, .02, .1, .06, .06, .05, .02, 0), 2), sh.through('x'), edge(-.046, .046, .012, seg=1), 'arm', [sh.Hole(R(W, (.012, .012, .1, .012, .02), 2), .010, dens=.9)], 1.05); cut(o, k2, *[pocket(s, [(-1.118, .155), (-1.040, .155), (-1.010, .020), (-1.080, -.200), (-1.150, -.200), (-1.108, .000)], .046, .009, 'armin', 0) for s in (1, -1)])
    sh.turned(o, [(-.004, .0420), (.006, .0560), (.284, .0560), (.294, .0420)], 'bar', (0, -1.420, .2150), FRONT, 12, dens=.8); sh.turned(o, [(0, .0400), (.008, .0530), (.212, .0530), (.222, .0400)], 'bar', (0, -1.340, -.2300), FRONT, 10, dens=.8)
    # the butt: a rounded post with a ribbed rubber skin and a round knob on top
    Q = [(-1.4000, .275), (-1.4450, .285), (-1.4760, .255), (-1.4760, -.345), (-1.4500, -.400), (-1.4000, -.413), (-1.3550, -.390), (-1.3450, -.180), (-1.3650, .120)]; sh.prism(o, R(Q, (.01, .02, .02, .03, .03, .02, .03, .1, .1), 2), sh.through('x'), edge(-.072, .072, .018, seg=1), 'butt', dens=.95)
    E_ = [(-1.4300, .262), (-1.4700, .274), (-1.4980, .230), (-1.4960, -.330), (-1.4640, -.398), (-1.4300, -.394)][::-1]; sh.prism(o, R(E_, (0, .02, .03, .03, .01, 0), 2), sh.through('x'), edge(-.0815, .0815, .014, seg=1), 'pad', dens=.95)
    sh.turned(o, [(-.066, .0260), (-.058, .0330), (.058, .0330), (.066, .0260)], 'bar', (0, -1.3950, .2600), RIGHT, 12, dens=.9)
    for s in (1, -1): nub(o, (s * .072, -1.422, .160), (s, 0, 0), .0165); nub(o, (s * .072, -1.422, -.290), (s, 0, 0), .0165); nub(o, (s * .060, -1.010, .245), (s, 0, 0), .0165)

# ── sights ───────────────────────────────────────────────────────────────────
def foot(o, y0, y1, slope):
    """What clamps a sight on the rail: a low saddle with a cross bolt; it runs out toward the muzzle."""
    P = [(y0, .5400), (y0, .5880), (y0 + .016, .6000), (slope, .6000), (y1, .5680), (y1, .5400)]; sh.prism(o, P, sh.through('x'), edge(-.0720, .0720, .006, seg=1), 'sight', dens=1.1)
    for s in (1, -1): sh.prism(o, [(y0 + .006, .5230), (y1 - .030, .5230), (y1 - .030, .5500), (y0 + .006, .5500)], side(s), [(0, .0560), (0, .0730), (.003, .0760)], 'sight', caps=(True, True), dens=.8)
    c = ((y0 + y1) / 2 + .012, .5490); sh.turned(o, [(0, .0165), (.0080, .0165), (.0105, .0140)], 'nut', (.0750, *c), RIGHT, 6, caps=(False, True), dens=1.1); nub(o, (-.0755, *c), LEFT, .0150, .0050, kind='slot', turn=60)
def sight_rear():
    o = sh.Obj('SightRear', at=(0, .058, .588)); foot(o, .018, .206, .110); y = .072
    for s in (1, -1): sh.prism(o, sh.stadium((y, .570), (y, .610), .0230, 4), side(s), [(0, .0480), (0, .0610), (.003, .0640)], 'sight', dens=1.1)         # the ears of its hinge
    sh.turned(o, [(-.0690, .0125), (.0690, .0125)], 'pin', (0, y, .610), RIGHT, 8, dens=1.0)
    L = [(-.0460, .5900), (.0460, .5900), (.0460, .6250), (.0380, .6420), (.0380, .6750), (.0650, .7000), (.0650, .7760), (.0420, .8040), (-.0420, .8040), (-.0650, .7760), (-.0650, .7000), (-.0380, .6750), (-.0380, .6420), (-.0460, .6250)]
    sh.prism(o, R(L, (0, 0, 0, 0, 0, .01, .014, .012, .012, .014, .01, 0, 0, 0), 2), lambda a, c, h: A(a, y + .004 + h, c), edge(-.0250, .0250, .0045, seg=1), 'leaf', [sh.Hole(sh.circle(.0490, 20) + (0, AIM), 0, dens=1.0)], 1.45)          # the leaf with its ring
    P = [A(*sh.circle(q, 20).T) for q in (.0496, .0395, .0395, .0496)]; sh.grid(o, [[A(a, y + .006 + h, AIM + c) for a, c in q.T] for q, h in zip(P, (-.0050, -.0030, .0030, .0050))], 'peep', out=None, inward=True, dens=1.5)       # the peep: a thin disc in it
    sh.prism(o, sh.rect(.050, .024, 0, 2, (0, .6580)), lambda a, c, h: A(a, y - .020 - h, c), [(0, -.002), (0, .0055), (.002, .0075)], 'sight', caps=(False, True), dens=1.2)
    sh.turned(o, [(-.004, .0190), (.0120, .0190), (.0150, .0165)], 'knob', (.0650, y + .004, .7350), RIGHT, 10, caps=(False, True), dens=1.3)
def sight_front():
    o = sh.Obj('SightFront', at=(0, 1.660, .588)); foot(o, 1.624, 1.826, 1.705); y = 1.648
    for s in (1, -1): sh.prism(o, sh.stadium((y + .006, .570), (y + .006, .608), .0230, 4), side(s), [(0, .0440), (0, .0570), (.003, .0600)], 'sight', dens=1.0)
    sh.turned(o, [(-.0650, .0120), (.0650, .0120)], 'pin', (0, y + .006, .608), RIGHT, 8, dens=.9)
    U = [(-.0420, .5900), (.0420, .5900), (.0420, .6500), (.0560, .6800), (.0560, .7480), (.0400, .7920), (.0300, .7920), (.0400, .7480), (.0400, .6980), (.0240, .6820), (-.0240, .6820), (-.0400, .6980), (-.0400, .7480), (-.0300, .7920), (-.0400, .7920), (-.0560, .7480), (-.0560, .6800), (-.0420, .6500)]
    sh.prism(o, R(U, (0, 0, 0, .012, .02, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, .02, .012, 0), 2), lambda a, c, h: A(a, y + h, c), edge(-.0250, .0250, .0035, seg=1), 'leaf', dens=1.2)
    sh.turned(o, [(.6780, .0130), (.6960, .0130), (.6980, .0085), (AIM, .0070)], 'post', (0, y, 0), UP, 8, dens=1.1)

# ── the magazine ─────────────────────────────────────────────────────────────
def magazine():
    g = sh.Obj('Mag', at=tuple(mag_at(0, 0, 0)), slides=(0, *D), far=1.06); k = g.mark(); top, end = -.690, .718; L = sh.rect(2 * MW, 2 * MD, .020, 3)
    full = lambda x, f, a: mag_at(x, f + (.013 * float(np.interp(a, [-.118, -.104], [0, 1])) if f > 0 else 0), a); sh.prism(g, L, full, [(0, end), (0, -.104), (0, -.118), (0, top + .05), (.004, top + .02), (.014, top)], 'mag', longest=.5, dens=1.0)
    T = [lambda t: sh.prism(t, R([(-.0480, -.100), (.0480, -.100), (.0480, .180), (-.0480, .180)], .006, 2), mag_at, [(0, top + .120), (0, top - .10)], 'maginside', dens=.5)]
    cut(g, k, *T)
    # its foot: a plate that stands out all round
    sh.prism(g, R([(-.0900, -.1240), (.0900, -.1240), (.0900, .1420), (-.0900, .1420)], (.022, .022, .028, .028), 3), mag_at, [(.004, .724), (0, .720), (0, .690), (.004, .686)], 'magfoot', dens=.9); sh.prism(g, sh.rect(.060, .060, .012, 3), mag_at, [(0, .710), (.003, .7275)], 'plug', caps=(False, True), dens=.7)
    c = mag_at(0, -.088, top - .0060); sh.turned(g, [(0, .0385), (.004, .0385), (.1285, .0380), (.1290, .0355)], 'case', c, A(0, *F), 10, caps=(True, False)); sh.turned(g, [(.1285, .0355), (.160, .0310), (.184, .0140)], 'bullet', c, A(0, *F), 10, caps=(False, True))

# ── what moves ───────────────────────────────────────────────────────────────
def bolt():
    y0, y1, z0, z1 = PORT; o = sh.Obj('Bolt', at=(0, y0, .408), slides=BACK, far=BOLT); k = o.mark(); sh.prism(o, R([(y0 - .020, .330), (y1 + .030, .330), (y1 + .030, .484), (y0 - .020, .484)], .010, 3), sh.through('x'), edge(-.092, .092, .007, seg=1), 'bolt', dens=1.2)
    cut(o, k, *[lambda t, z=z, h=h: sh.box(t, (.078, y0 - .1, z), (.12, y1 + .1, z + h), 'boltcut', 0, 'y', seg=1, dens=.8) for z, h in ((.360, .012), (.392, .008), (.424, .008))], lambda t: sh.prism(t, R([(y1 - .010, .385), (y1 + .060, .385), (y1 + .060, .450), (y1 - .010, .450)], .008, 2), side(1), [(0, .060), (0, .12)], 'boltcut', dens=.8))
    sh.prism(o, R([(y0 + .060, .444), (y1 - .015, .444), (y1 - .015, .468), (y0 + .060, .468)], .005, 2), side(1), [(0, .088), (0, .0960), (.003, .0985)], 'extractor', caps=(False, True), dens=1.3); nub(o, (.0970, y0 + .085, .456), RIGHT, .0075, .003, 7, 'pin', kind='plain')
def charge():
    """The folding handle on the left: a slide in its slot, and a finger piece that lies along the gun."""
    y = 1.420; o = sh.Obj('Charge', at=(-WU, y, CZ), slides=BACK, far=CHG); f = side(-1)
    sh.prism(o, sh.stadium((y - .050, CZ), (y + .026, CZ), .0140, 3), f, [(0, .1130), (0, WU + .0060)], 'charge', dens=.8); plate(o, -1, sh.stadium((y - .055, CZ), (y + .043, CZ), .0255, 5), WU + .0015, .0120, 'charge', .004, root=0, dens=1.2)
    sh.turned(o, [(CZ - .0290, .0115), (CZ - .0260, .0140), (CZ + .0260, .0140), (CZ + .0290, .0115)], 'charge', (-(WU + .0215), y + .022, 0), UP, 8, dens=1.1)
    G = []                                                                                                  # the finger piece: thin at its hinge, a thick ribbed end behind
    for a, h, z in ((.030, .0110, .0180), (.010, .0135, .0215), (-.040, .0110, .0205), (-.090, .0140, .0225), (-.120, .0190, .0245), (-.150, .0195, .0245), (-.166, .0140, .0200)): s = sh.rect(2 * h, 2 * z, .007, 2); G.append([A(-(WU + .0245 + (max(0, -a - .05) * .10)) + q[0], y + a, CZ + q[1]) for q in s])
    I = sh.grid(o, G, 'handle', dens=1.4); sh.cap(o, I[0], 'handle', FRONT); sh.cap(o, I[-1], 'handle', BACK)
def trigger():
    o = sh.Obj('Trigger', at=(0, .321, .352), turns=RIGHT, degrees=-13); q = sh.spline([(.318, .362), (.3200, .318), (.3280, .280), (.3430, .243), (.3640, .211), (.3850, .184)], 6); s = np.linspace(0, 1, 6); sh.sweep(o, q, np.interp(s, [0, .4, .85, 1], [.026, .029, .029, .023]), np.interp(s, [0, .3, .6, 1], [.0200, .0170, .0125, .0080]), .0050, 'trigger', dens=1.3, crown=.0025)

def shape(folder=HERE):
    NUBS.clear(); G = sh.begin(folder, NAME, CLASS); body(); barrel(); muzzle(); stock(); sight_rear(); sight_front(); magazine(); bolt(); charge(); trigger(); return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .012, B), Sight=(0, .062, AIM), Support=(0, 1.500, -.100))
MORE = {}; EXTRA = {}
