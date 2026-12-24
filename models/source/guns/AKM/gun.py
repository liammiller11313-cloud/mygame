"""gun.py: the shape of the AKM after the owner's own model. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand. What it shares with its family is in families/ak.py."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); UP_ = os.path.join(HERE, *(['..'] * (3 if os.path.basename(HERE) == 'final' else 2))); [sys.path.insert(0, q) for q in (os.path.join(UP_, 'kit'), os.path.join(UP_, 'families')) if q not in sys.path]
import numpy as np, shape as sh, ak
from ak import UP, DOWN, BACK, FRONT, RIGHT, LEFT, HW, BOT, EDGE, BORE, GAS, FACE, NOSE, tool, side, loft
NAME, CLASS = 'AKM', 'Rifle'
BUTT, MUZ, AIM = -1.550, 3.640, .821                    # the butt's end, the muzzle, the line of aim
SB, FS = (1.137, 1.535), 3.335                          # the rear sight's block along the gun, the front sight's post
ROD = .418
MAG = dict(top=(.796, .390), long=1.105, deep=.378, wide=.156, lean=10, bend=47)
BOXES = dict(stock=(1180, 170, 1480, 230), guardlow=(470, 140, 640, 180), guardbulge=(640, 140, 695, 190), guardtop=(470, 85, 610, 110), grip=(1050, 250, 1090, 340), mag=(740, 230, 820, 380), receiver=(900, 140, 1120, 190), worn=(770, 135, 820, 165), cover=(780, 100, 1070, 130), barrel=(150, 140, 235, 155), gastube=(320, 98, 410, 114), front=(90, 75, 112, 165), block=(645, 85, 730, 115), brake=(45, 140, 78, 158))          # places in the owner's picture to compare color at

def body():
    b = sh.Obj('Body'); ak.receiver(b); ak.cover(b); ak.button(b, (-.236, .5585), out=.013)
    ak.rivets(b, [(1.185, .455), (1.262, .455), (1.225, .372), (-.205, .455), (-.205, .355), (.600, .440)]); ak.axles(b); ak.selector(b); ak.trigger_guard(b); ak.catch(b)
    sh.prism(b, np.array([(-.258, .32), (-.1535, .32), (-.1535, .547), (-.215, .547), (-.258, .515)]), sh.through('x'), [(0, -HW + .012), (0, HW - .012)], 'trunnion')               # the block the stock is held by
    return b

def barrel():
    r = sh.Obj('Barrel', at=(0, FACE, BORE)); at = (0, 0, BORE)
    sh.turned(r, [(-1.30, .079), (-FACE + .004, .079), (-FACE + .010, .073)], 'breech', at, BACK, 18, bore=[(-FACE + .010, .042), (-FACE - .010, .035), (-FACE - .09, .034)], dens=.7)
    sh.turned(r, [(1.31, .050), (2.10, .049), (3.440, .0475)], 'barrel', at, FRONT, 20, caps=(False, False), split=1, dens=1.0)
    # the rear sight's block, with the tunnel the bolt's piston runs in
    P = [(SB[0], .505), (1.500, .505), (SB[1], .560), (SB[1], .734), (1.498, .770), (1.225, .774), (1.180, .760), (SB[0], .752)]
    sh.prism(r, sh.rounded(P, (0, .01, .01, .012, .02, .02, .02, 0), 2), sh.through('x'), sh.soft_edge(-.083, .083, .008, seg=1), 'block', dens=1.2, longest=.5)
    sh.cap(r, r.add([(.048 * math.cos(q), SB[0] - .0012, GAS + .048 * math.sin(q)) for q in np.arange(14) * math.pi / 7]), 'bore', BACK, .5)
    for s in (1, -1): sh.box(r, (s * .054, 1.215, .768), (s * .070, 1.500, .787), 'block', .003, 'x', seg=1, r=0)              # the leaf lies between two cheeks
    c = (.083, 1.462, .618); sh.turned(r, [(-.002, .024), (.012, .024), (.015, .020)], 'lever', c, RIGHT, 12, caps=(False, True)); sh.prism(r, sh.rounded([(-.090, .004), (0, -.016), (0, .016), (-.090, .024)], .006, 2), sh.look_frame(c, RIGHT), [(0, .002), (0, .010), (.002, .012)], 'lever', caps=(False, True)) # it holds the gas tube
    sh.turned(r, [(-.002, .021), (.007, .018)], 'lever', (-.083, 1.462, .618), LEFT, 9, caps=(False, True))
    # the gas tube, its vents, and the slanted block that lets the gas into it
    m = r.mark(); sh.turned(r, [(1.50, .064), (2.262, .064), (2.268, .071), (2.300, .071), (2.306, .0680), (2.700, .0680)], 'gastube', (0, 0, GAS), FRONT, 20)
    def vents(t):
        for y in (2.390, 2.480, 2.570):
            for s in (1, -1): n = np.array([s * math.cos(.35), 0, math.sin(.35)]); sh.turned(t, [(.040, .0165), (.10, .0165)], 'vent', (0, y, GAS), n, 8, dens=.5)
    sh.carve(r, tool(vents), m)
    P = [(2.650, .566), (2.700, .566), (2.735, .452), (2.750, .380), (2.812, .380), (2.830, .452), (2.905, .458), (2.905, .570), (2.835, .578), (2.722, .716), (2.650, .716)]
    m = r.mark(); sh.prism(r, sh.rounded(P, (.004, .02, .02, .012, .012, .02, .008, .010, .03, .022, .004), 2), sh.through('x'), sh.soft_edge(-.057, .057, .013, seg=1), 'gasblock', dens=1.1, longest=.6)
    sh.turned(r, [(2.642, .068), (2.645, .0755), (2.690, .0755)], 'gasblock', (0, 0, GAS), FRONT, 16, dens=1.0); sh.turned(r, [(2.724, .0605), (2.915, .0605), (2.921, .054)], 'gasblock', at, FRONT, 16, dens=1.0)
    for y in (2.755, 2.870): sh.turned(r, [(-.002, .012), (.004, .010)], 'pin', (.0565, y, .478), RIGHT, 8, caps=(False, True))
    # the cleaning rod under the barrel
    sh.turned(r, [(2.24, .0205), (3.440, .0205), (3.446, .015), (3.454, .0205), (3.474, .0195)], 'rod', (0, 0, ROD), FRONT, 9, dens=.9)
    # the steel cap that holds the lower guard, its lever, the loop for the sling
    L = ak.guard_low(2.24, .1075, .351, 0, .593); sh.prism(r, L, sh.through('y'), sh.soft_edge(2.234, 2.270, .006, seg=1), 'cap', dens=1.2)
    sh.tube(r, [(-.085, 2.248, .455), (-.150, 2.246, .448), (-.166, 2.246, .428), (-.166, 2.246, .330), (-.150, 2.246, .312), (-.085, 2.248, .372)], .0105, 'loop', 5, caps=(False, False), dens=.9)
    c = (.1075, 2.252, .475); sh.turned(r, [(-.004, .0165), (.008, .0135)], 'lever', c, RIGHT, 8, caps=(False, True)); return r

def muzzle():
    """The slanted brake: a tube cut off at a slant, its lower lip longer, so that the gas pushes the barrel down."""
    o = sh.Obj('Muzzle', at=(0, 3.44, BORE)); m = o.mark(); a, b = 3.440, 3.565
    sh.turned(o, [(a + .002, .0565), (a + .022, .0565), (a + .026, .0625), (b - .016, .0625), (b + .054, .0620)], 'brake', (0, 0, BORE), FRONT, 20, bore=[(b + .054, .0530), (b - .030, .0460), (b - .036, .0235), (b - .12, .0225)], mouth_pid='crown', bore_pid='brakein', bore_dens=1.0, dens=1.3)
    def slant(p):
        k = float(sh.smooth(p[1], b - .030, b + .050)); n = (p[0] * .45 - (p[2] - BORE)) / .0625; return p + np.array([0, k * (.021 * n), 0])
    sh.moved(o, m, slant); sh.turned(o, [(-.002, .010), (.004, .008)], 'pin', (0, a + .040, BORE - .0615), DOWN, 6, caps=(False, True)); return o

# ── wood ─────────────────────────────────────────────────────────────────────
def guard():
    ak.guard([(1.330, .0950, .311, 0), (1.400, .1000, .306, 0), (1.450, .1030, .316, .002), (1.510, .1060, .342, .007), (1.570, .1070, .352, .016), (1.680, .1070, .353, .027), (1.860, .1070, .353, .029), (2.030, .1060, .353, .020), (2.200, .1035, .353, 0), (2.2345, .1030, .353, 0)],
             [(1.524, .0950, .7665), (1.527, .0985, .7700), (1.550, .0985, .7700), (1.553, .0930, .7610), (1.700, .0960, .7670), (2.000, .0960, .7670), (2.206, .0930, .7610), (2.209, .0990, .7710), (2.246, .0990, .7710), (2.250, .0955, .7670)], ['cap'] * 3 + ['woodtop'] * 3 + ['cap'] * 3, ((1.690, 1.830), (1.950, 2.075)))

def stock():
    s = sh.Obj('Stock')
    def sec(y, w, lo, hi): L = sh.rounded([(-w, lo), (w, lo), (w, hi), (-w, hi)], (min(w * .92, .1), min(w * .92, .1), w * .80, w * .80), 4); return L
    P = np.array([(-.258, .0900, .280, .518), (-.300, .0915, .264, .526), (-.385, .0900, .234, .510), (-.470, .0880, .212, .484), (-.540, .0890, .205, .474), (-.610, .0910, .183, .483), (-.690, .0940, .159, .511), (-.770, .0970, .136, .526), (-1.180, .1050, .020, .528), (-1.522, .1110, -.066, .528)]); loft(s, P, sec, 'stock', 1.0, end_pid='stockend')
    # the tang of the receiver, let into the wood, with its two screws
    sh.sweep(s, [(-.250, .5215), (-.315, .5250), (-.400, .5065), (-.480, .4825)], [.036, .036, .034, .030], .0055, .002, 'tang', dens=1.3)
    for y, z, n in ((-.335, .5270, (0, -.20, .98)), (-.440, .5015, (0, -.25, .97))): sh.screw(s, (0, y, z), n, .0165, 20 if y > -.38 else 65, 'slot', .0045, .0030, seg=12, dens=1.5)
    # the steel butt plate, folded a little over the wood's top, with its little door
    f = lambda a, c, h: np.array([a, -1.522 - h, c]); m = s.mark(); L = np.array(sec(0, .1125, -.0685, .5305)); sh.prism(s, L, f, sh.soft_edge(-.012, .028, .007, 0, 1), 'plate', dens=1.0, side_dens=1.0)
    sh.prism(s, sh.stadium((0, .215), (0, .300), .046, 7), f, [(0, .024), (0, .0290), (.0016, .0305)], 'door', caps=(False, True), dens=1.1); sh.plate(s, sh.rect(.050, .018, .006, 2, (0, .168)), f, [(0, .0275), (.002, .0330)], 'door', 1)
    for z in (.440, .055): sh.screw(s, f(0, z, .028), BACK, .021, 15 if z > .2 else -50, 'slot', .0045, .0034, seg=14, dens=1.1)
    # the loop for the sling: on the left flank, low at the back, a small plate with two screws and a three-cornered wire hanging from it
    X, Y, Z = .1040, -1.262, .142; f = ak.side(-1, X); sh.prism(s, sh.rounded([(Y - .088, Z - .012), (Y - .060, Z - .032), (Y + .060, Z - .032), (Y + .088, Z - .012), (Y + .088, Z + .012), (Y + .060, Z + .032), (Y - .060, Z + .032), (Y - .088, Z + .012)], .012, 2), f, [(0, -.004), (0, .0060), (.0030, .0085)], 'swivel', caps=(False, True), dens=1.0)
    for y in (Y - .060, Y + .060): sh.turned(s, [(.007, .0175), (.0110, .0175), (.0135, .012)], 'rivet', f(y, Z, 0), LEFT, 8, caps=(False, True), dens=1.0)
    sh.box(s, (-X - .027, Y - .020, Z - .034), (-X - .004, Y + .020, Z + .034), 'swivel', .006, 'z', seg=1, r=.008, dens=1.0)
    x = -X - .018; sh.tube(s, [(x, Y - .004, Z + .026), (x, Y - .060, Z + .056), (x, Y - .132, Z + .086), (x, Y - .150, Z + .074), (x, Y - .118, Z - .020), (x, Y - .070, Z - .134), (x, Y - .052, Z - .142), (x, Y - .038, Z - .130), (x, Y - .010, Z - .028)], .0080, 'loop', 5, caps=(False, False), dens=.9); return s

# ── sights ───────────────────────────────────────────────────────────────────
LEAF = (1.118, 1.490, .0455, .7965)                     # from the notch to its hinge, half its width, its top
def sight_rear():
    s = sh.Obj('SightRear', at=(0, 1.490, .775)); y0, y1, w, t = LEAF
    sh.prism(s, sh.rounded([(-w, y0 + .004), (w, y0 + .004), (w, y1), (-w, y1)], (.003, .003, .012, .012), 3), sh.through('z'), sh.soft_edge(t - .013, t, .0025, seg=1), 'leaf', dens=3.0, side_dens=1.4)
    N = sh.rounded([(-.050, .7820), (.050, .7820), (.050, .8140), (.0400, .8250), (.0110, .8250), (.0065, .8045), (-.0065, .8045), (-.0110, .8250), (-.0400, .8250), (-.050, .8140)], (0, 0, .009, 0, 0, .003, .003, 0, 0, .009), 2); sh.prism(s, N, lambda a, c, h: np.array([a, y0 - h, c]), sh.soft_edge(-.018, .006, .0022, seg=1), 'notch', dens=1.8)
    a, b = 1.158, 1.206; sh.prism(s, sh.rounded([(-.064, .7830), (.064, .7830), (.064, .7995), (.050, .8055), (-.050, .8055), (-.064, .7995)], .003, 2), sh.through('y'), sh.soft_edge(a, b, .003, seg=1), 'slider', dens=1.6)
    for q in (1, -1): sh.box(s, (q * .062, a + .006, .7800), (q * .080, b - .006, .8025), 'slider', .003, 'x', r=0, seg=1, dens=1.3)
    sh.turned(s, [(-.060, .011), (.060, .011)], 'pin', (0, y1 - .006, .776), RIGHT, 8, dens=.8); return s
def sight_front():
    o = sh.Obj('SightFront', at=(0, FS, BORE)); y0, y1 = 3.262, 3.440
    sh.turned(o, [(y0 - .008, .0585), (y1 - .012, .0585), (y1 - .008, .054)], 'fsight', (0, 0, BORE), FRONT, 16, dens=1.0)
    P = [(y0, .505), (y0 + .010, .388), (y1 - .012, .388), (y1 - .006, .505), (y1 - .022, .600), (y1 - .030, .668), (y0 + .028, .668), (y0 + .014, .600)]
    sh.prism(o, sh.rounded(P, (.01, .014, .014, .01, .03, .006, .006, .03), 2), sh.through('x'), sh.soft_edge(-.034, .034, .008, seg=1), 'fsight', [sh.Hole(sh.rounded([(FS - .036, .580), (FS + .056, .580), (FS + .042, .645), (FS - .030, .645)], (.012, .012, .010, .010), 2), .004, dens=.7)], 1.1)
    for q in (1, -1):                                                                                 # the two ears that stand beside the post, leaning in at the top
        m = o.mark(); E = [(y0 + .020, .652), (y1 - .020, .652), (y1 - .014, .740), (y1 - .024, .814), (y1 - .052, .830), (y0 + .078, .826), (y0 + .058, .806), (y0 + .034, .720)]; sh.prism(o, sh.rounded(E, (0, 0, .02, .016, .016, .010, .016, .02), 2), sh.through('x'), sh.soft_edge(.030, .044, .004, seg=1), 'ear', dens=1.2)
        def curl(p, q=q): return np.array([q * (p[0] + .010 * (p[2] - .652) / .174), p[1], p[2]])
        v0 = m[0]; sh.moved(o, m, curl)
        if q < 0: o.f[m[1]:] = [f[::-1] for f in o.f[m[1]:]]; o.uv[m[1]:] = [u[::-1] for u in o.uv[m[1]:]]
    sh.turned(o, [(.655, .019), (.692, .019), (.696, .0115), (AIM, .0080)], 'post', (0, FS + .004, 0), UP, 9, caps=(False, True), dens=1.4)
    return o

def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS)
    body(); barrel(); muzzle(); stock(); ak.grip(); guard(); sight_rear(); sight_front(); ak.magazine(**MAG); ak.bolt(); ak.trigger(); return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, BORE), Sight=(0, LEAF[0], AIM), Support=(0, 1.800, .153))
ALONE = ('Bolt', 'Mag')
PICS = ('hero', 'right', 'left', 'back34', 'close', 'fp_hip', 'fp_aim')
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((5.2, 7.6, 2.55), (0, 1.42, .06), 70), 'right': ((14.5, 1.0, .5), (0, 1.0, .08), 96), 'left': ((-14.5, 1.0, .5), (0, 1.0, .08), 96), 'back34': ((-5.0, -5.6, 2.9), (0, .90, .14), 56), 'close': ((2.55, .10, 1.45), (.05, .72, .44), 62),
    'port': ((2.1, .60, 1.35), (.05, .93, .52), 78), 'rear': ((-1.25, -1.9, 1.30), (0, .05, .52), 62), 'top': ((-.35, -.35, 2.6), (0, .90, .60), 60), 'leaf': ((-.42, .25, 1.50), (0, 1.32, .72), 86), 'nose': ((2.3, 4.6, 1.15), (0, 3.02, .56), 74), 'butt': ((-1.7, -3.3, .95), (0, -1.40, .24), 66), 'guard': ((2.6, 2.6, .95), (0, 1.85, .50), 66),
    'flank': ((-2.7, .10, 1.10), (0, .55, .40), 62), 'under': ((2.2, -.1, -1.0), (0, .55, .22), 60), 'magtop': ((1.0, -.2, 1.9), (0, 1.02, .30), 90), 'wayside': ((9, .75, .25), (0, .75, .05), 92), 'waybelow': ((3.2, -1.2, -2.6), (0, .72, .15), 62)}
