"""ak.py: what the guns of one family share: receiver, cover, bolt, selector, guard, trigger, grip, magazine, pins, their paint, and how they are built and drawn.
Props for a video game: the outside only, and what a moved piece lets one see.

Studs, 5.9 to a meter. Muzzle +Y, top +Z, right +X, (0, 0, 0) = the middle of the closed hand. Every gun of the family has its receiver at the same place, so a function without arguments builds the AKM's part."""
import sys, os, math, json
HERE = os.path.dirname(os.path.abspath(__file__)); KIT = os.path.join(HERE, '..', 'kit'); REF = os.path.join(HERE, '..', 'guns', 'ref')
if KIT not in sys.path: sys.path.insert(0, KIT)
import numpy as np, shape as sh, surface as su, marks as mk
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
HW, BOT, EDGE, BORE, GAS = .0975, .309, .525, .511, .649               # half width, underside and upper edge of the receiver; the barrel's and the gas tube's middle
REAR, FACE, NOSE = -.262, 1.150, 1.325                                  # the receiver's back, the breech, its front
CTOP, PORT = .724, (.700, 1.135)                                        # the cover's top; the ejection port along the gun
PIVOT, ARM, SET = (.200, .458), .520, -2.0                              # the selector: where it turns, how long, and how it stands (degrees): on its upper mark
FAR = .575                                                              # how far the bolt runs
HANDLE = .960
side = lambda s, x=0.0: (lambda a, b, h: np.array([s * (x + h), a, b]))  # a flank: along the gun, up, out
def tool(*build):
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def loft(o, rows, section, pid, dens=1.0, ends=(True, True), split=2, end_pid=None):
    """Rings along the gun: rows [(y, ...)], section(*row) -> outline (x, z)."""
    G = [[(x, r[0], z) for x, z in section(*r)] for r in rows]; K = len(G[0]); q = np.linspace(0, K, split + 1).round().astype(int); I = sh.grid(o, G, pid, parts=[(a, b, dens) for a, b in zip(q, q[1:])])
    d = np.sign(rows[-1][0] - rows[0][0])
    if ends[0]: sh.cap(o, I[0], end_pid or pid, (0, -d, 0), dens)
    if ends[1]: sh.cap(o, I[-1], end_pid or pid, (0, d, 0), dens)
    return I

# ── the receiver ─────────────────────────────────────────────────────────────
def receiver(b, rear=REAR, front=NOSE, well=(.580, 1.045), dimple=(.890, .385), cut_z=.503):
    """A box of pressed sheet: rounded below, open above; the magazine's well, the bolt's room, the dip under the port, the dimple over the magazine."""
    m = b.mark(); L = sh.rounded([(-HW, BOT), (HW, BOT), (HW, EDGE), (-HW, EDGE)], (.020, .020, .004, .004), 3); sh.prism(b, L, sh.through('y'), sh.soft_edge(rear, front, .006, seg=1), 'receiver', longest=.35, dens=1.1)
    dent = lambda s: lambda t: sh.prism(t, sh.rect(.168, .074, .034, 4, dimple), side(s), [(.016, HW - .012), (.010, HW - .0105), (0, HW - .002), (-.004, HW + .0015)], 'receiver', dens=1.1)
    for f in (lambda t: sh.box(t, (-HW + .014, -.150, .345), (HW - .014, FACE, .640), 'inside', 0, 'y', seg=1, dens=.4), lambda t: sh.box(t, (-.0845, well[0], .20), (.0845, well[1], .40), 'inside', 0, 'z', r=.018, seg=1, dens=.4),
              lambda t: sh.prism(t, sh.rounded([(PORT[0] + .030, cut_z), (PORT[1], cut_z), (PORT[1], .60), (PORT[0] - .01, .60), (PORT[0] - .01, EDGE)], (.02, .010, 0, 0, 0), 3), sh.through('x'), [(0, .05), (0, HW + .01)], 'cutedge', dens=.7), *((dent(1), dent(-1)) if dimple else ())): sh.carve(b, tool(f), m)          # one after the other: where two cutters overlap in one tool the metal stays (dimple=None: a flat flank, as on the modern one)
def rivets(b, spots, sides=(1, -1), r=.0155, h=.0065):
    for s in sides:
        T = sh.Twins()
        for y, z in spots:
            with T: sh.turned(b, [(-.002, r), (h, r * .62)], 'rivet', (s * HW, y, z), (s, 0, 0), 7, caps=(False, True), dens=1.2)
def axles(b, spots=((.330, .385), (.462, .385)), left=((.200, .458, .024),)):
    """The ends of the pins the trigger and the hammer turn on, and on the left that of the selector."""
    for s in (1, -1):
        T = sh.Twins()
        for y, z in spots:
            with T: sh.turned(b, [(-.002, .0170), (.0050, .0150)], 'pin', (s * HW, y, z), (s, 0, 0), 9, caps=(False, True), dens=1.2)
    for y, z, r in left: sh.turned(b, [(-.002, r), (.0050, r), (.0075, r - .005)], 'pin', (-HW, y, z), LEFT, 10, caps=(False, True), dens=1.2)

# ── the pressed cover ────────────────────────────────────────────────────────
def cover_section(top=CTOP, out=0.0, inset=0.0, low=EDGE - .0025, rib=0.0):
    """Half of it, then the other half: straight flanks, a shoulder, a round back. rib: how far the back is pressed out."""
    P = [(.0955, low, 0), (.0950, .606, .1), (.0845, .655, 1), (.0675, .690, 1), (.0400, .714, 1), (0, CTOP, 1)]; s = (top - low) / (CTOP - low); H = []
    for x, z, k in P: H.append((max(x - inset, 0), low + (z - low) * s - inset * (z > .61) * min(1, (z - .55) / .12) , k))
    N = [(.0, .0), (.5, .10), (.85, .55), (.65, .78), (.35, .94), (0, 1)]; H = [(x + n[0] * rib * k, z + n[1] * rib * k) for (x, z, k), n in zip(H, N)]; return [(x, z) for x, z in H] + [(-x, z) for x, z in H[-2::-1]]
def cover(b, front=PORT[1] + .003, slope=((-.246, .545), (-.190, .597), (-.120, .660), (-.064, .706), (-.030, .721)), ribs=(.110, .295, .480, .665, .850, 1.035), up=.0030, port_top=.640, dens=1.2):
    """The top cover: its back end falls away, ribs are pressed across it; the port and the slot of the handle are cut out on the right."""
    m = b.mark(); rows = [(y, z, 0) for y, z in slope] + [(.0, CTOP, 0)]
    for c in ribs: rows += [(c - .017, CTOP, 0), (c, CTOP, up), (c + .017, CTOP, 0)]
    rows += [(front - .004, CTOP, 0), (front, CTOP, -.003)]; loft(b, rows, lambda y, z, r: cover_section(z, rib=r), 'cover', dens)
    for f in (lambda t: loft(t, [(slope[0][0] + .050, slope[0][1] + .020), (-.02, CTOP - .001), (front + .05, CTOP - .001)], lambda y, z: cover_section(z, inset=.011, low=EDGE - .02), 'inside', .4, split=1),          # one after the other: all at once the cutter loses its way
              lambda t: sh.prism(t, sh.rounded([(PORT[0], .500), (front + .06, .500), (front + .06, port_top), (PORT[0] + .035, port_top), (PORT[0], port_top - .035)], (0, 0, 0, .025, .02), 3), sh.through('x'), [(0, .030), (0, .13)], 'cutedge', dens=.7),
              lambda t: sh.prism(t, sh.rounded([(.335, .494), (PORT[0] + .05, .494), (PORT[0] + .05, .570), (.335, .570)], (0, 0, 0, .022), 3), sh.through('x'), [(0, .050), (0, .127)], 'cutedge', dens=.5)): sh.carve(b, tool(f), m)
def button(b, at=(-.234, .568), w=.028, h=.022, out=.020):
    """The end of the spring's rod, that sticks out of the cover's back: press it and the cover comes off."""
    f = lambda a, c, k: np.array([a, at[0] - k, at[1] + c]); sh.prism(b, sh.rect(2 * w, 2 * h, .008, 2), f, sh.soft_edge(-.05, out, .005, 0, 1), 'button', caps=(False, True), dens=1.5)
    T = sh.Twins()
    for c in (-.010, .006):
        with T: sh.plate(b, sh.rect(2 * w - .012, .0055, .002, 2, (0, c)), f, [(0, out - .001), (.0012, out + .0030)], 'button', 1.2)

# ── selector, guard, catch, trigger ──────────────────────────────────────────
def selector(b, turn=SET):
    """The long pressed lever on the right: it turns round its axle at the back, its tip points at a mark."""
    c, s_ = math.cos(math.radians(turn)), math.sin(math.radians(turn)); f = lambda a, z, h: np.array([HW + h, PIVOT[0] + a * c - z * s_, PIVOT[1] + a * s_ + z * c])
    L = sh.rounded([(-.036, -.030), (.10, -.031), (.38, -.026), (.440, -.042), (ARM - .012, -.042), (ARM, -.010), (ARM - .028, .010), (.40, .016), (.16, .027), (.02, .040), (-.036, .034)], (.03, 0, 0, .02, .012, .02, 0, 0, 0, .03, .03), 3)
    sh.prism(b, L, f, [(0, .0015), (0, .0105), (.0030, .0130)], 'selector', dens=1.25); sh.stamp(b, sh.stadium((.075, .001), (.395, -.004), .0125, 4), lambda a, z, h: f(a, z, h + .0125), 'selector', .0055, .007, 1.2)
    sh.turned(b, [(.008, .026), (.0195, .026), (.0225, .022)], 'selector', f(0, 0, 0), RIGHT, 14, caps=(False, True), dens=1.2)
    sh.prism(b, sh.rounded([(ARM - .075, -.047), (ARM - .012, -.047), (ARM - .012, -.034), (ARM - .075, -.034)], .005, 2), f, [(0, .006), (0, .034), (.004, .040)], 'selector', caps=(False, True), dens=1.2)
def trigger_guard(b):
    p = np.array([(.5315, .3135), (.5310, .270), (.5290, .200), (.5240, .150), (.5080, .1200), (.4700, .1070), (.3700, .1060), (.3000, .1110), (.2590, .1290), (.2330, .1650), (.2230, .2100), (.2160, .2620), (.2100, .3135)]); w = [.0235, .0235, .0210, .0180, .0155, .0145, .0145, .0145, .0155, .0175, .0200, .0250, .0300]; sh.sweep(b, p, .041, w, .0035, 'guardstrap', dens=.9)          # thick where it stands before the magazine's catch and where it leans on the grip
def catch(b):
    """The magazine's catch, before the guard: the thumb pushes it forward."""
    P = [(.550, .294), (.596, .294), (.602, .240), (.611, .206), (.626, .150), (.642, .110), (.634, .088), (.606, .090), (.590, .130), (.560, .160)]; sh.prism(b, sh.rounded(P, (0, 0, 0, .03, .03, .012, .010, .012, .02, .012), 2), sh.through('x'), sh.soft_edge(-.029, .029, .005, seg=1), 'catch')
def trigger():
    o = sh.Obj('Trigger', at=(0, .330, .385), turns=RIGHT, degrees=-12); p = sh.spline([(.294, .335), (.293, .275), (.298, .222), (.317, .178), (.350, .150)], t=np.linspace(0, 1, 7)); sh.sweep(o, p, [.026, .026, .025, .024, .022, .021, .019], [.022, .020, .0175, .0155, .0135, .0115, .009], .005, 'trigger', dens=1.1); return o

# ── the wooden guards ────────────────────────────────────────────────────────
def guard_low(y, w, zl, swell, zt=.587):
    """The lower guard's section: a round belly, sides that swell for the hand, a flat upper edge."""
    P = [(0, zl), (.045, zl + .001), (w * .74, zl + .013), (w * .94, zl + .042), (w + swell * .62, zl + .080), (w + swell, zl + .120), (w + swell * .55, zl + .160), (w - .002, zt - .030), (w - .004, zt - .006), (w - .010, zt)]; return P + [(-x, z) for x, z in P[:0:-1]]
def guard_top(y, w, z): t = np.linspace(0, math.pi, 11); c = .628; return [(w, .598)] + [(w * np.sign(math.cos(q)) * abs(math.cos(q)) ** .80, c + (z - c) * abs(math.sin(q)) ** .90) for q in t] + [(-w, .598)]
def guard(low, top, pids, slots):
    """Both halves, the upper one with its sheet caps, and the slots between them."""
    g = sh.Obj('Guard'); m = g.mark(); loft(g, low, guard_low, 'wood', 1.0, end_pid='woodend'); loft(g, top, guard_top, pids, 1.15, end_pid='cap')
    sh.carve(g, tool(lambda t: [sh.prism(t, sh.stadium((y0, .588), (y1, .588), .0225, 6), sh.through('x'), [(0, -.2), (0, .2)], 'woodslot', dens=.6) for y0, y1 in slots]), m); return g

# ── the grip ─────────────────────────────────────────────────────────────────
GRIP = ((.316, .040, .150, .084, 0), (.215, .030, .137, .080, 2), (.125, .012, .126, .079, 6), (.030, -.012, .126, .083, 10), (-.070, -.036, .131, .087, 14), (-.160, -.066, .131, .090, 17), (-.226, -.083, .136, .092, 18), (-.260, -.092, .132, .089, 18), (-.273, -.095, .118, .076, 18))
def grip(rows=GRIP, pid='grip', dens=1.0):
    o = sh.Obj('Grip'); G = []
    for z, y, d, w, t in rows:
        t = math.radians(t); G.append([(x * (1 - .10 * max(f, 0) / d), y + f * math.cos(t), z - f * math.sin(t)) for x, f in sh.rounded([(-w, -d), (w, -d), (w, d), (-w, d)], (w * .92, w * .92, w * .72, w * .72), 4)])
    K = len(G[0]); I = sh.grid(o, G, pid, parts=[(0, K // 2, dens), (K // 2, K, dens)]); sh.cap(o, I[0], pid, UP, .3); sh.cap(o, I[-1], 'gripfoot', DOWN, .8)
    z, y, d, w, t = rows[-1]; t = math.radians(t); n = np.array([0, -math.sin(t), -math.cos(t)]); sh.screw(o, np.array([0, y, z]) + n * .001, n, .030, 25, 'slot', .006, .0055, .004, 16, .9); return o

# ── the bolt with its handle ─────────────────────────────────────────────────
def bolt(far=FAR, rear=.535, front=1.127, piston=1.690):
    o = sh.Obj('Bolt', at=(0, front, BORE), slides=BACK, far=far); m = o.mark(); o.moves['handle'] = [.215, HANDLE - .010, .568]
    P = [(-.074, .5285), (.0800, .5285), (.0780, .604), (.0580, .650), (.0330, .678), (-.0330, .678), (-.0580, .650), (-.0720, .604)]; sh.prism(o, sh.rounded(P, (.004, .004, .008, .01, .012, .012, .01, .008), 2), sh.through('y'), sh.soft_edge(rear, front, .006, seg=1), 'carrier', longest=.35, dens=1.2)
    def cuts(t):
        sh.prism(t, sh.rounded([(.735, .566), (.880, .566), (.905, .584), (.905, .602), (.735, .602)], .010, 3), sh.through('x'), [(.004, .068), (0, .072), (0, .09)], 'carriercut', dens=.9)
        sh.prism(t, sh.rounded([(1.020, .520), (1.20, .520), (1.20, .560), (1.055, .560)], (0, 0, 0, .02), 3), sh.through('x'), [(0, .030), (0, .10)], 'carriercut', dens=.7)
    sh.carve(o, tool(cuts), m)
    sh.turned(o, [(.80, .046), (front - .030, .046), (front - .028, .055), (front + .013, .054)], 'bolthead', (0, 0, BORE), FRONT, 14, caps=(False, False), dens=.8); sh.cap(o, o.add([(.050 * math.cos(a), front + .013, BORE + .050 * math.sin(a)) for a in np.arange(14) * math.pi / 7]), 'bolthead', FRONT, .8)
    sh.prism(o, sh.rect(.020, .022, 0, 2, (.050, BORE)), sh.through('y'), [(0, front - .11), (0, front + .015)], 'extractor')
    if piston: sh.turned(o, [(front - .02, .029), (piston - .045, .029), (piston - .043, .043), (piston, .043)], 'piston', (0, 0, GAS), FRONT, 10, caps=(False, True), dens=.5)
    # the handle: flat where it runs in its slot, then round, swung a little back and up
    y = HANDLE; path = [(.066, y, .5485), (.112, y, .5485), (.128, y, .5490), (.152, y - .001, .5530), (.186, y - .008, .5620), (.224, y - .020, .5715), (.247, y - .030, .5770), (.2570, y - .034, .5795)]
    sh.tube(o, path, [.027, .026, .025, .0255, .0265, .0275, .0235, .012], 'handle', 10, dens=1.3, flat=1.0, caps=(False, True)); v0 = len(o.v)
    for i in range(v0 - 10 * len(path), v0):                                                          # where it lies in the slot it is lower than it is wide
        x, yy, z = o.v[i]; k = .68 + .32 * float(sh.smooth(x, .118, .160)); o.v[i] = (x, yy, .5485 + (z - .5485) * k if x < .16 else z)
    return o

# ── the magazine ─────────────────────────────────────────────────────────────
def magazine(top=(.802, .390), long=1.095, deep=.385, wide=.156, lean=10, bend=48, pid='mag', ribs=3, rib_wide=.036, rib_up=.0065, seg=9, foot_h=.026, foot_out=.007, slide=14, far=.62, round_=(.330, .0335), rib_pid=None, foot='magfoot', r=.026):
    """Curved, pressed ribs down its sides, lips, the first round between them, the lug the catch takes hold of."""
    g = sh.Obj('Mag', at=(0, *top), slides=(0, math.sin(math.radians(slide)), -math.cos(math.radians(slide))), far=far)
    M = sh.magazine(g, top, long, deep, wide, pid, lean, bend, r=r, wall=.008, open=.10, seg=seg, ribs=ribs, rib_wide=rib_wide, rib_up=rib_up, rib_pid=rib_pid, foot=foot, foot_h=foot_h, foot_out=foot_out, dens=1.0)
    for s in (1, -1): L = [(s * (wide / 2 - .0015), .012), (s * (wide / 2 - .0015), -.034), (s * (wide / 2 - .012), -.048), (s * .040, -.054), (s * .037, -.046), (s * (wide / 2 - .018), -.036), (s * (wide / 2 - .0100), .012)]; sh.prism(g, np.array(L), lambda x, a, f: M.put(a, x, f), [(0, -deep / 2 + .022), (0, .035)], 'lips', dens=.8)
    t = math.radians(4); L, q = round_; sh.cartridge(g, M.put(-.014, .004, -deep / 2 + .024), (0, math.cos(t), math.sin(t)), L, q, 'case', 'bullet', 10, dens=1.0); sh.turned(g, [(0, q), (L * .57, q * .93), (L * .62, q * .8), (L * .85, q * .6), (L, q * .1)], ['case', 'case', 'bullet', 'bullet'], M.put(.036, -.030, -deep / 2 + .024), (0, 1, 0), 7, dens=.5)
    b = M.back; sh.prism(g, sh.rounded([(-.024, .006), (.024, .006), (.024, .052), (-.024, .052)], .005, 2), lambda x, a, h: b(a, x, h), [(0, -.004), (0, .009), (.003, .012)], pid, caps=(False, True), dens=.8)
    return g, M

# ── the paint ────────────────────────────────────────────────────────────────
nz, S, mix, V, L = su.nz, su.S, su.mix, su.V, su.look; f32 = np.float32; A = lambda q: np.asarray(q, f32)
BARE = A((.300, .296, .288))
def steel(g, k, seed=1, c=(.060, .065, .076), rough=.38, wear=1.0, edge=None, dirt=.7, scratches=22, along=FRONT, matte=.3, plum=.30, rusty=.12, to=(.150, .152, .157), hand=.5, metal=1.0, clouds=.70, uneven=1.0):
    """Blackened steel, each part in its own dark: clouds of blue and plum, rubbed gray where it is handled, bright at its edges. matte: how much grain it has. clouds: rubbed places without a cause, 0 = none. metal: old, gray, dull steel (.6) shows its own color in any light, polished one (1) only the room's."""
    p, n = g.P[k], g.N[k]; a, x, h = su.frame_of(p, along); line = nz(V(a * 3, x * 90, h * 90), 1, 2, seed + 9); cl, f = nz(p, 5, 4, seed), nz(p, 34, 3, seed + 2); c = A(c); m = su.Mat(len(p), m=metal)
    m.c = mix(c * .74, c * 1.26, .5 + .62 * uneven * cl); m.c = mix(m.c, c.mean() * A((1.28, .98, .92)), plum * S(nz(p, (6, 2.6, 6), 3, seed + 1), .1, 1.1)); m.c = m.c * (1 + .06 * line * (1 - matte) + .06 * f)[:, None]; m.r = (rough + .022 * cl + .035 * line * (1 - matte) + .03 * f).astype(f32); m.h += (.00006 * line * (1 - matte)).astype(f32)
    if matte: f1, _, id_ = su.cells(p, 210, seed + 3); m.c *= (1 + matte * .20 * (id_ - .5))[:, None]; m.h += (.00012 * matte * (id_ - .5)).astype(f32); m.r += .10 * matte
    su.rub(m, g, k, np.maximum(su.hand(g, k), clouds * S(nz(p, (8, 3, 8), 3, seed + 6), .30, 1.1)), to, max(rough - .07, .24), hand * wear); su.line_wear(m, g, k, seed + 7, scratches, su.SILVER * .9, .36, (.02, .11), along); su.worn_edges(m, g, k, p, 'blued', wear if edge is None else edge); su.rust(m, p, rusty, seed + 4); su.grime(m, g, k, p, dirt); return m
def through(m, g, k, where, to=(.168, .160, .138), rough=.40, seed=5, f=11, much=.92, metal=.75, along=FRONT, pits=1.0):
    """The black rubbed through to bare steel. where: 0..1, half worn at .5. Its rim is ragged and sharp, outside it the black is only thin; in it the pits stay dark, and scratches run the way things rub."""
    p = g.P[k]; a, x, h = su.frame_of(p, along); v = .34 * nz(p, f, 4, seed, gain=.6) + .30 * nz(p, np.asarray(f) * 5.0, 3, seed + 1, gain=.7) + 2 * np.asarray(where, f32) - 1; thin = S(v, -.60, .05); bare = S(v, -.04, .20); line = nz(V(a * 4, x * 110, h * 110), 1, 2, seed + 9); pit = S(nz(p, 58, 3, seed + 3), .42, .62)
    m.c = mix(m.c, A(to) * .46, .60 * thin * much); m.c = mix(m.c, A(to) * (1 + .20 * line + .16 * nz(p, 7, 3, seed + 4))[:, None], bare * much * (1 - .62 * pits * pit)); m.r = mix(m.r, rough, .7 * bare); m.m = mix(m.m, metal, bare); m.h -= (.00025 * bare).astype(f32); return bare
def bare_steel(seed=1, to=(.127, .116, .092), left=.30, rough=.42, along=FRONT, base=(.066, .063, .056), wear=1.0, pits=.5, **kw):
    """Worn, warm gray steel all over: of the black only what lies in corners, on the underside and in patches is still there. left: how much of it."""
    def f(g, k):
        m = steel(g, k, seed, base, rough + .06, wear, metal=.75, clouds=0, along=along, hand=0, **{**dict(plum=.15, rusty=.12, scratches=30, dirt=.75), **kw}); p, n = g.P[k], g.N[k]; w = 1.04 - left + .10 * n[:, 2] + .30 * g.halo[k] - .85 * np.clip(.82 - g.ao[k], 0, 1); through(m, g, k, w, to, rough, seed + 40, 14, along=along, pits=pits); su.worn_edges(m, g, k, p, 'blued', .9 * wear); return m
    return f
def welds(m, g, k, spots, r=.0115):
    """Spot welds: shallow round prints with a burnt ring."""
    p, n = g.P[k], np.abs(g.N[k][:, 0]) > .9
    for y, z in spots: d = np.hypot(p[:, 1] - y, p[:, 2] - z); i = n & (d < r * 1.8); q = np.where(i, 1 - S(d, r * .55, r), 0); ring = np.where(i, np.clip(1 - np.abs(d - r) / (r * .45), 0, 1), 0); m.h -= (.0016 * q).astype(f32); m.c = m.c * (1 - .38 * ring)[:, None]; m.c = mix(m.c, (.125, .122, .118), .28 * q)
MARKS = mk.Canvas(-.16, .16, -.16, .16)                                 # round the selector's axle; a tick and a letter at both places its tip can stand at below the closed one
def _marks():
    for t, w in ((SET, 'A'), (SET - 8.5, '1')): c, s_ = math.cos(math.radians(t)), math.sin(math.radians(t)); at = lambda r: (r * c - .56, r * s_ + .05); MARKS.stroke([at(ARM + .008), at(ARM + .022)], .0034, None, 1, True); x, y = at(ARM + .044); mk.text(MARKS, w, (x, y), .036, middle=True, w=.0034, unsteady=.4)
_marks()
def receiver_paint(seed=3, number='40582', c=(.054, .059, .070), wear=1.0, at=(.740, .4600), bare=(), marks=(.60, .58, .52), metal=1.0, extra=None, light=0):
    """bare: [(along, up, how long, how high, how much)] places where the black is rubbed through, 1 = quite. at: the middle of the number on the left, clear of every rivet. extra: (m, g, k) -> more on it."""
    words = mk.Canvas(-.16, .16, -.03, .03); number and mk.text(words, number, (0, 0), .0320, middle=True, w=.0034, unsteady=.6)
    def f(g, k):
        p, n = g.P[k], g.N[k]; e = g.edge[k].copy(), g.halo[k].copy(); q = 1 - .72 * (np.hypot((p[:, 1] - .890) / .10, (p[:, 2] - .385) / .055) < 1); g.edge[k] = e[0] * q; g.halo[k] = e[1] * q * .45; m = steel(g, k, seed, c, .40, wear, edge=.95 * wear, matte=.25, hand=.20, plum=.22, clouds=0, metal=metal, uneven=.5); g.edge[k], g.halo[k] = e
        flat = S(np.abs(n[:, 0]), .75, .95)
        if len(bare): w = np.max([a * np.exp(-(((p[:, 1] - y) / ly) ** 2 + ((p[:, 2] - z) / lz) ** 2) ** 1.5) for y, z, ly, lz, a in bare], 0); through(m, g, k, np.where(flat > .5, w, 0), seed=seed + 50, f=(13, 10, 15), pits=.28)
        welds(m, g, k, [(y, .5095) for y in np.arange(-.10, .66, .125)] + [(y, .3300) for y in (.02, .155, .30, .46)] + [(1.135, .335), (1.290, .335), (1.300, .500)])
        if number: su.engrave(m, g, k, mk.on(words, mk.flat((-HW, *at), LEFT))(g, k), .0020, .15); light and su.fill(m, g, k, mk.on(words, mk.flat((-HW, *at), LEFT))(g, k), A(marks) * light, .3)
        right = S(n[:, 0], .8, .95); q = mk.on(MARKS, mk.flat((HW, PIVOT[0] + .56, PIVOT[1] - .05), RIGHT))(g, k); su.engrave(m, g, k, q, .0018, .1); su.fill(m, g, k, q, marks, .35)
        r, t = np.hypot(p[:, 1] - PIVOT[0], p[:, 2] - PIVOT[1]), np.degrees(np.arctan2(p[:, 2] - PIVOT[1], p[:, 1] - PIVOT[0])); arc = right * S(t, -13.5, -11) * (1 - S(t, 9.0, 11)) * np.clip(1 - np.abs(r - ARM + .035) / .015, 0, 1); line = .5 + .5 * np.sin(r * 1900 + 2.2 * nz(p, 9, 2, 41)); a = np.clip(arc * 1.6, 0, 1) * (.45 + .55 * line) * (.70 + .4 * nz(p, (12, 12, 12), 3, 42)); m.c = mix(m.c, BARE * 1.05 * wear, .82 * np.clip(a, 0, 1)); m.r = mix(m.r, .28, .7 * np.clip(a, 0, 1)); m.h -= (.0004 * arc * line).astype(f32)          # what the lever has scratched on its way
        low = S(-n[:, 2], .7, .9) * S(p[:, 1], .55, .66) * (1 - S(p[:, 1], 1.06, 1.16)); through(m, g, k, .62 * wear * low, seed=seed + 60, f=14); extra and extra(m, g, k); return m          # where magazines go in and out
    return f
def cover_paint(seed=5, c=(.066, .073, .088), wear=1.05, ribs=(.110, .295, .480, .665, .850, 1.035), number=None, metal=1.0, lines=0.0, bare=()):
    """Wear sits on its shape: the crown of every rib, the two bends that run along it (lines), the bend where it falls away at the back. bare: as for the receiver."""
    words = mk.Canvas(-.10, .10, -.03, .03); number and mk.text(words, number, (0, 0), .0300, middle=True, w=.0030, unsteady=.8, seed=4)
    def f(g, k):
        p, n = g.P[k], g.N[k]; e = g.edge[k].copy(), g.halo[k].copy(); q = .30 + .70 * S(p[:, 2], .560, .600); g.edge[k] = e[0] * q; g.halo[k] = e[1] * q * .20; m = steel(g, k, seed, c, .39, wear, edge=.8, matte=.2, scratches=30, along=(0, 1, .1), hand=0, plum=.18, rusty=.06, dirt=.55, clouds=0, metal=metal, uneven=.35); g.edge[k], g.halo[k] = e          # its lower edge lies on the receiver: nothing rubs it there
        rag = nz(p, (15, 15, 15), 4, seed + 31); x, z = np.abs(p[:, 0]), p[:, 2]; long = S(p[:, 1], -.05, .02)
        for y in ribs: d = np.abs(p[:, 1] - y); t = np.clip(1 - d / .0065, 0, 1) * S(z, .640, .690) * S(rag, -.15, .30); m.c = mix(m.c, BARE * .60, .60 * t * wear); m.r = mix(m.r, .32, .5 * t)
        if lines:
            for zc, wide, a in ((.6905, .0050, .75), (.6560, .0042, 1.0), (.6070, .0030, .40)):
                d = np.abs(z - zc - .0012 * rag); t = np.clip(1 - d / wide, 0, 1) * long * (.30 + .70 * S(nz(p, (9, 7, 9), 4, seed + 33) + .35, -.30, .35)) * a; m.c = mix(m.c, A((.200, .185, .150)), .80 * lines * t); m.r = mix(m.r, .32, .5 * t)
        if len(bare): w = np.max([a * np.exp(-(((p[:, 1] - y) / ly) ** 2 + ((z - zz) / lz) ** 2) ** 1.5) for y, zz, ly, lz, a in bare], 0); through(m, g, k, w, seed=seed + 50, f=(14, 11, 14))
        if number: su.engrave(m, g, k, mk.on(words, mk.flat((-.095, .055, .574), LEFT, depth=.02))(g, k), .0016, .12)
        return m
    return f
def bolt_paint(seed=9, light=1.0):
    def f(g, k): m = su.bright(g, k, seed, light, 1.0, .9, 46, stain=.35); p = g.P[k]; su.soot(m, p, .34 * S(p[:, 1], 1.00, 1.13) * S(nz(p, 12, 4, seed + 20), -.6, .7)); m.r = np.maximum(m.r, .26); return m
    return f
RED = [(0.0, (.058, .0135, .0050)), (.26, (.092, .0225, .0078)), (.52, (.138, .0365, .0118)), (.78, (.186, .0540, .0170)), (1.05, (.250, .0820, .0270))]
def wood(seed=21, along=FRONT, light=1.0, tones=RED, wear=1.0, dents=16, layers=0.0, across=0, raw=(.340, .165, .072), gloss=.0, coarse=1.0, story=None, bright_at=()):
    """Birch under many coats of red-brown shellac: grain that shows through, darker where hands lie, the coat worn through to pale wood at edges and knocks. layers: thin boards glued together, how thick each."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m, a, x, h = su._wood(g, k, seed, along, [(q, tuple(A(c) * light)) for q, c in tones], 1.0, wear, dents, story, .45, raw, coarse, .55, .50); cl = nz(p, 3.5, 4, seed + 81); m.c = m.c * (1 + .13 * cl)[:, None]
        if layers: q = (h if across else x) / layers + .10 * nz(V(a * 2, x, h), 1, 2, seed + 71); i = np.floor(q).astype(int); t = A(((1.18, 1.12, 1.05), (.70, .66, .64), (.98, .94, .90), (.82, .74, .70)))[(i * 7 + (i // 3)) % 4]; m.c = np.clip(m.c * t * 1.08, 0, 1); glue = S(np.abs(su.frac(q) - .5) * 2, .82, .98); m.c *= (1 - .50 * glue)[:, None]
        drip = S(nz(V(a * 1.6, x * 7, h * 7), 1, 3, seed + 83), .25, 1.0); m.c = mix(m.c, m.c * A((.62, .50, .46)), .55 * drip); m.r = (m.r - .09 - gloss + .05 * nz(p, 7, 3, seed + 84)).astype(f32)          # the coat lies thicker in places
        thin = S(nz(p, 6, 5, seed + 85) + 1.25 * g.halo[k], .75, 1.35) * wear; m.c = mix(m.c, A(raw) * (1 + .22 * nz(V(a * 6, x * 120, h * 120), 1, 2, seed + 86))[:, None], .34 * thin); m.r = mix(m.r, .52, .6 * thin); m.r = np.clip(m.r, .26, 1); return m
    return f
HONEY = [(0.0, (.085, .0240, .0035)), (.24, (.175, .0570, .0085)), (.50, (.290, .1080, .0180)), (.76, (.400, .1720, .0330)), (1.05, (.510, .2650, .0720))]
def figured(seed=21, along=FRONT, tones=HONEY, light=1.0, bold=1.0, size=1.0, stains=1.0, pale=1.0, burnt=None, dents=14, gloss=.34, raw=(.440, .240, .080), red=None, wear=1.0, burn=(.20, .13, .10)):
    """Old varnished wood with a figure: the year's rings cut at a slant run in long flames, over them soft light and dark clouds, fine fibres and pores; dark oil in patches, pale places where hands took the varnish off.
    bold: how strong the figure is, size: how large, burnt: p -> 0..1 where it is nearly black (at its ends), red: p -> 0..1 where it is redder."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p)); a, x, h = su.frame_of(p, along); a, x, h = a / size, x / size, h / size; w1, w2 = nz(V(a * 1.5, x * 4.2, h * 4.2), 1, 3, seed), nz(V(a * 3.4, x * 9, h * 9), 1, 3, seed + 1)
        q = (h * .9 + x * .6) * 6.5 + 1.90 * w1 + .30 * w2 + .07 * nz(V(a * 9, x * 40, h * 40), 1, 2, seed + 2); fr = su.frac(q); ring = S(fr, .05, .86) ** 1.5 * (1 - S(fr, .86, 1.0)); id_ = np.floor(q); each = .5 + .5 * np.sin(id_ * 12.99 + seed)          # every ring darkens slowly and ends in a line
        cloud = nz(V(a * 3.2, x * 6.5, h * 6.5), 1, 4, seed + 5); fibre = nz(V(a * 7, x * 170 * size, h * 170 * size), 1, 2, seed + 6); pore = S(nz(V(a * 16, x * 210 * size, h * 210 * size), 1, 2, seed + 7), .34, .62)
        t = .56 - bold * ring * (.20 + .24 * each) + .30 * cloud + .07 * bold + .050 * fibre; m.c = su.ramp(t, [(u, tuple(A(c) * light)) for u, c in tones]); m.c *= (1 - .34 * pore * (.4 + .6 * ring))[:, None]; m.h -= (.00016 * pore + .00005 * ring).astype(f32); m.r = (gloss + .05 * nz(p, 7, 3, seed + 8) + .10 * pore).astype(f32)
        if red is not None: m.c = mix(m.c, m.c * A((1.22, .74, .50)), red(p))
        oil = S(nz(V(a * 2.6, x * 7, h * 7), 1, 5, seed + 9, gain=.6) + .20 * ring + .55 * np.clip(.85 - g.ao[k], 0, 1), .28, .95) * stains; m.c = mix(m.c, m.c * A((.44, .32, .24)), .72 * oil); m.r = mix(m.r, gloss + .10, .5 * oil)
        hd = su.hand(g, k); m.c = mix(m.c, m.c * A((.80, .70, .62)), .5 * hd); m.r = mix(m.r, gloss - .04, .6 * hd)
        thin = S(nz(V(a * 4, x * 10, h * 10), 1, 5, seed + 10, gain=.6) + .9 * g.halo[k] - .5 * oil, .30, .85) * pale * (1 - .8 * hd); m.c = mix(m.c, A(raw) * (1 + .20 * fibre - .45 * ring)[:, None], .38 * thin); m.r = mix(m.r, .56, .7 * thin)
        su.wood_wear(m, g, p, n, seed + 5, [], int(round(dents * min(su.area(g, k), 3))), raw); e = S(g.edge[k] + .25 * nz(p, 36, 3, seed + 46), .42, .90) * wear; m.c = mix(m.c, A(raw) * 1.10, .60 * e); m.r = mix(m.r, .60, e)
        if burnt is not None: b = burnt(p); b = np.clip(b + .30 * cloud * np.minimum(1, 3 * b), 0, 1); m.c = mix(m.c, m.c * A(burn), b)
        m.c *= (1 - .55 * np.clip((1 - S(g.ao[k], .35, .80)) * (.8 + .4 * nz(p, 26, 3, seed + 44)), 0, 1))[:, None]; m.r = np.clip(m.r, .24, 1); return m
    return f
def grip_paint(seed=31, colour=(.064, .0125, .0058), panel=True, flakes=1.0):
    """Dark red-brown bakelite; on both sides a field of fine diamonds in a border, flat where the palm lies (panel=False: smooth). flakes: how much of the light filler shows."""
    def f(g, k):
        m = su.bakelite(g, k, seed, colour, 1.0, .75, 24); p, n = g.P[k], g.N[k]; m.r = np.maximum(m.r + .06, .25); m.c = mix(m.c, A(colour) * (1 + .35 * nz(p, (7, 4, 5), 4, seed + 3))[:, None], 1 - .38 * flakes)
        if panel:
            zc = p[:, 2]; mid = np.interp(zc, [r[0] for r in GRIP[::-1]], [r[1] for r in GRIP[::-1]]); u, v = p[:, 1] - mid + .30 * (0), (zc + .055) / math.cos(math.radians(13)); O = sh.rounded([(-.088, -.165), (.076, -.165), (.082, .130), (.035, .205), (-.074, .205)], .024, 4); d = mk.field(O, u, v); w = S(np.abs(n[:, 0]), .55, .75); q = su.checker(u, v, .0150, 38, .74); area_ = S(d, .0030, .0050) * w; worn = 1 - .55 * su.hand(g, k)
            m.h -= (.0026 * (1 - q) * area_ * worn).astype(f32); m.c = m.c * (1 - .55 * (1 - S(q, .05, .6)) * area_)[:, None]; m.c = mix(m.c, A(colour) * 2.2, .22 * S(q, .85, 1) * area_ * worn); b = np.clip(1 - np.abs(d) / .0035, 0, 1) * w; m.h -= (.0026 * b).astype(f32); m.c = m.c * (1 - .72 * b)[:, None]
        return m
    return f
def along_mag(p, top, long, lean, bend):
    """A point on the curved magazine: how far down its middle line, and how far before it."""
    R = long / math.radians(bend); a = math.radians(lean); C = np.array([top[0] + R * math.cos(a), top[1] + R * math.sin(a)]); d = np.stack([C[0] - p[:, 1], C[1] - p[:, 2]], 1); r = np.hypot(d[:, 0], d[:, 1]); return (np.degrees(np.arctan2(d[:, 1], d[:, 0])) - lean) / bend * long, R - r
def mag_paint(seed=41, c=(.050, .052, .056), top=(.802, .390), long=1.095, deep=.385, wide=.156, lean=10, bend=48, ribs=3, rib_wide=.036, to=(.300, .280, .235), metal=1.0, wear=1.0, rough=.43):
    """Pressed steel: a bright line down every rib and every fold, dirt in the grooves beside them, a pressed band before its foot; where it goes into its well bright scratches down its flanks, no cloud."""
    at = [(i + 1) / (ribs + 1) * deep - deep / 2 for i in range(ribs)]; pitch = deep / (ribs + 1); folds = [-deep / 2 + pitch * (i + .5) for i in range(ribs + 1)]
    def f(g, k):
        e = g.edge[k].copy(), g.halo[k].copy(); q = S(along_mag(g.P[k], top, long, lean, bend)[0], .10, .16); g.edge[k] = e[0] * q; g.halo[k] = e[1] * q          # up there the lug and the lips are near, no reason for a bright patch
        m = steel(g, k, seed, c, rough, wear, edge=1.0 * wear, matte=.7, scratches=34, along=(0, .4, -.9), dirt=.85, plum=.12, rusty=.10, clouds=0, hand=.2, metal=metal, to=to); g.edge[k], g.halo[k] = e; p, n = g.P[k], g.N[k]; s_, q = along_mag(p, top, long, lean, bend); flank = S(np.abs(n[:, 0]), .45, .75); x = np.abs(p[:, 0]); foot = long - .165
        fine = nz(V(s_ * 5, q * 120, x * 120), 1, 3, seed + 21); rag = nz(V(s_ * 7, q * 26, p[:, 0] * 9), 1, 4, seed + 22); m.c *= (1 + .22 * fine * flank)[:, None]; down = S(s_, .05, .09) * (1 - S(s_, foot - .02, foot)); on = flank * down
        for u in at:
            d = np.abs(q - u); t = np.clip(1.15 - d / (rib_wide * .26), 0, 1) * (.35 + .65 * S(rag, -.60, .20)) * on; m.c = mix(m.c, to, .72 * t * wear); m.r = mix(m.r, .34, .6 * t); b = np.clip(1 - np.abs(d - rib_wide * .62) / .0060, 0, 1) * on; m.c *= (1 - .45 * b)[:, None]
        for u in folds: d = np.abs(q - u); w = np.clip(1 - d / .0075, 0, 1) * on; m.h += (.0022 * w).astype(f32); t = np.clip(1.1 - d / .0050, 0, 1) * (.35 + .65 * S(rag, -.50, .30)) * on; m.c = mix(m.c, to, .60 * t * wear); b = np.clip(1 - np.abs(d - .0110) / .0050, 0, 1) * on; m.c *= (1 - .34 * b)[:, None]
        for s0, a in ((foot, 1.0), (foot + .030, .55), (long - .030, .8)): d = np.abs(s_ - s0); m.h += (.0024 * a * np.clip(1 - d / .008, 0, 1) * flank).astype(f32); t = np.clip(1.1 - d / .0055, 0, 1) * S(rag, -.4, .2) * flank; m.c = mix(m.c, to, .70 * a * t * wear); m.c *= (1 - .40 * a * np.clip(1 - np.abs(d - .012) / .006, 0, 1) * flank)[:, None]
        rubbed = S(p[:, 2], .215, .300) * flank * S(fine + .30 * rag, .30, .70); m.c = mix(m.c, to, .45 * rubbed * wear); m.r = mix(m.r, .32, .5 * rubbed); return m
    return f
def bakelite_mag(seed=41, colour=(.098, .0190, .0078), number='30', at=(1.02, -.44), lean=30):
    """The same red-brown stuff as the grip, a seam of the mold down the middle of its back and front, a plain number."""
    words = mk.Canvas(-.06, .06, -.04, .04); mk.text(words, number, (0, 0), .044, middle=True, w=.0040, unsteady=.2); t = math.radians(lean)
    def f(g, k):
        m = su.bakelite(g, k, seed, colour, 1.0, .8, 34); p, n = g.P[k], g.N[k]; w = p + .03 * np.stack([nz(p, 5, 2, seed + i) for i in range(3)], 1); m.c = mix(m.c, A(colour) * (1 + .42 * nz(w, (5, 9, 3), 4, seed + 3))[:, None], .60); m.r = np.maximum(m.r + .05, .24)
        seam = np.clip(1 - np.abs(p[:, 0]) / .0040, 0, 1) * S(1 - np.abs(n[:, 0]), .7, .9); m.h += (.0010 * seam).astype(f32); m.c = mix(m.c, A(colour) * 1.7, .35 * seam); su.engrave(m, g, k, mk.on(words, mk.flat((-.075, *at), LEFT, (0, -math.sin(t), math.cos(t)), depth=.03))(g, k), .0016, .1)
        z = S(p[:, 2], .245, .325) * S(nz(V(p[:, 0] * 60, p[:, 1] * 60, p[:, 2] * 5), 1, 3, seed + 21), -.4, .8); m.c = mix(m.c, A(colour) * 2.3 + .01, .30 * z); m.r = mix(m.r, .45, .6 * z); return m
    return f
def smooth_mag(seed=41, colour=(.390, .0450, .0018), pale=(.565, .1330, .0130), top=(.836, .390), long=1.090, deep=.408, lean=7, bend=29, strip=.112, wear=1.0, gloss=.33):
    """Smooth orange bakelite, cloudy like tea with milk, scuffed: a flat step runs down its flank a little behind the front edge, a pale line on it; darker down its back edge; pale where it is rubbed at its corners."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; m = su.Mat(len(p), colour, 0.0, gloss); s_, q = along_mag(p, top, long, lean, bend); flank = S(np.abs(n[:, 0]), .55, .85); w = p + .05 * np.stack([nz(p, 6, 2, seed + i) for i in range(3)], 1); cl = nz(w, (7, 4, 5), 4, seed + 4); fine = nz(p, 60, 3, seed + 6)
        m.c = mix(A(colour) * (.82, .70, .80), A(pale) * .84, np.clip(.24 + .22 * cl + .06 * fine, 0, 1)); m.r = (gloss + .05 * nz(p, 7, 4, seed + 7) + .02 * fine).astype(f32); m.h += .00008 * nz(p, 24, 2, seed + 8)
        d = q - strip; m.h -= (.0030 * S(d, -.003, .003) * flank).astype(f32); t = np.clip(1 - np.abs(d) / .0055, 0, 1) * flank * (.55 + .45 * S(nz(V(s_ * 6, q * 9, p[:, 0] * 9), 1, 3, seed + 9), -.4, .3)); m.c = mix(m.c, A(pale) * (1.05, 1.5, 2.6), .62 * t); b = np.clip(1 - np.abs(d + .0100) / .0055, 0, 1) * flank; m.c *= (1 - .30 * b)[:, None]
        back = S(-q, deep / 2 - .062, deep / 2 - .040) * flank; m.c = m.c * (1 - A((.20, .34, .30)) * back[:, None]); seam = np.clip(1 - np.abs(p[:, 0]) / .0040, 0, 1) * S(1 - np.abs(n[:, 0]), .7, .9); m.h += (.0010 * seam).astype(f32); m.c = mix(m.c, A(pale), .35 * seam)
        su.line_wear(m, g, k, seed + 9, 16, A(pale) * (1.0, 1.35, 2.2), .40, (.02, .10)); fold = S(g.edge[k] + .25 * nz(p, 36, 3, seed + 46), .40, .90) * wear * S(s_, .10, .15); m.c = mix(m.c, A((.640, .260, .090)), .72 * fold); m.r = mix(m.r, .5, .6 * fold)
        z = S(p[:, 2], .245, .305) * S(nz(V(p[:, 0] * 60, p[:, 1] * 60, p[:, 2] * 5), 1, 3, seed + 21), .0, .5); m.c = mix(m.c, A(colour) * (.45, .40, .8), .45 * z); m.r = mix(m.r, .45, .5 * z)          # dark scratches where it goes into its well
        su.grime(m, g, k, p, .45); return m
    return f
def case_paint(g, k): p = g.P[k]; m = su.Mat(len(p), (.128, .112, .050), .6, .32); m.c *= (1 + .10 * nz(p, 22, 3, 3))[:, None]; su.worn_edges(m, g, k, p, 'blued', .7); su.grime(m, g, k, p, .6); return m
def numbers(at, up=(0, 1, 0), rows=(1.246, .0470), x=.0215, size=.0310):
    """1 to 10 on the leaf, odd ones on the left, even ones on the right, a line to every one at the edge."""
    cv = mk.Canvas(-.06, .06, -.20, .20)
    for i in range(10): q = -1 if i % 2 == 0 else 1; y = rows[0] + (i // 2) * rows[1] + (.0235 if q > 0 else 0) - at[1]; mk.text(cv, str(i + 1), (q * (x - (.0045 if i == 9 else 0)), y), size, middle=True, w=.0034, unsteady=.3); cv.stroke([(q * .0385, y), (q * .0455, y)], .0026, None, 1, True)
    return mk.flat(at, UP, up, depth=.004), cv
def looks(seed=0, **own):
    s = seed; d = dict(receiver=receiver_paint(s + 3), cover=cover_paint(s + 5), inside=lambda g, k: _inside(g, k, s), cutedge=L('bright', seed=s + 7, light=.42, stain=.3), rivet=lambda g, k: steel(g, k, s + 11, (.075, .078, .084), .36, 1.1, scratches=0), pin=lambda g, k: steel(g, k, s + 12, (.150, .150, .152), .32, 1.1, scratches=6), button=lambda g, k: steel(g, k, s + 13, (.130, .131, .135), .34, 1.1, scratches=8, matte=0),
        selector=lambda g, k: steel(g, k, s + 14, (.098, .102, .112), .34, 1.25, matte=.1, scratches=40, plum=.2, to=(.22, .22, .222), hand=.8), guardstrap=lambda g, k: steel(g, k, s + 15, (.058, .061, .068), .40, 1.0, matte=.4), catch=lambda g, k: steel(g, k, s + 16, (.080, .082, .086), .38, 1.15, matte=.3), trunnion=lambda g, k: steel(g, k, s + 17, (.05, .05, .052), .5, .6), trigger=lambda g, k: steel(g, k, s + 18, (.110, .112, .118), .31, 1.1, along=UP, matte=0),
        grip=grip_paint(s + 31), gripfoot=grip_paint(s + 31, panel=False), carrier=bolt_paint(s + 9, .92), carriercut=L('bright', seed=s + 8, light=.50, stain=.5), bolthead=bolt_paint(s + 10, 1.05), extractor=L('blued', seed=s + 19), piston=bolt_paint(s + 20, .95), handle=bolt_paint(s + 22, .95), mag=mag_paint(s + 41), lips=lambda g, k: steel(g, k, s + 42, (.13, .13, .13), .36, 1.2), magfoot=lambda g, k: steel(g, k, s + 43, (.062, .063, .066), .42, 1.1, matte=.5), case=case_paint, bullet=L('copper', seed=s + 44, polish=.7), screw=lambda g, k: steel(g, k, s + 45, (.125, .125, .128), .34, 1.1, scratches=4), breech=L('bright', seed=s + 46, light=.7))
    d.update(own); return d
def _inside(g, k, s): m = steel(g, k, s + 6, (.175, .176, .180), .44, .6, scratches=34, dirt=.45, matte=.1, plum=.15, rusty=.04); su.soot(m, g.P[k], .16 * S(nz(g.P[k], 8, 4, s + 66), -.3, .9)); return m

# ── from the shape to the files, and the pictures to judge them by ───────────
FINALS = 'hero,right,left,back34,fp_hip,fp_aim'
def beside(folder, name, final, out, boxes=None, samples=12, wide=1548, muzzle='left'):
    """muzzle: which way his picture looks (a gun that shows its right flank has it on the right).
    The owner's picture and under it ours from the same side, in the same even light and at the same size. boxes: {name: (x0, y0, x1, y1)} in the owner's picture: how light and which color both are there, ours as painted (his times .8, he took it a stop too bright)."""
    import bpy, studio_bl as st, subprocess, files as fi; from mathutils import Vector
    ref = os.path.join(REF, name + '_color_side.png'); st.reset(2); s = bpy.context.scene; s.view_settings.view_transform = 'Standard'; s.view_settings.look = 'None'; s.render.film_transparent = True
    bpy.ops.import_scene.gltf(filepath=os.path.join(final, name + '.glb')); o = [q for q in s.objects if q.type == 'MESH']; su.material(o, final, name); P = np.array([q.matrix_world @ Vector(c) for q in o for c in q.bound_box]); lo, hi = P.min(0), P.max(0); mid = (lo + hi) / 2; L = hi[1] - lo[1]
    w = bpy.data.worlds.new('even'); s.world = w; w.use_nodes = True; b = w.node_tree.nodes['Background']; b.inputs[0].default_value = (1, .985, .955, 1); b.inputs[1].default_value = .72
    k = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN')); k.data.energy = 3.6; k.data.angle = .5; s.collection.objects.link(k); sg = -1 if muzzle == 'left' else 1; k.rotation_euler = Vector((-sg, -.35, -1.1)).to_track_quat('-Z', 'Y').to_euler()
    c = bpy.data.objects.new('cam', bpy.data.cameras.new('cam')); s.collection.objects.link(c); s.camera = c; c.location = (sg * 3.2 * L, mid[1], mid[2] + .25); c.rotation_euler = (Vector((0, mid[1], mid[2])) - c.location).to_track_quat('-Z', 'Y').to_euler(); c.data.lens = 36 * 3.2 / 1.08; r = s.render; r.resolution_x, r.resolution_y = 1600, 760; r.film_transparent = True; r.image_settings.color_mode = 'RGBA'; s.cycles.samples = samples
    a, e = os.path.join(folder, 'side_lit.png'), os.path.join(folder, 'side_plain.png'); r.filepath = a; bpy.ops.render.render(write_still=True); m = o[0].data.materials[0]; n, l = m.node_tree.nodes, m.node_tree.links; em = n.new('ShaderNodeEmission'); l.new([q for q in n if q.type == 'TEX_IMAGE' and q.image.name.startswith(name + '_color')][0].outputs[0], em.inputs[0]); l.new(em.outputs[0], [q for q in n if q.type == 'OUTPUT_MATERIAL'][0].inputs[0]); s.cycles.samples = 4; s.cycles.use_denoising = False; r.filepath = e; bpy.ops.render.render(write_still=True)
    code = """import sys, json, numpy as np
from PIL import Image
ref, a, e, out, boxes = sys.argv[1:]; R = Image.open(ref).convert('RGB'); q = np.asarray(R).astype(int); bg = np.median(np.r_[q[:4].reshape(-1, 3), q[-4:].reshape(-1, 3)], 0); m = np.abs(q - bg).sum(2) > 90; X, Y = np.flatnonzero(m.sum(0) > 2), np.flatnonzero(m.sum(1) > 4); x0, x1, y0, y1 = X[0], X[-1], Y[0], Y[-1]; P = []
for f in (a, e):
    im = Image.open(f).convert('RGBA'); b = im.getchannel('A').point(lambda v: 255 * (v > 100)).getbbox(); im = im.crop(b); im = im.resize((x1 - x0, round(im.size[1] * (x1 - x0) / im.size[0])), Image.LANCZOS); c = Image.new('RGB', R.size, tuple(int(v) for v in bg)); c.paste(im, (int(x0), int(y0)), im); P.append(c)
S = Image.new('RGB', (R.size[0], R.size[1] * 2)); S.paste(R, (0, 0)); S.paste(P[0], (0, R.size[1])); S.save(out); P[1].save(e.replace('.png', '_on.png')); g = lambda im, b: np.median(np.asarray(im)[b[1]:b[3], b[0]:b[2]].reshape(-1, 3), 0).astype(int)
for n, b in json.loads(boxes).items(): print('%-10s his x .8 %-16s ours painted %-16s   lit: his %-16s ours %s' % (n, (g(R, b) * .8).astype(int), g(P[1], b), g(R, b), g(P[0], b)))"""
    subprocess.check_call([fi.PIL_PYTHON, '-I', '-c', code, ref, a, e, out, json.dumps(boxes or {})])
def main(path, gun, paint):
    """What a gun's build.py ends with.
    build.py clay right,port,hip,aim@phone moves=Bolt:1 without=Mag   the shape in plain colours into work/, and its outline over the original's
    build.py all | paint | check                                      the files into final/
    build.py see hip,aim@phone,port moves=...                         the finished file from any camera into work/
    build.py way Mag,Bolt                                             a moving piece on its whole way, from the side and from below, into work/
    build.py finals [names]                                           the pictures that are handed over, into pics/"""
    import subprocess, files as fi; from collections import OrderedDict
    here = os.path.dirname(os.path.abspath(path)); here = os.path.dirname(here) if os.path.basename(here) == 'final' else here; final, work, pics = (os.path.join(here, q) for q in ('final', 'work', 'pics')); [os.makedirs(q, exist_ok=True) for q in (final, work, pics)]
    a = [q for q in sys.argv[1:] if '=' not in q]; opt = dict(q.split('=', 1) for q in sys.argv[1:] if '=' in q); what = a[0] if a else 'all'; names = a[1].split(',') if len(a) > 1 else []; wh = lambda q: tuple(int(c) for c in q.split('x'))
    size, smp = wh(opt.get('size', '1280x720')), int(opt.get('samples', 16)); moves = {q.split(':')[0]: float(q.split(':')[1]) for q in opt['moves'].split(',')} if 'moves' in opt else {}; crop = tuple(float(q) for q in opt['crop'].split(':')) if 'crop' in opt else None; without = opt.get('without', '').split(','); tag = opt.get('tag', '')
    name, cams = gun.NAME, gun.CAMS
    def outline(glb, out):
        """outline.py leaves out every node called Grip or Muzzle, as it takes them for the points of that name: it gets a copy in which the two pieces have other names."""
        import struct
        raw = open(glb, 'rb').read(); n = struct.unpack_from('<I', raw, 12)[0]; doc = json.loads(raw[20:20 + n]); glb = os.path.join(work, 'for_outline.glb')
        for q in doc['nodes']: q['name'] = q['name'] + 'Piece' if 'mesh' in q else q['name']
        j = json.dumps(doc).encode(); j += b' ' * (-len(j) % 4); rest = raw[20 + n:]; open(glb, 'wb').write(b'glTF' + struct.pack('<II', 2, 20 + len(j) + len(rest)) + struct.pack('<I', len(j)) + b'JSON' + j + rest); subprocess.check_call([fi.PIL_PYTHON, '-I', '-B', os.path.join(REF, 'outline.py'), name, glb, out])
    def claymodel():
        import bpy, studio_bl as st; from mathutils import Matrix, Vector
        st.reset(2); gun.shape(final); G = sh.NOW; sh.count(); 'cull' in opt and (sh.cull(), sh.count()); C = su.flat_colours(paint.LOOKS); mats = {}
        for o in G.objs.values(): o.met = o.uv
        objs = sh.to_blender(); about = {'name': name, 'class': gun.CLASS, 'points': gun.POINTS, 'pieces': {}, 'lights': []}
        for o in objs:
            q = G.objs[o.name]; me = o.data; pid = np.zeros(len(me.polygons), np.int32); me.attributes['pid'].data.foreach_get('value', pid); me.materials.clear(); used = np.unique(pid)
            for k in used:
                n = sh.part_name(k); c = getattr(paint, 'FLAT', {}).get(n) or C.get(n, (.4, .4, .4, 1, .4))
                if k not in mats: m = mats[k] = bpy.data.materials.new(n); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (*c[:3], 1); b.inputs['Metallic'].default_value = c[3]; b.inputs['Roughness'].default_value = c[4]
                me.materials.append(mats[k])
            me.polygons.foreach_set('material_index', np.searchsorted(used, pid).astype(np.int32)); p = Vector(q.at); me.transform(Matrix.Translation(-p)); o.location = p; about['pieces'][o.name] = {'from': list(q.at), **{k: list(w) if isinstance(w, (tuple, list)) else w for k, w in q.moves.items()}}
        [o.select_set(True) for o in objs]; f = os.path.join(work, 'clay.glb'); bpy.ops.export_scene.gltf(filepath=f, export_format='GLB', use_selection=True, export_yup=True, export_normals=True); json.dump(about, open(os.path.join(work, 'clay.json'), 'w')); outline(f, os.path.join(work, 'outline.png'))
    def draw(names, glb, about, plain, tag, size=size, smp=smp, moves=moves, out=None):
        """Studio and first person, from a file."""
        import bpy, studio_bl as st, firstperson as fp; from mathutils import Matrix
        hands = [n for n in names if n.split('@')[0] in ('hip', 'aim')]; studio = [n for n in names if n not in hands]; ab = json.load(open(about)); put = lambda n: out(n) if out else os.path.join(work, tag + n.replace('@', '_') + '.png')
        if studio:
            st.reset(2); bpy.ops.import_scene.gltf(filepath=glb); bpy.context.view_layer.update(); o = [q for q in bpy.context.scene.objects if q.type == 'MESH']; plain or su.material(o, final, name); f = sh.stage(o)
            for q in o:
                t = moves.get(q.name, 0); q.hide_render = q.name in without
                if t: B = Matrix(((f.k, 0, 0, f((0, 0, 0))[0]), (0, f.k, 0, f((0, 0, 0))[1]), (0, 0, f.k, f((0, 0, 0))[2]), (0, 0, 0, 1))); q.matrix_world = B @ Matrix(fp.moved(ab['pieces'][q.name], t).tolist()) @ B.inverted() @ q.matrix_world
            st.lights(True, f.floor); r = bpy.context.scene.render; bpy.context.scene.cycles.adaptive_threshold = .03
            for n in studio:
                bpy.data.objects['ST_Floor'].hide_render = cams[n][0][2] < -.6; e, t, l = cams[n]; st.CAMS[n] = (f(e), f(t), l); r.use_border = r.use_crop_to_border = bool(crop)
                if crop: r.border_min_x, r.border_min_y, r.border_max_x, r.border_max_y = crop
                q, = st.shoot(os.path.join(work, 'x'), [n], size, smp); os.replace(q, put(n)); print('drawn', put(n), flush=True)
        if hands:
            s = fp.Scene(final, name, glb=glb, about=ab, keep_materials=plain)
            for n in hands: h, _, z = n.partition('@'); s.draw(put(n), fp.SIZES.get(z) or (wh(z) if z else size), h == 'aim', None, moves, smp, crop=crop, bigger=int(opt.get('bigger', 1)))
    clay = os.path.join(work, 'clay.glb'), os.path.join(work, 'clay.json'), True; done = os.path.join(final, name + '.glb'), os.path.join(final, 'gun.json'), False
    if what == 'clay':
        if "old" not in opt: claymodel()
        if names: draw(names, *clay, 'c_' + tag)
    elif what == 'see': draw(names, *done, 'p_' + tag)
    elif what == 'way':
        for n in names:
            for i in range(5): draw([c for c in opt.get('cams', 'wayside,waybelow').split(',')], *(clay if 'plain' in opt else done), f'way_{n}_{i * 25}_', wh(opt.get('size', '640x400')), int(opt.get('samples', 8)), {**moves, n: i / 4})
    elif what == 'hits':                                                # does a moving piece run through another one? Its faces against theirs, in 21 steps of its way
        import studio_bl as st, firstperson as fp; from mathutils import Vector; from mathutils.bvhtree import BVHTree
        st.reset(2); gun.shape(final); G = sh.NOW; T = {}
        for n, o in G.objs.items(): t = [(q, sh.part_name(p)) for f, p in zip(o.f, o.pid) for q in sh.triangles(o.v, f)]; T[n] = (np.array(o.v), [q for q, _ in t], [p for _, p in t])
        tree = lambda V, F: BVHTree.FromPolygons([Vector(v) for v in V], F, all_triangles=True); still = {n: tree(V, F) for n, (V, F, _) in T.items()}
        for n in names or [n for n, o in G.objs.items() if o.moves]:
            o = G.objs[n]; V, F, P = T[n]; ab = {'from': o.at, **o.moves}; said = {}
            for i in range(21):
                M = fp.moved(ab, i / 20); W = V @ M[:3, :3].T + M[:3, 3]; t = tree(W, F)
                for k in T:
                    if k != n:
                        for a, b in t.overlap(still[k]): said.setdefault((P[a], k + '.' + T[k][2][b]), {}).setdefault(i * 5, []).append(W[list(F[a])].mean(0))
            print(n, 'on its way:'); [print('   %s in %s at %s percent, e.g. %s' % (a, b, ' '.join(map(str, d)), np.round(list(d.values())[0][0], 3))) for (a, b), d in said.items()]
    elif what == 'beside': beside(work, name, final, os.path.join(work, 'beside.png'), getattr(gun, 'BOXES', None), int(opt.get('samples', 12)), muzzle=getattr(gun, 'LOOKS_TO', 'left'))
    elif what == 'finals':
        for n in names or gun.PICS: draw([{'fp_hip': 'hip', 'fp_aim': 'aim'}.get(n, n)], *done, '', wh('1280x720'), 24, {}, lambda q, n=n: os.path.join(pics, n + '.png'))
        outline(done[0], os.path.join(pics, 'outline.png')); beside(work, name, final, os.path.join(pics, 'beside.png'), None, 24, muzzle=getattr(gun, 'LOOKS_TO', 'left'))
    else:
        sys.argv = [sys.argv[0]] + [q for q in sys.argv[1:]]; fi.main(os.path.join(final, 'build.py'), lambda: gun.shape(final), paint.LOOKS, gun.POINTS, hands=paint.HANDS, alone=gun.ALONE, cams=cams, name=name, tries=int(opt.get('tries', 60)))
        if what in ('all', 'paint'): outline(done[0], os.path.join(work, 'outline_done.png'))

_w, _st = (.150, .042, .016, 0, .42), lambda q, r=.38: (q, q * 1.04, q * 1.12, 1, r)
FLAT = dict(receiver=_st(.050), cover=_st(.060, .36), inside=(.03, .03, .03, .8, .5), cutedge=_st(.25, .35), rivet=_st(.06), pin=_st(.12), button=_st(.10), selector=_st(.085, .34), guardstrap=_st(.05), catch=_st(.06), trunnion=_st(.05), trigger=_st(.08), grip=(.075, .018, .010, 0, .35), gripfoot=(.075, .018, .010, 0, .35), carrier=_st(.42, .32), carriercut=_st(.25, .4), bolthead=_st(.45, .3), extractor=_st(.2), piston=_st(.5, .3), handle=_st(.42, .3), mag=_st(.040, .42), lips=_st(.10), magfoot=_st(.045), maginside=(.02, .02, .02, .5, .6), case=(.10, .12, .07, .3, .4), bullet=(.6, .28, .15, 1, .3),
    block=_st(.045), breech=_st(.35), barrel=_st(.055, .34), bore=(.01, .01, .01, .5, .6), lever=_st(.08), gastube=_st(.060), vent=(.01, .01, .01, .5, .6), gasblock=_st(.045), rod=_st(.09), cap=_st(.05), loop=_st(.10), brake=_st(.05), brakein=_st(.03), crown=_st(.3), wood=_w, woodtop=_w, woodend=_w, woodslot=(.05, .02, .01, 0, .6), stock=_w, stockend=_w, tang=_st(.06), screw=_st(.12), slot=(.01, .01, .01, .5, .6), plate=_st(.07), door=_st(.09), leaf=_st(.05), notch=_st(.06), slider=_st(.09), fsight=_st(.05), ear=_st(.05), post=_st(.08))
