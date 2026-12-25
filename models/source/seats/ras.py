"""ras.py: triangles of many colors from one side, at once. draw([(tri, rgb), ...], view, box, w, h) -> PIL picture."""
import ctypes, os, numpy as np
from PIL import Image
L = ctypes.CDLL(os.path.dirname(os.path.abspath(__file__)) + '/work/ras.so').ras
# a view: what goes right on the paper, what goes up, and what comes toward the eye
VIEWS = dict(left=((0, 0, 1), (0, 1, 0), (-1, 0, 0)), right=((0, 0, -1), (0, 1, 0), (1, 0, 0)), top=((0, 0, 1), (1, 0, 0), (0, 1, 0)), under=((0, 0, 1), (-1, 0, 0), (0, -1, 0)), front=((-1, 0, 0), (0, 1, 0), (0, 0, -1)), rear=((1, 0, 0), (0, 1, 0), (0, 0, 1)))
def slant(yaw, pitch, base='left'):
    a, b = np.radians(yaw), np.radians(pitch); r, u, o = (np.array(q, float) for q in VIEWS[base]); r2 = r * np.cos(a) - o * np.sin(a); o2 = o * np.cos(a) + r * np.sin(a)
    return r2, u * np.cos(b) - o2 * np.sin(b), o2 * np.cos(b) + u * np.sin(b)
def bounds(tris, view):
    r, u, o = (np.array(q, float) for q in (VIEWS[view] if isinstance(view, str) else view)); p = np.concatenate([t.reshape(-1, 3) for t in tris]); a, b = p @ r, p @ u
    return a.min(), a.max(), b.min(), b.max()
def draw(things, view, box, w, h, back=(30, 32, 36), ss=2):
    r, u, o = (np.array(q, float) for q in (VIEWS[view] if isinstance(view, str) else view)); a0, a1, b0, b1 = box
    s = min(w / (a1 - a0), h / (b1 - b0)) * ss; ox = (w * ss - (a1 - a0) * s) / 2; oy = (h * ss - (b1 - b0) * s) / 2; T, C = [], []
    lit = np.array([(.35 * r + .75 * u + .6 * o)]) ; lit = lit[0] / np.linalg.norm(lit)
    for t, c in things:
        n = np.cross(t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]); n = n / np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]; f = n @ o; n = np.where(f[:, None] < 0, -n, n)
        sh = .38 + .62 * np.clip(n @ lit, 0, 1); q = np.stack([(t @ r - a0) * s + ox, (b1 - t @ u) * s + oy, -(t @ o)], -1); T.append(q); C.append(np.array(c, float)[None] * sh[:, None] * np.where(f < 0, .55, 1)[:, None])
    T = np.ascontiguousarray(np.concatenate(T), np.float32); C = np.ascontiguousarray(np.concatenate(C), np.float32); W, H = w * ss, h * ss
    out = np.empty((H, W, 3), np.float32); out[:] = back; z = np.full((H, W), 1e9, np.float32); p = lambda q: q.ctypes.data_as(ctypes.POINTER(ctypes.c_float))
    L(len(T), p(T), p(C), W, H, p(out), p(z)); return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)
