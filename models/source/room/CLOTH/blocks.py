"""blocks.py: the parts of a dumped moment as triangles, without the pieces that are made here"""
import json, numpy as np
MINE = ('Couch', 'Throw', 'Fringe', 'Pillow', 'Button', 'Armchair', 'Tape', 'Rug', 'Floor Cushion', 'Curtain', 'Coat', 'Sleeve', 'Scarf', 'Boot', 'Door Mat')
AWAY = ('Bead', 'Drop', 'Pane', 'Sash Pane', 'Globe', 'Crack')
def shapes():
    h = .5; q = lambda P, F: (np.array(P, float), np.array(F))
    def fix(P, F):
        P = np.array(P, float); o = []
        for f in F:
            for i in range(1, len(f) - 1): t = [f[0], f[i], f[i + 1]]; n = np.cross(P[t[1]] - P[t[0]], P[t[2]] - P[t[0]]); o.append(t if n @ P[t].mean(0) >= 0 else t[::-1])
        return P, np.array(o)
    cube = fix([(x, y, z) for x in (-h, h) for y in (-h, h) for z in (-h, h)], [(0, 1, 3, 2), (4, 5, 7, 6), (0, 1, 5, 4), (2, 3, 7, 6), (0, 2, 6, 4), (1, 3, 7, 5)]); n, m = 20, 12; v = []; f = []
    for i in range(m + 1):
        for j in range(n): a, b = np.pi * i / m, 2 * np.pi * j / n; v.append((h * np.sin(a) * np.cos(b), h * np.cos(a), h * np.sin(a) * np.sin(b)))
    for i in range(m):
        for j in range(n): k = (j + 1) % n; f.append((i * n + j, i * n + k, (i + 1) * n + k, (i + 1) * n + j))
    ball = fix(v, f); n = 24; v = [(s, h * np.cos(2 * np.pi * j / n), h * np.sin(2 * np.pi * j / n)) for s in (-h, h) for j in range(n)]; tube = fix(v, [tuple(range(n)), tuple(range(n, 2 * n))] + [(j, (j + 1) % n, n + (j + 1) % n, n + j) for j in range(n)])
    wedge = fix([(-h, -h, -h), (h, -h, -h), (-h, -h, h), (h, -h, h), (-h, h, h), (h, h, h)], [(0, 1, 3, 2), (2, 3, 5, 4), (0, 1, 5, 4), (0, 2, 4), (1, 3, 5)]); corner = fix([(-h, -h, -h), (h, -h, -h), (-h, -h, h), (h, -h, h), (h, h, -h)], [(0, 1, 3, 2), (0, 1, 4), (1, 3, 4), (0, 2, 4), (2, 3, 4)]); return [cube, ball, tube, wedge, corner]
def mine(n): return any(n == m or n.startswith(m + ' ') for m in MINE)
def load(fn, drop=lambda n: mine(n) or n in AWAY):
    d = json.load(open(fn)); S = shapes(); P, C, N, E = [], [], [], []
    for p in d['parts']:
        if drop(p['n']) or p['a'] > .5: continue
        c = np.array(p['cf']); R = c[3:12].reshape(3, 3); at = c[:3] - (0, 4000, 0)
        if np.abs(at).max() > 60: continue
        V, F = S[p['k']]; v = V * np.maximum(p['s'], .004); T = v[F]; n = np.cross(T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]); l = np.linalg.norm(n, axis=1, keepdims=True); T, n, l = T[l[:, 0] > 1e-12], n[l[:, 0] > 1e-12], l[l[:, 0] > 1e-12]; n = np.repeat((n / l)[:, None], 3, 1)
        if p['k'] == 1: n = T / np.maximum(np.array(p['s']) ** 2, 1e-6); n /= np.linalg.norm(n, axis=-1, keepdims=True)
        elif p['k'] == 2: side = np.abs(n[..., 0]) < .5; m = T * (0, 1, 1); m /= np.maximum(np.linalg.norm(m, axis=-1, keepdims=True), 1e-9); n = np.where(side[..., None], m, n)
        while max(p['s']) > 4 and np.linalg.norm(T[:, 0] - T[:, 1], axis=1).max() > 2.5 and len(T) < 6000:      # big ones in small pieces, for the near end of the picture
            m = [(T[:, i] + T[:, (i + 1) % 3]) / 2 for i in range(3)]; mn = [(n[:, i] + n[:, (i + 1) % 3]) / 2 for i in range(3)]; T, n = (np.concatenate([np.stack(k, 1) for k in ((X[:, 0], a[0], a[2]), (a[0], X[:, 1], a[1]), (a[2], a[1], X[:, 2]), (a[0], a[1], a[2]))]) for X, a in ((T, m), (n, mn)))
        P.append(T @ R.T + at); N.append(n @ R.T); C.append(np.tile(np.array(p['c'], float), (len(T), 1))); E.append(np.full(len(T), bool(p['neon'])))
    return d, np.concatenate(P), np.concatenate(N), np.concatenate(C), np.concatenate(E)
