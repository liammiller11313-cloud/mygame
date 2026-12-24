"""quick.py: the finished meshes with their pictures in a few seconds, without Blender: /usr/bin/python3 quick.py out.png eye=x,y,z look=x,y,z [fov=40] [only=Couch,Throw] [hide=..] [size=1000x560] [light=studio|room] [plain]
A lamp with a shadow, some sky, a little shine. To see shapes, seams and paint; not how the game lights it."""
import sys, os, ctypes, numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); SO = os.path.join(HERE, 'work', 'quick.so')
if not os.path.exists(SO): import subprocess; subprocess.run(['gcc', '-O3', '-march=native', '-ffast-math', '-shared', '-fPIC', os.path.join(HERE, 'quick.c'), '-o', SO, '-lm'], check=True)
LIB = ctypes.CDLL(os.path.join(HERE, 'work', 'quick.so')); f32 = np.float32; ptr = lambda a: a.ctypes.data_as(ctypes.c_void_p)
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
def raster(V, F, M, persp, W, H, sx, sy, cull):
    Z, T, B = np.zeros((H, W), f32), np.zeros((H, W), np.int32), np.zeros((H, W, 2), f32); LIB.raster(ptr(V), ptr(F), len(F), ptr(M), int(persp), W, H, ctypes.c_float(sx), ctypes.c_float(sy), int(cull), ptr(Z), ptr(T), ptr(B)); return Z, T, B
def lin(c): return np.where(c <= .04045, c / 12.92, ((c + .055) / 1.055) ** 2.4)
def srgb(c): c = np.clip(c, 0, 1); return np.where(c <= .0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - .055)
def main():
    o = dict(a.split('=', 1) for a in sys.argv[2:] if '=' in a); vec = lambda k, d: np.array([float(x) for x in o[k].split(',')]) if k in o else np.array(d, float); W, H = (int(x) for x in o.get('size', '1000x560').split('x')); ss = 2; only, hide = set(filter(None, o.get('only', '').split(','))), set(o.get('hide', 'CurtainLBlown,CurtainRBlown').split(','))
    P, F, U, N, T4, book, n = [], [], [], [], [], [], 0; pics = []
    for i, nm in enumerate(('CLOTH1', 'CLOTH2')):
        fn = os.path.join(HERE, 'work', nm + '_mesh.npz')
        if not os.path.exists(fn): pics.append(None); continue
        d = np.load(fn); keep = np.array([(not only or p in only) and p not in hide for p in d['names']])[d['piece']]; k = keep.sum(); P.append(d['P'][keep].reshape(-1, 3)); U.append(d['U'][keep]); N.append(d['N'][keep]); T4.append(d['T'][keep]); F.append(np.arange(k * 3).reshape(-1, 3) + n); n += k * 3; book.append(np.full(k, i)); pics.append([np.asarray(Image.open(os.path.join(HERE, 'work' if 'try' in sys.argv else 'final', '%s_%s.png' % (nm, s))).convert('RGB')).astype(f32)[::-1] / 255 for s in ('color', 'normal', 'roughness', 'metalness')] if k else None)
    P, F, U, N, T4, book = (np.concatenate(x) for x in (P, F, U, N, T4, book)); Vv = P.astype(f32); c0 = Vv.mean(0)
    nb = 0
    if 'room' in o:
        import blocks; dump, bp, bn, bc, be = blocks.load(o['room']); nb = len(bp); Vv = np.concatenate([Vv, bp.reshape(-1, 3).astype(f32)]); Ff = np.concatenate([F, np.arange(nb * 3).reshape(-1, 3) + n]).astype(np.int32)
    elif 'nofloor' not in sys.argv: gx, gz = np.meshgrid(np.linspace(-30, 30, 41), np.linspace(-30, 30, 41)); fl = np.stack([gx, 0 * gx, gz], -1).reshape(-1, 3).astype(f32); Vv = np.concatenate([Vv, fl]); a = np.arange(1681).reshape(41, 41) + n; Ff = np.concatenate([F, np.stack([a[:-1, :-1], a[1:, 1:], a[:-1, 1:]], -1).reshape(-1, 3), np.stack([a[:-1, :-1], a[1:, :-1], a[1:, 1:]], -1).reshape(-1, 3)]).astype(np.int32)
    else: Ff = F.astype(np.int32)
    cam = np.array(dump['cam'], float) if 'room' in o and 'eye' not in o else None; eye, look = vec('eye', (8, 4, -6)), vec('look', (0, 1.5, 3)); z = unit(look - eye); x = unit(np.cross(z, (0, 1, 0))); y = np.cross(x, z); 
    if cam is not None: eye = cam[:3] - (0, 4000, 0); R_ = cam[3:12].reshape(3, 3); x, y, z = R_[:, 0], R_[:, 1], -R_[:, 2]; o.setdefault('fov', dump['fov'])
    M = np.array([[*x, -x @ eye], [*y, -y @ eye], [*z, -z @ eye]], f32).copy(); fov = float(o.get('fov', 40)); k = H * ss / 2 / np.tan(np.radians(fov) / 2); Z, T, B = raster(Vv, Ff, M, 1, W * ss, H * ss, k, k, 'both' not in sys.argv)
    ld = unit(vec('sun', (0, 7.6, -4) if 'room' in o else (-.55, 1.1, -.75))); c = Vv[:n].mean(0); r = np.abs(Vv[:n] - c).max() * 1.5 if 'room' not in o else 17.; lx = unit(np.cross(ld, (0, 1, .01))); ly = np.cross(lx, ld); L = np.array([[*lx, -lx @ c], [*ly, -ly @ c], [*(-ld), ld @ c + 50]], f32).copy(); R = 2400; ZL, _, _ = raster(Vv, Ff[Vv[Ff][..., 1].max(1) < 7.1].copy() if 'room' in o else Ff, L, 0, R, R, R / 2 / r, R / 2 / r, 0)
    hit = T >= 0; t = T[hit]; b = B[hit]; w = np.stack([1 - b.sum(1), b[:, 0], b[:, 1]], 1); pos = (Vv[Ff[t]] * w[..., None]).sum(1); m = t < len(F); nr = np.zeros_like(pos); nr[:, 1] = 1; col = np.tile(lin(np.array([.45, .40, .36])), (len(t), 1)); rough = np.full(len(t), .8); met = np.zeros(len(t)); glow = np.zeros(len(t))
    if nb: k = t >= len(F); nr[k] = unit((bn[t[k] - len(F)] * w[k][..., None]).sum(1)); col[k] = lin(bc[t[k] - len(F)]); glow[k] = be[t[k] - len(F)]
    if m.any():
        tt, ww = t[m], w[m][..., None]; uv = (U[tt] * ww).sum(1); n0 = unit((N[tt] * ww).sum(1)); tan = (T4[tt][..., :3] * ww).sum(1); tan = unit(tan - n0 * (tan * n0).sum(-1, keepdims=True)); bit = np.cross(n0, tan) * T4[tt][:, 0, 3:]; cc, nn, rr, mm = (np.zeros((len(tt), 3)) for _ in range(4)); bk = book[tt]
        for i, pc in enumerate(pics):
            s = bk == i
            if not s.any(): continue
            S = pc[0].shape[0]; u, v = uv[s, 0] * S - .5, uv[s, 1] * S - .5; u0, v0 = np.clip(np.floor(u).astype(int), 0, S - 2), np.clip(np.floor(v).astype(int), 0, S - 2); fu, fv = (u - u0)[:, None], (v - v0)[:, None]
            for out, a in zip((cc, nn, rr, mm), pc): out[s] = (a[v0, u0] * (1 - fu) + a[v0, u0 + 1] * fu) * (1 - fv) + (a[v0 + 1, u0] * (1 - fu) + a[v0 + 1, u0 + 1] * fu) * fv
        nn = nn * 2 - 1
        if 'smooth' in sys.argv: nn = nn * 0 + (0, 0, 1)
        nr[m] = unit(tan * nn[:, :1] + bit * nn[:, 1:2] + n0 * nn[:, 2:]); col[m] = lin(cc) if 'plain' not in sys.argv else .5; rough[m] = rr[:, 0]; met[m] = mm[:, 0]
    q = pos + nr * .03; px, py, pz = (q @ L[i, :3] + L[i, 3] for i in range(3)); sh = np.zeros(len(t)); fx, fy = R / 2 + px * R / 2 / r, R / 2 - py * R / 2 / r
    for dx, dy in ((0, 0), (3, 1), (-1, 3), (-3, -1), (1, -3), (2, 4), (-4, 2), (4, -2), (-2, -4)): ix, iy = np.clip((fx + dx).astype(int), 0, R - 1), np.clip((fy + dy).astype(int), 0, R - 1); sh += (ZL[iy, ix] > pz - .02) / 9.
    vd = unit(eye - pos); hd = unit(vd + ld); nl = np.clip(nr @ ld, 0, 1); a = np.maximum(rough, .15) ** 2; nh = np.clip((nr * hd).sum(1), 0, 1); D = a * a / (np.pi * ((nh * nh * (a * a - 1) + 1) ** 2)); f0 = .04 * (1 - met)[:, None] + col * met[:, None]; spec = f0 * (D * .25)[:, None]; warm, cool = np.array([1.0, .86, .68]), np.array([.55, .66, .85]); fill = np.clip(nr @ unit(np.array([.7, .4, -.6])), 0, 1); sky = .5 + .5 * nr[:, 1]; out = (col * (1 - met * .7)[:, None] + spec) * (nl * sh)[:, None] * warm * 2.4 + col * (cool * (.18 + .30 * sky)[:, None] + warm * .35 * fill[:, None]) + spec * 0
    if nb:   # the room's own lamps, as the dump says; the first of them throws the shadow
        out = col * np.array([.05, .05, .065])
        for l in dump['lights']:
            lp = np.array(l['p'], float) - (0, 4000, 0)
            if abs(lp[0]) > 13 or lp[2] < -11: continue
            d = lp - pos; r_ = np.linalg.norm(d, axis=1); d = d / r_[:, None]; at = np.clip(1 - (r_ / l['r']) ** 2, 0, 1) ** 2; at = at * (1 if l['kind'] == 0 else np.clip((-(d @ unit(np.array(l['d'], float))) - .1) * 1.4, 0, 1)); hd = unit(vd + d); nh = np.clip((nr * hd).sum(1), 0, 1); D = a * a / (np.pi * ((nh * nh * (a * a - 1) + 1) ** 2)); s_ = sh if l['sh'] and l['kind'] == 0 else 1.; out += (col * (1 - met * .7)[:, None] + f0 * (D * .25)[:, None]) * (np.clip((nr * d).sum(1), 0, 1) * at * s_ * l['b'] * 2.6)[:, None] * lin(np.array(l['c'], float))
        out = np.where(glow[:, None] > 0, col * 2, out)
    im = np.full((H * ss * W * ss, 3), .03); im[hit.ravel()] = out; im = im.reshape(H, ss, W, ss, 3).mean((1, 3)); Image.fromarray((srgb(im / (1 + .25 * im)) * 255).astype(np.uint8)).save(sys.argv[1])
if __name__ == '__main__': main()
