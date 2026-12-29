"""tour.py: the measuring tour. What a map's list says that later work needs, in words and as a table.

  python3 -I tour.py out/Zombieville.json [out/Zombieville_tour]      writes .md (to read) and .json (to build with)
  python3 -I tour.py 4-volt-lines.txt                                 the tester's measured building, the same way

A building is what touches. It is looked at from above on a grid of one stud: where its floors are and how much
room is over them, what is wall, which gaps in the walls lead outside (doors), which only let light in (windows),
whether one can walk up from floor to floor. Nothing is guessed from names but the panes of glass.
"""
import json, math, re, sys, os
import numpy as np
HEAD = 5.0      # studs of air a body needs over a floor
STEP = 2.3      # studs a body climbs at once
GAP = 14        # a gap in a wall is a door up to this wide; what is wider is an open side
PANE = re.compile(r'window|glass|pane', re.I)

def load(f):
    if f.endswith('.txt'): return volt(f)
    d = json.load(open(f)); up = []
    for n in d['nodes']: up.append((up[n['up']] if n['up'] >= 0 else [])+[n['name']])
    P = []
    for p in d['parts']: p['path'] = (up[p['up']] if p['up'] >= 0 else [])+[p['name']]; P.append(p)
    return d, P
def volt(f):
    "P1|B|10 10 11|x y z|turn in degrees|transparency|solid|L|name, as the tester's script writes them"
    P = []
    for l in open(f, encoding='utf8'):
        m = re.match(r'VOLT\d+ P\d+\|(\w)\|([^|]+)\|([^|]+)\|([^|]+)\|([^|]+)\|(\w+)\|([^|]*)\|(.*)', l.strip())
        if not m: continue
        s, p, a = ([float(v) for v in m.group(i).split()] for i in (2, 3, 4)); x, y, z = (math.radians(v) for v in a); cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
        Rx, Ry, Rz = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]), np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]), np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
        P.append(dict(name=m.group(8), path=['VOLT', m.group(8)], cls=m.group(1), **{'class': 'Part'}, shape={'B': 'Block', 'W': 'Wedge', 'U': 'Union', 'M': 'Mesh', 'T': 'Truss'}.get(m.group(1), 'Block'), size=s, pos=p, rot=(Ry@Rx@Rz).ravel().tolist(), tr=float(m.group(5)), collide=m.group(6) == 'solid', mat='?', color=[0, 0, 0]))
    return dict(file=os.path.basename(f), parts=P, nodes=[], geoms=[], classes={}, notes=[], sounds=[], roots=['VOLT'], format='tester', bytes=os.path.getsize(f)), P

class Solids:
    def __init__(s, P):
        s.P = P; s.pos = np.array([p['pos'] for p in P], float); s.rot = np.array([p['rot'] for p in P], float).reshape(-1, 3, 3); s.size = np.array([p['size'] for p in P], float)
        for i, p in enumerate(P):
            m = p.get('mesh')
            if m and m['type'] != 'FileMesh': s.size[i] = s.size[i]   # a mesh in a part changes its look, not what one bumps into
            if p['shape'] == 'Ball': s.size[i] = s.size[i].min()
        e = np.einsum('nij,nj->ni', np.abs(s.rot), s.size)/2; s.lo, s.hi = s.pos-e, s.pos+e
        s.pane = np.array([bool(PANE.search(p['name']) or p['mat'] == 'Glass' or (.02 < p.get('tr', 0) < .95 and min(p['size']) < 1.5)) and sorted(p['size'])[0] < 2.1 and p['shape'] in ('Block', 'Mesh', 'Union') for p in P]); s.solid = np.array([p.get('collide', True) is not False and p['shape'] != 'Negative' for p in P])
def buildings(S, y):
    "what touches, above the ground"
    A = (S.hi[:, 0]-S.lo[:, 0])*(S.hi[:, 2]-S.lo[:, 2]); I = np.where((S.hi[:, 1] > y+1.2) & (np.array([p.get('tr', 0) < .95 for p in S.P])))[0]; W = max(np.ptp(np.r_[S.lo[:, 0], S.hi[:, 0]]), np.ptp(np.r_[S.lo[:, 2], S.hi[:, 2]])); I = np.array([i for i in I if not (S.hi[i, 1] < y+4 and A[i] > .1*W*W)], int); I = I[np.argsort(S.lo[I, 0])]; lo, hi = S.lo[I]-.06, S.hi[I]+.06; f = list(range(len(I)))
    def root(a):
        while f[a] != a: f[a] = f[f[a]]; a = f[a]
        return a
    for i in range(len(I)):
        j = np.searchsorted(lo[:, 0], hi[i, 0]); q = np.where((lo[i+1:j, 2] <= hi[i, 2]) & (hi[i+1:j, 2] >= lo[i, 2]) & (lo[i+1:j, 1] <= hi[i, 1]) & (hi[i+1:j, 1] >= lo[i, 1]))[0]
        for b in q: a, b = root(i), root(int(b)+i+1); f[max(a, b)] = min(a, b)
    g = {}
    for i in range(len(I)): g.setdefault(root(i), []).append(int(I[i]))
    return [np.array(v) for v in g.values()]
def runs(mask):
    "the pieces a mask falls into (4 neighbors): a map of numbers from 1, and how many"
    L = np.zeros(mask.shape, int); n = 0
    for a, b in zip(*np.where(mask)):
        if L[a, b]: continue
        n += 1; L[a, b] = n; t = [(a, b)]
        while t:
            u, v = t.pop()
            for p, q in ((u+1, v), (u-1, v), (u, v+1), (u, v-1)):
                if 0 <= p < mask.shape[0] and 0 <= q < mask.shape[1] and mask[p, q] and not L[p, q]: L[p, q] = n; t.append((p, q))
    return L, n
def look(S, I, y):
    "one building: which way it stands, its floors, rooms, doors, windows, stairs"
    w = np.zeros(90)    # the way most of its walls run
    for i in I:
        if S.P[i]['shape'] == 'Block' and max(S.size[i]) > 4:
            for k in range(3):
                a = S.rot[i][:, k]
                if abs(a[1]) < .02: w[int(round(math.degrees(math.atan2(a[2], a[0])))) % 90] += S.size[i][k]
    yaw = math.radians(float(w.argmax())); 
    # finer than a degree: the mean of what is near that way
    dev = tot = 0.
    for i in I:
        if S.P[i]['shape'] == 'Block' and max(S.size[i]) > 4:
            for k in range(3):
                a = S.rot[i][:, k]
                if abs(a[1]) < .02:
                    q = (math.degrees(math.atan2(a[2], a[0]))-math.degrees(yaw)+45) % 90-45
                    if abs(q) < 1.6: dev += q*S.size[i][k]; tot += S.size[i][k]
    yaw += math.radians(dev/tot) if tot else 0
    c, s = math.cos(yaw), math.sin(yaw); T = np.array([[c, 0, s], [0, 1, 0], [-s, 0, c]]); own = I; q = S.pos[I]@T.T; e = np.einsum('nij,nj->ni', np.abs(T@S.rot[I]), S.size[I])/2; m0, m1 = (q-e).min(0), (q+e).max(0)
    # everything that lies in the same place counts, not only what touches: a floor, a path, a tree in front of the door
    a, b = S.lo[I].min(0)-3, S.hi[I].max(0)+3; I = np.where((S.hi > a).all(1) & (S.lo < b).all(1) | ((S.hi[:, [0, 2]] > a[[0, 2]]).all(1) & (S.lo[:, [0, 2]] < b[[0, 2]]).all(1) & (np.abs(S.hi[:, 1]-y) < 4)))[0]; pos = S.pos[I]@T.T; rot = T@S.rot[I]; size = S.size[I]; ext = np.einsum('nij,nj->ni', np.abs(rot), size)/2; lo, hi = pos-ext, pos+ext
    a0 = np.floor(m0[[0, 2]])-3; n = (np.ceil(m1[[0, 2]])-a0+3).astype(int)
    if n.max() > 900: return None
    X = a0[0]+.5+np.arange(n[0]); Z = a0[1]+.5+np.arange(n[1]); cols = {}; pane = np.zeros(n, bool); panes = []
    base = [(-1e3, y)]
    for q, i in enumerate(I):
        if S.pane[i]: panes.append(q); continue
        if not S.solid[i]: continue
        x0, x1 = np.searchsorted(X, lo[q, 0]+.02), np.searchsorted(X, hi[q, 0]-.02); z0, z1 = np.searchsorted(Z, lo[q, 2]+.02), np.searchsorted(Z, hi[q, 2]-.02)
        if x1 <= x0 or z1 <= z0: continue
        R = rot[q]; up = np.abs(R[1]); box = up.max() > .9999
        gx, gz = np.meshgrid(X[x0:x1]-pos[q, 0], Z[z0:z1]-pos[q, 2], indexing='ij'); lowy, topy = np.full(gx.shape, -1e9), np.full(gx.shape, 1e9)
        # the upright line through each column against the part's own three pairs of sides
        for k in range(3):
            d = R[1, k]; o = gx*R[0, k]+gz*R[2, k]; h = size[q, k]/2
            if abs(d) < 1e-4: bad = np.abs(o) > h; lowy[bad], topy[bad] = 1, -1
            else: u, v = (-h-o)/d, (h-o)/d; lowy = np.maximum(lowy, np.minimum(u, v)); topy = np.minimum(topy, np.maximum(u, v))
        if S.P[i]['shape'] == 'Wedge':    # under its slope only: local y <= local z * height / depth
            sy, sz = size[q, 1], size[q, 2]; nr = np.array([0, 1/sy, -1/sz]); d = R[1]@nr; o = gx*(R[0]@nr)+gz*(R[2]@nr)
            if abs(d) > 1e-5:
                t = -o/d
                if d > 0: topy = np.minimum(topy, t)
                else: lowy = np.maximum(lowy, t)
        elif S.P[i]['shape'] in ('Ball',): r = size[q, 0]/2; h = np.sqrt(np.maximum(r*r-gx**2-gz**2, 0)); lowy, topy = np.where(h > 0, -h, 1), np.where(h > 0, h, -1)
        for u, v in zip(*np.where(topy > lowy)): cols.setdefault((x0+u, z0+v), []).append((lowy[u, v]+pos[q, 1], topy[u, v]+pos[q, 1]))
    tops = {}; free = {}
    for u in range(n[0]):
        for v in range(n[1]):
            L = sorted(base+cols.get((u, v), [])); M = [list(L[0])]
            for a, b in L[1:]:
                if a <= M[-1][1]+.35: M[-1][1] = max(M[-1][1], b)
                else: M.append([a, b])
            tops[u, v] = [(M[i][1], (M[i+1][0] if i+1 < len(M) else 1e3)-M[i][1]) for i in range(len(M))]
    # floors: heights at which there is much to stand on with something over one's head
    H = {}
    for t in tops.values():
        for h, a in t:
            if a >= HEAD and a < 60: H[round(h*2)/2] = H.get(round(h*2)/2, 0)+1
    F = []; foot = (m1[0]-m0[0])*(m1[2]-m0[2])
    for h, c_ in sorted(H.items(), key=lambda k: -k[1]):
        near = sum(v for k, v in H.items() if abs(k-h) <= .6)
        if near >= max(60, .06*foot) and all(abs(h-g) > 3 for g in F): F.append(h)
    F.sort(); out = dict(floors=[], yaw=round(-math.degrees(yaw) % 90, 1)); world = T.T
    def place(u, v, h): p = world@np.array([X[0]+u, h, Z[0]+v]); return [round(float(q), 1) for q in p]
    cover = {}
    for f in F:
        stand = np.full(n, False); wall = np.zeros(n, bool); room = np.zeros(n); level = np.full(n, np.nan); sill = np.zeros(n, bool); void = np.zeros(n, bool)
        for (u, v), t in tops.items():
            best = min(t, key=lambda q: abs(q[0]-f) if q[1] >= HEAD else 1e6+abs(q[0]-f))
            if best[1] >= HEAD and abs(best[0]-f) <= 1.3: stand[u, v] = True; room[u, v] = best[1]; level[u, v] = best[0]
            elif all(h+a > f+HEAD and h < f+.8 or h+a < f+.8 or h > f+HEAD for h, a in t) and any(h < f+.8 and h+a > f+HEAD for h, a in t): void[u, v] = True    # nothing there at all: the air outside an upper floor
            else:
                wall[u, v] = True    # a sill: something to look over but not to walk over, with air above it
                if any(1.4 < h-f < 6.5 and a >= 1.9 and h+a < f+16 for h, a in t): sill[u, v] = True
        roof = stand & (room < 60); gap = np.zeros(n, bool)
        # gaps: short ways through a wall. For each row the stretches between two walls; a stretch that keeps its ends for at most 4 rows is a gap
        for ax in (0, 1):
            Wm = wall if ax == 0 else wall.T; G = np.zeros(Wm.shape, bool); live = {}
            def close(k, r): 
                if r-live[k] <= 4: G[live[k]:r, k[0]:k[1]] = True
            for r in range(Wm.shape[0]+1):
                now = set()
                if r < Wm.shape[0]:
                    e = np.flatnonzero(Wm[r]); 
                    for a, b in zip(e, e[1:]):
                        if 2 <= b-a-1 <= GAP: now.add((int(a)+1, int(b)))
                for k in [k for k in live if k not in now]: close(k, r); del live[k]
                for k in now: live.setdefault(k, r)
            gap |= (G if ax == 0 else G.T) & (stand | void)
        # outside is what is reached from the edge of the grid without going through a gap; inside is the rest
        O, m = runs((stand | void) & ~gap); edge = set(O[0])|set(O[-1])|set(O[:, 0])|set(O[:, -1]); edge.discard(0); big = [k for k in range(1, m+1) if (O == k).sum() >= 12]; outside = np.isin(O, list(edge)); openly = {k for k in big if k not in edge and (roof & (O == k)).sum() < .5*(O == k).sum()}; rooms = [k for k in big if k not in edge and k not in openly]; inside = np.isin(O, rooms); cover[f] = inside
        g, m = runs(gap); doors, inner = [], 0
        for k in range(1, m+1):
            q = g == k; a, b = np.where(q); near = np.zeros(n, bool); near[max(a.min()-1, 0):a.max()+2, max(b.min()-1, 0):b.max()+2] = True; r = {int(v) for v in np.unique(O[near & (O > 0)])}; r = {v for v in r if v in big or v in edge}
            if len(r) < 2: continue
            if any(v in edge or v in openly for v in r) and any(v in rooms for v in r): wd = max(np.ptp(a), np.ptp(b))+1; drop = void[near & np.isin(O, list(edge))].mean() > .5 if (near & np.isin(O, list(edge))).any() else False; doors.append(dict(at=place(a.mean(), b.mean(), f), wide=int(wd), high=round(float(min(np.median(room[q]), 99)), 1), drop=bool(drop), glass=bool(any(lo[p, 0] < X[a.max()]+.5 and hi[p, 0] > X[a.min()]-.5 and lo[p, 2] < Z[b.max()]+.5 and hi[p, 2] > Z[b.min()]-.5 and lo[p, 1] < f+4 and hi[p, 1] > f+1 for p in panes))))
            else: inner += 1
        # windows: a sill with air over it, between inside and outside
        grow = lambda M, k: np.logical_or.reduce([np.roll(np.roll(M, a, 0), b, 1) for a in range(-k, k+1) for b in range(-k, k+1)]); s_, m = runs(sill & grow(inside, 7) & grow(outside | np.isin(O, list(openly)), 2)); win = 0
        for k in range(1, m+1):
            q = np.where(s_ == k); 
            if max(np.ptp(q[0]), np.ptp(q[1])) >= 1: win += 1
        glazed = sum(1 for p in panes if lo[p, 1] < f+9 and hi[p, 1] > f+1.5 and max(hi[p]-lo[p]) > 2)
        a = int(inside.sum())
        if a < 40 or wall.sum() < 12: continue
        out['floors'].append(dict(height=round(f, 1), over_ground=round(f-y, 1), area=a, ceiling=round(float(np.median(room[inside])), 1), rooms=sorted((int((O == k).sum()) for k in rooms), reverse=True)[:30], doors=doors, inner_doors=inner, windows=win, panes=glazed))
    if sum(f['area'] for f in out['floors']) < 110: return None
    # stairs: from the ground outside, over steps a body can climb, how high does one come?
    seen = {}; todo = []
    for (u, v), t in tops.items():
        if (u in (0, n[0]-1) or v in (0, n[1]-1)):
            for i, (h, a) in enumerate(t):
                if a >= HEAD and abs(h-y) < 1: seen[u, v, i] = 1; todo.append((u, v, i))
    if not todo:
        # nothing but this building was measured: begin where its lowest floor is
        f = out['floors'][0]['height']; todo = [(u, v, i) for (u, v), t in tops.items() for i, (h, a) in enumerate(t) if a >= HEAD and abs(h-f) < .6]; seen = {k: 1 for k in todo}
    while todo:
        u, v, i = todo.pop(); h, a = tops[u, v][i]
        for p, q in ((u+1, v), (u-1, v), (u, v+1), (u, v-1)):
            for j, (g_, b) in enumerate(tops.get((p, q), ())):
                if (p, q, j) not in seen and b >= HEAD and -12 < g_-h <= STEP and min(h+a, g_+b)-max(h, g_) >= HEAD-1: seen[p, q, j] = 1; todo.append((p, q, j))
    for F_ in out['floors']: ins = cover[min(cover, key=lambda k: abs(k-F_['height']))]; q = [(u, v) for (u, v, i) in seen if abs(tops[u, v][i][0]-F_['height']) < 1.3 and ins[u, v]]; F_['walk_in'] = len(q) > .15*F_['area']
    mid = world@((m0+m1)/2); d = m1-m0; out.update(center=[round(float(v), 1) for v in mid], size=[round(float(v), 1) for v in d], base=round(float(max(m0[1], y)), 1), top=round(float(m1[1]), 1), parts=len(own)); return out

def ground(S):
    A = (S.hi[:, 0]-S.lo[:, 0])*(S.hi[:, 2]-S.lo[:, 2])*(np.abs(S.rot[:, 1, :]).max(1) > .9995)*np.array([p.get('tr', 0) < .95 for p in S.P]); H = np.round(S.hi[:, 1]*2)/2; T = {float(h): A[H == h].sum() for h in np.unique(H)}; t = max(T.values()); big = sorted(h for h in T if T[h] > .4*t); y = big[0]
    for h in big:
        if h-y < 5: y = h
    # to the hair: the exact top of the largest plate there
    i = np.where((np.abs(S.hi[:, 1]-y) < .6), A, 0).argmax(); return float(S.hi[i, 1])
def tour(f, out=None):
    d, P = load(f); S = Solids(P); y = ground(S); B = []; small = 0
    for I in sorted(buildings(S, y), key=len, reverse=True):
        e = S.hi[I].max(0)-S.lo[I].min(0)
        if len(I) < 5 or min(e[0], e[2]) < 9 or e[1] < 7: small += 1; continue
        b = look(S, I, y)
        if not b: small += 1; continue
        names = {}
        for i in I:
            for n in P[i]['path'][1:-1]: names[n] = names.get(n, 0)+1
        k = [n for n, c in names.items() if c >= .8*len(I)]; b['name'] = k[-1] if k else (max(names, key=names.get) if names else P[I[0]]['name']); b['materials'] = count(S.P[i]['mat'] for i in I); B.append(b)
    B.sort(key=lambda b: -sum(f['area'] for f in b['floors'])); box = [S.lo.min(0).round(1).tolist(), S.hi.max(0).round(1).tolist()]; q = dict(file=d['file'], roots=d['roots'], ground=y, box=box, parts=len(P), kinds=count(p['shape']+(' with '+p['mesh']['type'] if 'mesh' in p else '') for p in P), materials=count(p['mat'] for p in P), variants=count(p['variant'] for p in P if p.get('variant')), classes=d['classes'], buildings=B, other_things=small, notes=d['notes'])
    T = {}
    for p in P:
        for t in p.get('faces', []): T.setdefault((t['kind'], t.get('id', '?'), t['name']), []).append(p['path'][-1])
    q['pictures'] = [dict(kind=k[0], id=k[1], name=k[2], count=len(v), on=v[0]) for k, v in sorted(T.items(), key=lambda t: -len(t[1]))]
    M = {}
    for p in P:
        m = p.get('mesh') or {}; g = p.get('geom') or {}
        if p['shape'] in ('Mesh', 'Union') or m.get('type') == 'FileMesh': M.setdefault((p['shape'] if p['shape'] in ('Mesh', 'Union') else 'special mesh', p.get('meshid') or p.get('assetid') or m.get('id') or '-', 'its picture is in the file' if 'picture' in g else 'its hulls are in the file' if 'hulls' in g else 'its pieces are in the file' if p.get('inner') else 'NO SHAPE IN THE FILE'), []).append(p)
    q['meshes'] = [dict(kind=k[0], id=k[1], shape=k[2], count=len(v), example='.'.join(v[0]['path']), size=v[0]['size'], scale=(v[0].get('mesh') or {}).get('scale')) for k, v in sorted(M.items(), key=lambda t: -len(t[1]))]
    q['tags'] = count(t for p in P for t in p.get('tags', []))+[] if False else count(t for x in P+d['nodes'] for t in x.get('tags', [])); q['attributes'] = count(a for x in P+d['nodes'] for a in x.get('attrs', {})); q['lights'] = count(l['kind'] for p in P for l in p.get('lights', [])); q['words'] = [dict(on='.'.join(p['path']), **t) for p in P for t in p.get('texts', [])][:60]; q['sounds'] = d['sounds']; q['spawns'] = [p['pos'] for p in P if p['class'] == 'SpawnLocation']; q['loose'] = sum(p.get('anchored') is False for p in P)
    # one stacks doubles in old maps: they flicker in the game and cost for nothing
    seen = {}
    for p in P: k = (tuple(np.round(p['pos'], 2)), tuple(np.round(p['size'], 2)), tuple(np.round(p['rot'], 2)), p['shape']); seen[k] = seen.get(k, 0)+1
    q['doubles'] = sum(v-1 for v in seen.values()); q['invisible'] = sum(p.get('tr', 0) >= .95 for p in P)
    if out: json.dump(q, open(out+'.json', 'w'), indent=1); open(out+'.md', 'w').write(words(q))
    return q
def count(x):
    c = {}
    for v in x: c[v] = c.get(v, 0)+1
    return dict(sorted(c.items(), key=lambda k: -k[1]))
def words(q):
    L = lambda c, n=14: ', '.join(f'{k} {v}' for k, v in list(c.items())[:n]) or 'none'; w = q['box']; s = [round(b-a) for a, b in zip(*w)]; o = [f'# {", ".join(q["roots"])} ({q["file"]})', '', f'{q["parts"]} parts in {s[0]} x {s[2]} studs, {s[1]} high. The ground is at y {q["ground"]:g}.', f'Kinds: {L(q["kinds"])}.', f'Materials: {L(q["materials"])}.' + (f' Own materials: {L(q["variants"])}.' if q['variants'] else ''), f'{q["invisible"]} invisible, {q["doubles"]} exact doubles, {q["loose"]} not anchored. Lights: {L(q["lights"])}. Tags: {L(q["tags"])}. Attributes: {L(q["attributes"])}. Spawns: {len(q["spawns"])}. Sounds: {len(q["sounds"])}.']
    if q['notes']: o += ['']+['- '+n for n in q['notes']]
    o += ['', f'## Buildings one can be inside of: {len(q["buildings"])}', '', '| Building | Middle x y z | Size x, height, z | Turned | Floors (over the ground): room, ceiling | Ways in (wide x high) | Inner doors | Windows | Upstairs |', '|---|---|---|---|---|---|---|---|---|']
    for b in q['buildings']:
        f = b['floors']; ds = [d for x in f for d in x['doors']]; up = 'one floor' if len(f) == 1 else 'yes' if all(x['walk_in'] for x in f) else 'only to floor '+str(max([i+1 for i, x in enumerate(f) if x['walk_in']] or [0]))
        o.append(f'| {b["name"]} ({b["parts"]} parts) | {" ".join(f"{v:g}" for v in b["center"])} | {" x ".join(f"{v:g}" for v in b["size"])} | {b["yaw"]:g} | '+'; '.join(f'{x["over_ground"]:g}: {x["area"]}, {x["ceiling"]:g}' for x in f)+' | '+(', '.join(f'{d["wide"]} x {d["high"]:g}'+(' glass' if d['glass'] else '')+(' (a drop)' if d['drop'] else '') for d in ds[:12]) or 'none')+f' | {sum(x["inner_doors"] for x in f)} | {sum(x["windows"] for x in f)} | {up} |')
    o += ['', f'{q["other_things"]} other things that touch nothing (trees, posts, boxes, solid blocks).', '', '## Pictures on parts (only their numbers are in the file, never the pictures)', '']+[f'- {t["kind"]} {t["name"]} {t["id"]}: {t["count"]} times, for example on {t["on"]}' for t in q['pictures'][:40]]+['', '## Meshes and unions', '']+[f'- {m["kind"]} {m["id"]}: {m["count"]} times, {m["shape"]}; {m["example"]}, size {m["size"]}'+(f', scale {m["scale"]}' if m['scale'] else '') for m in q['meshes'][:60]]
    if q['words']: o += ['', '## Words on signs', '']+[f'- {t["on"]}: {t["text"]}' for t in q['words']]
    none = [m for m in q['meshes'] if m['shape'].startswith('NO')]; o += ['', '## What is not in the file', '', f'- The {len(q["pictures"])} pictures: only their numbers are.', f'- The shape of {sum(m["count"] for m in none)} meshes and unions ({len(none)} different ones): only their numbers are. They are drawn as blocks, balls or cones of the right size.' if none else '- No mesh or union is without a shape.', '- Terrain, sky, light and fog of the place, and what the game itself puts on the map while it runs (item pads, light towers, crates).', f'- Scripts: {q["classes"].get("Script", 0)+q["classes"].get("LocalScript", 0)+q["classes"].get("ModuleScript", 0)} in it, not opened.']
    return '\n'.join(o)+'\n'
if __name__ == '__main__':
    f = sys.argv[1]; out = sys.argv[2] if len(sys.argv) > 2 else os.path.splitext(f)[0]+'_tour'
    if os.path.dirname(os.path.abspath(out)).startswith(os.path.dirname(os.path.abspath(f))) and f.endswith('.txt') and len(sys.argv) < 3: out = None
    q = tour(f, out); print(words(q) if '--quiet' not in sys.argv else f'{q["file"]}: {q["parts"]} parts, {len(q["buildings"])} buildings')
