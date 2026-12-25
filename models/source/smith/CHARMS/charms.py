"""charms.py: the shapes of the 8 charms. Kit axes: right +X, up +Z, the face toward -Y (the game's +Z). Origin = top of the cord's loop; they hang down from it. One unit = one stud."""
import math, os, sys
import numpy as np, bpy, shape as sh
from shape import Hole, rect, rounded, circle, stadium, soft_edge, through, prism, turned, grid, cap, box, plate, look_frame, Twins, tube
U, D, B, F, R, L = (0, 0, 1), (0, 0, -1), (0, -1, 0), (0, 1, 0), (1, 0, 0), (-1, 0, 0)       # B is where the face looks
A = lambda *q: np.asarray(q, float); S = sh.smooth
STRETCH = {}; DENS = {}; ALL = {}; PRE = 'GC_'; LESS = {'': ((1, 1, .72), (2, -1, .75))}
MORE = {n: dict(front=[0, 0, 1]) for n in ('GC_Wally', 'GC_DogTags', 'GC_LuckyRound', 'GC_Dice', 'GC_Duck', 'GC_Bulb', 'GC_RocketWally', 'GC_GoldWally')}
MORE['GC_Bulb']['glow'] = [0, -.330, 0]
ANGLE = 78                                                      # edges sharper than this stay edges
def HANDS(): return ()
SMOOTH = ('hide', 'flip', 'flip2', 'muzzle', 'chin', 'nose', 'eye', 'tusk', 'whisker', 'duck', 'beak', 'glass', 'helmet', 'cord', 'string', 'rim', 'ring', 'eyelet', 'chain', 'copper')      # round things in few faces: their shading comes from the shape, no rubbed edges
def piece(dens=1.0):
    def d(f): ALL['GC_' + f.__name__] = f; DENS['GC_' + f.__name__] = dens; return f
    return d

# ── things that melt together ────────────────────────────────────────────────
def melt(a, b, k): h = np.clip(.5 + .5 * (b - a) / k, 0, 1); return b * (1 - h) + a * h - k * h * (1 - h)
def turnm(x=0, y=0, z=0):
    from mathutils import Euler
    return np.array(Euler((x, y, z)).to_matrix())
def egg(P, c, half, m=None):
    q = P - np.asarray(c, float); q = q @ m if m is not None else q; h = np.asarray(half, float); k0 = np.linalg.norm(q / h, axis=-1); k1 = np.linalg.norm(q / (h * h), axis=-1); return np.where(k1 > 1e-9, k0 * (k0 - 1) / np.maximum(k1, 1e-9), -h.min())
def rod(P, a, b, ra, rb):
    a, b = np.asarray(a, float), np.asarray(b, float); t = np.clip(((P - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1); return np.linalg.norm(P - (a + t[..., None] * (b - a)), axis=-1) - (ra + (rb - ra) * t)
def both(P): return np.concatenate([np.abs(P[..., :1]), P[..., 1:]], -1)
SKINS = []; PLACE = {'Wally': np.linalg.inv(np.diag([.2075, .2075, .2075, 1]) + np.array([[0, 0, 0, 0]] * 2 + [[0, 0, 0, -.408], [0, 0, 0, 0]])), 'GoldWally': None}; PLACE['GoldWally'] = PLACE['Wally']; DIE = {}; TAGS = {}; ROCKET = None      # from a piece's own frame into the walrus's (and each die's) units
def skin(o, f, lo, hi, step, pid, M=None, keep=None, dens=1.0, angle=70):
    """The surface f = 0 as an even net, its corners on it; its normals come from f later (after()). M: 4 x 4, from the shape's own space to the piece's."""
    lo, hi = np.asarray(lo, float), np.asarray(hi, float); st = np.broadcast_to(step, 3).astype(float); n = np.ceil((hi - lo) / st).astype(int) + 1; lo = np.array([-st[0] * (n[0] - 1) / 2 if abs(lo[0] + hi[0]) < 1e-6 else lo[0], lo[1], lo[2]]); ax = [lo[i] + st[i] * np.arange(n[i]) for i in range(3)]; s = f(np.stack(np.meshgrid(*ax, indexing='ij'), -1)); DD = s; s = s < 0
    c = [s[(slice(i, n[0] - 1 + i), slice(j, n[1] - 1 + j), slice(k, n[2] - 1 + k))] for i in (0, 1) for j in (0, 1) for k in (0, 1)]; cnt = sum(q.astype(int) for q in c); act = (cnt > 0) & (cnt < 8); idx = -np.ones(act.shape, int); idx[act] = np.arange(act.sum()); I = np.argwhere(act); acc = np.zeros((len(I), 3)); num = np.zeros(len(I))
    for a in range(3):
        for d1 in (0, 1):
            for d2 in (0, 1):
                o0 = np.zeros(3, int); b, e = [q for q in range(3) if q != a]; o0[b], o0[e] = d1, d2; o1 = o0.copy(); o1[a] = 1; P0, P1 = I + o0, I + o1; da, db = DD[tuple(P0.T)], DD[tuple(P1.T)]; x = (da < 0) != (db < 0); t = da / np.where(da == db, 1, da - db); acc += np.where(x[:, None], lo + st * (P0 + (P1 - P0) * t[:, None]), 0); num += x
    V = acc / num[:, None]; e = float(st.min()) * .02
    grad = lambda P: np.stack([(f(P + np.eye(3)[i] * e) - f(P - np.eye(3)[i] * e)) / (2 * e) for i in range(3)], -1)
    for _ in range(4): g = grad(V); V = V - np.clip(f(V)[:, None] / np.maximum((g * g).sum(1, keepdims=True), .05), -st.max() * .5, st.max() * .5) * g
    fs = []
    for a in range(3):
        b, c_ = (a + 1) % 3, (a + 2) % 3; s0 = [slice(1, n[q] - 1) for q in range(3)]; s0[a] = slice(0, n[a] - 1); s1 = list(s0); s1[a] = slice(1, n[a]); E = np.argwhere(s[tuple(s0)] != s[tuple(s1)]) + np.array([q.start for q in s0])
        for d in E:
            q = []
            for u, v in ((-1, -1), (0, -1), (0, 0), (-1, 0)): k = d.copy(); k[b] += u; k[c_] += v; q.append(int(idx[tuple(k)]))
            fs.append(q if s[tuple(d)] else q[::-1])
    if keep is not None: ok = keep(np.array([V[q].mean(0) for q in fs])); fs = [q for q, k in zip(fs, ok) if k]
    used = np.unique(np.array(fs)); re = -np.ones(len(V), int); re[used] = np.arange(len(used)); V = V[used]; fs = [[int(re[i]) for i in q] for q in fs]; M = np.eye(4) if M is None else M; W = V @ M[:3, :3].T + M[:3, 3]
    # its unwrap by Blender, each island as large as it is
    me = bpy.data.meshes.new('skin'); me.from_pydata(W.tolist(), [], fs); me.uv_layers.new(name='UV'); ob = bpy.data.objects.new('skin', me); bpy.context.scene.collection.objects.link(ob); [q.select_set(False) for q in bpy.context.scene.objects]; ob.select_set(True); bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(angle), island_margin=.01, area_weight=.3, correct_aspect=False, scale_to_bounds=False); bpy.ops.object.mode_set(mode='OBJECT')
    uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UV'].data.foreach_get('uv', uv); uv = uv.reshape(-1, 4, 2).astype(float); bpy.data.objects.remove(ob); key = {}; par = list(range(len(fs)))
    def root(i):
        while par[i] != i: par[i] = par[par[i]]; i = par[i]
        return i
    for i, q in enumerate(fs):
        for j, u in zip(q, uv[i]): k = (j, *np.round(u, 5)); par[root(i)] = root(key.setdefault(k, i))
    I0 = o.add(W); isl = {}; cr = lambda p: abs(sum(p[i][0] * p[(i + 1) % 4][1] - p[(i + 1) % 4][0] * p[i][1] for i in range(4))) / 2; a3, a2 = {}, {}
    for i, q in enumerate(fs): r = root(i); n_ = np.cross(W[q[2]] - W[q[0]], W[q[3]] - W[q[1]]); a3[r] = a3.get(r, 0) + np.linalg.norm(n_) / 2; a2[r] = a2.get(r, 0) + cr(uv[i])
    for i, q in enumerate(fs): r = root(i); isl.setdefault(r, None); isl[r] = sh.island(dens) if isl[r] is None else isl[r]; o.face([I0[j] for j in q], uv[i] * math.sqrt(a3[r] / max(a2[r], 1e-12)), isl[r], pid)
    SKINS.append((o.name[3:] + '.' + pid, f, np.linalg.inv(M))); return len(fs) * 2
def after(G, at):
    by = {}
    for n, f, Mi in SKINS: by.setdefault(n, []).append((f, Mi))
    for n, q in by.items():
        o = at['GC_' + n.split('.')[0]]
        def F_(x, y, z, q=q, o=o): P = np.stack([x, y, z], -1) - o; r = [f(P @ Mi[:3, :3].T + Mi[:3, 3]) for f, Mi in q]; return r[0] if len(r) == 1 else np.min(r, 0)
        sh.shading(n, F_)
def ball(o, c, half, pid, seg=8, rings=5, dens=1.0, turn=None, lo=-90, hi=90):
    """An egg of rings, from its back (lo) to where it looks (-Y)."""
    t = np.radians(np.linspace(lo, hi, rings + 1)); m = np.eye(3) if turn is None else turn; a = np.arange(seg) * 2 * np.pi / seg; G = [[np.asarray(c) + m @ (np.array([math.cos(q) * math.cos(w), -math.sin(q), math.cos(q) * math.sin(w)]) * half) for w in a] for q in t if abs(math.cos(q)) > 1e-3]; n = m @ A(0, -1, 0)
    I = grid(o, G, pid, dens=dens, plane=(m @ A(1, 0, 0), m @ A(0, 0, 1)) if lo > -30 else None, out=n if lo > -30 else None); cap(o, I[-1], pid, n, dens, (m @ A(1, 0, 0), m @ A(0, 0, 1))); SKINS.append((o.name[3:] + '.' + pid, lambda P, c=np.array(c, float), h=np.array(half, float), m=m: egg(P, c, h, m), np.eye(4)))

# ── what all of them hang from ───────────────────────────────────────────────
RING = -.0905                                                   # the middle of the little ring
def cord(o, eye=-.1100, eyelet='eyelet'):
    """A loop of braided cord, bound with thread, a split ring through it, and the eyelet of the charm."""
    n = 12; q = np.arange(n) * 2 * np.pi / n + np.pi / 2; P = [(.0135 * math.cos(a) * (1.0 - .35 * max(0, -math.sin(a))), .0, -.0385 + .0340 * math.sin(a)) for a in q]; tube(o, P, .0047, 'cord', 4, closed=True, dens=1.0, up=(0, 1, 0))
    turned(o, [(-.0775, .0060), (-.0755, .0085), (-.0600, .0085), (-.0580, .0060)], 'thread', (0, 0, 0), U, 7, dens=1.0)
    q = np.arange(10) * 2 * np.pi / 10; tube(o, [(0, .0165 * math.cos(a), RING + .0165 * math.sin(a)) for a in q], .0033, 'ring', 4, closed=True, dens=1.0, up=(1, 0, 0))
    if eyelet: tube(o, [(x, 0, eye + z) for x, z in ((-.0100, -.0160), (-.0096, .0010), (0, .0100), (.0096, .0010), (.0100, -.0160))], .0035, eyelet, 4, dens=1.0, up=(0, 1, 0), caps=(False, False))

# ── Wally: a small vinyl walrus who sits, in his own units (1.42 high), then made small ──────────────────────
FOOT, HIGH = -.408, .2075                                       # where he sits; one of his units in studs
def w_body(P):
    d = egg(P, (0, .03, .42), (.425, .40, .42)); d = melt(d, egg(P, (0, -.04, 1.02), (.415, .39, .365)), .12); Q = both(P); d = melt(d, egg(Q, (.20, -.27, .92), (.175, .15, .15)), .09)      # cheeks
    d = melt(d, egg(Q, (.17, -.31, 1.270), (.10, .06, .045)), .06); d = melt(d, egg(Q, (.27, .10, .22), (.20, .24, .19)), .12)                                                              # brows, thighs
    return d
def w_muz(P):
    Q = both(P); d = egg(Q, (.110, -.395, .925), (.150, .125, .120)); return d
def loft(o, M, rows, n, pid, dens=1.0):
    """A limb: ovals along a line, each a middle and its two half axes, the last one closed."""
    a = np.arange(n) * 2 * np.pi / n + np.pi / n; G = np.array([[np.asarray(c, float) + np.asarray(u, float) * math.cos(w) + np.asarray(v, float) * math.sin(w) for w in a] for c, u, v in rows]) @ M[:3, :3].T + M[:3, 3]; I = grid(o, G, pid, dens=dens, parts=[(0, n, dens)]); d = G[-1].mean(0) - G[-2].mean(0); cap(o, I[-1], pid, d, dens)
def matrix(at, size, turn=None): M = np.eye(4); M[:3, :3] = (np.eye(3) if turn is None else turn) * size; M[:3, 3] = at; return M
def walrus(o, M, fine=1.0, whisk=True):
    s = np.linalg.norm(M[:3, 0]); m = M[:3, :3] / s; g = lambda p: M[:3, :3] @ np.asarray(p, float) + M[:3, 3]; k = fine
    skin(o, w_body, (-.60, -.60, -.10), (.60, .62, 1.50), .158 * k, 'hide', M, lambda P: w_muz(P) > -.085, 1.0, 75)
    arm, leg = 6 if whisk else 5, 6 if whisk else 5
    for e in (1, -1):
        loft(o, M, [((e * .300, -.040, .690), (.02, .10, 0), (0, 0, .09)), ((e * .405, -.090, .575), (.030, .115, 0), (e * .075, 0, .045)), ((e * .462, -.180, .425), (e * .035, .095, 0), (e * .055, 0, .040)), ((e * .470, -.290, .325), (e * .105, .030, 0), (e * .008, .030, .052)), ((e * .468, -.385, .275), (e * .120, .020, 0), (0, .020, .040)), ((e * .458, -.455, .250), (e * .080, .010, 0), (0, .008, .022))], arm, 'flip', 1.0)
        loft(o, M, [((e * .215, -.130, .175), (.13, 0, 0), (0, .02, .12)), ((e * .235, -.300, .140), (.135, e * .02, 0), (0, .02, .095)), ((e * .250, -.440, .150), (.125, e * .03, 0), (0, .02, .070)), ((e * .258, -.545, .172), (.070, e * .02, 0), (0, .01, .030))], leg, 'flip2', 1.0)
    loft(o, M, [((0, .330, .200), (.13, 0, 0), (0, 0, .11)), ((0, .455, .170), (.12, 0, 0), (0, .01, .060)), ((0, .570, .180), (.215, 0, 0), (0, .01, .036)), ((0, .640, .205), (.175, 0, 0), (0, .01, .018))], leg, 'flip2', .7)
    skin(o, w_muz, (-.33, -.60, .75), (.33, -.20, 1.12), (.100 * k, .105 * k, .096 * k), 'muzzle', M, lambda P: w_body(P) > -.03, 1.35, 80)
    ball(o, g((0, -.500, 1.045)), A(.078, .052, .050) * s, 'nose', 7, 3, 1.4, m); ball(o, g((0, -.450, .835)), A(.080, .050, .050) * s, 'chin', 7, 3, 1.0, m)
    for q in (1, -1):
        e = m @ turnm(-.10, 0, q * .42); ball(o, g((q * .185, -.345, 1.140)), A(.070, .034, .088) * s, 'eye', 9 if whisk else 7, 2, 2.2, e, -10, 90)
        P = [g(p) for p in ((q * .085, -.455, .880), (q * .100, -.505, .770), (q * .108, -.515, .660), (q * .100, -.500, .575))]; tube(o, P, A(.044, .040, .029, .010) * s, 'tusk', 6 if whisk else 5, dens=1.3, caps=(False, True), up=m @ A(1, 0, 0))
        if whisk:
            for dz, t in ((.045, .10), (-.020, -.12)): P = [g((q * .20, -.475, .945 + dz)), g((q * .40, -.500, .945 + dz + t))]; tube(o, P, A(.0125, .006) * s, 'whisker', 3, dens=.6, caps=(False, True))
@piece(1.0)
def Wally(o): cord(o, -.1105); walrus(o, matrix((0, 0, FOOT), HIGH))
@piece(1.0)
def GoldWally(o): cord(o, -.1105); walrus(o, matrix((0, 0, FOOT), HIGH))
@piece(1.0)
def RocketWally(o):
    """He sits astride a tin rocket that climbs to the left, and looks at whoever holds him."""
    tilt = math.radians(27); d = A(-math.cos(tilt), 0, math.sin(tilt)); up = A(math.sin(tilt), 0, math.cos(tilt)); c = A(.004, .006, -.335); r = .046; global ROCKET; ROCKET = (c, d, up)
    cord(o, -.1105); T = np.stack([A(math.cos(tilt * .35), 0, -math.sin(tilt * .35)) * -1 * -1, A(0, 1, 0), A(math.sin(tilt * .35), 0, math.cos(tilt * .35))], 1); s = .1400; top = A(0, 0, -.1145); M = matrix((0, 0, 0), s, T @ turnm(0, 0, -.62)); M[:3, 3] = top - M[:3, :3] @ A(0, -.03, 1.375); PLACE['RocketWally'] = np.linalg.inv(M); walrus(o, M, 1.50, False)
    turned(o, [(-.100, .028), (-.090, .038), (-.062, .0440), (.008, r), (.050, .0440), (.055, .0455), (.064, .0445), (.096, .032), (.118, .015), (.125, .004)], ['nozzle', 'tin', 'tin', 'tin', 'band', 'band', 'nosecone', 'nosecone', 'nosecone'], c, d, 12, dens=1.1, up=up, split=2)
    turned(o, [(.094, .024), (.106, .030), (.124, .020), (.142, .003)], 'flame', c, -d, 8, dens=1.0, caps=(False, True))
    for a in (90, 210, 330):
        v = up * math.sin(math.radians(a)) + A(0, 1, 0) * math.cos(math.radians(a)); w = np.cross(v, d); f = lambda x, y, h, v=v, w=w: c - d * x + v * y + w * h
        if a == 90: continue
        prism(o, rounded([(.032, .037), (.088, .033), (.120, .070), (.120, .085), (.096, .079)], .004, 2), f, [(.001, -.0045), (.001, .0045)], 'fin', dens=1.0)
    v = up; w = np.cross(v, d); prism(o, rounded([(.050, .037), (.088, .033), (.120, .074), (.120, .088), (.098, .083)], .004, 2), lambda x, y, h: c - d * x + v * y + w * h, [(.001, -.0045), (.001, .0045)], 'fin', dens=1.0)
@piece(1.0)
def DogTags(o):
    """Two pressed tags in black rubber rims on a ball chain."""
    cord(o, eyelet=None); h1, h2 = A(-.017, -.012, -.166), A(.019, .010, -.168); q = np.linspace(0, 1, 60); P = np.array([(.036 * math.sin(2 * math.pi * t) * (1 if t < .5 else 1), -.004 * math.cos(2 * math.pi * t), RING - .017 - .0375 * (1 - math.cos(2 * math.pi * t)) + .0) for t in q]); sh.chain(o, P, .0064, .0200, 'chain', .7, 5)
    for i, (h, turn, tip) in enumerate(((h1, -17, -.05), (h2, 23, .05))):
        t = math.radians(turn); a, b = A(math.cos(t), 0, math.sin(t)), A(-math.sin(t), 0, math.cos(t)); n = A(0, -1, 0) + b * tip; n = n / np.linalg.norm(n); b = np.cross(n, a); f = lambda x, y, z, h=h, a=a, b=b, n=n: h + a * x + b * y + n * z
        TAGS[i] = (h, a, b, n); w, l = .124, .232; c = -(l / 2 - .020); O = stadium((0, c - l / 2 + w / 2), (0, c + l / 2 - w / 2), w / 2, 8); H = circle(.0085, 6); T = '12'[i]
        prism(o, O, f, [(.003, -.0035), (.003, .0035)], 'tag' + T, [Hole(H, 0, pid='tag' + T, dens=.4)], 1.35)
        m = sh.inward_normals(O); R_ = [[f(x, y, z) for x, y in O + m * q_] for q_, z in ((.0085, .0030), (.0030, .0070), (-.0030, 0), (.0030, -.0070), (.0085, -.0030))]; grid(o, R_, 'rim', dens=.75, out=None)
@piece(1.0)
def LuckyRound(o):
    """A brass cartridge, bullet down, hung from an eye in its foot."""
    cord(o, -.1105, 'eyelet'); z = -.114; r = .0520; turned(o, [(0, .0470), (.003, .0510), (.0125, .0510), (.0150, .0440), (.0215, .0440), (.0270, r), (.150, .0500), (.172, .0400), (.196, .0385), (.200, .0375)], ['brass'] * 9, (0, 0, z), D, 22, dens=1.15, caps=(True, False), split=2)
    turned(o, [(.197, .0360), (.225, .0345), (.255, .0265), (.280, .0140), (.291, .0050)], ['copper'] * 4, (0, 0, z), D, 18, dens=1.0, caps=(False, True)); turned(o, [(-.0015, .0190), (.0010, .0190)], 'primer', (0, 0, z), U, 12, caps=(False, True), dens=.8)
@piece(1.0)
def Dice(o):
    """Two old dice of bone on their own strings, a four and a three to the front."""
    cord(o, eyelet=None); from mathutils import Matrix, Euler
    for i, (c, e, s) in enumerate(((A(-.050, -.012, -.232), (.16, .10, .42), .100), (A(.050, .014, -.338), (-.12, -.16, -.30), .100))):
        k = o.mark(); h = s / 2; L_ = rounded([(-h, -h), (h, -h), (h, h), (-h, h)], .020, 4); prism(o, L_, through('y'), [(.020, -h), (.0060, -h + .0060), (0, -h + .020), (0, h - .020), (.0060, h - .0060), (.020, h)], 'die%d' % (i + 1), dens=1.1, longest=.16, corner=20); M = np.eye(4); M[:3, :3] = np.array(Euler(e).to_matrix()); M[:3, 3] = c; sh.moved(o, k, M); DIE[i + 1] = np.linalg.inv(M); hole = c + M[:3, :3] @ A(0, 0, h)
        t = np.linspace(0, 1, 6); P = [A(0, 0, RING - .016) * (1 - q) + hole * q + A((-.010, .010)[i] * math.sin(math.pi * q), 0, 0) for q in t]; tube(o, P, .0040, 'string', 5, dens=.9); turned(o, [(-.004, .0070), (.002, .0088), (.007, .0060)], 'thread', hole + M[:3, :3] @ A(0, 0, .0), M[:3, :3] @ A(0, 0, 1), 7, dens=.8)
    turned(o, [(-.0145, .0060), (-.0125, .0085), (-.0035, .0085), (-.0015, .0060)], 'thread', (0, 0, RING - .0125), U, 8, dens=.8)
def d_duck(P):
    d = egg(P, (0, .10, .40), (.42, .56, .36)); d = melt(d, egg(P, (0, .58, .64), (.17, .17, .20), turnm(.6)), .22); d = melt(d, egg(P, (0, -.17, .98), (.305, .31, .30)), .11); Q = both(P); d = melt(d, egg(Q, (.350, .16, .47), (.095, .30, .185), turnm(.22, 0, .10)), .07); return d
def d_beak(P):
    a = egg(P, (0, -.50, .925), (.165, .165, .042), turnm(.16)); b = egg(P, (0, -.47, .865), (.125, .125, .036), turnm(-.10)); return melt(a, b, .015)
@piece(1.0)
def Duck(o):
    """A rubber duck who has found a helmet."""
    cord(o, -.1105); s = .2100; M = matrix((0, 0, -.410), s); g = lambda p: M[:3, :3] @ np.asarray(p, float) + M[:3, 3]; h = A(0, -.120, 1.115); tilt = turnm(-.16, .07, 0)
    skin(o, d_duck, (-.60, -.60, -.10), (.60, .95, 1.40), .146, 'duck', M, lambda P: ((P - h) @ tilt)[:, 2] < .09, 1.0, 75); skin(o, d_beak, (-.25, -.75, .78), (.25, -.28, 1.05), (.092, .092, .040), 'beak', M, lambda P: d_duck(P) > -.03, 1.3, 85)
    H_ = [(.030, .372), (.040, .388), (.062, .382), (.105, .345), (.200, .322), (.290, .245), (.340, .130), (.352, .045)]; f = lambda a, z, r: g(h + tilt @ A(r * math.cos(a), r * 1.04 * math.sin(a) + (.0 if z > .08 else -.018 * -math.sin(a)), z)); a = np.arange(16) * 2 * np.pi / 16; G = [[f(q, z, r) for q in a] for z, r in H_]; I = grid(o, G, 'helmet', parts=[(0, 8, 1.1), (8, 16, 1.1)]); cap(o, I[-1], 'helmet', tilt @ A(0, 0, 1), 1.0); G2 = [[f(q, z, r) for q in a] for z, r in ((.030, .372), (.055, .300))]; grid(o, G2, 'helmetin', out=tilt @ A(0, 0, -1), dens=.5)
    for q in (1, -1): ball(o, g((q * .160, -.408, 1.040)), A(.050, .022, .064) * s, 'eye', 9, 2, 2.0, turnm(-.05, 0, q * .42), -10, 90)
@piece(1.0)
def Bulb(o):
    """An old light bulb hung by its screw."""
    cord(o, -.1105, 'eyelet'); z = -.113; seg = 20
    turned(o, [(-.002, .0130), (.004, .0190), (.010, .0200), (.013, .0270)], ['black'] * 3, (0, 0, z), D, 14, dens=.9, caps=(True, False)); n = 4; line = [(.013, .0270), (.017, .0325)]
    for i in range(n): y = .022 + i * .0145; line += [(y, .0335), (y + .0070, .0388)]
    line += [(.082, .0350), (.092, .0370)]; turned(o, line, 'screw', (0, 0, z), D, 16, dens=1.0, caps=(False, False))
    turned(o, [(.088, .0350), (.100, .0365), (.122, .0440), (.146, .0620), (.170, .0790), (.196, .0895), (.222, .0920), (.248, .0860), (.270, .0720), (.286, .0510), (.295, .0260)], 'glass', (0, 0, z), D, 22, dens=1.1, caps=(False, True), split=2)
