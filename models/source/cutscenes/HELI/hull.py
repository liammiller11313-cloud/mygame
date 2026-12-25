"""HC_Hull, HC_Glass and HC_DoorSlid."""
import bpy, bmesh
from body import *
DZ0, DZ1, DY0, DY1 = -3.5, 1.8, 3.5, 8.4
RAY = {'L': (V(-9, 0, 0), V(1, 0, 0)), 'R': (V(9, 0, 0), V(-1, 0, 0)), 'W': (WIND_N * 4, -WIND_N), 'F': (V(0, 1.2, -3), unit(V(0, -.3846, .923)))}
WIND0 = V(0, 9.6, -7.6)                                                         # the windscreen's own plane: x across, s down it
WD = V(0, -.5127411, -.8585433)
def at_wind(x, s): return WIND0 + V(x, 0, 0) + WD * s
LOW0, LOWD = V(0, 6.6, -12.3), unit(V(0, -3, 1.25))
def at_low(x, s): return LOW0 + V(x, 0, 0) + LOWD * s
side = lambda sx: (lambda a, b, h: V(sx * h, b, a))                             # a = z, b = y

def tidy(L, sx=1): return L if sx > 0 else L[::-1]
WINDOWS = {}                                                                    # name: (outline in its own flat, place, look direction)
for sx in (1, -1):
    s0, s1 = .72, 5.02; w0, w1 = 2.93, 1.92
    pane = rounded([(.13, s0), (w0, s0), (w1, s1), (.13, s1)], [.16, .42, .50, .16], 5); WINDOWS['wind%+d' % sx] = ([(sx * a, b) for a, b in pane], at_wind, 'W')
    WINDOWS['quarter%+d' % sx] = (rounded([(-7.86, 6.3), (-7.86, 8.80), (-8.35, 8.52), (-10.95, 6.95), (-10.95, 6.3)], [.16, .16, .8, .22, .22], 4), lambda a, b, sx=sx: V(sx * 3, b, a), 'R' if sx > 0 else 'L')
    WINDOWS['door%+d' % sx] = (rounded([(-6.66, 6.22), (-4.28, 6.22), (-4.28, 8.86), (-6.66, 8.86)], .30, 5), lambda a, b, sx=sx: V(sx * 3, b, a), 'R' if sx > 0 else 'L')
    WINDOWS['chin%+d' % sx] = ([(sx * a, b) for a, b in rounded([(.42, .98), (1.85, .98), (1.66, 2.36), (.42, 2.36)], [.22, .3, .4, .22], 5)], at_low, 'F')
WINDOWS['cabin'] = (rounded([(-2.05, 6.9), (.35, 6.9), (.35, 8.15), (-2.05, 8.15)], .22, 5), lambda a, b: V(3, b, a), 'R')
DOOR = rounded([(DZ0, DY0), (DZ1, DY0), (DZ1, DY1), (DZ0, DY1)], [0, 0, .25, .25], 5)

def solid(name, mats): 
    def f(m, slot):
        me = m.mesh(name, mats); o = bpy.data.objects.new(name, me); bpy.context.scene.collection.objects.link(o); return o
    return f
def prism(outline, place, lo, hi, dirn, slot):
    """A cutter: the outline from `lo` to `hi` along dirn."""
    d = unit(dirn); P0 = [place(a, b) for a, b in outline]; c = np.mean(P0, 0); nn = sum(np.cross(P0[i] - c, P0[(i + 1) % len(P0)] - c) for i in range(len(P0)))
    if np.dot(nn, d) < 0: P0 = P0[::-1]
    return Mesh(slot).loft([[p + d * lo for p in P0], [p + d * hi for p in P0]], (True, True))

def weld(me): bm = bmesh.new(); bm.from_mesh(me); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-5); bm.to_mesh(me); bm.free(); me.update()
def cut(o, cutters, names):
    """Takes the cutters out of o. Every mesh has the same list of materials, so a cut face knows what cut it."""
    c = Mesh(names[0])
    for k in cutters: c.join(k)
    me = c.mesh('cut', lambda n: bpy.data.materials[n]); me.materials.clear(); [me.materials.append(bpy.data.materials[n]) for n in names]; me.polygons.foreach_set('material_index', [names.index(m) for m in c.m]); weld(me)
    t = bpy.data.objects.new('cut', me); bpy.context.scene.collection.objects.link(t); m = o.modifiers.new('b', 'BOOLEAN'); m.operation = 'DIFFERENCE'; m.object = t; m.solver = 'EXACT'; m.use_self = False; m.material_mode = 'INDEX'
    dg = bpy.context.evaluated_depsgraph_get(); n = bpy.data.meshes.new_from_object(o.evaluated_get(dg), depsgraph=dg); o.modifiers.clear(); o.data = n; bpy.data.objects.remove(t)

_in = LINE + .23 * np.array([(lambda t: V(-t[1], t[0]))(unit(LINE[min(i + 1, len(LINE) - 1)] - LINE[max(i - 1, 0)])) for i in range(len(LINE))])
_k = int(_in[:, 0].argmin()); _it, _ib = _in[:_k + 1][::-1], _in[_k:]
inner_top = lambda z: float(np.interp(z, _it[:, 0], _it[:, 1], left=0)); inner_bot = lambda z: float(np.interp(z, _ib[:, 0], _ib[:, 1], left=9))
SLOTS = ['skin', 'reveal', 'inside', 'pocket']
def pocket(skin, L, place, d, deep):
    P, N = ccw(*on_skin(skin, L, place, d, .35)); return Mesh('pocket').loft([[p - n * deep for p, n in zip(P, N)], [p + n * .3 for p, n in zip(P, N)]], (True, True))
def shell():
    for n in SLOTS:
        if n not in bpy.data.materials: bpy.data.materials.new(n)
    zs = ZS_NOSE[:-1] + [-3.62, 0., 4.72, 4.86, 5.0, 5.14, SEAM]; me = Mesh('skin').loft([section(z) for z in zs], (True, True)).mesh('hull', lambda n: bpy.data.materials[n]); weld(me); skin = Skin(me)
    me.materials.clear(); [me.materials.append(bpy.data.materials[n]) for n in SLOTS]; o = bpy.data.objects.new('hull', me); bpy.context.scene.collection.objects.link(o)
    # the cockpit's hollow
    zc = [z for z in ZS_NOSE if inner_top(z) - max(inner_bot(z), 3.42) > .12]; rings = [section(z, .2, 3.42, inner_bot(z), min(inner_top(z), 9.35)) for z in zc]; cut(o, [Mesh('inside').loft(rings, (True, True))], SLOTS)
    K = []
    for n, (L, place, d) in WINDOWS.items():
        look = RAY[d][1]
        if n.startswith('chin'): K.append(pocket(skin, L, place, d, .075))
        elif n == 'cabin': K.append(prism(L, lambda a, b: V(3.4, b, a), -2, 0, V(-1, 0, 0), 'reveal'))
        elif d == 'W': K.append(prism(L, place, -1, .75, look, 'reveal'))
        else: K.append(prism(L, lambda a, b, s=(1 if d == 'R' else -1): V(s * 2.2, b, a), -2.5, .2, look, 'reveal'))
    K.append(prism(DOOR, lambda a, b: V(-3.4, b, a), -2, 0, V(1, 0, 0), 'reveal')); cut(o, K, SLOTS)
    bm = bmesh.new(); bm.from_mesh(o.data); bm.normal_update(); gone = []
    for f in bm.faces:
        c, n, s = f.calc_center_median(), f.normal, SLOTS[f.material_index]; x, y, z = c.x, c.z, -c.y
        if abs(abs(x) - 3.4) < 2e-3 and abs(n.x) > .99 and s == 'reveal' and (x < 0 or -2.1 < z < .4): gone.append(f)       # behind the openings the cabin begins
        elif abs(z + 3.62) < 2e-3 and abs(n.y) > .99 and s == 'inside': gone.append(f)                                    # the cabin's bulkhead
        elif abs(z - SEAM) < 2e-3 and abs(n.y) > .99: gone.append(f)                                                      # the boom goes on here
        elif s == 'inside' and abs(y - 3.42) < 2e-3: gone.append(f)                                                       # under the cockpit's floor
    bmesh.ops.delete(bm, geom=gone, context='FACES'); bmesh.ops.remove_doubles(bm, verts=bm.verts[:], dist=1e-4)
    bmesh.ops.dissolve_limit(bm, angle_limit=math.radians(.4), verts=bm.verts[:], edges=bm.edges[:], delimit={'MATERIAL', 'SHARP'}); bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4], ngon_method='BEAUTY'); bm.to_mesh(o.data); bm.free()
    return o, skin

def on_skin(skin, L, place, d, step=.45):
    P, N = [], []
    for a, b in (dense(L, step) if step else L):
        p = place(a, b); o, r = RAY[d]; o = V(*o); q = p.copy()
        if d in 'LR': q[0] = o[0]
        else: q = p - r * 1.2
        h, n = skin.hit(q, r); P.append(h); N.append(n)
    return P, N
def ccw(P, N):
    """The line so that it runs counter-clockwise seen from outside."""
    c = np.mean(P, 0); a = sum(np.cross(P[i] - c, P[(i + 1) % len(P)] - c) for i in range(len(P))); return (P, N) if np.dot(a, np.mean(N, 0)) > 0 else (P[::-1], N[::-1])

RIM = [(-.012, -.05), (-.004, .026), (.085, .030), (.105, -.012)]
def hull_things(skin):
    """All that is screwed on the hull."""
    m = Mesh('paint')
    for n, (L, place, d) in WINDOWS.items():                                    # a rubber and a metal rim round every pane
        P, N = ccw(*on_skin(skin, L, place, d, .8)); m.frame(P, N, RIM, 'rim', 1.2)
    for back, y0, y1, z0, z1, x in ((1, DY0, DY1, DZ0, DZ1, -3.4), (0, 6.9, 8.15, -2.05, .35, 3.4)):                      # the round corners seen from inside
        r = .25 if back else .22
        for cy, cz, qs in ([(y1, z0, 1), (y1, z1, 1)] if back else [(y0, z0, 1), (y0, z1, 1), (y1, z0, 1), (y1, z1, 1)]):
            sy, sz = (1 if cy == y1 else -1), (1 if cz == z1 else -1); a = [V(x, cy, cz)] + [V(x, cy - sy * r * (1 - math.sin(t)), cz - sz * r * (1 - math.cos(t))) for t in np.linspace(0, math.pi / 2, 6)]
            nn = np.cross(a[1] - a[0], a[-1] - a[0])[0] * (1 if x < 0 else -1); m.add(a, [tuple(range(7)) if nn > 0 else tuple(range(7))[::-1]], 'inside', .5, 'keep')
    for y0, y1, z0, z1, x, s in ((DY0, DY1, DZ0, DZ1, -3.42, 1), (6.9, 8.15, -2.05, .35, 3.42, -1)):                      # a lip behind the lining
        a = [V(x, y, z) for y, z in ((y0, z0), (y0, z1), (y1, z1), (y1, z0))]; b = [V(x, y, z) for y, z in ((y0 - .1, z0 - .1), (y0 - .1, z1 + .1), (y1 + .1, z1 + .1), (y1 + .1, z0 - .1))]
        F = [(i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i) for i in range(4)]; q = np.cross(np.array(a[1]) - a[0], np.array(b[1]) - a[0])[0]; m.add(a + b, F if q * s > 0 else [f[::-1] for f in F], 'dark', .15, 'keep')
    m.add([V(-3.38, 9.18, -3.625), V(3.38, 9.18, -3.625), V(3.38, 9.37, -3.625), V(-3.38, 9.37, -3.625)], [(3, 2, 1, 0)], 'inside', .3, 'keep')    # over the bulkhead, where the two roofs' undersides meet
    # the sliding doors' rails: a channel open downward (above) and a ledge (below), with end stops
    for sx, ya, yb, zz in ((-1, 8.52, 8.66, 4.98), (1, 8.53, 8.65, 4.86)):
        L = [(3.585, ya + .02), (3.70, ya + .02), (3.70, ya - .015), (3.735, ya - .015), (3.735, yb - .02), (3.71, yb), (3.585, yb + .02)]
        if sx > 0: L = [(3.585, ya), (3.69, ya), (3.71, ya + .02), (3.71, yb - .02), (3.69, yb), (3.585, yb)]
        A = [V(sx * x, y, -3.6) for x, y in L]; Bz = [V(sx * x, y, zz) for x, y in L]; m.loft([A, Bz] if sx > 0 else [A[::-1], Bz[::-1]], (True, True), 'rail', 1.5)
        for z in (-3.6, zz - .04): m.box((sx * 3.665, (ya + yb) / 2, z), (.17, .19, .09), .02, None, 'steel', 1.2)
    L = [(3.585, 3.29), (3.70, 3.29), (3.73, 3.31), (3.73, 3.44), (3.70, 3.44), (3.70, 3.40), (3.585, 3.40)]; A = [V(-x, y, -3.6) for x, y in L][::-1]; Bz = [V(-x, y, 4.98) for x, y in L][::-1]; m.loft([A, Bz], (True, True), 'rail', 1.7)
    # a gutter over the doors, bent down at its ends
    for sx in (1, -1): m.tube([V(sx * 3.585, 8.86, -4.05), V(sx * 3.63, 8.93, -3.9), V(sx * 3.62, 8.94, -1), V(sx * 3.62, 8.94, 2), V(sx * 3.63, 8.93, 4.4), V(sx * 3.585, 8.86, 4.55)], .035, 5, mat='paint', dens=.8)
    # handles: a pull in a shallow dish
    def handle(sx, y, z, l, x=W):
        m.box((sx * (x + .012), y, z), (.03, .24, l + .16), .012, None, 'rim', 1.2); m.tube([V(sx * (x + .02), y, z - l / 2), V(sx * (x + .075), y, z - l / 2 + .07), V(sx * (x + .075), y, z + l / 2 - .05), V(sx * (x + .03), y, z + l / 2)], .035, 6, mat='chrome', dens=1.2)
    for sx in (1, -1):
        handle(sx, 5.61, -4.6, .5)
        for y in (4.05, 5.75, 8.7 if False else 6.0):                           # hinges at the front of the cockpit door
            if y < 6: m.tube([V(sx * 3.615, y - .16, -6.98), V(sx * 3.615, y + .16, -6.98)], .045, 8, mat='paint', dens=1.); m.box((sx * 3.605, y, -6.86), (.03, .26, .2), .01, None, 'paint'); m.box((sx * 3.605, y, -7.10), (.03, .26, .2), .01, None, 'paint')
    handle(1, 5.87, 1.25, .6)
    # the wire cutters, over the windscreen and under the nose
    m.box((0, 9.63, -6.72), (.34, .06, 1.1), .015, None, 'paint'); m.plate([(-7.55, 9.60), (-6.35, 9.60), (-6.55, 9.95), (-7.28, 10.42), (-7.42, 10.38), (-7.22, 9.95)], lambda a, b, h: V(h, b, a), -.035, .035, .015, 'black', .8)
    m.tube([V(0, 9.98, -6.62), V(0, 9.62, -5.75)], .04, 6, mat='black'); m.box((0, 9.62, -5.72), (.2, .04, .24), .012, None, 'paint')
    m.plate([(-7.5, 2.56), (-6.72, 2.53), (-6.9, 2.2), (-7.62, 1.70), (-7.74, 1.76), (-7.42, 2.2)][::-1], lambda a, b, h: V(h, b, a), -.035, .035, .015, 'black', .7)
    # blade antennas under the belly, the lower beacon's foot, the hook in its frame
    for x, z, h in ((-1.2, -2.2, .62), (1.2, 1.9, .5)):
        L = lambda k, y: [V(x + a * k, y, z + c + (2.5 - y) * .28) for a, c in ((0, -.24 * k), (.035, -.08 * k), (.03, .12 * k), (0, .24 * k), (-.03, .12 * k), (-.035, -.08 * k))]
        m.loft([L(1, 2.52), L(.85, 2.5 - h * .7), L(.6, 2.5 - h)][::-1], (True, True), 'black', .7); m.box((x, 2.49, z + .02), (.2, .04, .66), .015, None, 'paint', .6)
    m.lathe([(0, .26), (.05, .25), (.07, .2)], (0, 2.51, 3.9), (0, -1, 0), 14, mat='rim', dens=.7)
    for sx in (1, -1): m.box((sx * .5, 2.42, .4), (.1, .22, 1.1), .02, None, 'steel', .7)
    for z in (-.1, .9): m.box((0, 2.42, z), (1.1, .16, .1), .02, None, 'steel', .7)
    m.box((0, 2.33, .4), (.9, .10, .2), .02, None, 'steel', .7); m.tube([V(0, 2.32, .4), V(0, 2.12, .4)], .1, 8, mat='steel')
    m.tube([V(0, 2.16, .30), V(0, 2.02, .24), V(0, 1.86, .28), V(0, 1.78, .42), V(0, 1.84, .56), V(0, 1.96, .58)], [.08, .08, .085, .085, .07, .045], 7, mat='steel', dens=.8); m.tube([V(0, 2.12, .5), V(0, 1.95, .575)], .035, 5, mat='steel')
    # pitots on the lip
    for sx in (1, -1):
        h, n = skin.hit(V(sx * 1.27, 6.62, -14), V(0, 0, 1)); m.lathe([(0, .10), (.04, .10), (.06, .05)], h - n * .015, n, 10, mat='rim'); m.tube([h + n * .02, h + V(0, .02, -.18), h + V(0, .06, -.32), V(sx * 1.27, 6.70, -13.11)], [.05, .042, .036, .028], 7, mat='chrome', dens=.9)
    # wipers, resting on the glass: arm and blade
    for sx in (1, -1):
        def g(x, s, up): q, n = skin.hit(at_wind(x, s) + WIND_N * 2, -WIND_N); return q + n * up
        piv = g(sx * 1.45, 5.18, .03); m.lathe([(-.03, .09), (.05, .08), (.07, .05)], piv, WIND_N, 10, mat='rim'); a, b = g(sx * 1.45, 5.15, .07), g(sx * .86, 3.55, .045); m.tube([a, (a + b) / 2 + WIND_N * .035, b], [.032, .026, .02], 5, mat='black')
        c0, c1 = g(sx * 1.10, 4.50, -.03), g(sx * .60, 2.62, -.03); m.tube([c0, (c0 + c1) / 2, c1], .028, 5, mat='black', flat=1.6, up=WIND_N)
    # the searchlight's post, its lower end inside the housing whichever way that looks
    c = section(-9.95)[0]; m.lathe([(-.03, .34), (.05, .34), (.09, .27), (.13, .21), (.36, .19)], (0, c[1], -9.95), (0, -1, 0), 14, mat='gun', dens=.8)
    for k in range(6): a = k * math.pi / 3; m.lathe([(0, .035), (.03, .03)], (.29 * math.cos(a), c[1] - .045, -9.95 + .29 * math.sin(a)), (0, -1, 0), 6, mat='steel', dens=.6)
    # the riveted band over the joint with the boom
    a, b = SEAM - .13, SEAM + .0; m.loft([[p * V(1, 1, 1) + d for p, d in zip(section(z), out(z, h))] for z, h in ((a - .02, -.01), (a, .022), (b + .06, .022), (b + .08, -.01))], (False, False), 'paint', .9, True)
    return m
def out(z, h):
    """How far to go for h over the skin at every corner of a section."""
    P = np.array(section(z)); t = np.roll(P, -1, 0) - np.roll(P, 1, 0); n = np.c_[t[:, 1], -t[:, 0], 0 * t[:, 0]]; return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9) * h

def pane(skin, L, place, d, deep, step=.42):
    """Glass: the outline and a net of points inside it, laid on the skin and set `deep` behind it; two-sided."""
    from mathutils.geometry import delaunay_2d_cdt
    L = dense(np.array(L), step); n = len(L); lo, hi = L.min(0), L.max(0); inside = lambda q: sum(((L[i][1] > q[1]) != (L[i - 1][1] > q[1])) and q[0] < (L[i - 1][0] - L[i][0]) * (q[1] - L[i][1]) / (L[i - 1][1] - L[i][1]) + L[i][0] for i in range(n)) % 2
    net = [V(a, b) for a in np.arange(lo[0] + step / 2, hi[0], step) for b in np.arange(lo[1] + step / 2, hi[1], step) if inside((a, b)) and min(np.linalg.norm(L - (a, b), axis=1)) > step * .45] if d in 'WF' else []
    q = [Vector(p) for p in list(L) + net]; vs, _, fs, orig, _, _ = delaunay_2d_cdt(q, [], [list(range(n))], 1, 1e-6)
    P, N = on_skin(skin, [(v.x, v.y) for v in vs], place, d, None); P = [p - n_ * deep for p, n_ in zip(P, N)]; F = [tuple(f) for f in fs]
    nn = sum(np.cross(P[f[1]] - P[f[0]], P[f[2]] - P[f[0]]) for f in F); F = F if np.dot(nn, np.mean(N, 0)) > 0 else [f[::-1] for f in F]; return P, F
def glass(skin):
    m = Mesh('glass')
    for n, (L, place, d) in WINDOWS.items():
        P, F = pane(skin, L, place, d, .03 if n.startswith('chin') else .07); m.add(P, F, way='keep')
        if not n.startswith('chin'): m.add([p for p in P], [f[::-1] for f in F], way='keep')
    P = [V(-SX - .055, y, z) for z, y in DW]; m.add(P, [tuple(range(len(P)))], way='keep')
    return m

# ── the left cabin door, slid back ──
SX, Z0, Z1, Y0, Y1 = 3.60, 1.82, 5.0, 3.45, 8.5; SXS = True
DW = rounded([(2.385, 6.95), (4.435, 6.95), (4.435, 8.2), (2.385, 8.2)], .26, 5)
def door():
    m = Mesh('doorpaint', 1.7); pl = lambda a, b, h: V(-SX - h, b, a); out_ = rounded([(Z0, Y0), (Z1, Y0), (Z1, Y1), (Z0, Y1)], [.12, .2, .28, .22], 5)
    # the leaf: its skin with the window's hole, a dish round it, its rim turned in
    O = np.array(out_); H = np.array(DW); from mathutils.geometry import delaunay_2d_cdt
    def ring(L, hs): return [[pl(a, b, h) for a, b in np.array(L) + inward(L) * d] for d, h in hs]
    m.loft([r[::-1] for r in ring(O, [(0, .005), (0, .085), (.03, .115)])], (False, False), 'doorpaint', 1.0)
    In = O + inward(O) * .03; q = [Vector(p) for p in In] + [Vector(p) for p in H - inward(H) * .02]; n = len(In); k = len(H); vs, _, fs, _, _, _ = delaunay_2d_cdt(q, [], [list(range(n)), list(range(n, n + k))[::-1]], 0, 1e-6)
    hx, hy = H.mean(0); ins = lambda c: Hins(H, c); F = []
    for f in fs:
        c = np.mean([(vs[i].x, vs[i].y) for i in f], 0)
        if not ins(c): F.append(tuple(f))
    P = [pl(v.x, v.y, .115) for v in vs]; nn = np.cross(P[F[0][1]] - P[F[0][0]], P[F[0][2]] - P[F[0][0]])[0]; F = F if nn < 0 else [f[::-1] for f in F]; m.add(P, F, 'doorpaint', None, 'keep')
    m.loft(ring(H, [(-.02, .115), (0, .10), (0, .012)]), (False, False), 'rim', .8) if False else None
    L = np.array(H); rr = ring(L, [(-.115, .108), (-.10, .142), (-.015, .142), (0, .125), (0, .02)]); m.loft(rr, (False, False), 'rim', 1.5, True, 'keep'); m.add([pl(a, b, .02) for a, b in L], [tuple(range(len(L)))], 'pocket', .7, 'keep')
    # the handle in its dish, the lock, two rollers in each rail, a pull strap's eye
    m.box((-SX - .118, 5.87, 2.19), (.03, .30, .70), .012, None, 'rim', 1.6); m.tube([V(-SX - .125, 5.87, 1.94), V(-SX - .20, 5.87, 2.00), V(-SX - .20, 5.87, 2.37), V(-SX - .14, 5.87, 2.44)], .042, 7, mat='chrome', dens=1.6)
    m.lathe([(0, .06), (.03, .055)], (-SX - .11, 5.52, 2.05), (-1, 0, 0), 10, mat='chrome', dens=1.4)
    for z in (2.2, 4.5):
        m.box((-SX - .10, 8.50, z), (.05, .22, .30), .015, None, 'rim', 1.2); m.lathe([(-.035, .07), (.035, .07)], (-SX - .10, 8.565, z), (0, 0, 1), 8, mat='steel') if False else None
        m.box((-SX - .115, 3.47, z), (.05, .20, .26), .015, None, 'rim', 1.2)
    # two ribs pressed into the lower half, and the hinge side's bumper
    m.box((-SX - .06, 5.9, Z0 + .0), (.10, 4.2, .04), .015, None, 'rubber', .8)
    return m
def Hins(L, q):
    n = len(L); return sum(((L[i][1] > q[1]) != (L[i - 1][1] > q[1])) and q[0] < (L[i - 1][0] - L[i][0]) * (q[1] - L[i][1]) / (L[i - 1][1] - L[i][1]) + L[i][0] for i in range(n)) % 2
