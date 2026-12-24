"""gun.py: the shape of the M1911A1, piece by piece. The outside of a video game prop, nothing else.

Studs. Muzzle +Y, top +Z, right side +X, (0, 0, 0) = the middle of the closed hand. One inch of the old pistol is .1651 studs; Y(x) below turns "so many inches behind the muzzle" into a place.

Its idea: THE SUN SETS. A half disc of steel caps the back of the slide. Nine rays stand in it, 22.5 degrees apart: eight are glow rods, one for every round, and the ninth, straight up,
is the notch: in it stands the front sight's amber bead, which is the sun and never goes out."""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__)); KIT = os.path.join(HERE, '..', '..', 'kit')
if KIT not in sys.path: sys.path.insert(0, KIT)
import numpy as np, bpy, shape as sh
UP, DOWN, BACK, FRONT, RIGHT, LEFT = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)
A = np.array

# ── the numbers everything hangs on ──────────────────────────────────────────
ZB = .385                                    # the barrel's middle line
SR, SF = -.142, 1.0485                       # the slide's own back and front end; the sun sits behind SR
SW, ST, SL = .0757, .461, .3275              # the slide: half its width, its top, its lower edge
YB, BR, MUZ = .231, .275, 1.066              # the slide's breech, the barrel's back end, the muzzle
FAR = .31                                    # how far the slide runs
SUN, RS, RM, RL, PB = A((0., .3480)), .1525, .1175, .0510, -.168   # the sun: its middle (x, z), how large, where the rods lie, the plane of its back
AIM = SUN[1] + RS                            # the line of aim: the sun's upper edge
YE = .9420                        # the front sight: its foot's middle, the bead's face
LEAN = math.radians(18.5); TL = math.tan(LEAN)
HW, RW = .062, .0705                         # half the grip's width, half the receiver's
PIV = A((-.0907, .311))                      # the hammer's axle (y, z)
front_line = lambda z: .0414 + (z + .3745) * TL       # the front strap
back_line = lambda z: -.2545 + (z + .392) * .2577     # the frame's own back edge; the arched housing stands out behind it
butt = lambda y: -.3745 + (y - .0414) * .0591         # the grip's lower end

side = lambda s, at=RW: (lambda a, b, h: A([s * (at + h), a, b]))       # an outline (y, z) standing on the right (s = 1) or left side
def pin(o, c, n, r, h=.004, pid='pin', seg=8, dens=1.2): sh.plate(o, sh.circle(r, seg), sh.look_frame(c, n), [(0, -.003), (0, h * .5), (r * .45, h)], pid, dens)
def screw(o, c, n, r, turn=0.0, h=.0045, slot=.0024, deep=.0030, seg=12, dens=1.3, pid='screw'):
    f = sh.frame_at(c, n, turn); a0 = math.asin(slot / r)
    for q in (1, -1): a = np.linspace(a0, math.pi - a0, seg // 2 + 1); sh.plate(o, np.stack([r * np.cos(a), r * np.sin(a) * q], 1), f, [(0, -.003), (.0022, h)], pid, dens)
    w = slot * 1.45; e = math.sqrt((r * .985) ** 2 - w * w); sh.cap(o, o.add([f(-e, -w, h - deep), f(e, -w, h - deep), f(e, w, h - deep), f(-e, w, h - deep)]), 'slot', n, dens * .8)
def tool(): return sh.Obj('tool', loose=True)
def arc(c, r, a0, a1, n): t = np.radians(np.linspace(a0, a1, n)); return np.stack([c[0] + r * np.cos(t), c[1] + r * np.sin(t)], 1)
def xz(P): return A(P, float)

def boole(o, t, since, op='UNION'):
    """The kit's carve(), but the two become one skin."""
    v0, f0 = since; bpy.context.view_layer.update()
    def mesh(q, v0=0, f0=0):
        me = bpy.data.meshes.new('b'); me.from_pydata(q.v[v0:], [], [[i - v0 for i in f] for f in q.f[f0:]]); u = me.uv_layers.new(name='UVMap'); u.data.foreach_set('uv', np.array([c for f in q.uv[f0:] for c in f], np.float32).ravel())
        for k in ('pid', 'isl'): a = me.attributes.new(k, 'INT', 'FACE'); a.data.foreach_set('value', np.array(getattr(q, k)[f0:], np.int32))
        ob = bpy.data.objects.new('b', me); bpy.context.scene.collection.objects.link(ob); return ob
    P, Q = mesh(o, v0, f0), mesh(t); m = P.modifiers.new('b', 'BOOLEAN'); m.operation = op; m.solver = 'EXACT'; m.object = Q; e = P.evaluated_get(bpy.context.evaluated_depsgraph_get()); me = e.to_mesh(); uv = me.uv_layers['UVMap'].data; pid, isl = me.attributes['pid'].data, me.attributes['isl'].data
    new = [([*p.vertices], [tuple(uv[i].uv) for i in p.loop_indices], isl[p.index].value, pid[p.index].value) for p in me.polygons]; pts = [tuple(v.co) for v in me.vertices]; assert new; e.to_mesh_clear(); [bpy.data.objects.remove(q) for q in (P, Q)]
    del o.v[v0:]; [x.__delitem__(slice(f0, None)) for x in (o.f, o.uv, o.isl, o.pid)]; I = o.add(pts)
    for ix, u, k, p in new:
        if len(set(ix)) > 2: o.f.append([int(I[i]) for i in ix]); o.uv.append(u); o.isl.append(k); o.pid.append(p)

def outward(o, since):
    """Makes every face added since a mark look out of its shell. The kit guesses that from the middle of the rings, which goes wrong for bent outlines (a tail, a half disc)."""
    import bmesh
    v0, f0 = since; bm = bmesh.new(); V = [bm.verts.new(p) for p in o.v[v0:]]; F = []
    for f in o.f[f0:]:
        q = [V[i - v0] for i in f]
        try: F.append(bm.faces.new(q))
        except ValueError: F.append(None)
    bm.verts.index_update(); bm.faces.ensure_lookup_table(); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); n = 0
    for k, (f, g) in enumerate(zip(o.f[f0:], F)):
        if g is None: continue
        a = [v.index + v0 for v in g.verts]; i = a.index(f[0])
        if a[(i + 1) % len(a)] != f[1]: o.f[f0 + k] = f[::-1]; o.uv[f0 + k] = o.uv[f0 + k][::-1]; n += 1
    bm.free(); return n

# ── the slide ────────────────────────────────────────────────────────────────
def slide_line(out=0.0, n=13):
    """The slide seen from behind (x, z): flat sides, a round back. out: that much larger all round."""
    t = np.linspace(0, np.pi, 500); w, top, e = SW + out, ST + out, .80; c, s = np.cos(t), np.sin(t); a = sh.resample(np.c_[w * np.sign(c) * np.abs(c) ** e, .400 + (top - .400) * np.abs(s) ** e], n)
    return np.r_[[(w - .004, SL), (w, SL + .004)], a, [(-w, SL + .004), (-w + .004, SL)]]
def top_at(x): return .400 + (ST - .400) * (1 - min(1, abs(x) / SW) ** 2.5) ** .4

CUTS = [(.632 + i * .1015) for i in range(3)]; CUT_W, CUT_Z, CUT_S, GILL = .070, (.350, .4365), math.tan(math.radians(27)), math.tan(math.radians(40))
def slide():
    s = sh.Obj('Slide', at=(0, SR, ZB), slides=(0, -1, 0), far=FAR); m = s.mark()
    sh.prism(s, slide_line(), sh.through('y'), [(0, SR), *sh.soft_edge(SR, SF, .007)[3:]], 'slide', dens=1.25)
    # the housing of the spring under the muzzle: one skin with the slide
    t = tool(); sh.prism(t, np.r_[arc((0, .276), .0530, 180, 360, 13), [(.0530, .336), (-.0530, .336)]], sh.through('y'), sh.soft_edge(.828, SF - .0008, .006), 'slide', dens=.9); boole(s, t, m)
    # what the barrel lies in: open below as far as the frame reaches, closed under the muzzle
    t = tool(); sh.prism(t, np.r_[arc((0, ZB), .0587, 0, 180, 7), [(-.0585, .262), (.0585, .262)]], sh.through('y'), [(0, YB), (0, .812)], 'slidein', dens=.30); sh.carve(s, t, m)
    t = tool(); sh.prism(t, arc((0, ZB), .0642, 0, 330, 12), sh.through('y'), [(0, .604), (0, 1.030)], 'slidein', dens=.25); sh.carve(s, t, m)
    t = tool(); sh.prism(t, arc((0, ZB), .0490, 0, 337.5, 16), sh.through('y'), [(0, 1.02), (0, 1.09)], 'slidein', dens=.3); sh.carve(s, t, m)
    t = tool(); sh.box(t, (-.0300, -.30, .29), (.0300, .205, .3450), 'slidein', .003, 'y', dens=.35); sh.carve(s, t, m)                      # the groove the hammer lies in when the slide runs over it
    # the window over the chamber
    t = tool(); sh.box(t, (-.030, .222, .3665), (.13, .575, .55), 'port', .003, 'x', r=.013); sh.carve(s, t, m)
    # three slanted cuts on each side, milled like gills: they lean back through the wall, so that the one who holds the gun looks straight at the barrel
    for y in CUTS:
        for q in (1, -1):
            h = CUT_Z[1] - CUT_Z[0]; L = sh.rounded([(y, CUT_Z[0]), (y + CUT_W, CUT_Z[0]), (y + CUT_W + h * CUT_S, CUT_Z[1]), (y + h * CUT_S, CUT_Z[1])], .0150, 4); t = tool()
            sh.prism(t, L, lambda a, b, h, q=q: A([q * h, a - (h - SW) * GILL, b]), [(0, 0), (0, .12)], 'cut', dens=1.0); sh.carve(s, t, m)
    # the two notches in the left lower edge
    t = tool(); sh.turned(t, [(0, .0155), (.050, .0155)], 'cut', (-.1165, .452, .3262), (1, 0, 0), 12, dens=.8); sh.carve(s, t, m)
    t = tool(); sh.box(t, (-.110, .584, .300), (-.0655, .617, .3440), 'cut', .002, 'x', r=.006, dens=.8); sh.carve(s, t, m)
    def skin(x, y, z):                       # the slide's own round, as a formula: where a window is cut into it the light still runs over it without a dent
        q = np.maximum(z - .400, 0) / (ST - .400); up = (np.abs(x / SW) ** 2.5 + q ** 2.5) ** .4 - 1; return np.where(z > SL - .0015, up, np.hypot(x, np.minimum(z - .276, 0)) - .0530)
    sh.shading('slide', skin)
    # its back: the plate that holds the firing pin, and the pin
    b = lambda a, c, h: A([a, SR - h, c]); sh.plate(s, sh.rounded([(-.0290, .3475), (.0290, .3475), (.0290, .4270), (-.0290, .4270)], .005, 3), b, [(0, -.002), (0, .0022), (.0012, .0034)], 'stop', 1.1); pin(s, (0, SR - .0030, ZB), BACK, .0085, .0030, pid='pin', dens=1.2)
    # the front: bushing and plug
    ang = np.arange(24) * 2 * np.pi / 24 + np.pi / 24; f = lambda a, c: sh.smin(np.hypot(a, c) - .0578, np.hypot(a, c + .0560) - .0255, .016); r = sh.trace(f, ang, .12)
    sh.prism(s, np.c_[r * np.cos(ang), ZB + r * np.sin(ang)], sh.through('y'), [(0, SF - .003), (0, SF + .0085), (.0032, SF + .0118)], 'bushing', [sh.Hole(sh.circle(.0487, 24) + (0, ZB), 0, None, 'bushing')], caps=(False, True), dens=1.0)
    sh.turned(s, [(0, .0405), (.0090, .0405), (.0120, .0370), (.0120, .0205), (.0170, .0175)], 'plug', (0, SF - .004, .276), FRONT, 20, caps=(False, True), dens=.9)
    # the breech: what the open window shows at its back
    pin(s, (0, YB - .0005, ZB), FRONT, .0100, .0015, pid='pin', seg=10, dens=.6); sh.box(s, (.0400, YB - .020, .3790), (.0520, YB + .0330, .3980), 'pin', .003, 'x', dens=.8, seg=1)

# ── the sun: rear sight and lights, and the bead on the front sight ──────────
def sight():
    o = sh.Obj('Sight', at=(0, PB, SUN[1]), slides=(0, -1, 0), far=FAR); w, x0 = .0360, .0195; low = math.radians(-7)
    half = [(w, .3272), (.0780, .3272), (.1180, .3280), (RS * math.cos(low), SUN[1] + RS * math.sin(low) + .001)]
    rim = arc(SUN, RS, -2.5, math.degrees(math.acos(x0 / RS)), 13); notch = np.r_[[(.0165, rim[-1][1] - .0030)], arc((0, AIM - .0140), .0165, 0, -180, 7), [(-.0165, rim[-1][1] - .0030)]]; flip = lambda P: (A(P) * (-1, 1))[::-1]
    P = np.r_[half, rim, notch, flip(rim), flip(half), arc((0, .3920), w, 180, 0, 8)]; r = np.zeros(len(P)); r[3] = r[len(half) + 2 * len(rim) + len(notch)] = .007
    sh.prism(o, sh.rounded(P, r, 3), sh.through('y'), [(.0036, PB), (0, PB + .0036), (0, SR - .0030), (.0030, SR)], 'sun', dens=1.55, side_dens=1.2); outward(o, (0, 0))
    # the collar that holds it on the slide
    m = o.mark(); a, b = slide_line(.0115, 11), slide_line(.0007, 11); sh.prism(o, np.r_[a, b[::-1]], sh.through('y'), [(0, SR - .0010), (0, SR + .0200), (.0034, SR + .0235)], 'sun', caps=(False, True), dens=1.0); outward(o, m)
    rods = []
    for i in range(4):                       # out they go from the horizon up, left and right in turn
        for q in (-1, 1): t = math.radians(22.5 * i); sh.vial(o, (q * RM * math.cos(t), PB, SUN[1] + RM * math.sin(t)), BACK, .0268, RL, (q * math.cos(t), 0, math.sin(t)), rim=.0050, up=.0045, seg=8); rods.append((A([q * RM * math.cos(t), PB, SUN[1] + RM * math.sin(t)]), A([q * math.cos(t), 0, math.sin(t)])))
    def glass(x, y, z):
        d = 9.
        for c, a in rods: v = np.stack([x, y, z], -1) - c; t = np.clip(v @ a, -(RL / 2 - .0134), RL / 2 - .0134); w = v - t[..., None] * a; w = w * (1, 1 / .74, 1); d = np.minimum(d, np.linalg.norm(w, axis=-1) - .0134)
        return d
    sh.shading('vial', glass)
    for q in (-1, 1): screw(o, (q * .0610, PB, .3420), BACK, .0090, 25 * q + 90, h=.0045, slot=.0022, deep=.0030, seg=12)
    # the front sight: a low fin that lets the holster go, with a cup that holds the sun
    m = o.mark(); F = [(YE + .0030, ST - .0082), (YE + .0030, AIM), (YE + .010, AIM + .0125), (YE + .018, AIM + .0095), (YE + .030, AIM - .0040), (YE + .046, ST + .0150), (YE + .066, ST + .0050), (YE + .072, ST - .0082)]
    sh.prism(o, F, sh.through('x'), sh.soft_edge(-.0100, .0100, .0040, seg=1), 'fin', dens=1.2); outward(o, m)
    sh.turned(o, [(0, .0172), (.0016, .0190), (.0120, .0190), (.0180, .0130)], 'fin', (0, YE, AIM), FRONT, 16, dens=1.2)
    sh.box(o, (-.0200, YE - .004, ST - .010), (.0200, YE + .080, ST + .0040), 'fin', .0030, 'y', dens=1.0, seg=1)
    sh.vial(o, (0, YE, AIM), BACK, .0280, rim=.0036, up=.0036, seg=14, glass='bead')

# ── the barrel ───────────────────────────────────────────────────────────────
def barrel():
    o = sh.Obj('Barrel'); m = o.mark(); n = 24; back = lambda y: MUZ - y                                       # off the lathe from the muzzle backward, so that its bore can be the chamber
    L = [(0, .0440), (.0040, .0472), (.0085, .0479), (back(.612), .0479), (back(.597), .0540), (back(.590), .0565), (back(BR + .003), .0565), (back(BR), .0545)]
    P = ['crown', 'barrel', 'barrel'] + ['barrel'] * 4
    I = sh.turned(o, L, P, (0, MUZ, ZB), BACK, n, bore=[(back(BR), .0415), (back(BR + .15), .0395)], bore_pid='chamber', caps=(False, True), mouth_pid='barrel', bore_dens=.5, dens=1.0)
    # the muzzle itself: a crown, and six grooves that turn as they go in
    f = sh.look_frame((0, MUZ, ZB), BACK); a = np.arange(n) * 2 * np.pi / n - np.pi / 2; G = [[f(-r * math.cos(q), r * math.sin(q), y) for q in a] for y, r in ((0.0, .0385), (.0035, .0368), (.17, .0368))]; J = o.add(A(G).reshape(-1, 3)).reshape(3, n)
    sh.grid(o, [[o.v[i] for i in I[0]], G[0]], 'crown', idx=np.stack([I[0], J[0]]), out=A(FRONT), plane=(A(RIGHT), A(UP)), dens=1.2); sh.grid(o, G, 'bore', idx=J, inward=True, dens=.6); sh.cap(o, J[-1], 'bore', FRONT, .2)
    # the ramp a round climbs, cut into its lower lip
    t = tool(); ramp(t); sh.carve(o, t, m)
    # its hood reaches back over the ramp to the slide's breech
    h = math.radians(47); q = np.linspace(-h, h, 8); L = np.r_[np.c_[.0565 * np.sin(q), ZB + .0565 * np.cos(q)], np.c_[.0455 * np.sin(q), ZB + .0455 * np.cos(q)][::-1]]; sh.prism(o, L, sh.through('y'), [(.0015, YB + .0010), (0, YB + .003), (0, BR + .004)], 'barrel', caps=(True, False), dens=1.0)
def ramp(t): d = A((0, math.cos(math.radians(50)), math.sin(math.radians(50)))); sh.turned(t, [(0, .041), (.140, .041)], 'ramp', A((0, .2536, .3719)) - d * .120, d, 18, dens=.7)

# ── frame ────────────────────────────────────────────────────────────────────
def body():
    b = sh.Obj('Body'); m = b.mark()
    # the receiver and the long lip under the barrel: one body whose belly gets round toward the front
    def ring(y, ins=0.0):
        z0, r = np.interp(y, (-.2, .42, .49, .9), (.228, .228, .212, .212)) + ins, np.interp(y, (-.2, .40, .54, .9), (.013, .013, .050, .052)) - ins * .5; w = RW - ins; q = [(w - .002, .3265 - ins), (w, .3245 - ins)] + [*arc((w - r, z0 + r), r, 0, -90, 5)] + [*arc((-w + r, z0 + r), r, -90, -180, 5)] + [(-w, .3245 - ins), (-w + .002, .3265 - ins)]; return [(x, y, z) for x, z in q]
    ys = [(-.1385, .004), (-.1345, 0), (.42, 0), (.49, 0), (.54, 0), (.8300, 0), (.8340, .003)]; G = [ring(*q) for q in ys]; I = sh.grid(b, G, 'frame', parts=[(0, 13, 1.0), (13, 14, .3)]); sh.cap(b, I[0], 'frame', BACK, .9); sh.cap(b, I[-1], 'frame', FRONT, .8)
    t = tool(); sh.prism(t, np.r_[arc((0, .276), .0553, 180, 360, 11), [(.0553, .40), (-.0553, .40)]], sh.through('y'), [(0, .512), (0, .95)], 'trough', dens=.45); sh.carve(b, t, m)
    well(b, m); t = tool(); ramp(t); sh.carve(b, t, m); slot(b, m)
    # the grip: slices from the top down, its front strap round
    m = b.mark(); zs = [.2330, .140, .115, .094, .074, .055, -.30, -.3665, -.3745]; yf = lambda z: float(sh.pchip([-.40, .050, .070, .085, .100, .117, .140, .30], [front_line(-.40), front_line(.050), .1925, .2030, .2210, .2375, .2455, .2460], z))
    G = []
    for i, z in enumerate(zs):
        ins = .006 if i == len(zs) - 1 else 0.0; f, r = yf(z) - ins, (back_line(z) if z < .1 else np.interp(z, (.1, .25), (back_line(.1), -.1))) + ins; w = HW - ins; q = np.linspace(0, np.pi, 9); e = .78; R = [(w * np.sign(np.cos(a)) * abs(np.cos(a)) ** e, f - .046 + .046 * abs(np.sin(a)) ** e) for a in q] + [(-w, r + .014), (-w + .014, r), (w - .014, r), (w, r + .014)]
        G.append([(x, y, z if z > -.31 else z + (y - .0414) * .0591 * (1 if z < -.33 else 0)) for x, y in R])
    I = sh.grid(b, G, 'frame', parts=[(0, 8, .95), (8, 9, .62), (9, 12, .95), (12, 13, .62)]); sh.cap(b, I[0], 'frame', UP, .1); sh.cap(b, I[-1], 'frame', DOWN, .7); well(b, m)
    for q in (1, -1):                        # the two scoops behind the trigger, where the finger comes in
        t = tool(); sh.turned(t, [(-.062, .004), (-.054, .020), (-.036, .034), (0, .041), (.036, .034), (.054, .020), (.062, .004)], 'frame', (q * .0890, .2620, .1640), (0, .22, 1), 18, dens=.8); sh.carve(b, t, m)
    # the guard: one bow, open at the top, where the receiver closes it; its ends stay out of the spring's trough and out of the magazine's well
    m = b.mark(); P = sh.spline([(.6000, .2185), (.5790, .2095), (.5620, .1930), (.5535, .1680), (.5450, .1330), (.5260, .0990), (.4950, .0755), (.4500, .0632), (.3900, .0585), (.3200, .0600), (.2600, .0665), (.2150, .0770), (.1905, .0905)], 19)
    W = sh.spline([(.5285, .2050), (.5270, .1700), (.5180, .1330), (.4990, .1055), (.4680, .0885), (.4250, .0810), (.3700, .0785), (.3150, .0815), (.2760, .0905), (.2560, .1080), (.2500, .1350), (.2500, .2150)], 17)
    sh.prism(b, np.r_[P, [(.1965, .1150), (.2255, .2000), (.2330, .2370), (.2500, .2370)], W[::-1], [(.5285, .2185)]], sh.through('x'), sh.soft_edge(-.0300, .0300, .0075, seg=1), 'guard', dens=.95); outward(b, m)
    # the grip safety with its long tail
    m = b.mark(); T = sh.spline([(-.1425, .3000), (-.1480, .2800), (-.1700, .2660), (-.2050, .2540), (-.2450, .2445), (-.2820, .2405), (-.3120, .2425), (-.3320, .2485), (-.3385, .2425), (-.3300, .2280), (-.2980, .2160), (-.2550, .2110), (-.2100, .2050), (-.1740, .1945), (-.1500, .1770), (-.1395, .1530), (-.1380, .1220), (-.1440, .0850), (-.1550, .0480), (-.1630, .0240)], 22)
    sh.prism(b, np.r_[T, [(-.1600, .0115), (-.110, .0115), (-.080, .10), (-.080, .300)]], sh.through('x'), sh.soft_edge(-.0500, .0500, .0080, seg=2), 'tail', dens=1.0, side_dens=1.15); outward(b, m)
    sh.moved(b, m, lambda p: A([p[0] * float(np.interp(-p[1], (.15, .24, .31, .339), (1.0, .88, .70, .50))), p[1], p[2]])); slot(b, m, .0011)
    # the arched housing, its pin, the lanyard loop
    m = b.mark(); H = sh.spline([(-.1655, .0010), (-.1712, -.014), (-.1880, -.060), (-.2110, -.115), (-.2305, -.170), (-.2455, -.225), (-.2560, -.280), (-.2635, -.335), (-.2680, -.383), (-.2660, -.3950)], 14)
    sh.prism(b, np.r_[[(-.1020, .0092), (-.1560, .0092)], H, [(-.2590, -.3985), (-.2275, -.3958)]], sh.through('x'), sh.soft_edge(-.0520, .0520, .0100, seg=2), 'housing', dens=1.0, side_dens=1.15); outward(b, m)
    q = np.linspace(0, 2 * np.pi, 11)[:-1]; sh.tube(b, [(0, LOOP[0] + .0165 * math.sin(a), LOOP[1] - .0165 * math.cos(a)) for a in q], .0052, 'loop', 5, closed=True, dens=.9)
    controls(b)
LOOP = (-.2520, -.4100)
def well(o, m):
    """The hole the magazine goes into, through grip and receiver."""
    t = tool(); c = lambda z: -.0941 + (z + .374) * TL; L = sh.rect(.0965, .2420, .012, 3); sh.prism(t, L, lambda a, b, h: A([a, c(h) + b, h]), [(0, -.46), (0, .37)], 'well', dens=.30); sh.carve(o, t, m)
def slot(o, m, a=0.0): t = tool(); sh.box(t, (-.0290 - a, -.225 - a, .2380 - a), (.0290 + a, -.055 + a, .42), 'slotin', .002, 'x', r=.012, dens=.6); sh.carve(o, t, m)

def controls(b):
    R, L = side(1), side(-1)
    # left: the slide stop, a lever on a pin that goes right through
    S = sh.rounded([(.4640, .2590), (.4700, .2860), (.4540, .3060), (.4100, .3120), (.3400, .3235), (.2520, .3235), (.2480, .3110), (.3000, .3025), (.3700, .2920), (.4180, .2760), (.4300, .2590)], (.012, .012, .012, 0, 0, 0, 0, 0, 0, 0, .010), 3); sh.plate(b, S, L, [(0, -.002), (0, .0085), (.0034, .0120)], 'control', 1.1)
    sh.box(b, (-RW - .0360, .2500, .3080), (-RW - .0060, .3210, .3235), 'control', .0036, 'y', dens=1.2, seg=1); pin(b, (-RW - .0118, .4460, .2810), LEFT, .0135, .0040, pid='pin', seg=14)
    # the little tube between them, with the springs of both in it
    sh.turned(b, [(0, .0075), (.0030, .0105), (.1390, .0105), (.1420, .0075)], 'control', (-RW - .0070, .0975, .3065), FRONT, 10, dens=.9); sh.plate(b, sh.stadium((.1150, .3000), (.2230, .3000), .0125, 5), L, [(0, -.002), (.0010, .0034)], 'control', .8)
    # the safety
    S = sh.rounded([(-.0880, .2600), (-.0880, .3190), (.0100, .3235), (.0880, .3235), (.0900, .3090), (.0300, .3045), (-.0100, .2960), (-.0220, .2640), (-.0480, .2540)], (.016, .008, 0, 0, 0, 0, 0, .012, .016), 3); sh.plate(b, S, L, [(0, -.002), (0, .0085), (.0034, .0120)], 'control', 1.1)
    sh.box(b, (-RW - .0330, .0200, .3055), (-RW - .0060, .0890, .3235), 'control', .0036, 'y', dens=1.2, seg=1); pin(b, (-RW - .0118, -.0494, .2830), LEFT, .0120, .0032, pid='pin', seg=12)
    # the magazine's button left, its screwed end right
    sh.turned(b, [(0, .0250), (.0040, .0244)], 'control', (-HW + .001, .2120, .1430), LEFT, 16, caps=(False, True), dens=.9); sh.turned(b, [(0, .0205), (.0125, .0205), (.0150, .0180)], 'button', (-HW - .001, .2120, .1430), LEFT, 16, caps=(False, True), dens=1.3)
    sh.turned(b, [(0, .0215), (.0070, .0200)], 'control', (HW - .001, .2120, .1430), RIGHT, 16, caps=(False, True), dens=.9); screw(b, (HW + .0060, .2120, .1430), RIGHT, .0120, 35, h=.0042, slot=.0026, seg=12)
    # right: the ends of the pins
    pin(b, (RW, .4460, .2810), RIGHT, .0165, .0060, pid='pin', seg=14); pin(b, (RW, -.0494, .2830), RIGHT, .0115, .0040, pid='pin'); pin(b, (RW, PIV[0] - .004, .3090), RIGHT, .0100, .0030, pid='pin')

# ── the wood ─────────────────────────────────────────────────────────────────
GT, GB = .1800, -.3600
SCREWS = ((.0330, .1130), (-.1050, -.3080))
def panel_edges(z):
    """Front and back edge of the panels at a height, corners rounded."""
    c = lambda d, r: r - math.sqrt(max(0, r * r - max(0, r - d) ** 2)) if d < r else 0.0; d, e = GT - z, z - GB; f = min(front_line(z), .176 if z > .05 else 9) - .0290; return f - c(d, .055) - c(e, .010), back_line(z) + .0120 + c(d, .060) + c(e, .010)
def crown(u): return .0085 + .0365 * (1 - abs(2 * u - 1) ** 2.3) ** .85
def grips():
    g = sh.Obj('Grip'); zs = [GT, GT - .0010, GT - .0070, GT - .020, GT - .042, .070, -.090, -.240, GB + .009, GB + .0010, GB]; us = [0, 0, .045, .15, .30, .50, .70, .85, .955, 1, 1]; m = g.mark(); G = []
    for i, z in enumerate(zs):
        f, r = panel_edges(z); end = min(1, .55 + .45 * math.sqrt(max(0, 1 - max(0, 1 - min(GT - z, z - GB) / .012) ** 2))); G.append([(HW - .0015 if i in (0, len(zs) - 1) or j in (0, len(us) - 1) else HW - .0015 + crown(u) * end, f + (r - f) * u, z) for j, u in enumerate(us)])
    I = sh.grid(g, G, 'wood', closed=False, out=A(RIGHT), dens=1.05); sh.cap(g, np.r_[I[0], I[1:, -1], I[-1][::-1][1:], I[1:-1, 0][::-1]], 'woodback', LEFT, .15)
    for y, z in SCREWS:
        f, r = panel_edges(z); x = HW - .0015 + crown((f - y) / (f - r)); sh.turned(g, [(-.006, .0190), (.0012, .0185)], 'washer', (x - .0008, y, z), RIGHT, 14, caps=(False, True), dens=1.1); screw(g, (x + .0012, y, z), RIGHT, .0148, 20 if z > 0 else 115, h=.0044, slot=.0028, seg=14, pid='gripscrew')
    sh.mirror(g, m)

# ── hammer, trigger, magazine, tag ───────────────────────────────────────────
def hammer():
    h = sh.Obj('Hammer', at=(0, *PIV), turns=(1, 0, 0), degrees=54, rest='down'); m = h.mark(); f = SR - .0040
    P = [(-.0690, .3010), (-.0765, .3185), (-.1000, .3235), (f + .004, .3260), (f, .3340), (f, .4100), (f - .006, .4165), (-.1720, .4170), (-.1960, .4165), (-.2180, .4215), (-.2380, .4320), (-.2470, .4355), (-.2520, .4310), (-.2480, .4215), (-.2310, .4070), (-.2110, .3950), (-.1970, .3810), (-.1915, .3650), (-.1880, .3380), (-.1760, .3080), (-.1520, .2870), (-.1180, .2790), (-.0850, .2850)]
    sh.prism(h, P, sh.through('x'), sh.soft_edge(-.0245, .0245, .0050, seg=1), 'hammer', dens=1.25); outward(h, m)
    def slim(p):
        d = math.hypot(p[1] - PIV[0], p[2] - PIV[1]); k = float(np.interp(d, (.03, .075, .12, .150, .175, .200), (1.0, .80, .92, .80, .82, .74))); return A([p[0] * k, p[1], p[2]])
    sh.moved(h, m, slim)
def trigger():
    t = sh.Obj('Trigger', at=(0, .280, .170), slides=(0, -1, 0), far=.014); m = t.mark(); sh.prism(t, [(.2360, .2240), (.2900, .2240), (.2830, .2050), (.2795, .1830), (.2795, .1620), (.2840, .1400), (.2930, .1235), (.2800, .1180), (.2360, .1290)], sh.through('x'), sh.soft_edge(-.0265, .0265, .0038, seg=1), 'trigger', dens=1.1); outward(t, m)
def magazine():
    g = sh.Obj('Mag', at=(0, -.0941, -.385), slides=(0, -math.sin(LEAN), -math.cos(LEAN)), far=.78); c = lambda z: -.0941 + (z + .374) * TL; w, d = .0900, .2360; sec, ins = sh.rect(w, d, .014, 3), sh.rect(w - .012, d - .012, .010, 3); K = len(sec)
    top = lambda y, z: z if z < .2 else z - .030 * float(sh.smooth(y - c(z), .035, .085)); ring = lambda z, S: [(x, c(top(c(z) + f, z)) + f, top(c(z) + f, z)) for x, f in S]; m = g.mark()
    zs = [.3190, .3165, .06, -.16, -.3880]; G = [ring(z, S) for z, S in zip(zs, (sh.rect(w - .004, d - .004, .012, 3), sec, sec, sec, sec))]; I = sh.grid(g, G, 'mag', parts=[(0, K // 2, .62), (K // 2, K, .62)]); B = [ring(.3190, ins), ring(.2850, ins)]; J = g.add(A(B).reshape(-1, 3)).reshape(2, K); sh.grid(g, [G[0], B[0]], 'mag', idx=np.stack([I[0], J[0]]), out=A(UP), dens=.8); sh.grid(g, B, 'maginside', idx=J, inward=True, dens=.5); sh.cap(g, J[-1], 'maginside', UP, .3); sh.cap(g, I[-1], 'mag', DOWN, .1)
    z = .3080; sh.prism(g, sh.rounded([(-.0365, -.090), (.0365, -.090), (.0365, .070), (.020, .098), (-.020, .098), (-.0365, .070)], .006, 3), lambda a, b, h: A([a, c(z) + b, z + h - .10 * max(0, b - .02) + .0000 * b]), [(0, -.010), (0, -.0030), (.0030, 0)], 'follower', caps=(False, True), dens=1.0)
    P = sh.rounded([(-.0470, -.2235), (.0470, -.2235), (.0470, .0330), (.0380, .0500), (-.0380, .0500), (-.0470, .0330)], (.012, .012, .02, .012, .012, .02), 2); sh.prism(g, P, lambda a, b, h: A([a, b, butt(b) + h]), sh.soft_edge(-.0165, -.0006, .0040, .0050, seg=1), 'magfoot', dens=.9)
def charm():
    c = sh.Obj('Charm', at=(0, LOOP[0], LOOP[1] - .0165), turns=(1, 0, 0), degrees=-35); y, z = LOOP[0], LOOP[1] - .0165; L = [(0, y, z + .002), (.001, y - .001, z - .035), (0, y + .001, z - .070), (0, y, z - .1000)]; sh.chain(c, sh.spline(L, 20), .0090, .0235, dens=.7, sides=5)
    a = math.radians(24); f = lambda p, q, h: A([p * math.sin(a) + h * math.cos(a), y - p * math.cos(a) + h * math.sin(a), z - .1110 + q]); m = c.mark(); w, l, t = .096, .168, .0036; R = w / 2; P = sh.stadium((0, .0218 - l + R), (0, .0218 - R), R, 8)
    sh.prism(c, P, f, [(.0085, -t + .0024), (.0050, -t), (.0012, -t), (0, 0), (.0012, t), (.0050, t), (.0085, t - .0024)], 'tag', [sh.Hole(sh.circle(.0115, 8), 0, dens=.4)], dens=1.3); Charm.frame = f
class Charm: frame = None

def shape(out):
    G = sh.begin(out, 'M1911A1', 'Pistol'); body(); barrel(); slide(); sight(); hammer(); trigger(); magazine(); grips(); charm()
    G.always = [G.lights.pop()]                      # the bead on the front sight: the sun itself, it never goes out
    assert len(G.lights) == 8; return G
POINTS = dict(Grip=(0, 0, 0), Muzzle=(0, MUZ, ZB), Sight=(0, PB, AIM), Support=(0, .150, -.060))
