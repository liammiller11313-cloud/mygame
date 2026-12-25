"""A cloth pushed together by hands: numpy only. It lies flat, a few places on it are drawn toward each other, and the cloth between them finds room for itself."""
import os, math
import numpy as np
H = os.path.dirname(os.path.abspath(__file__))
S = lambda x, a, b: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
def crumpled(n=26, wide=1.34, deep=1.12, steps=700, seed=9, thick=.030):
    keep = os.path.join(H, 'work', 'rag_%d_%d.npz' % (n, seed))
    if os.path.exists(keep): d = np.load(keep); return d['V'], d['F'].tolist(), d['U']
    N = n * n; rng = np.random.default_rng(seed); g = np.linspace(-.5, .5, n); X, Z = np.meshgrid(g * wide, g * deep, indexing='ij'); idx = np.arange(N).reshape(n, n); E = []
    P = np.stack([X, .012 + .03 * np.sin(7 * X + 3 * Z) ** 2 + .03 * np.sin(5 * Z - 4 * X + 1) ** 2, Z], -1).reshape(-1, 3) + rng.normal(0, .004, (N, 3)); P0 = P.copy(); Q = P.copy()
    for di, dj, s in ((1, 0, 1.), (0, 1, 1.), (1, 1, .5), (1, -1, .5), (2, 0, .22), (0, 2, .22)):
        i, j = np.meshgrid(np.arange(n), np.arange(n), indexing='ij'); ok = (i + di < n) & (j + dj < n) & (j + dj >= 0); A, B = idx[i[ok], j[ok]], idx[i[ok] + di, j[ok] + dj]; L = np.hypot((X.reshape(-1)[A] - X.reshape(-1)[B]), (Z.reshape(-1)[A] - Z.reshape(-1)[B])); E.append((A, B, L, s))
    deg = np.zeros(N)
    for A, B, L, s in E: np.add.at(deg, A, s); np.add.at(deg, B, s)
    grid = np.stack(np.meshgrid(np.arange(n), np.arange(n), indexing='ij'), -1).reshape(-1, 2)
    # where it is held (0..1 on the cloth) and where that goes
    hold = [((.02, .04), (-.47, -.36)), ((.98, .06), (.42, -.40)), ((.97, .95), (.50, .30)), ((.05, .97), (-.40, .42)), ((.50, .03), (.02, -.30)), ((.52, .97), (.10, .36)), ((.03, .52), (-.40, .05)), ((.97, .50), (.36, -.02)), ((.36, .40), (-.11, -.05)), ((.64, .60), (.12, .08)), ((.42, .68), (-.08, .13)), ((.68, .30), (.12, -.10))]
    HI = np.array([idx[int(round(a * (n - 1))), int(round(b * (n - 1)))] for (a, b), _ in hold]); HT = np.array([t for _, t in hold])
    for t in range(steps):
        v = (P - Q) * .94; Q = P.copy(); P = P + v; P[:, 1] -= .00025; k = float(S(t, 0, steps * .6)); W = np.ones(N)
        for _ in range(8):
            D = np.zeros_like(P)
            for A, B, L, s in E: d = P[B] - P[A]; l = np.linalg.norm(d, axis=1); c = (d * ((l - L) / np.maximum(l, 1e-9) * .5 * s)[:, None]); np.add.at(D, A, c); np.add.at(D, B, -c)
            P = P + D / deg[:, None] * 1.4
            P[HI][:, [0, 2]]; tgt = P0[HI][:, [0, 2]] * (1 - k) + HT * k; P[HI, 0] = tgt[:, 0]; P[HI, 2] = tgt[:, 1]; P[:, 1] = np.maximum(P[:, 1], .010)
        if t % 2 == 0:
            d = P[:, None] - P[None]; l2 = (d * d).sum(-1); I, J = np.nonzero(np.triu((l2 < thick ** 2) & (np.abs(grid[:, None] - grid[None]).max(-1) > 1)))
            if len(I): e = d[I, J]; l = np.sqrt(l2[I, J]) + 1e-9; c = e * ((thick - l) / l * .45)[:, None]; m = np.zeros(N); np.add.at(m, I, 1); np.add.at(m, J, 1); D = np.zeros_like(P); np.add.at(D, I, c); np.add.at(D, J, -c); P += D / np.maximum(m, 1)[:, None] * 1.4
    # a little smoother, so that no net shows
    G = P.reshape(n, n, 3).copy()
    for _ in range(2):
        K = G.copy(); K[1:-1, 1:-1] = G[1:-1, 1:-1] * .6 + .1 * (G[:-2, 1:-1] + G[2:, 1:-1] + G[1:-1, :-2] + G[1:-1, 2:]); G = K
    P = G.reshape(-1, 3); P[:, 1] = np.maximum(P[:, 1], .008); P[:, [0, 2]] -= (P[:, [0, 2]].max(0) + P[:, [0, 2]].min(0)) / 2; F = []
    for i in range(n - 1):
        for j in range(n - 1):
            q = [idx[i, j], idx[i, j + 1], idx[i + 1, j + 1], idx[i + 1, j]]; a, b = np.linalg.norm(P[q[0]] - P[q[2]]), np.linalg.norm(P[q[1]] - P[q[3]]); F += [[int(q[0]), int(q[1]), int(q[2])], [int(q[0]), int(q[2]), int(q[3])]] if a < b else [[int(q[0]), int(q[1]), int(q[3])], [int(q[1]), int(q[2]), int(q[3])]]
    U = np.stack([X.reshape(-1) / wide + .5, Z.reshape(-1) / deep + .5], 1); np.savez(keep, V=P, F=np.array(F), U=U); f = np.array(F); nn = np.cross(P[f[:, 1]] - P[f[:, 0]], P[f[:, 2]] - P[f[:, 0]]); print('rag', P.min(0), P.max(0), 'turned over', (nn[:, 1] < 0).sum(), 'of', len(f)); return P, F, U
if __name__ == '__main__': crumpled()
