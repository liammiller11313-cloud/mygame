"""The cowling with what stands on the roof, the boom and tail, the skids, both rotors, the searchlight."""
import bpy
from hull import *
DEF = lambda n: bpy.data.materials[n]
# ── the cowling ──
CW, CY = 2.6, 11.7
def loop_at(y, grow=0., n=7):
    """The cowling's outline at height y."""
    t = max(0., (y - 9.6) / 2.1); zf, zb = -4.9 + .6 * t, 4.7 - .7 * t; r = .85; d = 0 if y <= CY - r else r - math.sqrt(max(r * r - (y - CY + r) ** 2, 0)); d -= grow; R = 1.25
    zf += d; zb -= d; w = CW - d; R = max(R - d * .75, .3); L = rounded([(-w, zf), (w, zf), (w, zb), (-w, zb)], [R, R, min(R, 1.0), min(R, 1.0)], n); return [V(x, y, z) for x, z in L]
CSLOTS = ['cowl', 'duct']
FN = unit(V(0, .27472, -.96152))
def at_front(x, y): t = (y - 9.6) / 2.1; return V(x, y, -4.9 + .6 * t)
IN_F = [rounded([(sx * .10, 10.04), (sx * 1.62, 10.04), (sx * 1.62, 11.0), (sx * .10, 11.0)], [.16, .38, .38, .16] if sx > 0 else [.16, .38, .38, .16], 5) for sx in (1, -1)]
IN_S = rounded([(-2.9, 10.0), (-1.1, 10.0), (-1.1, 10.75), (-2.9, 10.75)], .14, 4)
def cowl():
    for n in CSLOTS:
        if n not in bpy.data.materials: bpy.data.materials.new(n)
    ys = [9.5, 9.6, 10.2, CY - .85] + [CY - .85 + .85 * math.sin(a) for a in np.linspace(0, math.pi / 2, 8)[1:]]
    me = Mesh('cowl').loft([loop_at(y) for y in ys][::1], (True, True)); 
    a = me.mesh('cowl', lambda n: bpy.data.materials[n]); weld(a); skin = Skin(a); a.materials.clear(); [a.materials.append(bpy.data.materials[n]) for n in CSLOTS]; o = bpy.data.objects.new('cowl', a); bpy.context.scene.collection.objects.link(o); K = []
    for L in IN_F: K.append(prism(L, at_front, -.8, .55, -FN, 'duct'))
    for sx in (1, -1): K.append(prism(IN_S, lambda a, b: V(sx * CW, b, a), -.6, .26, V(-sx, 0, 0), 'duct'))
    cut(o, K, CSLOTS); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.delete(bm, geom=[f for f in bm.faces if abs(f.calc_center_median().z - 9.5) < 1e-3 and abs(f.normal.z) > .99], context='FACES'); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(.4), verts=bm.verts[:], edges=bm.edges[:], delimit={'MATERIAL'}); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4]); bm.to_mesh(o.data); bm.free(); return o, skin
def roof_y(x, z):
    """How high the airframe is over (x, z)."""
    P = [p for p in section(z) if p[0] >= -1e-6 and p[1] > (top(z) + bot(z)) / 2]; P.sort(key=lambda p: p[0]); return float(np.interp(abs(x), [p[0] for p in P], [p[1] for p in P]))
def dorsal():
    """The long fairing behind the cowling, lying on the roof and running out on the boom."""
    R = []
    for z in (3.6, 4.6, 5.6, 6.7, 7.8, 8.9, 9.9, 10.8, 11.5, 12.0, 12.3, 12.42):
        t = (z - 7.6) / 4.85; k = math.sqrt(max(1 - t * t, 0)) if z > 6 else math.sqrt(max(1 - ((6 - 7.6) / 4.85) ** 2, 0)); y1 = 10.0 + .9 * k - .084 * (z - 7.6); hw = min(2.05 * k, wide(z) - .5 * radii(z)[0]); hw = max(hw, .06); y0 = roof_y(hw, z) - .03; h = max(y1 - y0, .03); ring = []
        for a in np.linspace(0, math.pi, 17):
            c, s = math.cos(a), math.sin(a); x = hw * np.sign(c) * abs(c) ** .82; y = h * abs(s) ** .9; b = y0 + (roof_y(x, z) - y0) * 0; ring.append(V(x, b + y, z))
        R.append(ring)
    return R
def roof_things(skin):
    m = Mesh('cowl'); m.loft([r for r in dorsal()], (False, False), 'fairing', 1.0, False)
    # the skirt where the cowling meets the roof
    m.loft([loop_at(9.575, .13), loop_at(9.63, .12), loop_at(9.66, .015)][::1], (False, False), 'cowl', .8)
    fr = lambda P, N, prof, mat='rim', d=1.: m.frame(*ccw(P, N), prof, mat, d)
    for L in IN_F: P = [at_front(a, b) for a, b in L]; q = [skin.hit(p + FN, -FN) for p in P]; fr([a for a, _ in q], [b for _, b in q], [(-.03, -.10), (-.03, .03), (0, .055), (.05, .05), (.085, -.02)], 'rim', 1.)
    for y in (10.2, 10.37, 10.54, 10.71, 10.88): 
        for sx in (1, -1): m.box(at_front(sx * .86, y) - FN * .10, (1.56, .035, .10), .012, rot((1, 0, 0), 28), 'gun', .6)
    for x in (.62, 1.12):
        for sx in (1, -1): m.box(at_front(sx * x, 10.52) - FN * .17, (.03, 1.0, .03), .008, rot((1, 0, 0), 16), 'gun', .4)
    for sx in (1, -1):
        P = [V(sx * CW, b, a) for a, b in IN_S]; fr(P, [V(sx, 0, 0)] * len(P), [(-.012, -.08), (-.012, .025), (0, .04), (.07, .04), (.09, -.01)])
        for k in range(5): m.box((sx * (CW - .07), 10.09 + .1425 * k, -2.0), (.17, .025, 1.80), .008, rot((0, 0, 1), -sx * 38), 'gun', .8)
        # latches along the skirt and a grab hold for the mechanic
        for z in (-3.0, 0., 2.6): m.box((sx * (CW + .012), 9.86, z), (.04, .17, .10), .012, None, 'steel', 1.)
        m.box((sx * (CW + .015), 10.15, 1.2), (.03, .07, .5), .012, None, 'steel', .8)
        # the exhaust: a collar, a pipe that turns up and out, burnt, one can look into it
        a, b = V(sx * .95, 10.45, 3.7), V(sx * 1.3, 11.35, 5.15); d = unit(b - a); mid = a + d * .55 - V(0, .07, 0); pts = [a, mid, a + d * 1.15 - V(0, .03, 0), b - d * .09, b]; m.tube(pts, [.37, .37, .385, .39, .425], 16, (False, False), 'burnt', 1.1)
        m.tube(pts[::-1][:4], [.425, .35, .33, .33], 16, (False, True), 'soot', .5, way='in'); c = a + d * ((7.4946 - np.dot(V(0, .31623, .94868), a)) / np.dot(V(0, .31623, .94868), d)); m.tube([c - d * .12, c + d * .03, c + d * .08], [.50, .49, .40], 16, (False, False), 'gun', .8); q = c + d * .42 - V(0, .05, 0); m.tube([q - d * .05, q - d * .04, q + d * .04, q + d * .05], [.37, .42, .42, .37], 16, (False, False), 'gun', .8)
    # the fairing round the mast, mast, fixed swashplate, servos
    m.loft([[V(rx * math.cos(a), y, .4 + rz * math.sin(a)) for a in np.linspace(0, 2 * math.pi, 20, False)][::-1] for y, rx, rz in ((11.66, 1.16, 1.27), (11.80, 1.12, 1.22), (11.95, .98, 1.07), (12.06, .76, .82), (12.12, .5, .52), (12.14, .34, .34))], (False, False), 'cowl', .9)
    m.lathe([(-.6, .27), (.35, .27), (.35, .24), (1.0, .24)], (0, 12.4, .4), (0, 1, 0), 14, (False, False), 'steel'); m.lathe([(0, .40), (.03, .72), (.13, .75), (.16, .70), (.165, .3)], (0, 12.34, .4), (0, 1, 0), 22, mat='gun')
    for k in (30, 150, 270): x, z = .62 * math.cos(math.radians(k)), .4 + .62 * math.sin(math.radians(k)); m.lathe([(-.1, .085), (.16, .085), (.17, .045), (.5, .045)], (x, 11.93, z), (0, 1, 0), 8, mat='steel', dens=.8)
    m.lathe([(0, .30), (.05, .29), (.09, .22)], (0, 11.58, 3.6), (0, 1, 0), 14, mat='rim') if False else m.lathe([(-.1, .27), (.02, .26), (.05, .20)], (0, skin.hit(V(0, 14, 3.6), V(0, -1, 0))[0][1], 3.6), (0, 1, 0), 14, mat='rim', dens=.7)
    m.box((0, 11.74, -3.42), (.30, .08, .42), .02, None, 'rim', .6)             # an outside light's stump: a cover
    return m

# ── boom and tail ──
def fin_y(t): return 9.32 + (13.58 - 9.32) * t
def fin_ring(y):
    t = (y - 9.27) / (13.55 - 9.27); le, te = 21.02 + (23.50 - 21.02) * t, 25.10 + .65 * min(max(t, 0), 1.03); c = te - le; k = 1 - .12 * max(t, 0)
    P = [(0, 0), (.012, .10), (.045, .16), (.11, .197), (.30, .205), (.585, .20), (.60, .135), (.75, .122), (.90, .07), (1.0, .022)]; P = [(a, b * (k if a > .3 else 1)) for a, b in P]
    return [V(b, y, le + a * c) for a, b in P] + [V(-b, y, le + a * c) for a, b in P[:0:-1]]
def boom():
    m = Mesh('boom'); zs = [SEAM, 5.9, 6.6, 7.4, 8.2, 9.0, 9.6, 10.2, 10.8, 11.4, 12.0, 12.9, 14.6, 16.6, 18.6, 20.6, 22.8, 24.8]; m.loft([section(z) for z in zs] + [[p + V(0, 0, 0) for p in section(24.9)], [V(p[0] * .93, boom_y(25) + (p[1] - boom_y(25)) * .93, 25.0) for p in section(24.95)]], (False, True), 'boom', None, True, 'out', [6, 17, 29, 40, 52], [11])
    for z in (9.6, 12.9, 14.6, 16.6, 18.6, 20.6, 22.8):                         # the joints
        m.loft([[p + d for p, d in zip(section(q), out(q, h))] for q, h in ((z - .10, -.008), (z - .08, .014), (z + .08, .014), (z + .10, -.008))], (False, False), 'boom', .9)
    # the shaft's cover, held by straps
    a, b = V(0, 8.254 + 1.4 - .08, 11), V(0, 8.434 + 1.148 - .08, 21); L = lambda z, r, dy=0.: [a + (b - a) * (z - 11) / 10 + V(r * math.cos(t), r * math.sin(t) + dy, 0) for t in np.linspace(-.5, math.pi + .5, 9)]
    m.loft([L(z, r) for z, r in ((10.55, .10), (10.75, .185), (11.0, .22), (16, .22), (20.7, .22))], (False, False), 'boom', 1., False)
    for z in (11.6, 13.3, 15.3, 17.2, 18.8, 20.35): m.loft([L(z + d, r) for d, r in ((-.05, .20), (-.045, .235), (.045, .235), (.05, .20))], (False, False), 'gun', .8, False)
    # gearbox where the shaft turns up the fin
    c = V(0, 9.60, 20.95); R = [[c + rot((1, 0, 0), -12)[:3, :3] @ V(.31 * k * math.cos(t), .34 * k * math.sin(t), .68 * q) for t in np.linspace(0, 2 * math.pi, 14, False)] for q, k in ((-1, .05), (-.88, .47), (-.6, .8), (-.2, .98), (.2, .98), (.6, .8), (.88, .47), (1, .05))]; m.loft(R, (True, True), 'boom', .8)
    # the fin, its cap, the bulge round the gearbox and the drum
    m.loft([fin_ring(y)[::-1] for y in (9.2, 9.9, 10.9, 12.1, 13.1, 13.5)] + [[V(p[0] * k, p[1] + dy, zc + (p[2] - zc) * q) for p in fin_ring(13.5)[::-1]] for dy, k, q, zc in ((.10, .92, .99, 24.6), (.19, .65, .96, 24.6), (.24, .2, .9, 24.6))], (False, True), 'fin', 1.05, True, 'out', [0, 9, 19])
    m.loft([[V(.33 * k * math.cos(t), 12.25 + .53 * k * math.sin(t), 24.15 + 1.05 * q) for t in np.linspace(0, 2 * math.pi, 14, False)] for q, k in ((-1, .04), (-.86, .5), (-.55, .83), (-.1, 1), (.3, .95), (.7, .7), (.93, .36), (1, .04))], (True, True), 'fin', .9)
    m.lathe([(-.05, .46), (.40, .46), (.425, .43), (.43, .2)], (0, 12.2, 24.0), (-1, 0, 0), 18, (False, True), 'gun', .9)
    for k in range(8): t = (k + .5) * math.pi / 4; m.lathe([(0, .042), (.03, .036)], (-.425, 12.2 + .37 * math.sin(t), 24 + .37 * math.cos(t)), (-1, 0, 0), 6, mat='steel', dens=.7)
    for sx in (1, -1):
        for y in (10.0, 11.75, 13.1): r = fin_ring(y); m.tube([V(sx * .175, y - .13, r[5][2] + .03), V(sx * .175, y + .13, r[5][2] + .03 + .07)], .04, 6, mat='fin', dens=.6)
    # the stabilizer: a wing across the boom, plates at its ends
    P = [(-.5, 0), (-.485, .045), (-.42, .09), (-.25, .118), (.0, .115), (.28, .075), (.5, .018)]; P = P + [(a, -b) for a, b in P[-1:0:-1]]
    R = [[V(x, 8.373 + b * k, 17.6 + a * 1.35 * q) for a, b in P] for x, k, q in ((-3.44, .8, .96), (-2.2, .92, 1), (0, 1, 1), (2.2, .92, 1), (3.44, .8, .96))]; m.loft(R, (False, False), 'boom', 1.)
    for sx in (1, -1):
        r = rot((1, 0, 0), -10)[:3, :3]; c = V(sx * 3.45, 8.493, 17.65); L = rounded([(-.72, -.50), (.55, -.62), (.74, .34), (.50, .66), (-.42, .62)], [.22, .2, .2, .2, .3], 4)
        m.loft([[c + V(sx * h, 0, 0) + r @ V(0, b * k, a * k) for a, b in L][::1 if sx < 0 else -1] for h, k in (((-.05), .97), (-.035, 1), (.035, 1), (.05, .97))][::1], (True, True), 'boomdark', 1.)
        m.lathe([(-.02, .17), (.24, .15), (.44, .06)], (sx * 3.50, 8.373, 16.93), (0, 0, 1), 10, (True, True), 'boomdark', .7)
        for z in (17.15, 18.05): m.box((sx * 1.28, 8.373, z), (.16, .30, .20), .03, None, 'gun', .6)
    # under the tail: the lower fin and the skid that keeps it off the ground
    c = V(0, boom_y(24) - boom_r(24) - .45, 24.15); r = rot((1, 0, 0), -30)[:3, :3]
    m.loft([[c + r @ V(x * k, y, z * q + s) for x, z in [(0, -.55), (.06, -.50), (.115, -.35), (.12, .05), (.05, .5), (.012, .55), (-.012, .55), (-.05, .5), (-.12, .05), (-.115, -.35), (-.06, -.50)]] for y, k, q, s in ((-.80, .55, .82, .03), (-.76, .8, .9, .02), (0, 1, 1, 0), (.8, 1, 1.04, 0))], (True, False), 'boomdark', .8)
    m.tube([V(0, 6.80, 24.35), V(0, 6.58, 24.44), V(0, 6.50, 24.62), V(0, 6.42, 25.12), V(0, 6.44, 25.26)], .07, 8, mat='steel', round_=1); m.box((0, 6.40, 24.95), (.17, .05, .42), .015, rot((1, 0, 0), 8), 'steel')
    # the tail light's socket, the antenna
    m.lathe([(-.05, .24), (.03, .235), (.07, .18)], (0, 8.506, 25.0), (0, 0, 1), 14, (False, True), 'gun', .8)
    y = lambda q: a[1] + (b[1] - a[1]) * (q - 11) / 10 + .21; m.loft([[V(x * k, y(15.6) + h, 15.6 + z * k + h * .33) for x, z in ((0, -.27), (.03, -.12), (.028, .1), (0, .27), (-.028, .1), (-.03, -.12))][::-1] for h, k in ((-.05, 1), (.5, .85), (.68, .62), (.72, .4))], (False, True), 'black', .8); m.box((0, y(15.6) + .012, 15.62), (.16, .03, .66), .01, None, 'gun', .6)
    m.lathe([(-.1, .19), (.05, .18), (.10, .12)], (0, 9.62, 9.3), (0, 1, 0), 10, mat='white', dens=.4) if False else None
    return m

# ── skids ──
def curve(P, n=4):
    """Rounder: a line through the points (Catmull-Rom)."""
    P = [np.asarray(p, float) for p in P]; out_ = []
    for i in range(len(P) - 1):
        a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
        for k in range(n): t = k / n; out_.append(.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out_ + [P[-1]]
def skids():
    m = Mesh('skid')
    for sx in (1, -1):
        X = sx * 3.45; m.tube([V(X, .235, 6.2), V(X, .235, 2.6), V(X, .235, -4.4), V(X, .235, -7.45)] + curve([V(X, .24, -7.75), V(X, .29, -8.1), V(X, .42, -8.55), V(X, .655, -9.05), V(X, .95, -9.45)], 2), .21, 12, mat='skid', round_=2, dens=1.1)
        for z0, z1 in ((-7.4, -4.9), (-3.9, -.6), (-.5, 2.1), (3.1, 6.1)):      # shoes, a hand's breadth between them
            L = lambda z, r: [V(X + r * math.sin(t), max(.235 - r * math.cos(t), 0), z) for t in np.linspace(-1.1, 1.1, 7)]; q = [L(z0, .20), L(z0 + .02, .235), L(z1 - .02, .235), L(z1, .20)]; m.loft([r[::1] for r in q], (False, False), 'shoe', .8, False)
        for z in (-4.4, 2.6):                                                   # saddles
            m.tube([V(X, .235, z - .34), V(X, .235, z - .32), V(X, .235, z + .32), V(X, .235, z + .34)], [.215, .234, .234, .215], 12, (False, False), 'gun'); m.tube([V(sx * 3.42, .30, z), V(sx * 3.30, .70, z)], [.23, .205], 10, (False, False), 'gun')
            for q in (-.24, .24): m.tube([V(X - .27, .235, z + q), V(X + .27, .235, z + q)], .045, 6, mat='steel', dens=.5)
        # the step on the front leg, with its bracket
        m.box((sx * 3.17, 1.26, -4.4), (.68, .07, .60), .02, None, 'tread', 1.3); m.box((sx * 2.86, 1.18, -4.4), (.10, .30, .50), .02, None, 'gun', .8); m.tube([V(sx * 3.40, 1.22, -4.4), V(sx * 3.16, .92, -4.4)], .04, 6, mat='gun', dens=.7)
        for z in (.6, 1.3): m.box((X - sx * .02, .48, z), (.05, .14, .16), .015, None, 'gun', .6)      # lugs for the wheels it is pushed on
    for z in (-4.4, 2.6):                                                       # each cross tube is one bow from skid to skid
        h = [V(3.45, .30, z), V(3.18, 1.02, z), V(2.86, 1.62, z), V(2.42, 2.12, z), V(1.85, 2.36, z), V(1.1, 2.40, z)]; P = curve(h, 2); P = P + [V(-p[0], p[1], p[2]) for p in P[::-1]]; m.tube(P, .17, 10, (False, False), 'gun', 1.)
        for sx in (1, -1): m.box((sx * 1.55, 2.40, z), (.34, .30, .52), .04, None, 'gun', .7); m.tube([V(sx * 1.55, 2.2, z - .2), V(sx * 1.55, 2.2, z + .2)], .035, 6, mat='steel', dens=.5) if False else None
    return m

# ── rotors, each in its own frame ──
def blade(tip=19.7):
    """One blade along +x, its front edge toward -z: droops, twists, a cuff at its root."""
    P = [(-.32, 0), (-.312, .30), (-.27, .62), (-.15, .95), (.02, 1.0), (.25, .72), (.50, .32), (.68, .10)]; S = P + [(a, -b * .75) for a, b in P[-1:0:-1]]; R = []
    for x, c, th, tw in ((1.75, .42, .15, 6), (2.0, .50, .16, 6), (2.6, .72, .12, 6), (3.2, 1.0, .085, 6), (5.5, 1.05, .072, 5.4), (8.5, 1.05, .07, 4.6), (11.5, 1.05, .068, 3.8), (14.5, 1.05, .066, 3), (17, 1.05, .064, 2.3), (18.9, 1.05, .062, 1.8), (18.96, 1.05, .064, 1.8), (19.45, 1.02, .060, 1.6), (19.7, .82, .03, 1.5)):
        q = rot((1, 0, 0), tw)[:3, :3]; y = -.62 * max(0, (x - 2) / 17.7) ** 1.9; s = .10 if x > 19.6 else 0; R.append([V(x, y, 0) + q @ V(0, b * th, a * c + s) for a, b in S])
    m = Mesh('blade', 1.); m.loft([r[::-1] for r in R], (True, True)); return m
def main_rotor():
    """[(name, mesh, twin)]"""
    m = Mesh('steel', 1.); m.lathe([(-.30, .42), (-.24, .52), (.20, .52), (.26, .44)], (0, 0, 0), (0, 1, 0), 20); m.lathe([(-1.08, .235), (-.25, .235)], (0, 0, 0), (0, 1, 0), 12, (True, False), 'steel', .6)
    for k in range(2): m.box((0, 0, 0), (2.4, .30, .60), .06, rot((0, 1, 0), 45 + 90 * k), 'gun')
    m.lathe([(.24, .36), (.30, .36), (.42, .33), (.58, .33), (.60, .30)], (0, 0, 0), (0, 1, 0), 6, mat='steel', turn=.5); m.lathe([(.58, .26), (.70, .25), (.80, .17), (.84, .05)], (0, 0, 0), (0, 1, 0), 14, mat='gun')
    m.lathe([(-1.09, .40), (-1.09, .64), (-1.06, .66), (-.97, .66), (-.94, .62), (-.94, .26)], (0, 0, 0), (0, 1, 0), 24, (False, False), 'steel')
    for k in range(4):
        M = rot((0, 1, 0), 45 + 90 * k); q = Mesh('steel')
        q.lathe([(.55, .17), (.60, .23), (1.05, .23), (1.09, .20), (1.16, .20), (1.20, .235), (1.70, .235), (1.78, .21), (1.86, .16)], (0, 0, 0), (1, 0, 0), 12, mat='steel'); q.box((1.45, 0, 0), (.30, .20, .56), .04, None, 'gun'); 
        for z in (-.17, .17): q.lathe([(-.26, .055), (.26, .055)], (1.45, 0, z), (0, 1, 0), 6, mat='steel', dens=.6)
        q.box((.90, -.07, -.34), (.17, .13, .52), .03, None, 'gun'); q.tube([V(.58, -.96, -.56), V(.66, -.75, -.56), V(.82, -.32, -.56), V(.90, -.12, -.56)], [.055, .045, .045, .055], 7, mat='steel'); q.box((.57, -.98, -.52), (.14, .12, .20), .02, None, 'gun', .7)
        m.join(q.moved(M))
    m.tube([V(.30, -.98, .50), V(.42, -.66, .50), V(.24, -.28, .36)], .05, 6, mat='steel')
    return [('hub', m, None)] + [('blade%d' % k, blade().moved(rot((0, 1, 0), 45 + 90 * k)), 'blade0' if k else None) for k in range(4)]
def tail_rotor():
    m = Mesh('steel'); m.lathe([(-.25, .29), (-.22, .31), (.10, .31), (.22, .27), (.25, .22)], (0, 0, 0), (0, 1, 0), 16); m.lathe([(.33, .30), (.33, .46), (.345, .475), (.375, .475), (.39, .46), (.39, .15)], (0, 0, 0), (0, 1, 0), 18, (False, False), 'gun'); m.lathe([(.2, .13), (.45, .13), (.46, .20), (.62, .20), (.67, .14)], (0, 0, 0), (0, 1, 0), 12, (False, True), 'steel'); P = []
    for k in range(4):
        M = rot((0, 1, 0), 90 * k); q = Mesh('steel'); q.lathe([(.18, .11), (.52, .11), (.56, .08)], (0, .18, 0), (0, 0, 1), 8, mat='steel', dens=.8); q.tube([V(.17, .36, .40), V(.17, .22, .46)], .032, 5, mat='steel', dens=.6); q.box((.10, .19, .46), (.20, .05, .10), .012, None, 'gun', .6); m.join(q.moved(M))
        b = Mesh('tailblade', 1.); S = [(-.5, 0), (-.46, .5), (-.3, .95), (-.05, 1), (.25, .6), (.5, .1), (.25, -.45), (-.05, -.75), (-.3, -.7), (-.46, -.4)]; r = rot((0, 0, 1), 14)[:3, :3]
        b.loft([[V(0, .18, z) + r @ V(a * c, d * t, 0) for a, d in S] for z, c, t in ((.46, .16, .05), (.62, .26, .05), (.80, .40, .042), (1.35, .42, .038), (1.72, .42, .036), (1.98, .42, .035), (2.30, .42, .034), (2.40, .36, .015))], (True, True)); P.append(('tblade%d' % k, b.moved(M), 'tblade0' if k else None))
    return [('thub', m, None)] + P
def searchlight():
    """The beam goes down -z, up is +y."""
    m = Mesh('gun', 1.); f = V(0, 0, -1)
    m.lathe([(-.60, .10), (-.585, .22), (-.53, .36), (-.44, .45), (-.36, .475), (.30, .475), (.33, .50), (.50, .50), (.53, .535), (.63, .535), (.645, .515), (.645, .455)], (0, 0, 0), f, 24, (True, False), 'lamp'); m.lathe([(.645, .455), (.50, .45), (.46, .30), (.44, .05)], (0, 0, 0), f, 24, (False, True), 'mirror', .5, way='in')
    for z in (-.30, -.18, -.06, .06): m.lathe([(z, .47), (z + .005, .515), (z + .035, .515), (z + .04, .47)], (0, 0, 0), f, 24, (False, False), 'lamp', .7)
    for sx in (1, -1): m.lathe([(0, .15), (.05, .15), (.07, .11), (.12, .10), (.13, .07)], (sx * .465, 0, 0), (sx, 0, 0), 10, mat='steel', dens=.8)
    for k in range(4): t = math.pi / 4 + k * math.pi / 2; m.box((.535 * math.cos(t), .535 * math.sin(t), -.57), (.09, .09, .10), .02, rot((0, 0, 1), math.degrees(t)), 'steel', .7)
    m.tube(curve([V(0, .30, .50), V(0, .42, .62), V(0, .50, .56), V(0, .52, .40), V(0, .46, .30)], 2), .035, 6, mat='rubber', dens=.6)
    m.loft([[V(.26 * math.cos(t) , .42 + .11 * math.sin(t) * 0 + h, .26 * math.sin(t)) for t in np.linspace(0, 2 * math.pi, 12, False)][::-1] for h in (0, .10)], (False, True), 'lamp', .6)
    return m
