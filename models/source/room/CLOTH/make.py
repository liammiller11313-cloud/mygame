"""make.py: from fine grids to the finished file. Each grid is one island in the picture: a coarse copy of it is the mesh, the fine one gives the normals,
and a look (a function on arrays) gives colour, roughness, metal and the small relief. The file and its check are the shared tool's (../tool/bake.py)."""
import sys, os, time, types
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', 'tool')); sys.path.insert(0, HERE)
import numpy as np, soft as so
GAP = 7
T0 = time.time()
def say(*a): print('[%5.0f]' % (time.time() - T0), *a, flush=True)

class Grid:
    """piece, name. P: fine grid (rows, columns, 3), outward = along columns x down rows. rows, cols: how many (or which) of them the mesh keeps. look: name in the looks.
    twin: name of a grid that has the same place in the picture (mirror: it is that one seen in a mirror). dens: texels against the others. soft: how much smoother than the fine one the mesh is."""
    def __init__(s, piece, name, P, rows, cols, look, dens=1., twin=None, mirror=False, wrap=False, soft=None, size=None, N=None, info=None, turn=False, hold=True, drop=None):
        s.piece, s.name, s.P, s.look, s.dens, s.twin, s.mirror, s.wrap, s.info, s.turn, s.drop = piece, name, np.asarray(P, float), look, dens, twin, mirror, wrap, info or {}, turn, drop
        H, W = s.P.shape[:2]; pick = lambda k, n: np.unique(np.round(np.linspace(0, n - 1, min(k, n))).astype(int)) if np.isscalar(k) else np.unique(np.clip([int(round(i if i >= 0 else n + i)) if not isinstance(i, float) else int(round(i * (n - 1))) for i in k], 0, n - 1))
        s.r, s.c = pick(rows, H), pick(cols, W); sr, sc = (H / len(s.r) * .42, W / len(s.c) * .42) if soft is None else (soft if isinstance(soft, tuple) else (soft, soft))
        s.Q = so.blur(s.P, sr if H / len(s.r) > 1.5 else 0, sc if W / len(s.c) > 1.5 else 0, wrap, hold)
        if wrap: s.Q[:, -1] = s.Q[:, 0]
        s.N = so.normals(s.P, wrap) if N is None else N; s.M = so.normals(s.Q, wrap) if N is None else N
        if mirror: s.N, s.M = -s.N, -s.M
        s.tex = None; du, dv = np.linalg.norm(np.diff(s.P, axis=1), axis=-1).sum(1), np.linalg.norm(np.diff(s.P, axis=0), axis=-1).sum(0); s.size = size or (np.percentile(du, 80), np.percentile(dv, 80))
    def tris(s):
        nr, nc = len(s.r), len(s.c); a = np.arange(nr * nc).reshape(nr, nc); q = np.stack([a[:-1, :-1], a[:-1, 1:], a[1:, 1:], a[1:, :-1]], -1); V = s.Q[np.ix_(s.r, s.c)].reshape(-1, 3)
        # each four-cornered face is cut along its shorter way
        d1 = np.linalg.norm(V[q[..., 0]] - V[q[..., 2]], axis=-1); d2 = np.linalg.norm(V[q[..., 1]] - V[q[..., 3]], axis=-1); s.diag = d1 <= d2; one = np.where(s.diag[..., None, None], np.stack([q[..., [0, 1, 2]], q[..., [0, 2, 3]]], -2), np.stack([q[..., [0, 1, 3]], q[..., [1, 2, 3]]], -2))
        F = one.reshape(-1, 3); ar = np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1); keep = ar > 1e-7
        if s.drop is not None: keep &= ~s.drop(V[F].mean(1))
        return V, F, keep, s.M[np.ix_(s.r, s.c)].reshape(-1, 3)

def pack(sizes, N):
    """rectangles (w, h) in whole texels into a square, lowest place first; None when they do not fit"""
    order = sorted(range(len(sizes)), key=lambda i: (-sizes[i][1], -sizes[i][0])); sky = [(0, 0, N)]; at = [None] * len(sizes)
    for i in order:
        w, h = sizes[i]; best = None
        for k in range(len(sky)):
            x = sky[k][0]
            if x + w > N: break
            y, j, left = 0, k, w
            while left > 0: y = max(y, sky[j][1]); left -= sky[j][2] if j != k else sky[j][2]; j += 1
            if y + h <= N and (best is None or (y, x) < best[:2]): best = (y, x)
        if best is None: return None
        y, x = best; at[i] = (x, y); new = []
        for (a, b, c) in sky:
            if a + c <= x or a >= x + w: new.append((a, b, c)); continue
            if a < x: new.append((a, b, x - a))
            if a + c > x + w: new.append((x + w, b, a + c - x - w))
        new.append((x, y + h, w)); new.sort(); sky = []
        for q in new:
            if sky and sky[-1][1] == q[1]: sky[-1] = (sky[-1][0], q[1], sky[-1][2] + q[2])
            else: sky.append(q)
    return at

class Book:
    def __init__(s, name, folder, N=1024): s.name, s.folder, s.N, s.g, s.more = name, folder, N, [], {}
    def add(s, *g):
        for q in g: s.g += q if isinstance(q, (list, tuple)) else [q]
        return s
    def place(s):
        own = [g for g in s.g if not g.twin]; lo, hi = 5., 400.
        def sizes(k): 
            o = []
            for g in own: w, h = (max(int(round(x * g.dens * k)), 3) for x in g.size); w, h = (h, w) if g.turn else (w, h); o.append((w + GAP, h + GAP))
            return o
        for _ in range(22):
            m = (lo + hi) / 2; a = pack(sizes(m), s.N - GAP)
            if a: lo, best = m, a
            else: hi = m
        for g, (x, y), (w, h) in zip(own, best, sizes(lo)): g.box = (x + GAP, y + GAP, w - GAP, h - GAP)
        by = {g.name: g for g in own}
        for g in s.g:
            while g.twin and g.twin not in by: g.twin = next(q.twin for q in s.g if q.name == g.twin)
            if g.twin: g.box, g.turn, g.of = by[g.twin].box, by[g.twin].turn, by[g.twin]
        used = sum((w - GAP) * (h - GAP) for w, h in sizes(lo)) / s.N ** 2; say('%s: %d islands, %.0f texels to a stud, %.0f%% used' % (s.name, len(own), lo, used * 100)); s.k = lo
    def uv(s, g, r, c):
        x, y, w, h = g.box; H, W = g.P.shape[:2]; a, b = np.asarray(c) / (W - 1), np.asarray(r) / (H - 1)
        if g.turn: return np.stack([(x + (1 - b) * w) / s.N, (y + a * h) / s.N], -1)
        return np.stack([(x + a * w) / s.N, (y + b * h) / s.N], -1)
    def objects(s):
        """the meshes, one object a grid, and each corner's tangent as the engine will have it"""
        import bpy
        s.n = {}
        for g in s.g:
            V, F, keep, M = g.tris(); R, C = np.meshgrid(g.r, g.c, indexing='ij'); U = s.uv(g, R, C).reshape(-1, 2); g.keep = keep; T = F[keep]; T = T[:, ::-1] if g.mirror else T
            me = bpy.data.meshes.new(g.name); me.from_pydata(so_B(V).tolist(), [], T.tolist()); me.uv_layers.new(name='UV').data.foreach_set('uv', U[T].astype(np.float32).ravel()); me.polygons.foreach_set('use_smooth', np.ones(len(T), bool)); me.normals_split_custom_set(so_B(M)[T].reshape(-1, 3).tolist()); me.update()
            assert len(me.polygons) == len(T), g.name
            o = bpy.data.objects.new(g.name, me); bpy.context.scene.collection.objects.link(o); g.ob = o; s.n[g.piece] = s.n.get(g.piece, 0) + len(T)
            if g.twin: continue
            me.calc_tangents(uvmap='UV'); a = np.empty(len(me.loops) * 3, np.float32); me.loops.foreach_get('tangent', a); sg = np.empty(len(me.loops), np.float32); me.loops.foreach_get('bitangent_sign', sg); t = np.zeros((len(F), 3, 3)); w = np.ones((len(F), 3)); t[keep] = so_R(a.reshape(-1, 3)).reshape(-1, 3, 3); w[keep] = sg.reshape(-1, 3); g.tan, g.sgn = t, w
            if g.mirror: raise SystemExit('a mirrored grid must be a twin')
        # the same for quick.py
        names = list(s.n); P, U_, N_, T_, I_ = [], [], [], [], []
        for g in s.g:
            me = g.ob.data; m = len(me.polygons); me.calc_tangents(uvmap='UV'); f = np.empty(m * 3, np.int32); me.loops.foreach_get('vertex_index', f); v = np.empty(len(me.vertices) * 3, np.float32); me.vertices.foreach_get('co', v); u = np.empty(m * 6, np.float32); me.uv_layers['UV'].data.foreach_get('uv', u); n = np.empty(m * 9, np.float32); me.loops.foreach_get('normal', n); t = np.empty(m * 9, np.float32); me.loops.foreach_get('tangent', t); w = np.empty(m * 3, np.float32); me.loops.foreach_get('bitangent_sign', w); P.append(so_R(v.reshape(-1, 3))[f].reshape(-1, 3, 3)); U_.append(u.reshape(-1, 3, 2)); N_.append(so_R(n.reshape(-1, 3)).reshape(-1, 3, 3)); T_.append(np.concatenate([so_R(t.reshape(-1, 3)), w[:, None]], 1).reshape(-1, 3, 4)); I_.append(np.full(m, names.index(g.piece)))
        np.savez(os.path.join(HERE, 'work', s.name + '_mesh.npz'), P=np.concatenate(P).astype(np.float32), U=np.concatenate(U_), N=np.concatenate(N_), T=np.concatenate(T_), piece=np.concatenate(I_), names=np.array([n[3:] for n in names]))
        say(s.name, 'triangles', sum(s.n.values()), s.n)
    def shade(s, others=(), samples=24, far=1.3, hide=(), walls=()):
        """how much sky each texel sees"""
        import bpy, bake
        sc = bpy.context.scene; sc.world.light_settings.distance = far; N = s.N; m = bpy.data.materials.new('ao'); m.use_nodes = True; nt = m.node_tree; img = bpy.data.images.new('ao', N, N, float_buffer=True); a = np.full(N * N * 4, -9., np.float32); img.pixels.foreach_set(a); t = nt.nodes.new('ShaderNodeTexImage'); t.image = img; nt.nodes.active = t; extra = []
        for V, F in walls: me = bpy.data.meshes.new('w'); me.from_pydata(so_B(np.array(V, float)).tolist(), [], F); me.materials.append(m); o = bpy.data.objects.new('w', me); sc.collection.objects.link(o); extra.append(o)
        for g in s.g: g.ob.data.materials.append(m); g.ob.hide_render = g.piece in hide
        own = [g.ob for g in s.g if not g.twin]; bake._alone(own); sc.cycles.samples = samples; bpy.ops.object.bake(type='AO', margin=0, use_clear=False, uv_layer='UV', target='IMAGE_TEXTURES'); img.pixels.foreach_get(a); a = a.reshape(N, N, 4)[..., 0].copy(); have = a > -8; s.ao = bake.fill(np.clip(a, 0, 1)[..., None], have)[..., 0]
        for o in extra: bpy.data.objects.remove(o)
        for g in s.g: g.ob.data.materials.clear(); g.ob.hide_render = False
        say(s.name, 'shade'); return s.ao
    def plain(s):
        """tangents and the file for quick.py without Blender: near enough to look at"""
        names = list(dict.fromkeys(g.piece for g in s.g)); O = [[] for _ in range(5)]; s.n = {}
        for g in s.g:
            V, F, keep, M = g.tris(); R, C = np.meshgrid(g.r, g.c, indexing='ij'); U = s.uv(g, R, C).reshape(-1, 2); g.keep = keep; A = lambda ax: np.gradient(g.Q, axis=ax)[np.ix_(g.r, g.c)].reshape(-1, 3); du, dv = A(1), A(0); t, b = (-dv, du) if g.turn else (du, dv); un = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12); t = un(t - M * (t * M).sum(-1, keepdims=True)); w = np.where((np.cross(M, t) * b).sum(-1) < 0, -1., 1.); g.tan, g.sgn = t[F], w[F]; T = F[keep]; T = T[:, ::-1] if g.mirror else T; s.n[g.piece] = s.n.get(g.piece, 0) + len(T)
            for o, x in zip(O, (V[T], U[T], M[T], np.concatenate([t[T], w[T][..., None]], -1), np.full(len(T), names.index(g.piece)))): o.append(x)
        P, U, N, T, I = (np.concatenate(o) for o in O); np.savez(os.path.join(HERE, 'work', s.name + '_mesh.npz'), P=P.astype(np.float32), U=U.astype(np.float32), N=N.astype(np.float32), T=T.astype(np.float32), piece=I, names=np.array([n[3:] for n in names])); say(s.name, 'triangles', sum(s.n.values()), s.n)
    def paint(s, looks, only=None, ss=2, ao=.5):
        N = s.N; C = np.zeros((N, N, 3)); Nr = np.zeros((N, N, 3)); Ro, Me = np.zeros((N, N)), np.zeros((N, N)); have = np.zeros((N, N), bool)
        for g in s.g:
            if g.twin: continue
            x, y, w, h = g.box; bw, bh = (h, w) if g.turn else (w, h); H, W = g.P.shape[:2]; sh = s.ao[y:y + h, x:x + w]; sh = sh.T[::-1] if g.turn else sh
            r = (np.arange(bh * ss) + .5) / (bh * ss) * (H - 1); c = (np.arange(bw * ss) + .5) / (bw * ss) * (W - 1); r0, c0 = np.minimum(r.astype(int), H - 2), np.minimum(c.astype(int), W - 2); fr, fc = (r - r0)[:, None, None], (c - c0)[None, :, None]
            at = lambda G: ((G[r0][:, c0] * (1 - fc) + G[r0][:, c0 + 1] * fc) * (1 - fr) + (G[r0 + 1][:, c0] * (1 - fc) + G[r0 + 1][:, c0 + 1] * fc) * fr)
            unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9); lu, lv = so.lengths(g.P); du, dv = np.gradient(g.P, axis=1), np.gradient(g.P, axis=0); P, Nh = at(g.P), unit(at(g.N)); big = so.blur(g.P, max(H * .05, 1.5), max(W * .05, 1.5), g.wrap); cav = ((g.P - big) * g.N).sum(-1)[..., None]
            shd = np.repeat(np.repeat(sh, ss, 0), ss, 1); shd = so.blur(shd, ss * 1.2, ss * 1.2)
            q = types.SimpleNamespace(P=P, N=Nh, s=np.broadcast_to(np.interp(c, np.arange(W), lu)[None], P.shape[:2]), t=np.broadcast_to(np.interp(r, np.arange(H), lv)[:, None], P.shape[:2]), u=np.broadcast_to((c / (W - 1))[None], P.shape[:2]), v=np.broadcast_to((r / (H - 1))[:, None], P.shape[:2]), ao=shd, cav=at(cav)[..., 0], L=lu[-1], T=lv[-1], g=g, at=lambda G: at(np.asarray(G, float)[..., None])[..., 0], px=1. / (s.k * g.dens * ss), **g.info)
            d = looks[g.look](q); col, rough, metal, hgt = d['color'], d.get('rough', .9), d.get('metal', 0.), d.get('height')
            col = np.broadcast_to(np.asarray(col, float), P.shape) * (1 - ao * d.get('ao', 1.) + ao * d.get('ao', 1.) * shd)[..., None]; n = Nh
            if hgt is not None:
                tu, tv = at(du) , at(dv); su, sv = np.linalg.norm(tu, axis=-1) * (W - 1) / (bw * ss), np.linalg.norm(tv, axis=-1) * (H - 1) / (bh * ss); gu, gv = np.gradient(hgt, axis=1) / np.maximum(su, 1e-6), np.gradient(hgt, axis=0) / np.maximum(sv, 1e-6); n = unit(Nh - unit(tu) * np.clip(gu, -1.5, 1.5)[..., None] - unit(tv) * np.clip(gv, -1.5, 1.5)[..., None])
            # the frame of the coarse mesh at every texel
            ri, ci = np.searchsorted(g.r, r, 'right') - 1, np.searchsorted(g.c, c, 'right') - 1; ri, ci = np.clip(ri, 0, len(g.r) - 2), np.clip(ci, 0, len(g.c) - 2); a = ((r - g.r[ri]) / (g.r[ri + 1] - g.r[ri]))[:, None]; b = ((c - g.c[ci]) / (g.c[ci + 1] - g.c[ci]))[None]; a, b = np.broadcast_arrays(a, b); RI, CI = np.meshgrid(ri, ci, indexing='ij'); dg = g.diag[RI, CI]; cell = (RI * (len(g.c) - 1) + CI) * 2
            # diag: (0,1,2) where b >= a, (0,2,3) else; not diag: (0,1,3) where a + b <= 1, (1,2,3) else; corners 0 (0,0) 1 (0,1) 2 (1,1) 3 (1,0) as (row, column)
            second = np.where(dg, a > b, a + b > 1); tri = cell + second
            w0 = np.where(dg, np.where(second, 1 - a, 1 - b), np.where(second, 1 - a, 1 - a - b)); w1 = np.where(dg, np.where(second, b, b - a), np.where(second, a + b - 1, b)); w2 = 1 - w0 - w1; Wt = np.stack([w0, w1, w2], -1)[..., None]
            V_, F_, _, M_ = g.tris(); ml = unit((M_[F_][tri] * Wt).sum(-2)); tl = (g.tan[tri] * Wt).sum(-2); sg = np.where((g.sgn[tri] * Wt[..., 0]).sum(-1) < 0, -1., 1.)[..., None]; tl = unit(tl - ml * (tl * ml).sum(-1, keepdims=True)); bl = np.cross(ml, tl) * sg
            nt = np.stack([(n * tl).sum(-1), (n * bl).sum(-1), np.maximum((n * ml).sum(-1), .05)], -1); down = lambda A: A.reshape(bh, ss, bw, ss, -1).mean((1, 3)); out = [down(col), unit(down(unit(nt))), down(np.broadcast_to(np.asarray(rough, float), P.shape[:2])[..., None])[..., 0], down(np.broadcast_to(np.asarray(metal, float), P.shape[:2])[..., None])[..., 0]]
            if g.turn: out = [np.swapaxes(o[::-1], 0, 1) for o in out]
            sl = np.s_[y:y + h, x:x + w]; C[sl], Nr[sl], Ro[sl], Me[sl] = out; have[sl] = True
        nr = pad(np.where(have[..., None], Nr, 0), have); nr /= np.maximum(np.linalg.norm(nr, axis=-1, keepdims=True), 1e-9); nr[np.abs(nr).sum(-1) < .1] = (0, 0, 1); q_ = np.linalg.norm(nr[..., :2], axis=-1, keepdims=True); lim = np.where(q_ > .45, .45 + .23 * np.tanh((q_ - .45) / .30), q_); nr[..., :2] *= lim / np.maximum(q_, 1e-9); nr[..., 2:] = np.sqrt(1 - lim ** 2);      # leaning further than this a texel goes black in the bulb's light (the deep folds of the curtains)
        c = pad(np.clip(C, 0, 1), have); s.pics = dict(color=np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - .055), normal=nr * .5 + .5, metalness=np.repeat(pad(np.clip(Me, 0, 1)[..., None], have), 3, 2), roughness=np.repeat(pad(np.clip(Ro, 0, 1)[..., None], have), 3, 2)); say(s.name, 'painted'); return s.pics
    def save(s, folder=None):
        try:
            import bpy, bake
            for k, a in s.pics.items(): bake.save(os.path.join(folder or s.folder, '%s_%s.png' % (s.name, k)), a, k != 'color')
        except ImportError:
            from PIL import Image
            for k, a in s.pics.items(): Image.fromarray((np.clip(a, 0, 1)[::-1] * 255 + .5).astype(np.uint8)).save(os.path.join(folder or s.folder, '%s_%s.png' % (s.name, k)))
    def write(s):
        import bake
        t = bake.Set(s.name, s.folder, s.N); order = list(dict.fromkeys(g.piece for g in s.g))
        for p in order: t.piece(p, [g.ob for g in s.g if g.piece == p], **s.more.get(p, {}))
        t._write(); return bake.check(s.folder, s.name)

def pad(img, have, steps=10):
    """what lies between the islands takes the colour of the nearest"""
    img, have = img.copy(), have.copy()
    for i in range(steps):
        for ax, d in ((0, 1), (0, -1), (1, 1), (1, -1)): h = np.roll(have, d, ax) & ~have; img[h] = np.roll(img, d, ax)[h]; have = have | h
    if not have.all(): img[~have] = img[have].mean(0)
    return img
def so_B(p): return np.stack([p[..., 0], -p[..., 2], p[..., 1]], -1)
def so_R(p): return np.stack([p[..., 0], p[..., 2], -p[..., 1]], -1)
