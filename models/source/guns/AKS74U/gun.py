"""gun.py: the shape of the AKS-74U after the owner's own model. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand. What it shares with its family is in families/ak.py."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); UP_ = os.path.join(HERE, *(['..'] * (3 if os.path.basename(HERE) == 'final' else 2))); [sys.path.insert(0, q) for q in (os.path.join(UP_, 'kit'), os.path.join(UP_, 'families')) if q not in sys.path]
import numpy as np, shape as sh, ak
from ak import UP, DOWN, BACK, FRONT, RIGHT, LEFT, HW, BOT, EDGE, BORE, GAS, FACE, NOSE, tool, side, loft
NAME, CLASS = 'AKS74U', 'SMG'
BUTT, MUZ, AIM = -1.612, 2.728, .841                    # the butt's end, the muzzle, the line of aim
HINGE = (-.098, -.342, .385)                            # the upright pin the stock folds round
FS, NOTCH = 2.123, .782                                 # the front sight's post and the rear sight's notch along the gun
MAG = dict(top=(.830, .390), long=1.100, deep=.408, wide=.150, lean=7, bend=29)

BOXES = dict(guard=(300, 160, 500, 215), guardtop=(300, 92, 470, 125), mag=(630, 280, 730, 500), grip=(960, 280, 1040, 420), receiver=(620, 170, 760, 185), cover=(600, 105, 1000, 130), stock=(1160, 180, 1480, 190), muzzle=(120, 150, 240, 190), front=(238, 70, 272, 130), block=(505, 100, 555, 150), rear=(1000, 218, 1050, 238))          # places in the owner's picture to compare color at
def body():
    b = sh.Obj('Body'); ak.receiver(b, well=(.585, 1.078)); ak.cover(b, ribs=(), slope=((-.246, .562), (-.205, .602), (-.140, .664), (-.080, .708), (-.035, .721))); ak.button(b, (-.232, .580), .026, .021, .010)
    # long pressed ribs along the cover instead of the AKM's cross ones
    top = lambda s: (lambda a, c, h: np.array([s * (.0600 + c * .69 + h * .72), a, .6985 - c * .72 + h * .69]))
    for s in (1, -1): sh.stamp(b, sh.stadium((.03, 0), (.52, 0), .0135, 3), top(s), 'cover', .0060, .008, 1.2); sh.stamp(b, sh.stadium((.03, .585), (.60 if s > 0 else 1.05, .585), .0125, 4), side(s, .0950), 'cover', .0060, .008, 1.2)
    R = [(1.185, .455), (1.262, .455), (1.225, .372), (-.205, .455), (-.205, .355)]; ak.rivets(b, R + [(.600, .440)], (1,)); ak.rivets(b, R, (-1,)); ak.axles(b, left=((-.090, .397, .023),))
    # on the left the flat rail a sight is pushed onto: a plate with a screw at both ends and two long openings
    ends = [(.050, .392), (.082, .347), (.705, .347), (.750, .392), (.705, .440), (.082, .440)]; hole = lambda a, c: sh.Hole(sh.rounded([(a, .357), (c, .357), (c, .424), (a, .424)], .010, 2), .002, dens=1.2)
    sh.prism(b, sh.rounded(ends, (.012, .02, .02, .012, .02, .02), 2), side(-1), sh.soft_edge(HW - .004, HW + .0090, .0020, 0, 1), 'rail', [hole(.118, .392), hole(.438, .690)], 1.3, caps=(False, True))
    T = sh.Twins()
    for y in (.084, .718):
        with T: sh.turned(b, [(.006, .0125), (.0125, .0125), (.0140, .009)], 'rivet', (-HW, y, .3935), LEFT, 8, caps=(False, True), dens=1.2)
    ak.selector(b); ak.trigger_guard(b); ak.catch(b)
    # the block behind the receiver with the stock's hinge, and the button that lets it go
    sh.prism(b, sh.rounded([(-.062, -.334), (.080, -.334), (.080, -.1535), (-.080, -.1535), (-.072, -.296)], (.006, .016, 0, 0, .004), 2), sh.through('z'), sh.soft_edge(.245, .535, .006, seg=1), 'trunnion', dens=1.1)
    for z0, z1 in ((.250, .300), (.362, .412), (.474, .528)): sh.prism(b, hinge_ear(), sh.through('z'), [(0, z0), (0, z1)], 'hinge', dens=1.1)
    sh.turned(b, [(-.150, .013), (.152, .013)], 'pin', HINGE, UP, 8); c = (.080, -.300, .440); sh.turned(b, [(-.004, .030), (.012, .030), (.016, .025)], 'button', c, RIGHT, 12, caps=(False, True))
    return b
def hinge_ear(back=False):
    """One knuckle: round the pin, and a tongue to the block (or to the stock)."""
    c = np.array(HINGE[:2]); r = .0225
    if back: return np.array([(-.030, c[1] - r - .030), (-.030, c[1] - .002)] + [tuple(c + r * np.array([math.cos(math.radians(q)), math.sin(math.radians(q))])) for q in np.linspace(60, 215, 8)] + [(c[0] - r * .6, c[1] - r - .030)])
    return np.array([(-.070, c[1] + r + .012), (c[0] - r * .6, c[1] + r + .012)] + [tuple(c + r * np.array([math.cos(math.radians(q)), math.sin(math.radians(q))])) for q in np.linspace(145, 300, 8)] + [(-.070, c[1] + .008)])

def barrel():
    r = sh.Obj('Barrel', at=(0, FACE, BORE)); at = (0, 0, BORE)
    sh.turned(r, [(-1.30, .079), (-FACE + .004, .079), (-FACE + .010, .073)], 'breech', at, BACK, 18, bore=[(-FACE + .010, .036), (-FACE - .010, .029), (-FACE - .09, .028)], dens=.7)
    sh.turned(r, [(1.31, .047), (2.320, .047)], 'barrel', at, FRONT, 16, caps=(False, False), dens=.8)
    # the block the cover is hinged on, its pin, and the tab that rises before it
    P = [(1.137, .505), (1.400, .505), (1.455, .560), (1.455, .740), (1.425, .762), (1.300, .764), (1.185, .758), (1.137, .750)]
    sh.prism(r, sh.rounded(P, (0, .01, .01, .012, .02, .02, .02, 0), 2), sh.through('x'), sh.soft_edge(-.083, .083, .008, seg=1), 'block', dens=1.2, longest=.5)
    sh.cap(r, r.add([(.048 * math.cos(q), 1.137 - .0012, GAS + .048 * math.sin(q)) for q in np.arange(14) * math.pi / 7]), 'bore', BACK, .5)
    sh.prism(r, sh.rounded([(1.130, .750), (1.285, .750), (1.285, .790), (1.264, .836), (1.236, .842), (1.143, .790)], (0, 0, .01, .012, .012, .02), 3), sh.through('x'), sh.soft_edge(-.026, .026, .004, seg=1), 'lever', dens=1.2)
    for s in (1, -1): sh.turned(r, [(-.002, .021), (.008, .021), (.011, .016)], 'pin', (s * .083, 1.215, .690), (s, 0, 0), 12, caps=(False, True), dens=1.2)
    c = (.083, 1.392, .620); sh.turned(r, [(-.002, .022), (.012, .022), (.015, .018)], 'lever', c, RIGHT, 10, caps=(False, True)); sh.prism(r, sh.rounded([(-.086, .004), (0, -.015), (0, .015), (-.086, .024)], .006, 2), sh.look_frame(c, RIGHT), [(0, .002), (0, .010), (.002, .012)], 'lever', caps=(False, True))
    sh.turned(r, [(1.40, .062), (2.060, .062)], 'gastube', (0, 0, GAS), FRONT, 18)
    L = ak.guard_low(0, .1060, .350, 0, .593); sh.prism(r, L, sh.through('y'), sh.soft_edge(2.005, 2.046, .006, seg=1), 'cap', dens=1.2)
    sh.tube(r, [(-.085, 2.020, .455), (-.150, 2.018, .448), (-.166, 2.018, .428), (-.166, 2.018, .365), (-.150, 2.018, .349), (-.085, 2.020, .395)], .0105, 'loop', 5, caps=(False, False), dens=.9)
    c = (.1075, 2.025, .475); sh.turned(r, [(-.004, .0165), (.008, .0135)], 'lever', c, RIGHT, 8, caps=(False, True)); return r

def muzzle():
    """The booster: a fat drum with flats for a spanner and holes round it, a neck, and the cone it ends in."""
    a = 2.228; o = sh.Obj('Muzzle', at=(0, a, BORE)); m = o.mark(); at = (0, 0, BORE); flat = lambda q, y: .93 if a + .257 < y < a + .298 and (q % 60) < 32 else 1.0
    sh.turned(o, [(a, .066), (a + .006, .0785), (a + .050, .0785), (a + .054, .0725), (a + .066, .0725), (a + .070, .0880), (a + .250, .0880), (a + .255, .0830), (a + .259, .0880), (a + .296, .0880), (a + .308, .074), (a + .335, .0580), (a + .358, .0580), (a + .425, .0700), (MUZ - .010, .0880), (MUZ, .0885)], 'brake', at, FRONT, 24, bore=[(MUZ, .0815), (MUZ - .070, .0560), (MUZ - .125, .0400), (MUZ - .127, .0260), (MUZ - .30, .0250)], mouth_pid='crown', bore_pid='brakein', bore_dens=1.0, dens=1.2, flute=flat, split=2)
    T = sh.Twins()
    for q in (90, 210, 330):
        n = np.array([math.cos(math.radians(q)), 0, math.sin(math.radians(q))]); f = sh.look_frame(np.array([0, a + .145, BORE]) + n * .0876, n, FRONT)
        with T: sh.cap(o, o.add([f(x, y, .0012) for x, y in sh.circle(.0150, 9)]), 'vent', n, .8)
    sh.turned(o, [(-.002, .011), (.006, .009)], 'pin', (0, a + .028, BORE + .0775), UP, 7, caps=(False, True)); return o

def stock():
    """Two pressed struts and a plate, open between them. It folds to the left, round the upright pin."""
    s = sh.Obj('Stock', at=HINGE, turns=UP, degrees=-180, rest='open'); fr = sh.through('x')
    O = [(BUTT + .030, .468), (-.640, .518), (-.480, .530), (-.366, .530), (-.366, .240), (-.450, .222), (-.700, .148), (BUTT + .090, -.102), (BUTT + .052, -.108)]; H = [(BUTT + .165, .044), (-.470, .327), (-.442, .345), (-.442, .398), (-.470, .413), (BUTT + .155, .355)]
    sh.prism(s, sh.rounded(O, (.02, 0, .03, .008, .008, .03, 0, .03, .02), 3), fr, sh.soft_edge(-.029, .029, .008), 'stock', [sh.Hole(sh.rounded(H, (.03, .03, .02, .02, .03, .03), 3), .007, dens=.6)], 1.0, longest=.5, side_dens=.9)
    for q in (1, -1):                                                                                     # a long groove pressed into each strut, the way sheet is made stiff
        for a, b in (((-1.36, .0085), (-.58, .2360)),): sh.stamp(s, sh.stadium(a, b, .0150, 4), side(q, .0285), 'stock', .0055, .008, 1.0)
    P = [(BUTT + .000, .472), (BUTT + .020, .482), (BUTT + .064, .480), (BUTT + .100, .10), (BUTT + .110, -.130), (BUTT + .060, -.143), (BUTT + .044, -.134), (BUTT + .028, .10), (BUTT + .010, .32)]
    sh.prism(s, sh.rounded(P, (.008, .010, .02, 0, .02, .012, .008, 0, 0), 2), fr, sh.soft_edge(-.056, .056, .010), 'butt', dens=1.1, longest=.7)
    for z in (.42, .34, .26, .18, .10, .02, -.06): y = np.interp(z, (-.126, .10, .32, .49), (BUTT + .046, BUTT + .028, BUTT + .010, BUTT)); sh.box(s, (-.040, y - .006, z - .009), (.040, y + .008, z + .009), 'butt', .003, 'x', r=0, seg=1, dens=.8)          # ribs so that it does not slip off the shoulder
    for z0, z1 in ((.303, .359), (.415, .471)): sh.prism(s, hinge_ear(True), sh.through('z'), [(0, z0), (0, z1)], 'hinge', dens=1.1)
    sh.prism(s, sh.rounded([(-.030, -.400), (.0325, -.400), (.0325, -.350), (-.030, -.350)], .004, 2), sh.through('z'), sh.soft_edge(.250, .522, .004, seg=1), 'hinge', dens=1.0)
    sh.turned(s, [(-.002, .018), (.006, .015)], 'pin', (.0325, -.378, .385), RIGHT, 9, caps=(False, True)); return s

def guard():
    ak.guard([(1.330, .0950, .311, 0), (1.345, .1010, .296, 0), (1.400, .1040, .294, .002), (1.460, .1060, .318, .005), (1.520, .1070, .335, .014), (1.620, .1080, .338, .027), (1.780, .1080, .338, .027), (1.900, .1060, .340, .014), (1.975, .1040, .345, .004), (2.006, .0990, .356, 0)],
             [(1.452, .0950, .7665), (1.455, .0985, .7700), (1.476, .0985, .7700), (1.479, .0940, .7620), (1.560, .0975, .7710), (1.840, .0975, .7710), (1.972, .0940, .7620), (1.975, .0990, .7710), (2.026, .0990, .7710), (2.030, .0955, .7670)], ['cap'] * 3 + ['woodtop'] * 3 + ['cap'] * 3, ((1.570, 1.660), (1.780, 1.870)))

# ── sights ───────────────────────────────────────────────────────────────────
def sight_rear():
    """On the cover: a plate, two round ears, and between them the leaf one tips over, with a notch in both its arms."""
    s = sh.Obj('SightRear', at=(0, NOTCH, .752)); sh.box(s, (-.060, .625, .708), (.060, 1.120, .742), 'sightbase', .006, 'z', r=.012, seg=1, dens=1.1)
    E = [(.668, .738), (.912, .738), (.890, .786), (.862, .832), (.832, .862), (.796, .868), (.754, .862), (.720, .834), (.692, .786)]
    for q in (1, -1): sh.prism(s, sh.rounded(E, (0, 0, .03, .03, .03, .03, .03, .03, .03), 2), side(q), sh.soft_edge(.0425, .0560, .0035, seg=1), 'ear', dens=1.5)
    N = sh.rounded([(-.036, .744), (.036, .744), (.036, .838), (.028, .846), (.0120, .846), (.0075, .8225), (-.0075, .8225), (-.0120, .846), (-.028, .846), (-.036, .838)], (0, 0, .004, 0, 0, .003, .003, 0, 0, .004), 2); sh.prism(s, N, lambda a, c, h: np.array([a, NOTCH - h, c]), sh.soft_edge(-.007, .007, .0020, seg=1), 'notch', dens=2.4)
    sh.box(s, (-.034, NOTCH, .757), (.034, NOTCH + .085, .769), 'leaf', .002, 'z', seg=1, dens=2.2); sh.turned(s, [(-.0600, .010), (.0600, .010)], 'pin', (0, NOTCH + .010, .763), RIGHT, 8)
    for y in (1.000, 1.075): sh.turned(s, [(-.002, .013), (.005, .009)], 'rivet', (0, y, .742), UP, 7, caps=(False, True), dens=1.2)
    return s
def sight_front():
    """Over the gas block: one steep block round barrel and gas tube, the post between two ears."""
    o = sh.Obj('SightFront', at=(0, FS, BORE)); y0, y1 = 2.026, 2.220
    sh.turned(o, [(y0, .0700), (y1 - .004, .0700), (y1, .066)], 'fsight', (0, 0, BORE), FRONT, 18, dens=1.0); sh.turned(o, [(y0, .0700), (y0 + .070, .0700), (y0 + .076, .064)], 'fsight', (0, 0, GAS), FRONT, 18, dens=1.0)
    P = [(y0 + .004, .470), (y1 - .004, .470), (y1 - .004, .600), (y1 - .012, .720), (y0 + .050, .720), (y0 + .010, .700)]
    sh.prism(o, sh.rounded(P, (0, 0, .02, .01, .02, .012), 2), sh.through('x'), sh.soft_edge(-.044, .044, .008, seg=1), 'fsight', dens=1.1)
    for q in (1, -1):
        m = o.mark(); E = [(y0 + .044, .705), (y1 - .012, .705), (y1 - .010, .800), (y1 - .022, .846), (y1 - .046, .860), (y0 + .108, .860), (y0 + .088, .842), (y0 + .064, .775)]; sh.prism(o, sh.rounded(E, (0, 0, .02, .016, .016, .010, .016, .02), 2), side(q), sh.soft_edge(.030, .0458, .004, seg=1), 'ear', dens=1.4)
    sh.turned(o, [(.712, .019), (.735, .019), (.739, .0115), (AIM, .0082)], 'post', (0, FS, 0), UP, 9, caps=(False, True), dens=1.4)
    for z in (.560, .680): sh.turned(o, [(-.002, .012), (.004, .010)], 'pin', (.0435 if z > .6 else .0640, FS + .02, z), RIGHT, 8, caps=(False, True), dens=1.0)
    return o

GRIP = ((.316, .055, .170, .084, 0), (.232, .046, .168, .082, 0), (.196, .024, .146, .080, 2)) + tuple((z * (1 if z > -.05 else 1.09), y - (.002 if z > 0 else .014), d, w, t) for z, y, d, w, t in ak.GRIP[2:])          # its shoulder reaches forward to the guard
def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS)
    body(); barrel(); muzzle(); stock(); ak.grip(GRIP); guard(); sight_rear(); sight_front(); ak.magazine(**MAG, ribs=0, foot_h=.022, slide=11, round_=(.345, .0290)); ak.bolt(piston=1.60); ak.trigger(); return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, BORE), Sight=(0, NOTCH, AIM), Support=(0, 1.700, .138))
ALONE = ('Bolt', 'Mag', 'Stock')
PICS = ('hero', 'right', 'left', 'back34', 'close', 'fp_hip', 'fp_aim')
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((4.4, 6.0, 2.15), (0, .80, .05), 68), 'right': ((12.2, .57, .4), (0, .57, .05), 96), 'left': ((-12.2, .57, .4), (0, .57, .05), 96), 'back34': ((-4.0, -5.0, 2.5), (0, .45, .10), 58), 'close': ((1.75, 4.1, 1.20), (0, 1.95, .52), 64),
    'port': ((2.1, .60, 1.35), (.05, .93, .52), 78), 'rear': ((-1.25, -1.9, 1.30), (0, .05, .52), 62), 'leaf': ((-.42, -.05, 1.35), (0, .86, .74), 80), 'nose': ((1.75, 4.1, 1.20), (0, 2.15, .52), 74), 'butt': ((-2.0, -3.3, 1.05), (0, -1.05, .24), 62), 'guard': ((2.6, 2.6, .95), (0, 1.65, .50), 66),
    'flank': ((-2.7, .10, 1.10), (0, .55, .40), 62), 'under': ((2.2, -.1, -1.0), (0, .55, .22), 60), 'magtop': ((1.0, -.2, 1.9), (0, 1.02, .30), 90), 'wayside': ((9, .45, .25), (0, .45, .05), 82), 'waybelow': ((-3.0, -2.2, -2.9), (0, .30, .15), 58), 'wayabove': ((-1.2, -.3, 8), (0, .2, .2), 74), 'hinge': ((-1.3, -1.5, 1.0), (-.03, -.36, .40), 78)}
