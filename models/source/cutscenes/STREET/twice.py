"""Where a texel belongs to two places of one piece: by place on the piece."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + '/tool']
import bpy, bake, numpy as np
bake.begin(); 
for o in bake.read(sys.argv[1]):
    v, f, u = bake._arrays(o); key = np.round(u.reshape(len(u), -1) * 262144).astype(np.int64); _, first = np.unique(key, axis=0, return_index=True); N = 1024; own = np.full((N, N), -1); out = {}
    for t in first:
        P = u[t] * N; a, b, c = P; x0, y0 = np.floor(P.min(0) - .5).astype(int); x1, y1 = np.ceil(P.max(0) + .5).astype(int); X, Y = np.meshgrid(np.arange(x0, x1) + .5, np.arange(y0, y1) + .5); d = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
        if abs(d) < 1e-9: continue
        p = ((X - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (Y - a[1])) / d; q = ((b[0] - a[0]) * (Y - a[1]) - (X - a[0]) * (b[1] - a[1])) / d; i = (p > 1e-3) & (q > 1e-3) & (p + q < .999); s = own[max(y0, 0):y1, max(x0, 0):x1]
        if s.shape != i.shape: continue
        for r in s[i & (s >= 0)]: k = tuple(np.round(v[f[t]].mean(0)[[0, 2, 1]] * (1, 1, -1), 1)); w = tuple(np.round(v[f[r]].mean(0)[[0, 2, 1]] * (1, 1, -1), 1)); out[k, w] = out.get((k, w), 0) + 1
        s[i] = t
    if out: print(o.name, sum(out.values())); [print('   ', n, *k) for k, n in sorted(out.items(), key=lambda x: -x[1])[:9]]
