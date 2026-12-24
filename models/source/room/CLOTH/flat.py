"""flat.py: grids by slanting light, in a second, without Blender: python3 flat.py couch out.png Seat0Face,Back1Face"""
import sys, importlib, numpy as np, soft as so
from PIL import Image
def show(gs, out, k=60, rows=1100):
    ims = []
    for g in gs:
        H, W = g.P.shape[:2]; h, w = int(g.size[1] * k), int(g.size[0] * k); r = np.linspace(0, H - 1, h).astype(int); c = np.linspace(0, W - 1, w).astype(int); N = g.N; T = np.gradient(g.P, axis=1); T /= np.maximum(np.linalg.norm(T, axis=-1, keepdims=True), 1e-9); M = so.normals(so.blur(g.P, H * .12, W * .12)); B = np.cross(M, T); L = T * .6 + B * .55 + M * .6; s = np.clip((N * L).sum(-1), 0, 1.2) / 1.2; ims.append((s[r][:, c] * 255).astype(np.uint8)[::-1])
    x = y = hh = 0; pos = []
    for i in ims:
        if x + i.shape[1] > rows and x: x = 0; y += hh + 6; hh = 0
        pos.append((x, y)); x += i.shape[1] + 6; hh = max(hh, i.shape[0])
    A = np.zeros((y + hh, max(p[0] + i.shape[1] for p, i in zip(pos, ims))), np.uint8)
    for (x, y), i in zip(pos, ims): A[y:y + i.shape[0], x:x + i.shape[1]] = i
    Image.fromarray(A).save(out)
if __name__ == '__main__':
    m = importlib.import_module(sys.argv[1]); gs = getattr(m, sys.argv[4] if len(sys.argv) > 4 else sys.argv[1])({}); want = sys.argv[3].split(','); show([g for g in gs if any(g.name.startswith(w) for w in want)], sys.argv[2])
