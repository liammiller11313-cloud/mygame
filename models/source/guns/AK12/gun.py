"""gun.py: the shape of the AK-12 after the owner's own model. A prop for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand. What it shares with its family (receiver, bolt, guard, catch, trigger) is in families/ak.py;
what the modern one has of its own is here: the angular cover with its rail, the rail handguard, the telescoping stock, the rubber grip, the ribbed magazine with its windows."""
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); UP_ = os.path.join(HERE, *(['..'] * (3 if os.path.basename(HERE) == 'final' else 2))); [sys.path.insert(0, q) for q in (os.path.join(UP_, 'kit'), os.path.join(UP_, 'families')) if q not in sys.path]
import numpy as np, shape as sh, ak
from ak import UP, DOWN, BACK, FRONT, RIGHT, LEFT, HW, BOT, EDGE, BORE, FACE, PORT, tool, side, loft
NAME, CLASS = 'AK12', 'Rifle'
BUTT, MUZ, AIM = -1.526, 3.660, .876                    # the butt's end, the muzzle, the line of aim
REAR, NOSE = -.204, 1.326                               # the receiver's back and front
TOP, RH, PITCH, SLOT = .738, .052, .0595, .0275         # the flat the rail stands on, how high the rail is, its teeth
FS, NOTCH = 2.842, .075                                 # the front sight's post and the rear sight's notch along the gun
TUBE = .432                                             # the middle of the stock's tube
P = lambda x, y: ((x - 469.8) / 286.3, .511 - (y - 155) / 286.3)          # a place in the owner's color picture -> along the gun, up
MAG = dict(top=(.918, .390), long=1.120, deep=.482, wide=.158, lean=4.5, bend=25)          # its curve measured along both edges of the owner's color picture
WINDOWS = [P(*q) for q in ((787, 240), (795, 284), (804, 327), (816, 370), (832, 412))]
BOXES = dict(receiver=(560, 170, 640, 200), cover=(560, 95, 800, 108), front=(860, 110, 905, 145), guard=(860, 165, 900, 205), side=(930, 95, 1050, 125), rail=(620, 78, 800, 86), mag=(700, 240, 760, 480), grip=(420, 320, 480, 390), stock=(110, 165, 320, 195), stocklow=(80, 215, 100, 340), butt=(45, 180, 65, 350), gasblock=(1250, 130, 1290, 165), barrel=(1310, 145, 1360, 162), brake=(1410, 145, 1510, 162), selector=(500, 160, 560, 180), worn=(490, 150, 520, 180))          # places in the owner's picture to compare color at

def rail(o, place, long, w=.124, h=RH, deep=.021, dens=1.0, cut=True, sink=.002):
    """A rail with every tooth, cheap: the edges' breaks are left to the baked normals. place(a along it, b across, up). cut: with the overhang under its teeth, for the one near the eye."""
    n = int((long + SLOT) / PITCH); a0 = (long - (n * PITCH - SLOT)) / 2; hw = w / 2; f = h - deep; out = np.array(place(0, 0, 1)) - np.array(place(0, 0, 0)); d = np.array(place(1, 0, 0)) - np.array(place(0, 0, 0))
    low = [(-hw * .76, -.002), (-hw * .76, f - .010), (-hw * .92, f), (hw * .92, f), (hw * .76, f - .010), (hw * .76, -.002)] if cut else [(-hw * .92, -sink), (-hw * .92, f), (hw * .92, f), (hw * .92, -sink)]
    I = sh.grid(o, [[place(a, b, z) for b, z in low] for a in (0, long)], 'rail', closed=False, out=out, dens=dens); sh.cap(o, I[0], 'rail', -d, dens); sh.cap(o, I[-1], 'rail', d, dens); c = deep * .55
    sec = [(-hw * .92, f - .0006), (-hw, f + deep * .34), (-hw + c, h), (hw - c, h), (hw, f + deep * .34), (hw * .92, f - .0006)] if cut else [(-hw * .92, f - .0006), (-hw + c, h), (hw - c, h), (hw * .92, f - .0006)]; T = [sh.Twins(), sh.Twins(), sh.Twins()]
    for i in range(n):
        with T[i % 3]:
            J = sh.grid(o, [[place(a0 + i * PITCH + q, b, z) for b, z in sec] for q in (0, PITCH - SLOT)], 'rail', closed=False, out=out, dens=dens); sh.cap(o, J[0], 'rail', -d, dens * .8); sh.cap(o, J[-1], 'rail', d, dens * .8)

# ── the receiver ─────────────────────────────────────────────────────────────
W0, W1 = .0955, .0630                                   # the cover's half width at its foot and at the flat under the rail
def cover_section(t, inset=0.0, low=EDGE - .0025):
    """Angular: a straight flank, a fold, a slanted shoulder, a flat back. t: how high it is there; what would stand higher lies flat (that makes its slanted end)."""
    H = [(W0, low), (W0, .6240), (.0885, .6400), (W1 + .004, .7280), (W1 - .008, TOP), (0, TOP)]; H = [(max(x - inset, 0), min(z - inset * (z > .60), t - inset)) for x, z in H]; return H + [(-x, z) for x, z in H[-2::-1]]
def cover(b):
    m = b.mark(); loft(b, [(-.198, .5480), (-.176, .5960), (-.150, .6240), (-.128, .6420), (-.012, TOP - .004), (.004, TOP), (.60, TOP), (1.212, TOP)], lambda y, t: cover_section(t), 'cover', 1.15)
    for f in (lambda t: loft(t, [(-.150, .585), (-.105, .645), (.010, TOP - .001), (1.30, TOP - .001)], lambda y, z: cover_section(z, .0155, EDGE - .02), 'inside', .4, split=1),
              lambda t: sh.prism(t, sh.rounded([(PORT[0], .500), (PORT[1] + .012, .500), (PORT[1] + .012, .6150), (PORT[0] + .035, .6150), (PORT[0], .585)], (0, 0, .012, .02, .02), 3), sh.through('x'), [(0, .030), (0, .13)], 'cutedge', dens=.7),
              lambda t: sh.prism(t, sh.rounded([(.335, .494), (PORT[0] + .05, .494), (PORT[0] + .05, .5720), (.335, .5720)], (0, 0, 0, .022), 3), sh.through('x'), [(0, .050), (0, .127)], 'cutedge', dens=.5)): sh.carve(b, tool(f), m)
    # a long shallow field pressed into both flanks behind the port, as the original has it, and a lip over the port
    for s in (1, -1):
        sh.prism(b, sh.rounded([(-.075, .548), (.300, .548), (.262, .610), (-.075, .610)], 0, 2), side(s, W0), [(-.0040, -.002), (-.0010, .0062), (.0065, .0062), (.0100, .0010)], 'coverfield', caps=(False, True), dens=1.3)
    sh.plate(b, np.array([(PORT[0] - .015, .6150), (PORT[1] + .014, .6150), (PORT[1] + .014, .6270), (PORT[0] - .015, .6270)]), side(1, W0), [(0, -.004), (.002, .0075)], 'cover', 1.1)
def body():
    b = sh.Obj('Body'); ak.receiver(b, REAR, NOSE, well=(.648, 1.206), dimple=None); cover(b)
    # the block at the back: it closes the receiver, the stock's tube goes into it; a catch across the cover holds it down
    m = b.mark(); sh.prism(b, sh.rounded([(-.1015, .285), (.1015, .285), (.1015, .530), (.082, .556), (-.082, .556), (-.1015, .530)], (.02, .02, .008, 0, 0, .008), 2), sh.through('y'), sh.soft_edge(REAR - .012, -.040, .007, seg=1), 'trunnion', dens=1.2)
    def sling(t):
        for s in (1, -1): sh.turned(t, [(.052, .030), (.120, .030)], 'socketin', (0, -.122, .417), (s, 0, 0), 10, dens=.8)
    sh.carve(b, tool(sling), m)
    for s in (1, -1):
        c = (s * .1015, -.122, .417); sh.turned(b, [(-.002, .0425), (.0060, .0390), (.0060, .0300), (-.0030, .0290)], 'ring', c, (s, 0, 0), 14, caps=(False, False), dens=1.3)
        for z in (.338, .500): sh.turned(b, [(-.002, .0150), (.0055, .0130)], 'rivet', (s * .1015, -.100 if z < .4 else -.170, z), (s, 0, 0), 7, caps=(False, True), dens=1.2)
    sh.prism(b, sh.rounded([(-.185, .566), (-.140, .566), (-.140, .598), (-.185, .598)], .010, 2), sh.through('x'), [(0, -.100), (0, .100)], 'catchbar', dens=1.4)
    for s in (1, -1): sh.turned(b, [(-.002, .0210), (.0080, .0185)], 'pin', (s * .100, -.1625, .582), (s, 0, 0), 9, caps=(False, True), dens=1.3)
    f = lambda a, c, h: np.array([a, REAR - .012 - h, c]); sh.prism(b, sh.rect(.052, .030, .008, 2, (0, .5400)), f, [(0, -.004), (0, .009), (.004, .013)], 'button', caps=(False, True), dens=1.4)          # the end of the spring's rod
    # the thick front: a plate on both flanks with its step, rivets, and the block the cover hinges on
    for s in (1, -1):
        top = .4960 if s > 0 else .5180
        sh.prism(b, sh.rounded([(.905, BOT + .006), (NOSE, BOT + .006), (NOSE, top), (.955, top), (.905, top - .045)], (0, 0, 0, .012, .012), 2), side(s, HW), [(0, -.003), (0, .0050), (.003, .0075)], 'plate', dens=1.2, caps=(False, True))
        sh.plate(b, np.array([(1.000, .345), (1.290, .345), (1.290, .405), (1.030, .405)]), side(s, HW + .0075), [(0, -.002), (.0025, .0055)], 'plate', 1.2)
        T = sh.Twins()
        for y, z in ((.945, .335), (.985, .455), (1.285, .450)):
            with T: sh.turned(b, [(.004, .0145), (.0135, .0100)], 'rivet', (s * HW, y, z), (s, 0, 0), 6, caps=(False, True), dens=1.2)
    sh.prism(b, sh.rounded([(-.1035, .5225), (.1035, .5225), (.1035, .690), (.0720, .752), (-.0720, .752), (-.1035, .690)], (0, 0, .014, .014, .014, .014), 2), sh.through('y'), sh.soft_edge(1.208, NOSE, .007, seg=1), 'block', dens=1.2, longest=.35)
    sh.prism(b, sh.rounded([(1.210, .748), (1.320, .748), (1.320, .772), (1.303, .789), (1.227, .789), (1.210, .772)], (0, 0, .004, .006, .006, .004), 2), sh.through('x'), [(0, -.052), (0, .052)], 'block', dens=1.2)          # its knuckle, as high as the rail's teeth
    for s in (1, -1): sh.turned(b, [(-.002, .0240), (.0085, .0215)], 'pin', (s * .1035, 1.266, .655), (s, 0, 0), 10, caps=(False, True), dens=1.3); sh.turned(b, [(-.002, .015), (.006, .012)], 'rivet', (s * .1035, 1.266, .570), (s, 0, 0), 7, caps=(False, True), dens=1.2); sh.turned(b, [(-.002, .0135), (.004, .0115)], 'pin', (s * .052, 1.265, .770), (s, 0, 0), 8, caps=(False, True), dens=1.2)
    sh.cap(b, b.add([(.046 * math.cos(q), 1.2068, .649 + .046 * math.sin(q)) for q in np.arange(14) * math.pi / 7]), 'bore', BACK, .5)
    # the rail on the cover
    rail(b, lambda a, x, h: np.array([x, .418 + a, TOP + h]), .790, dens=1.2)
    [sh.turned(b, [(-.002, .0170), (.0050, .0150)], 'pin', (s * HW, y, .385), (s, 0, 0), 8, caps=(False, True), dens=1.2) for s in (1, -1) for y in (.330, .462)]; ak.rivets(b, [(.600, .352)]); selector(b); guard_strap(b)
    # the block of the catch behind the magazine, with its two rivets
    sh.prism(b, sh.rect(.070, .148, .008, 2, (.571, .239)), sh.through('x'), [(0, -.040), (0, .040)], 'catch', dens=1.0)
    for s in (1, -1):
        for z in (.200, .262)[s > 0:]: sh.turned(b, [(-.002, .0130), (.005, .0105)], 'rivet', (s * .040, .570, z), (s, 0, 0), 6, caps=(False, True), dens=1.1)
    return b
def guard_strap(b):
    """The strap round the trigger, and the lever before it the thumb lets the magazine go with."""
    p = np.array([(.5315, .3135), (.5300, .200), (.5180, .1300), (.4800, .1070), (.3000, .1090), (.2540, .1330), (.2300, .1800), (.2160, .2620), (.2100, .3135)]); sh.sweep(b, p, .041, [.0235, .0210, .0165, .0145, .0145, .0155, .0185, .0250, .0300], .0035, 'guardstrap', dens=.9)
    sh.prism(b, np.array([(.602, .290), (.612, .206), (.628, .150), (.644, .108), (.634, .088), (.608, .092), (.594, .140), (.590, .290)]), sh.through('x'), [(.004, -.029), (0, -.025), (0, .025), (.004, .029)], 'catch')
SEL = (.128, .455)                                      # the selector's axle: farther back than on the old ones
def selector(b):
    """The pressed lever on the right: a wide plate that rises to the cover, a shelf along its foot for the thumb; on the left its small brother."""
    L = sh.rounded([(.052, .392), (.200, .392), (.420, .420), (.610, .450), (.716, .452), (.722, .474), (.700, .492), (.440, .500), (.345, .515), (.300, .600), (.232, .606), (.200, .560), (.150, .530), (.080, .520), (.050, .490)], (.03, .03, 0, 0, .012, 0, .012, 0, .04, .02, .03, 0, .03, .03, .03), 2)
    f = side(1, HW); sh.prism(b, L, f, [(0, .0015), (0, .0085), (.0030, .0110)], 'selector', dens=1.35, caps=(False, True))
    sh.prism(b, sh.rounded([(.185, .398), (.420, .426), (.690, .456), (.690, .4685), (.420, .4395), (.185, .4125)], .004, 2), f, [(0, .008), (0, .0240), (.0030, .0275)], 'selector', caps=(False, True), dens=1.2)
    sh.plate(b, sh.rounded([(.215, .466), (.430, .478), (.345, .492), (.285, .566), (.243, .566)], .016, 2), side(1, HW + .0108), [(-.003, -.001), (.004, .0050)], 'selector', 1.2)
    sh.turned(b, [(.008, .040), (.0195, .0365)], 'selector', f(SEL[0] - .012, SEL[1], 0), RIGHT, 14, caps=(False, True), dens=1.4); sh.screw(b, f(SEL[0] - .012, SEL[1], .0200), RIGHT, .017, 35, 'slot', .0040, .0030, seg=10, dens=1.4)
    g = side(-1, HW); sh.prism(b, sh.rounded([(SEL[0] - .034, SEL[1] - .026), (SEL[0] + .070, SEL[1] - .014), (SEL[0] + .205, SEL[1] - .008), (SEL[0] + .216, SEL[1] + .008), (SEL[0] + .200, SEL[1] + .020), (SEL[0] + .070, SEL[1] + .022), (SEL[0], SEL[1] + .036), (SEL[0] - .034, SEL[1] + .026)], (.026, 0, .012, .012, .012, 0, .03, .03), 2), g, [(0, .0015), (0, .0110), (.0030, .0140)], 'selector', dens=1.4, caps=(False, True))
    sh.turned(b, [(.008, .024), (.0205, .0215)], 'pin', (-HW, *SEL), LEFT, 11, caps=(False, True), dens=1.3)

# ── barrel, muzzle ───────────────────────────────────────────────────────────
GT = .674                                               # the middle of the gas tube where it is seen
def barrel():
    r = sh.Obj('Barrel', at=(0, FACE, BORE)); at = (0, 0, BORE)
    sh.turned(r, [(-1.30, .079), (-FACE + .004, .079), (-FACE + .010, .073)], 'breech', at, BACK, 14, bore=[(-FACE + .010, .036), (-FACE - .010, .029), (-FACE - .09, .028)], dens=.7)
    sh.turned(r, [(1.31, .058), (3.170, .0495)], 'barrel', at, FRONT, 18, caps=(False, False), dens=1.0)
    sh.turned(r, [(1.33, .043), (2.760, .043)], 'gastube', (0, 0, GT), FRONT, 14, caps=(False, False), dens=1.0)
    # the gas block: a clamp round the barrel, a square body up to the tube, a plug in front with its lever, the loop for the sling
    y0, y1 = 2.704, 2.902; Q = [(y0, .456), (y1 - .004, .456), (y1, .470), (y1, .630), (y1 - .014, .720), (y0 + .070, .724), (y0 + .052, .640), (y0, .636)]
    m = r.mark(); sh.prism(r, sh.rounded(Q, (.012, 0, 0, 0, .014, .012, .02, 0), 2), sh.through('x'), sh.soft_edge(-.0580, .0580, .012, seg=1), 'gasblock', dens=1.2, longest=.5)
    sh.turned(r, [(y0 - .008, .0630), (y0 + .030, .0665)], 'gasblock', at, FRONT, 18, caps=(True, False), dens=1.0); sh.turned(r, [(y1 - .010, .0640), (y1 + .010, .0610)], 'gasblock', at, FRONT, 18, caps=(False, True), dens=1.1)
    sh.turned(r, [(y1 - .010, .038), (y1 + .024, .0365)], 'plug', (0, 0, GT), FRONT, 12, caps=(False, True), dens=1.2, flute=lambda q, y: .93 if q % 60 < 30 else 1.0)
    c = np.array([0, y1 + .034, GT - .006]); sh.tube(r, [c + (.0, .034 * math.cos(q), .034 * math.sin(q)) for q in np.linspace(math.radians(215), math.radians(-145), 10)], .0085, 'loop', 4, caps=(True, True), dens=.9)
    for s in (1, -1):
        for y, z in ((y0 + .100, .484),): sh.turned(r, [(-.002, .0130), (.004, .0110)], 'pin', (s * .058, y, z), (s, 0, 0), 7, caps=(False, True), dens=1.1)
        sh.plate(r, sh.rounded([(y0 + .070, .548), (y1 - .020, .548), (y1 - .020, .600), (y0 + .070, .600)], .008, 2), side(s, .058), [(-.003, -.002), (.002, .0055)], 'gasblock', 1.1)
    return r
def muzzle():
    """A thick piece: a knurled ring that locks it, then the brake with its side windows, open in front between four tongues."""
    a = 3.140; o = sh.Obj('Muzzle', at=(0, a, BORE)); at = (0, 0, BORE)
    sh.turned(o, [(a, .0635), (a + .097, .0630)], 'collar', at, FRONT, 18, dens=1.3)
    m = o.mark(); sh.turned(o, [(a + .095, .0530), (a + .113, .0610), (MUZ - .008, .0610), (MUZ, .0570)], 'brake', at, FRONT, 20, bore=[(MUZ, .0440), (MUZ - .330, .0400), (MUZ - .332, .0200)], mouth_pid='crown', bore_pid='brakein', bore_dens=1.0, dens=1.35)
    def cuts(t):
        sh.box(t, (-.012, MUZ - .090, .40), (.012, MUZ + .02, .62), 'brakecut', 0, 'z', r=0, seg=1, dens=.8)
    def cuts2(t): sh.box(t, (-.10, MUZ - .090, BORE - .012), (.10, MUZ + .02, BORE + .012), 'brakecut', 0, 'x', r=0, seg=1, dens=.8)
    def windows(t):
        for y in (MUZ - .290,): sh.prism(t, sh.rounded([(y, BORE - .022), (y + .100, BORE - .022), (y + .100, BORE + .022), (y, BORE + .022)], .012, 2), sh.through('x'), [(0, -.10), (0, .10)], 'brakecut', dens=.8)
    for q in (cuts, cuts2, windows): sh.carve(o, tool(q), m)
    return o

# ── the stock ────────────────────────────────────────────────────────────────
def stock():
    s = sh.Obj('Stock'); at = (0, 0, TUBE); fr = sh.through('x')
    sh.turned(s, [(-.238, .0985), (-.206, .100)], 'nut', at, FRONT, 24, dens=1.2, caps=(True, False), flute=lambda q, y: .955 if q % 60 < 16 else 1.0)          # the ring that locks the tube
    sh.turned(s, [(-.215, .0900), (-.500, .0900)], 'tube', at, FRONT, 22, caps=(False, False), dens=1.1); sh.box(s, (-.026, -.470, .318), (.026, -.236, .360), 'tube', .005, 'y', seg=1, dens=1.0)
    # the sleeve that slides on it: round above, its shoulder at the front
    sh.turned(s, [(-1.392, .0790), (-1.376, .0940), (-.566, .0970), (-.560, .1010), (-.465, .1010), (-.455, .0950)], 'stock', at, FRONT, 20, split=2, caps=(True, True), dens=1.1)
    # the body under it: an open frame, thinner than the sleeve
    q = lambda *a: [P(x, y) for x, y in a]
    O = q((70, 206), (343, 206), (340, 222), (331, 243), (318, 253), (298, 264), (270, 285), (112, 368), (100, 372), (70, 372)); W = q((112, 260), (141, 235), (158, 235), (146, 246), (147, 262), (154, 268), (190, 268), (201, 262), (262, 250), (270, 256), (268, 264), (186, 314), (115, 314)); T = q((95, 345), (130, 345), (112, 358), (102, 357))
    sh.prism(s, sh.rounded(O, (0, 0, .01, .03, .02, 0, 0, .03, .01, 0), 2), fr, sh.soft_edge(-.0420, .0420, .0080, seg=1), 'stock', [sh.Hole(sh.rounded(W, (0, .02, 0, .02, .02, 0, .01, 0, .01, 0, 0, 0, 0), 2), .005, dens=.8), sh.Hole(np.array(T), 0, dens=.7), sh.Hole(sh.circle(.0165, 8) + P(313, 243), 0, dens=.7)], 1.1, longest=.6)
    for k in (1, -1):                                       # what stands on its flanks: the rib along the brace, the thick foot of the sleeve
        g = side(k, .0420); sh.prism(s, sh.rounded(q((78, 206), (338, 206), (335, 219), (300, 224), (200, 226), (140, 226), (112, 236), (78, 236)), (0, 0, 0, 0, 0, 0, 0, 0), 2), g, [(0, -.010), (0, .0230), (.010, .0330)], 'stock', caps=(False, True), dens=1.1)
        sh.prism(s, sh.rounded(q((120, 321), (188, 317.5), (261, 273), (267, 279), (190, 323.5), (150, 341), (122, 339)), 0, 2), g, [(0, -.010), (.004, .0075)], 'stock', caps=(False, True), dens=1.0)
        sh.turned(s, [(-.002, .022), (.0080, .0195)], 'ring', g(*P(290, 243), 0), (k, 0, 0), 10, caps=(False, True), dens=1.2)
    # the lever that lets it slide
    sh.prism(s, sh.rounded(q((262, 270), (290, 262), (302, 262), (303, 281), (293, 286), (284, 277), (268, 288)), 0, 2), fr, [(0, -.028), (0, .028)], 'lever', dens=1.2)
    # the rubber butt: thick, a little slanted, teeth down its back
    y = lambda z: np.interp(z, (-.247, .20, .535), (P(47, 0)[0], P(37, 0)[0], P(35, 0)[0])); n = 12; z = np.linspace(-.232, .512, 2 * n + 1); back = [(y(c) - (.0075 if i % 2 else -.0045), c) for i, c in enumerate(z)]; B = [(P(78, 0)[0], .5300), (P(78, 0)[0], -.247), (P(50, 0)[0], -.250)] + back + [(P(41, 0)[0], .5340)]
    sh.prism(s, np.array(B), fr, sh.soft_edge(-.078, .078, .011, seg=1), 'butt', dens=1.05, longest=.75, side_dens=1.05)
    for k in (1, -1):
        g = side(k, .078); sh.plate(s, np.array(q((57, 170), (68, 170), (70, 345), (62, 345))), g, [(-.003, -.002), (.002, .0050)], 'butt', .8)
    sh.prism(s, np.array([(-.066, -.236), (.066, -.236), (.066, .505), (-.066, .505)]), lambda a, c, h: np.array([a, h, c]), [(0, P(76, 0)[0]), (0, P(90, 0)[0]), (.012, P(94, 0)[0])], 'stock', caps=(False, True), dens=1.0)          # the plate the rubber sits on
    return s

# ── the grip ─────────────────────────────────────────────────────────────────
GRIP = ((.300, -.168, .221, .076), (.246, -.128, .222, .078), (.205, -.100, .220, .080), (.150, -.0945, .206, .083), (.108, -.103, .186, .085), (.070, -.118, .152, .086), (.035, -.134, .146, .087), (-.052, -.175, .140, .087), (-.092, -.190, .106, .087), (-.135, -.201, .098, .087), (-.225, -.215, .080, .086), (-.300, -.2215, .076, .086), (-.336, -.222, .092, .084), (-.352, -.218, .096, .080))
def grip():
    """Rubber over a hard core: a hump for the web of the hand, waves for the fingers, a foot that hooks forward."""
    o = sh.Obj('Grip'); G = []
    for z, a, c, w in GRIP:
        L = sh.rounded([(-w, a), (w, a), (w, c), (-w, c)], (w * .90, w * .90, w * .66, w * .66), 3); t = -.10 * sh.smooth(z, -.20, -.36); G.append([(x, y, z + t * (y + .06)) for x, y in L])
    K = len(G[0]); I = sh.grid(o, G, 'grip', parts=[(0, K // 2, 1.05), (K // 2, K, 1.05)]); sh.cap(o, I[0], 'grip', UP, .3); sh.cap(o, I[-1], 'gripfoot', DOWN, .8)
    for s in (1, -1): c = P(463, 305); sh.turned(o, [(-.008, .036), (.0045, .0340)], 'gripdisc', (s * .0850, *c), (s, 0, 0), 11, caps=(False, True), dens=1.3)
    return o

# ── the handguard ────────────────────────────────────────────────────────────
G0, G1 = 1.330, 2.622
def upper_section(y, w, top, low=.520):
    H = [(w - .006, low), (w, low + .010), (w, .682), (w - .040, top - .004), (w - .052, top), (0, top)]; return H + [(-x, z) for x, z in H[-2::-1]]
def lower_section(y, w, zl, zt=.516):
    H = [(0, zl), (w - .040, zl), (w - .012, zl + .034), (w, zl + .070), (w, zt - .012), (w - .006, zt)]; return H + [(-x, z) for x, z in H[:0:-1]]
def guard():
    g = sh.Obj('Guard'); W = .1140; m = g.mark()
    loft(g, [(G0, W - .004, TOP), (G0 + .010, W, TOP), (2.405, W, TOP), (2.455, W, .716), (G1 - .008, W, .714), (G1, W - .006, .708)], upper_section, 'guard', 1.1)
    def slots(t):                                       # a round hole in each flank
        for s in (1, -1):
            for x, z, q in ((1132, .625, .030),): sh.turned(t, [(.075, q), (.20, q)], 'guardcut', (0, P(x, 0)[0], z), (s, 0, 0), 10, dens=.8)
    sh.carve(g, tool(slots), m)
    m = g.mark(); loft(g, [(G0 - .023, W, .304), (1.560, W + .002, .303), (1.668, W - .002, .366), (2.585, W - .002, .366), (G1, W - .004, .402)], lower_section, 'guard', 1.1)
    def channel(t):                                     # the long hollow down each flank
        for s in (1, -1): sh.prism(t, sh.rounded([(1.690, .402), (2.470, .402), (2.395, .476), (1.752, .476)], .016, 2), side(s), [(.004, W - .018), (0, W - .012), (-.004, W + .004)], 'guard', dens=1.0)
    sh.carve(g, tool(channel), m)
    up = lambda a, x, h: np.array([x, 1.342 + a, TOP + h]); rail(g, up, 1.062, dens=1.1, cut=False)
    rail(g, lambda a, x, h: np.array([-x, 1.628 + a, .366 - h]), .960, .124, .046, .021, .8, False)
    for s in (1, -1):                                   # on both flanks three short pieces of rail with a bar between them
        for y, n in ((1.606, 5), (1.922, 3), (2.106, 3)): L = n * PITCH - SLOT; rail(g, lambda a, x, h, y=y, s=s: np.array([s * (W + h), y + a, .640 + s * x]), L, .118, .042, .020, .95, False, .020)          # its foot goes in to where the flank slants away above it
        for y in (1.900, 2.090): sh.plate(g, sh.rect(.013, .127, 0, 2, (y - .002, .6385)), side(s, W), [(0, -.003), (.002, .036)], 'guard', .8)
        sh.turned(g, [(-.002, .0250), (.0060, .0230)], 'bolt', (s * (W + .002), P(901, 0)[0], P(0, 193)[1]), (s, 0, 0), 10, caps=(False, True), dens=1.4)
        sh.turned(g, [(-.002, .013), (.005, .011)], 'pin', (s * W, 2.560, .560), (s, 0, 0), 7, caps=(False, True), dens=1.0)
    return g

# ── sights ───────────────────────────────────────────────────────────────────
def sight_rear():
    """On the back end of the rail: a low bed, two cheeks, between them the leaf with its notch and its numbers, a wheel to move it."""
    s = sh.Obj('SightRear', at=(0, NOTCH, TOP)); y0, y1 = P(472, 0)[0], P(592, 0)[0]
    sh.prism(s, sh.rounded([(y0 - .002, TOP - .003), (y1, TOP - .003), (y1, .770), (y1 - .018, .788), (y0 + .030, .788), (y0 - .002, .762)], (0, 0, .01, .008, .02, .01), 2), sh.through('x'), sh.soft_edge(-.060, .060, .006, seg=1), 'sightbase', dens=1.4)
    E = [(y0 + .020, .780), (y1 - .004, .780), (y1 - .020, .822), (y1 - .060, .838), (y1 - .110, .826), (.205, .826), (.180, .846), (.130, .846), (.100, .852), (.046, .850), (y0 + .036, .826)]
    for q in (1, -1): sh.prism(s, sh.rounded(E, (0, 0, .02, 0, 0, 0, .014, .014, 0, .016, 0), 2), side(q), sh.soft_edge(.0425, .0580, .0035, seg=1), 'ear', dens=1.8)
    N = sh.rounded([(-.038, .786), (.038, .786), (.038, .868), (.030, .8800), (.0130, .8800), (.0085, .8570), (-.0085, .8570), (-.0130, .8800), (-.030, .8800), (-.038, .868)], (0, 0, .006, 0, 0, .004, .004, 0, 0, .006), 2); sh.prism(s, N, lambda a, c, h: np.array([a, NOTCH - h, c]), sh.soft_edge(-.012, .008, .0024, seg=1), 'notch', dens=2.4)
    sh.plate(s, np.array([(-.036, NOTCH + .008), (.036, NOTCH + .008), (.036, y1 - .030), (-.036, y1 - .030)]), sh.through('z'), [(0, .804), (0, .816), (.002, .818)], 'leaf', 2.4)
    sh.plate(s, sh.rect(.084, .036, 0, 2, (0, .218)), sh.through('z'), [(0, .806), (0, .822), (.003, .826)], 'slider', 1.6)
    sh.turned(s, [(-.066, .0135), (.066, .0135)], 'pin', (0, y1 - .050, .806), RIGHT, 10, dens=1.2)
    for q in (1, -1): sh.turned(s, [(-.002, .0210), (.0140, .0195)], 'knob', (q * .058, .115, .815), (q, 0, 0), 12, caps=(False, True), dens=1.6)
    return s
def sight_front():
    """Short, on the gas block: a foot, a post between two ears."""
    o = sh.Obj('SightFront', at=(0, FS, .720)); y0, y1 = P(1265, 0)[0], P(1298, 0)[0]
    sh.prism(o, sh.rounded([(y0 - .006, .705), (y1 + .004, .705), (y1 + .004, .738), (y1 - .004, .768), (y0 + .004, .768), (y0 - .006, .748)], (0, 0, .006, .006, .006, .006), 2), sh.through('x'), sh.soft_edge(-.047, .047, .007, seg=1), 'fsight', dens=1.3)
    E = [(y0 + .002, .760), (y1, .760), (y1 + .002, .850), (y1 - .004, .892), (y1 - .018, .902), (y0 + .022, .902), (y0 + .008, .890), (y0 + .002, .850)]
    for q in (1, -1): sh.prism(o, sh.rounded(E, (0, 0, 0, 0, .008, .008, 0, 0), 2), side(q), sh.soft_edge(.0330, .0470, .0038, seg=1), 'ear', dens=1.5)
    sh.turned(o, [(.762, .018), (.786, .018), (.790, .0118), (AIM, .0100)], 'post', (0, FS, 0), UP, 10, caps=(False, True), dens=1.6)
    return o

# ── the magazine ─────────────────────────────────────────────────────────────
def magazine():
    """Gray plastic, nearly straight: bars across its flanks, teeth down its back, five round windows down each side with the rounds behind them, lips, a slanted foot."""
    top, long, deep, wide = MAG['top'], MAG['long'], MAG['deep'], MAG['wide']; g = sh.Obj('Mag', at=(0, *top), slides=(0, math.sin(math.radians(9)), -math.cos(math.radians(9))), far=.64); m = g.mark()
    M = sh.magazine(g, top, long, deep, wide, 'mag', MAG['lean'], MAG['bend'], r=.026, wall=.012, open=.09, seg=5, foot=None, dens=1.05); L = []
    for y, z in WINDOWS:                                # where each lies on the magazine: how far down, how far forward
        s = min(np.linspace(0, long, 400), key=lambda s: abs(np.dot(np.array([y, z]) - M.at(s)[0], M.at(s)[1]))); c, _, f = M.at(s); L.append((s, float(np.dot(np.array([y, z]) - c, f))))
    def holes(t):
        for s, f in L:
            for k in (1, -1): sh.turned(t, [(.018, .0330), (.2, .0330)], 'windowcut', M.put(s, 0, f), (k, 0, 0), 10, dens=.8)
    sh.carve(g, tool(holes), m)
    for k in (1, -1):
        p = M.side(k)
        for s in (.235, .400, .560, .720, .880):        # the bars
            a, b = -deep / 2 + .024, np.interp(s, [q[0] for q in L], [q[1] for q in L]) - .062; sh.plate(g, np.array([(a, -.015), (b, -.015 - .02), (b, .015 - .02), (a, .015)]), lambda f, u, h, s=s: p(s + u, f, h), [(0, -.002), (.0065, .0070)], 'mag', .9)
        sh.plate(g, np.array([(.120, -deep / 2 + .070), (.120, -deep / 2 + .150), (.175, -deep / 2 + .150), (.190, -deep / 2 + .110), (.175, -deep / 2 + .070)]), p, [(-.002, -.002), (.003, .0060)], 'mag', 1.0)
    T = sh.Twins()
    for i in range(10):                                 # teeth down its back for a wet hand
        s = .185 + i * .083
        with T: sh.plate(g, sh.rect(.100, .034), lambda x, a, h, s=s: M.back(s + a, x, h), [(-.003, -.002), (.004, .0085)], 'mag', .7)
    F = [P(752, 500), P(764, 541), P(815, 541), P(900, 484), P(888, 452)]; sh.prism(g, sh.rounded(F, (.004, .012, .02, .012, .004), 2), sh.through('x'), sh.soft_edge(-.089, .089, .010, seg=1), 'magfoot', dens=1.1)
    for k in (1, -1):
        X = [(k * (wide / 2 - .0015), .012), (k * (wide / 2 - .0015), -.034), (k * (wide / 2 - .012), -.048), (k * .038, -.054), (k * .035, -.046), (k * (wide / 2 - .018), -.036), (k * (wide / 2 - .0100), .012)]; sh.prism(g, np.array(X), lambda x, a, f: M.put(a, x, f), [(0, -deep / 2 + .040), (0, .035)], 'lips', dens=.8)
    # the rounds: the two on top, and behind every window the noses of those that lie there
    R, q = .420, .0300; t = math.radians(2); sh.turned(g, [(0, q), (R * .57, q * .94), (R * .63, q * .8), (R * .85, q * .6), (R, q * .12)], ['case', 'case', 'bullet', 'bullet'], M.put(-.012, .004, -deep / 2 + .030), (0, math.cos(t), math.sin(t)), 9, dens=1.0)
    for s, f in L:
        for k in (1, -1):
            for d in (.0,):                     # only the side that looks out: a half round, case and nose
                w = np.radians((-85, -30, 30, 85)); sh.grid(g, [[M.put(s + d + r_ * math.sin(a), k * (.026 + r_ * math.cos(a)), f + u) for a in w] for u, r_ in ((-.050, q), (.006, q * .95), (.050, q * .72))], ['case', 'bullet'], closed=False, out=(k, 0, 0), dens=.8)
    b = M.back; sh.prism(g, sh.rounded([(-.024, .006), (.024, .006), (.024, .052), (-.024, .052)], .005, 2), lambda x, a, h: b(a, x, h), [(0, -.004), (0, .009), (.003, .012)], 'mag', caps=(False, True), dens=.8)
    return g

def shape(folder=None):
    G = sh.begin(folder or os.path.join(HERE, 'final'), NAME, CLASS)
    body(); barrel(); muzzle(); stock(); grip(); guard(); sight_rear(); sight_front(); magazine(); ak.bolt(piston=None); ak.trigger(); return G

POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ + .01, BORE), Sight=(0, NOTCH, AIM), Support=(0, 2.050, .122))
ALONE = ('Bolt', 'Mag')
LOOKS_TO = 'right'                                     # the owner's picture shows its right flank
PICS = ('hero', 'right', 'left', 'back34', 'close', 'fp_hip', 'fp_aim')
CAMS = {   # name: (eye, looks at, focal length), in the gun's own studs
    'hero': ((5.2, 7.4, 2.45), (0, 1.36, .10), 70), 'right': ((14.5, 1.06, .5), (0, 1.06, .08), 96), 'left': ((-14.5, 1.06, .5), (0, 1.06, .08), 96), 'back34': ((-5.0, -5.4, 2.9), (0, .92, .14), 56), 'close': ((-1.75, -1.75, 1.75), (0, .38, .60), 62),
    'port': ((2.3, .50, 1.35), (.05, .80, .52), 66), 'rear': ((-1.25, -1.9, 1.40), (0, .05, .56), 62), 'top': ((-.35, -.35, 2.6), (0, .90, .60), 60), 'leaf': ((-.60, -.75, 1.45), (0, .22, .80), 86), 'nose': ((2.3, 4.7, 1.15), (0, 3.05, .56), 70), 'butt': ((-1.9, -3.3, .95), (0, -1.05, .24), 58), 'guard': ((2.6, 2.9, 1.05), (0, 1.95, .50), 62),
    'flank': ((-2.9, .10, 1.10), (0, .55, .40), 58), 'under': ((2.2, -.1, -1.0), (0, .55, .22), 60), 'magtop': ((1.0, -.2, 1.9), (0, 1.02, .30), 90), 'magside': ((3.2, 1.6, .2), (0, 1.05, -.18), 66), 'wayside': ((9, .85, .25), (0, .85, .05), 92), 'waybelow': ((3.2, -1.2, -2.6), (0, .82, .15), 62), 'above': ((-1.5, .5, 8), (0, 1.06, .4), 62)}
