"""gun.py: the shape of the DesertEagle, the heavy self-loading pistol of the game. A prop for a video game: the outside, and what a moved piece lets one see.

Studs, 6.5 to a meter. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. Everything seen from the side is written in millimeters of the real thing: how far
behind the muzzle, how far above the barrel's middle line. p(x, h) -> (y, z) in studs. 268 mm from muzzle to heel, 162 mm high, 32 mm wide, the barrel 150 mm.
Body (frame, guard, catches, springs) · Barrel (three-cornered, its rail, the front sight, the block in front) · Slide (its arms, the bolt, the piston, the safety) · SightRear · Hammer · Trigger · Grip (walnut) · Mag.
What makes it what it is: the barrel stands still. The slide runs back below it and behind it."""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__)); KIT = os.path.join(HERE, '..', '..', 'kit')
for q in (KIT, os.path.join(HERE, '..', '..', '..', 'kit')):
    if os.path.exists(os.path.join(q, 'shape.py')) and q not in sys.path: sys.path.insert(0, q)
import numpy as np, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
NAME, CLASS = 'DesertEagle', 'Pistol'
A = np.array
Q, X0, H0 = .0065, 226.0, 78.0                        # studs a millimeter; the middle of the hand
Y = lambda x: (X0 - x) * Q
Z = lambda h: (h + H0) * Q
W = lambda w: w * Q
p = lambda *a: A([(Y(x), Z(h)) for x, h in a])
sec = lambda *a: A([(W(x), Z(h)) for x, h in a])      # seen from behind: how far right, how high
side = lambda s: (lambda a, b, h: A([s * h, a, b]))
def outward(o, since=(0, 0)):
    """Makes every face added since a mark look out of its shell. The kit guesses that from the middle of the rings, which goes wrong for bent outlines (a frame, a spur)."""
    import bmesh
    v0, f0 = since; bm = bmesh.new(); V = [bm.verts.new(q) for q in o.v[v0:]]; F = []
    for f in o.f[f0:]:
        try: F.append(bm.faces.new([V[i - v0] for i in f]))
        except ValueError: F.append(None)
    bm.verts.index_update(); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for k, (f, g) in enumerate(zip(o.f[f0:], F)):
        if g is None: continue
        a = [v.index + v0 for v in g.verts]
        if a[(a.index(f[0]) + 1) % len(a)] != f[1]: o.f[f0 + k] = f[::-1]; o.uv[f0 + k] = o.uv[f0 + k][::-1]
    bm.free()
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    outward(t); return t
def pin(o, c, n, r, h=.0046, pid='pin', seg=9, dens=1.1): sh.plate(o, sh.circle(r, seg), sh.look_frame(c, n), [(0, -.003), (0, h * .5), (r * .4, h)], pid, dens)
def block(t, x0, x1, w0, w1, h0, h1, pid, r=0.0, dens=.5): sh.prism(t, sh.rounded(sec((w0, h0), (w1, h0), (w1, h1), (w0, h1)), W(r), 3), sh.through('y'), [(0, Y(x1)), (0, Y(x0))], pid, dens=dens)

# ── the numbers everything hangs on ──────────────────────────────────────────
BORE = Z(0)
SX0, SX1, SW, SB = 28.0, 243.0, 16.0, -28.0           # the slide: nose, back, half its width, its lower edge
BR = 150.0                                            # where the barrel ends and the bolt begins
FAR = 60.0                                            # how far the slide runs
FW, FT = 13.4, -28.5                                  # the frame: half its width, its top
SIGHT = 23.0                                          # the line of aim
LEAN = .200                                           # the magazine: millimeters back for each one down
MC = lambda h: 233.5 + (-139 - h) * LEAN              # its middle line
PIV = (239.0, -35.0)                                  # the hammer's pin
TPIN = (173.0, -38.5)                                 # the trigger's

def roof(w, low, top, half, foot, eave, ridge):
    """The gun's own section, from behind: upright sides, then two slopes up to a narrow back. foot, eave, ridge: how round its corners are."""
    return sh.rounded(sec((-w, low), (w, low), (w, eave[0]), (half, top), (-half, top), (-w, eave[0])), [W(q) for q in (foot, foot, eave[1], ridge, ridge, eave[1])], 3)

# ── the barrel ───────────────────────────────────────────────────────────────
def barrel():
    b = sh.Obj('Barrel', at=(0, Y(BR), BORE)); m = b.mark(); w = 15.7
    L = roof(w, -27.6, 10.0, 9.0, 1.6, (-1.2, 2.5), 1.5)
    sh.prism(b, L, sh.through('y'), [(W(.5), Y(BR)), (0, Y(BR - .5)), (0, Y(1.3)), (W(.4), Y(.35)), (W(1.25), Y(0))], 'barrel', [sh.Hole(sh.circle(W(8.0), 28) + (0, BORE), W(.45), W(2.6), 'crown', 'crown', dens=1.1)], longest=.40, dens=1.05, side_dens=1.05); outward(b, m)
    cut = lambda *q: sh.carve(b, tool(*q), m)
    cut(lambda t: sh.prism(t, sec((-20, -40), (20, -40), (20, -7.6), (11.2, -7.6), (11.2, -9.7), (-11.2, -9.7), (-11.2, -7.6), (-20, -7.6)), sh.through('y'), [(0, Y(170)), (0, Y(27.4))], 'barrelin', dens=.7))                                   # below, where the slide's arms lie: a ledge on each side
    cut(lambda t: sh.prism(t, p((-5, -14), (-1, -14), (6.5, -30), (-5, -30)), sh.through('x'), [(0, -.2), (0, .2)], 'barrel', dens=1.0))                                                                         # its chin runs back
    cut(lambda t: sh.turned(t, [(Y(BR + 5), W(7.35)), (Y(BR - 22), W(7.35))], 'chamber', (0, 0, BORE), FRONT, 20, dens=.7))                     # the chamber
    star = A([(q * math.cos(math.radians(a + d)), q * math.sin(math.radians(a + d))) for a in (45, 135, 225, 315) for d, q in ((-32, 8.5), (-13.5, 8.5), (-12, 10.8), (0, 10.9), (12, 10.8), (13.5, 8.5), (32, 8.5))]) * Q + (0, BORE)
    cut(lambda t: sh.prism(t, star, sh.through('y'), [(0, Y(BR + 5)), (0, Y(BR - 5.2))], 'breechring', dens=.8))                                                                                                     # what the bolt's four lugs lock into
    cut(lambda t: sh.turned(t, [(Y(40), W(5.0)), (Y(5), W(5.0))], 'cylin', (0, 0, Z(-18.2)), FRONT, 16, dens=.6))                                                                                                    # where the piston runs, in the block under the muzzle
    # the muzzle: a ring in a hollow, the bore deep in it
    c = (0, 0, BORE); sh.turned(b, [(Y(3.4), W(7.7)), (Y(2.0), W(7.7)), (Y(1.5), W(7.3))], 'muzzle', c, FRONT, 26, bore=[(Y(1.5), W(6.6)), (Y(2.1), W(6.1)), (Y(90), W(6.1))], bore_pid='bore', mouth_pid='muzzle', caps=(False, True), dens=1.4, bore_dens=.6)
    # the gas plug in the chin
    n = A([0, 16, -7.5]) / math.hypot(16, 7.5); c = A([0, Y(2.6), Z(-19.4)]); sh.turned(b, [(-.012, W(5.6)), (.0040, W(5.6)), (.0068, W(4.9))], 'plug', c, n, 20, caps=(False, True), dens=1.2, bore=[(.0068, W(3.0)), (.0020, W(2.7))], bore_pid='slot')
    # the rail
    sh.rail(b, lambda a, x, h: A([x, Y(23) - a, Z(10) + h]), Y(23) - Y(141), 'rail', w=W(21), h=W(7.0), pitch=W(10.0), slot=W(5.1), deep=W(3.0), base=W(7.6), dens=.95)
    sight_front(b); return b
def sight_front(b):
    """A foot let into the barrel, a blade with a steep back, a gold bead in it."""
    m = b.mark(); sh.prism(b, sh.rounded(p((5.0, 9.0), (6.0, 13.6), (21.0, 13.6), (22.0, 9.0)), W(.8), 2), sh.through('x'), sh.soft_edge(W(-7.2), W(7.2), W(.8), seg=1), 'sight', dens=1.2)
    sh.prism(b, sh.rounded(p((6.8, 12.5), (10.0, 19.5), (13.6, SIGHT), (17.6, SIGHT), (19.8, 12.5)), (0, W(3), W(2.4), W(.5), 0), 3), sh.through('x'), sh.soft_edge(W(-1.6), W(1.6), W(.4), seg=1), 'sight', dens=1.5)
    t = A([0, Y(17.6) - Y(19.8), Z(SIGHT) - Z(12.5)]); n = A([0, -t[2], t[1]]); n /= np.linalg.norm(n); n = n if n[1] < 0 else -n; c = A([0, Y(17.6), Z(SIGHT)]) - t / np.linalg.norm(t) * W(1.75); sh.turned(b, [(-.004, W(1.3)), (.0014, W(1.3)), (.0034, W(.9))], 'bead', c, n, 14, caps=(False, True), dens=2.4)

# ── the slide ────────────────────────────────────────────────────────────────
SER = (204.2, 221.2, -25.4, .6)                        # the cuts for the fingers: front, back, from, to
def slide():
    s = sh.Obj('Slide', at=(0, Y(BR), BORE), slides=BACK, far=round(W(FAR), 4)); m = s.mark(); L = roof(SW, SB, 16.0, 8.6, 1.4, (.4, 3.0), 2.0)
    sh.prism(s, L, sh.through('y'), [(W(1.2), Y(SX1)), (W(.35), Y(SX1 - .35)), (0, Y(SX1 - 1.2)), (0, Y(SX0 + .8)), (W(.8), Y(SX0))], 'slide', longest=.34, dens=1.0, side_dens=1.2); outward(s, m)
    cut = lambda *q: sh.carve(s, tool(*q), m)
    cut(lambda t: sh.prism(t, sh.rounded(p((BR + .3, 30), (BR + .3, -7.2), (10, -7.2), (10, 30)), (0, W(1.4), 0, 0), 3), sh.through('x'), [(0, -.2), (0, .2)], 'slide', dens=1.0))                              # everything before the bolt: here the barrel lies
    cut(lambda t: block(t, 10, BR + 3, -11.7, 11.7, -10.3, 0, 'slidein')); cut(lambda t: block(t, 39, 229, -11.7, 11.7, -40, -10.0, 'slidein', dens=.45))
    cut(lambda t: block(t, 224, 260, -4.6, 4.6, -40, -10.2, 'slidein', 1.0, .8))                                                                                                                                    # room for the hammer
    cut(lambda t: sh.turned(t, [(Y(203), W(10.7)), (Y(140), W(10.7))], 'slidein', (0, 0, BORE), FRONT, 24, dens=.6))
    cut(lambda t: sh.prism(t, sh.rounded(p((BR - 4, -5.6), (199, -5.6), (199, 30), (BR - 4, 30)), (0, W(2.4), 0, 0), 4), sh.through('x'), [(0, W(-4.2)), (0, .2)], 'port', dens=.9))                             # the window
    x0, x1, h0, h1 = SER; k = .30
    def pockets(t):
        for q in (1, -1): sh.prism(t, sh.rounded(p((x0 + k * 13 - .4, h0), (x1 + k * 13 + .4, h0), (x1 - k * 13 + .4, h1), (x0 - k * 13 - .4, h1)), W(.8), 2), side(q), [(0, W(SW - .95)), (0, W(SW + 4))], 'slide', dens=.9)
    cut(pockets); cut(lambda t: sh.prism(t, sh.rounded(p((136.5, -31), (143.5, -31), (143.5, -24.6), (136.5, -24.6)), (0, 0, W(1), W(1)), 3), side(-1), [(0, W(13.4)), (0, W(SW + 3))], 'cut', dens=.8))               # the notch that holds it open
    for q in (1, -1): sh.serrations(s, lambda a, b, h, q=q: A([q * (W(SW - .95) + h), Y(x0 + k * 13) - a, Z(h0) + b]), W(x1 - x0), W(h1 - h0), 9, 'serr', up=W(1.05), lean=-W(k * 26), flat=.40, dens=1.05, soft=W(1.6), slant=.14)
    # the bolt: a thick bright drum with four lugs; what the window shows, and what looks at the chamber
    c = (0, 0, BORE); u = lambda x: Y(x)
    sh.turned(s, [(u(202), W(10.15)), (u(161.5), W(10.15)), (u(159.8), W(8.9)), (u(157.9), W(8.9)), (u(156.8), W(10.15)), (u(151.6), W(10.15)), (u(150.9), W(9.4))], 'bolt', c, FRONT, 32, flute=lambda a, y: 1.0 if y < Y(157) or (a % 90) < 22 or (a % 90) > 68 else .84, caps=(False, True), bore=[(u(150.9), W(7.1)), (u(153.2), W(6.9))], bore_pid='bolt', dens=1.0, bore_dens=1.0)
    sh.plate(s, sh.circle(W(1.3), 8), sh.look_frame((0, u(153.2), BORE), FRONT), [(0, -.001), (.0008, .0012)], 'slot', 1.0); f = lambda a, b, h: A([h, a, b])
    sh.prism(s, sh.rounded(p((152.0, -1.7), (152.0, 1.7), (168.5, 1.4), (168.5, -1.4)), W(.5), 2), f, [(0, W(8.0)), (0, W(10.4)), (W(.4), W(10.75))], 'extractor', caps=(False, True), dens=1.2)
    n = 7; g = [(W(10.5) * math.cos(t), BORE + W(10.5) * math.sin(t), Y(x)) for t, x in zip(np.radians(np.linspace(18, 86, n)), np.linspace(176, 192, n))]                                                     # the slanted track that turns the bolt
    G = [[A([a * k_, y + e, BORE + (b - BORE) * k_]) for a, b, y in g] for k_, e in ((1.0, -W(1.9)), (1.0, W(1.9)))]; sh.grid(s, G, 'slot', closed=False, out=A([.6, 0, .8]), dens=.7)
    # the nose: what holds both arms together, and the piston that the gas pushes
    sh.turned(s, [(u(30), W(4.5)), (u(12.5), W(4.5)), (u(11.0), W(3.8))], 'piston', (0, 0, Z(-18.2)), FRONT, 16, caps=(False, True), dens=.9)
    # its back: a plate, the firing pin's end
    b = lambda x, z, h: A([x, Y(SX1) - h, z]); sh.plate(s, sh.rounded(sec((-5.2, -7.0), (5.2, -7.0), (5.2, 7.5), (-5.2, 7.5)), W(1.4), 3), b, [(0, -.002), (0, .0040), (W(.4), .0062)], 'stop', 1.1); pin(s, (0, Y(SX1) - .0055, Z(1.2)), BACK, W(1.9), .0040)
    for q in (1, -1): safety(s, q); pin(s, (q * W(SW), Y(193.0), Z(-22.0)), (q, 0, 0), W(1.7), .0030)
    return s
def safety(s, q):
    """The lever at the back, on both sides: a round boss and a wing that points forward."""
    f = side(q); c = (234.0, -9.6); sh.turned(s, [(-.010, W(5.6)), (W(2.2), W(5.6)), (W(2.9), W(4.9))], 'control', (q * W(SW), Y(c[0]), Z(c[1])), (q, 0, 0), 22, caps=(False, True), dens=1.2)
    L = sh.rounded(p((236.5, -4.9), (231.0, -4.0), (224.4, -2.4), (221.6, -3.6), (221.6, -8.6), (224.6, -10.4), (230.0, -14.0), (236.0, -14.4)), (0, 0, W(1.6), W(1.6), W(1.6), W(1.6), 0, 0), 3); sh.prism(s, L, f, [(0, W(SW - .5)), (0, W(SW + 2.6)), (W(.6), W(SW + 3.3))], 'control', caps=(False, True), dens=1.4)
    sh.plate(s, sh.circle(W(1.9), 10), sh.look_frame((q * W(SW + 2.9), Y(c[0]), Z(c[1])), (q, 0, 0)), [(0, -.001), (.0010, .0022)], 'pin', 1.2)
def sight_rear():
    """Driven into the back of the slide from the side: a wide block, a square notch, two white dots."""
    s = sh.Obj('SightRear', at=(0, Y(BR), BORE), slides=BACK, far=round(W(FAR), 4)); m = s.mark()
    sh.prism(s, sh.rounded(p((219.0, 15.2), (221.5, 20.6), (226.5, SIGHT), (236.0, SIGHT), (236.6, 15.2)), (0, W(1.6), W(1.4), W(.4), 0), 3), sh.through('x'), sh.soft_edge(W(-10.6), W(10.6), W(.9), seg=2), 'sight', dens=1.3)
    sh.carve(s, tool(lambda t: sh.prism(t, sec((-2.3, 19.2), (2.3, 19.2), (2.3, 30), (-2.3, 30)), sh.through('y'), [(0, Y(240)), (0, Y(210))], 'sight', dens=1.1)), m)
    for x in (-5.4, 5.4): sh.plate(s, sh.circle(W(1.28), 12), sh.look_frame((W(x), Y(236.18), Z(20.5)), (0, -1, -.077)), [(0, -.0015), (.0006, .0009)], 'dot', 2.2)
    sh.screw(s, (W(10.6), Y(230.0), Z(18.6)), RIGHT, W(1.9), 35, 'slot', .0030, .0022, .0022, seg=12, dens=1.2); return s

# ── the frame ────────────────────────────────────────────────────────────────
def well(t, more=0.0, low=-150, high=-20): sh.prism(t, sh.rect(W(23.4 + more), W(40.6 + more), W(2.4), 3), lambda a, b, h: A([a, Y(MC(h)) + b, Z(h)]), [(0, low), (0, high)], 'well', dens=.34)
def body():
    b = sh.Obj('Body'); m = b.mark()
    P = [(9.0, FT), (244, FT), (250, -31.0), (256.5, -34.6), (262.4, -37.6), (264.2, -40.4), (261.6, -43.4), (255.0, -46.8), (250.6, -50.6), (246.0, -54.0), (246, -72), (206, -72), (200.5, -66.0), (195.0, -62.6), (193.0, -52.4), (187.5, -47.4), (179, -46.4), (128, -45.8), (108, -45.0), (17.0, -43.6), (11.0, -39.0), (9.0, -34)]
    R = [1.7, 1.7, 3, 3, 1.7, 1.7, 1.7, 3, 2, 1.7, 1.7, 1.7, 1.7, 1.7, 3, 3, 0, 0, 0, 3, 2, 1.7]
    sh.prism(b, sh.rounded(p(*P), [W(q) for q in R], 3), sh.through('x'), [(W(1.55), W(-FW)), (W(.45), W(-FW + .45)), (0, W(-FW + 1.55)), (0, W(FW - 1.55)), (W(.45), W(FW - .45)), (W(1.55), W(FW))], 'frame', longest=.5, dens=1.05, side_dens=.85); outward(b, m)
    cut = lambda *q: sh.carve(b, tool(*q), m)
    def flanks(t):                                                                                                                                                                                                   # its tail narrows
        for q in (1, -1): sh.prism(t, A([(q * W(w), Y(x)) for w, x in ((FW + 3, 240.6), (FW + .35, 242.6), (FW - 1.0, 248.6), (FW - 3.2, 255.6), (FW - 7.2, 264.0), (FW - 9, 267), (FW + 3, 267))]), sh.through('z'), [(0, Z(-60)), (0, Z(-20))], 'frame', dens=1.0)
    cut(flanks)
    cut(lambda t: well(t)); cut(lambda t: block(t, 235.6, 257.4, -4.8, 4.8, -43.4, -10, 'slotin', 1.2, .6))                                                                                                                    # where the hammer stands
    cut(lambda t: sh.box(t, (W(-3.6), Y(181), Z(-53)), (W(3.6), Y(165), Z(-39)), 'slotin', .001, 'x', seg=1, dens=.4))                                                                                               # what the trigger hangs in
    def scoops(t):                                                                                                                                                                                                   # behind the trigger, where the finger comes in
        for q in (1, -1): sh.turned(t, [(-W(13), .004), (-W(11), W(3.4)), (-W(7), W(5.6)), (0, W(6.6)), (W(7), W(5.6)), (W(11), W(3.4)), (W(13), .004)], 'frame', (q * W(FW + 4.7), Y(188.5), Z(-52.5)), (0, .28, 1), 14, dens=.8)
    cut(scoops)
    # its rails between the slide's arms, and the two springs that lie on them
    m2 = b.mark(); sh.prism(b, p((12, FT - .6), (12, -26.4), (234, -26.4), (234, FT - .6)), sh.through('x'), [(0, W(-10.9)), (0, W(10.9))], 'framein', dens=.45, longest=.6); sh.carve(b, tool(lambda t: well(t, .3, -60)), m2)
    block(b, 232.3, 233.9, -4.3, 4.3, -27.2, -10.5, 'slotin', .3, 1.0)                                                                                                                                                # a block behind the magazine: without it one looks past the hammer onto the first round
    for q in (1, -1): sh.turned(b, [(Y(171), W(3.5)), (Y(28.2), W(3.5))], 'spring', (q * W(5.6), 0, Z(-24.6)), FRONT, 10, dens=.7, caps=(True, True))
    for q in (1, -1): sh.turned(b, [(-.020, W(4.1)), (.0030, W(4.1)), (.0055, W(3.4))], 'pin', (q * W(5.8), Y(9.0), Z(-34.4)), FRONT, 12, caps=(False, True), dens=1.0)                                                          # the ends of their rods
    # the guard: its front stands nearly straight and is hollow, for the finger of the other hand; a corner that points forward, a flat underside, and up behind the trigger
    g = [(109.2, -43.4), (110.6, -49.0), (111.6, -55.0), (111.7, -61.0), (110.6, -66.8), (108.9, -71.6), (108.9, -75.6), (112.4, -78.5), (119.0, -79.6), (132.0, -80.2), (150.0, -80.4), (167.0, -79.8), (180.5, -76.6), (190.4, -70.8), (196.6, -65.0)]; k = 24; t = sh.by_turn(p(*g), k, .75); q = sh.spline(p(*g), t=t)
    sh.sweep(b, q, np.interp(t, [0, .10, .24, .34, .72, .9, 1], [W(10.8), W(8.2), W(7.4), W(7.2), W(6.4), W(7.6), W(9.6)]), np.interp(t, [0, .08, .16, .26, .5, .85, 1], [W(4.6), W(2.9), W(2.4), W(2.3), W(2.05), W(2.5), W(3.0)]), W(1.0), 'guard', dens=1.05, crown=.0012)
    fittings(b); return b
def fittings(b):
    L, R = side(-1), side(1); f = W(FW)
    # left: the slide's catch, a long lever on a pin
    S = sh.rounded(p((164.0, -31.0), (164.0, -38.6), (170.0, -41.4), (178.0, -39.4), (199.0, -37.0), (209.6, -37.4), (211.0, -31.6), (204.0, -29.9), (170.0, -29.6)), [W(q) for q in (2, 3, 3, 4, 3, 1.6, 1.6, 1, 1.5)], 3); sh.prism(b, S, L, [(0, f - .004), (0, f + W(1.9)), (W(.6), f + W(2.5))], 'control', caps=(False, True), dens=1.3)
    sh.prism(b, sh.rounded(p((199.0, -35.8), (209.8, -36.2), (210.6, -31.2), (199.0, -31.0)), W(1), 2), L, [(0, f), (0, f + W(4.4)), (W(.7), f + W(5.1))], 'control', caps=(False, True), dens=1.3); sh.ribs(b, lambda a, z, h: L(Y(200.7) - a, Z(-35.3) + z, f + W(5.0) + h), [W(1.9 * i) for i in range(5)], W(3.8), W(.95), 'control', up=W(.6), bev=.0016, dens=1.0)
    sh.screw(b, (-f - W(2.4), Y(169.4), Z(-34.6)), LEFT, W(2.9), 65, 'slot', .0036, .0026, .0026, seg=14, dens=1.3)
    # the lock that lets the barrel go, over the front of the guard: a lever left, a button right
    S = sh.rounded(p((95.0, -30.4), (92.4, -35.0), (95.0, -39.8), (100.5, -40.4), (104.0, -37.6), (114.6, -36.6), (115.6, -33.8), (114.0, -31.6), (104.0, -31.0)), [W(q) for q in (2.5, 3, 2.5, 2.5, 2.5, 1.4, 1, 1.2, 2.5)], 3); sh.prism(b, S, L, [(0, f - .004), (0, f + W(1.8)), (W(.6), f + W(2.4))], 'control', caps=(False, True), dens=1.3)
    sh.turned(b, [(0, W(3.3)), (W(3.2), W(3.3)), (W(3.7), W(2.7))], 'button', (-f, Y(98.4), Z(-35.2)), LEFT, 16, caps=(False, True), dens=1.2); sh.ribs(b, lambda a, z, h: L(Y(108.6) - a, Z(-36.0) + z, f + W(2.3) + h), [W(1.8 * i) for i in range(3)], W(3.7), W(.85), 'control', up=W(.5), bev=.0014, dens=1.0)
    sh.turned(b, [(-.004, W(5.2)), (W(.7), W(5.2)), (W(1.2), W(4.7))], 'ring', (f, Y(98.4), Z(-35.2)), RIGHT, 20, caps=(False, True), dens=1.1); sh.turned(b, [(0, W(3.5)), (W(2.4), W(3.5)), (W(3.0), W(2.8))], 'button', (f, Y(98.4), Z(-35.2)), RIGHT, 16, caps=(False, True), dens=1.3)
    # the magazine's button, left; its other end, right
    c = (200.4, -55.4); sh.turned(b, [(-.004, W(5.3)), (W(.8), W(5.3)), (W(1.3), W(4.8))], 'ring', (-f, Y(c[0]), Z(c[1])), LEFT, 20, caps=(False, True), dens=1.1); sh.turned(b, [(0, W(3.9)), (W(3.6), W(3.9)), (W(4.2), W(3.3))], 'button', (-f, Y(c[0]), Z(c[1])), LEFT, 16, caps=(False, True), dens=1.4); sh.screw(b, (f, Y(c[0]), Z(c[1])), RIGHT, W(3.1), 110, 'slot', .0050, .0028, .0030, seg=14, dens=1.2)
    # pins, and the plate a number stands on
    T = sh.Twins()
    for s, x, h, r in ((1, *TPIN, 2.1), (1, 238.8, -34.8, 2.6), (-1, 238.8, -34.8, 2.6), (1, 224.5, -38.6, 1.7), (-1, 224.5, -38.6, 1.7), (1, 150.5, -36.0, 1.7), (-1, 150.5, -36.0, 1.7)): pin(b, (s * f, Y(x), Z(h)), (s, 0, 0), W(r))

# ── hammer, trigger ──────────────────────────────────────────────────────────
def hammer():
    o = sh.Obj('Hammer', at=(0, Y(PIV[0]), Z(PIV[1])), turns=RIGHT, degrees=46, rest='down')
    L = [(234.6, -36.0), (236.4, -31.0), (241.2, -26.0), (244.4, -20.0), (244.0, -4.5), (244.6, 3.6), (248.8, 5.4), (253.6, 4.4), (258.6, 4.6), (263.4, 6.4), (265.0, 4.6), (262.4, .4), (257.6, -3.4), (254.4, -9.0), (253.0, -18.0), (250.4, -27.0), (245.8, -36.4), (239.0, -39.6)]
    m = o.mark(); sh.prism(o, sh.rounded(p(*L), [W(q) for q in (3, 2, 3, 2, 1, 1.4, 2, 3, 3, .8, .8, 3, 3, 3, 5, 5, 4, 3)], 2), sh.through('x'), sh.soft_edge(W(-3.9), W(3.9), W(.8), seg=1), 'hammer', [sh.Hole(sh.circle(W(2.0), 12) + p((248.9, -11.0))[0], W(.4), dens=.7)], dens=1.3); outward(o, m)
    def wide(q): x, h = X0 - q[1] / Q, q[2] / Q - H0; return A([q[0] * (1 + .42 * float(sh.smooth(x, 252, 262)) * float(sh.smooth(h, -2, 4))), q[1], q[2]])                                                                                              # the spur is broader than the rest
    sh.moved(o, m, wide); return o
def trigger():
    o = sh.Obj('Trigger', at=(0, Y(TPIN[0]), Z(TPIN[1])), turns=RIGHT, degrees=-12); q = sh.spline(p((174.8, -40.0), (177.8, -49.0), (178.4, -56.6), (176.2, -64.0), (171.8, -69.8), (167.4, -73.0)), 11); s = np.linspace(0, 1, 11)
    sh.sweep(o, q, np.interp(s, [0, .25, .8, 1], [W(3.0), W(4.4), W(4.4), W(3.4)]), np.interp(s, [0, .25, .7, 1], [W(4.0), W(2.7), W(1.8), W(1.0)]), W(.8), 'trigger', dens=1.3, crown=.0024); return o

# ── the grip: two halves of walnut that go right round ───────────────────────
#        front           back         half width, how square
RINGS = [((198.2, -62.8), (248.6, -47.4), 12.6, 4.6), ((196.0, -63.4), (250.8, -47.8), 14.7, 4.4), ((194.6, -65.2), (252.4, -49.6), 16.5, 4.0), ((194.0, -69.0), (253.4, -54.4), 17.8, 3.5), ((194.7, -76.0), (254.4, -63.6), 18.9, 3.1), ((196.4, -86.0), (256.0, -76.2), 19.6, 2.8), ((199.4, -97.0), (258.4, -89.8), 19.5, 2.7), ((202.2, -107.5), (261.4, -103.0), 18.8, 2.8),
         ((204.0, -117.0), (264.4, -114.0), 18.2, 2.9), ((203.8, -125.0), (267.0, -123.5), 18.1, 3.0), ((202.4, -131.2), (268.8, -130.4), 18.6, 3.1), ((202.6, -135.4), (269.2, -134.9), 18.7, 3.2), ((204.0, -137.8), (268.0, -137.5), 17.7, 3.2), ((206.4, -138.8), (266.0, -138.6), 15.9, 3.2)]
def grip():
    o = sh.Obj('Grip', at=(0, Y(231), Z(-92))); m = o.mark(); n = 20; a = np.arange(n) * 2 * np.pi / n + np.pi; G = []
    for F, B, w, e in RINGS:
        f, b = p(F, B); c, d = (f + b) / 2, (f - b) / 2; ca, sa = np.cos(a), np.sin(a); u = np.sign(ca) * np.abs(ca) ** (2 / e); v = np.sign(sa) * np.abs(sa) ** (2 / e); w_ = W(w) * (1 - .15 * np.clip(u, 0, 1) ** 2); G.append([(w_[i] * v[i], *(c + d * u[i])) for i in range(n)])
    I = sh.grid(o, G, 'wood', dens=1.12, parts=[(0, n // 2, 1.12), (n // 2, n, 1.12)]); sh.cap(o, I[-1], 'woodfoot', DOWN, .75); sh.cap(o, I[0], 'wood', UP, .4)
    sh.carve(o, tool(lambda t: well(t, 1.0, -150, -30)), m)
    # what holds the halves together: a screw on the right; on the left a stone in a silver rim sits over its other end
    x, h, r = STONE; w = wide_at(x, h); sh.screw(o, (w + .0008, Y(x), Z(h)), RIGHT, W(3.3), 25, 'slot', .0060, .0030, .0034, seg=16, dens=1.3, pid='gripscrew'); sh.turned(o, [(-.012, W(4.6)), (.0010, W(4.6)), (.0022, W(4.2))], 'washer', (w, Y(x), Z(h)), RIGHT, 18, caps=(False, True), dens=1.0)
    c = (-w + .0040, Y(x), Z(h)); sh.turned(o, [(-.012, W(r + 1.1)), (.0052, W(r + 1.1)), (.0072, W(r + .55))], 'silver', c, LEFT, 24, bore=[(.0072, W(r)), (.0030, W(r - .2))], bore_pid='silver', dens=1.3, caps=(False, True)); sh.turned(o, [(.0020, W(r - .05)), (.0068, W(r * .86)), (.0098, W(r * .56)), (.0110, W(r * .20))], 'stone', c, LEFT, 18, caps=(False, True), dens=1.7); return o
STONE = (229.0, -64.5, 4.5)
def wide_at(x, h):
    """How far the wood stands out at a place seen from the side."""
    best = None
    for (F, B, w, e), (F2, B2, w2, e2) in zip(RINGS, RINGS[1:]):
        for t in np.linspace(0, 1, 9):
            f, b = [A(F) * (1 - t) + A(F2) * t, A(B) * (1 - t) + A(B2) * t]; c, d = (f + b) / 2, (f - b) / 2; u = float((A((x, h)) - c) @ d / (d @ d)); q = c + d * u; k = abs(q[1] - h) + abs(q[0] - x)
            if abs(u) < 1 and (best is None or k < best[0]): ww, ee = w * (1 - t) + w2 * t, e * (1 - t) + e2 * t; best = (k, W(ww) * (1 - .15 * max(u, 0) ** 2) * (1 - abs(u) ** ee) ** (1 / ee))
    return best[1]

# ── the magazine ─────────────────────────────────────────────────────────────
TOP = -12.6
def magazine():
    d = A([0, -LEAN, -1.0]); d /= np.linalg.norm(d); g = sh.Obj('Mag', at=(0, Y(MC(-60)), Z(-60)), slides=tuple(d), far=.88); m = g.mark(); at = lambda a, b, h: A([a, Y(MC(h)) + b, Z(h)]); w, dp = 21.6, 38.6
    sh.prism(g, sh.rect(W(w), W(dp), W(2.6), 3), at, [(0, -139.5), (0, -19.0), (W(1.0), -16.5), (W(2.6), TOP)], 'mag', caps=(True, True), longest=.6, dens=.75)
    sh.carve(g, tool(lambda t: sh.prism(t, sh.rounded(A([(W(-6.3), W(-17.6)), (W(6.3), W(-17.6)), (W(6.9), W(30)), (W(-6.9), W(30))]), 0, 2), at, [(0, -27.0), (0, 0)], 'maginside', dens=.6)), m)                                                                          # its lips: open above and in front
    # the first round, blunt and thick
    ax = A([0, .985, .17]); ax /= np.linalg.norm(ax); c = A([0, Y(MC(-20.5)) - W(16.6), Z(-21.4)]); sh.turned(g, [(0, W(6.2)), (W(.7), W(6.7)), (W(1.4), W(6.7)), (W(1.9), W(5.9)), (W(2.8), W(6.75)), (W(24.5), W(6.7))], 'case', c, ax, 14, caps=(True, False), dens=1.0)
    sh.turned(g, [(W(24.4), W(6.45)), (W(28.5), W(6.1)), (W(32.4), W(4.7)), (W(33.6), W(3.9))], 'bullet', c, ax, 14, bore=[(W(33.6), W(2.7)), (W(31.4), W(.12))], bore_pid='slot', caps=(False, True), dens=1.1)
    # its foot: a thick plate with a lip in front
    P = sh.rounded(A([(W(-12.4), Y(264.4)), (W(12.4), Y(264.4)), (W(13.2), Y(216)), (W(10.2), Y(203.6)), (W(-10.2), Y(203.6)), (W(-13.2), Y(216))]), [W(q) for q in (5, 5, 6, 3.5, 3.5, 6)], 3); sh.prism(g, P, lambda a, b, h: A([a, b, Z(-139.2 - h)]), [(W(.6), 0), (0, .6), (0, 4.6), (W(.5), 5.6), (W(1.7), 6.2)], 'magfoot', dens=1.0); return g

def shape(folder=HERE):
    G = sh.begin(folder, NAME, CLASS); body(); barrel(); slide(); sight_rear(); hammer(); trigger(); grip(); magazine(); return G
r4 = lambda *a: tuple(round(float(c), 4) for c in a)
POINTS = dict(Grip=(0, 0, 0), Muzzle=r4(0, Y(-.5), BORE), Sight=r4(0, Y(236.5), Z(SIGHT)), Support=r4(0, .16, -.10), Eject=r4(W(12), Y(174), Z(8)))
MORE = {}
EXTRA = {'SightRear': {'on': 'Slide'}}
