"""All pieces put together as the game will: is anything seen from behind, does anything stand where it should not, do the measures hold? Writes final/HELI_check.txt."""
import sys, os, json, math; HERE = os.path.dirname(os.path.abspath(__file__)); os.chdir(HERE); sys.path[:0] = [HERE, os.path.join(HERE, '../../film71/blend/tool')]
import bake; bake.begin(2)
from geo import *
lines, bad = [], 0
def tell(t, wrong=False):
    global bad; bad += wrong; lines.append(('! ' if wrong else '  ') + t); print(lines[-1], flush=True)
for n in ('HELI1', 'HELI2'): lines += [l.rstrip() for l in open('final/%s_check.txt' % n) if 'seen from behind' not in l and 'faults' not in l and 'nothing wrong' not in l]; bad += sum(l.startswith('!') and 'seen from behind' not in l for l in open('final/%s_check.txt' % n)); print(*[l for l in lines if l.startswith('!')], sep='\n')
place = {'HC_MainRotor': move(0, 13.6, .4), 'HC_TailRotor': move(-.62, 12.2, 24) @ rot((0, 0, 1), 90), 'HC_Searchlight': move(0, 2.45, -9.95) @ rot((1, 0, 0), -25)}; own = {}; VV, FF, who, off = [], [], [], 0
files = ['final/HELI1.glb', 'final/HELI2.glb'] + (['../CABIN/final/CABIN1.glb'] if os.path.exists('../CABIN/final/CABIN1.glb') else [])
for f in files:
    for o in bake.read(f):
        n = o.name.split('.')[0]; v, t, _ = bake._arrays(o); g = v[:, (0, 2, 1)] * (1, 1, -1)
        if n in place: M = place[n]; g = g @ M[:3, :3].T + M[:3, 3]
        own[n] = g
        if n != 'HC_Glass': VV.append(g); FF.append(t + off); who += [n] * len(t); off += len(g)
P, F = np.concatenate(VV), np.concatenate(FF); T_ = BVHTree.FromPolygons([Vector(p) for p in P], F.tolist(), all_triangles=True); N = np.cross(P[F[:, 1]] - P[F[:, 0]], P[F[:, 2]] - P[F[:, 0]]); ln = np.linalg.norm(N, axis=1); r = np.random.default_rng(5); back, hits = {}, {}
eyes = [V(-11.05, 10.5, 6.15), V(-13.6, 5.5, 8.2), V(-17.6, 4, 8.15), V(-6.6, 6.2, 1), V(-6.6, 5, -3), V(-20, 3, -20), V(0, 2, -30), V(15, 1, -20)]
for i in range(60000):
    if i % 3 == 0: e = eyes[i // 3 % len(eyes)]
    else: a, z = r.uniform(0, 2 * math.pi), r.uniform(-.8, 1); q = math.sqrt(1 - z * z); e = V(0, 7, 5) + (17 if i % 3 == 1 else 40) * V(q * math.cos(a), z, q * math.sin(a) * 1.7)
    to = V(r.uniform(-4, 4), r.uniform(0, 14.5), r.uniform(-13, 26)); d = unit(to - e); p, _, j, _ = T_.ray_cast(Vector(e), Vector(d))
    if j is None: continue
    hits[who[j]] = hits.get(who[j], 0) + 1
    if ln[j] > 1e-12 and np.dot(N[j], d) > .03 * ln[j]: back.setdefault(who[j], {}).setdefault(j, (tuple(round(x, 2) for x in p), tuple(round(float(x), 1) for x in e)))
for n in sorted(hits):
    b = back.get(n, {})
    if b: tell('%s: %d faces seen from behind of %d looked at, e.g. %s' % (n, len(b), hits[n], list(b.values())[:4]), len(b) > 3 and n[3:] not in ('Cabin', 'Seats', 'Cockpit', 'Panel', 'Kit'))
tell('looked at the whole helicopter from 60,000 lines: %d pieces, %s' % (len(hits), 'nothing seen from behind' if not back else 'see above'))
def near(t, a, b, tol=.011): tell('%s: %.3f (block one: %.3f)' % (t, a, b), abs(a - b) > tol)
H, S_, B_, D, MR, TR = (own['HC_' + k] for k in ('Hull', 'Skids', 'Boom', 'DoorSlid', 'MainRotor', 'TailRotor'))
near("skids' underside", S_[:, 1].min(), 0.); near('nose (pitot tips)', H[:, 2].min(), -13.11, .03); near("tail rotor's top", TR[:, 1].max(), 14.6, .03); near("main rotor's lowest point", MR[:, 1].min(), 12.51, .03); near("main rotor's reach", np.hypot(MR[:, 0], MR[:, 2] - .4).max(), 19.7, .03); near("fin's end", B_[:, 2].max(), 25.783, .06)
e = H[(abs(H[:, 0] + 3.4) < .003) & (H[:, 2] > -3.56) & (H[:, 2] < 2)]; near("door: front jamb", e[:, 2].min(), -3.5); near('door: aft jamb', e[:, 2].max(), 1.8); near('door: sill', e[:, 1].min(), 3.5); near('door: lintel', e[:, 1].max(), 8.4)
if 'HC_Cabin' in own:
    for n in ('HC_Cabin', 'HC_Seats', 'HC_Cockpit', 'HC_Panel', 'HC_Kit'):
        if n in own: c = own[n]; m = (c[:, 0] < -3.415); tell('%s: %d corners beyond x = -3.40 (the hull\'s side), %d through the hull' % (n, m.sum(), sum(bool(abs(p[0]) > 3.46 or p[1] > 9.45) for p in c)) + (', farthest %s' % c[c[:, 0].argmin()].round(3).tolist() if m.any() else ''), m.sum() > 0)
tell('HELI: %s' % ('nothing wrong' if not bad else '%d faults' % bad)); open('final/HELI_check.txt', 'w').write('\n'.join(lines) + '\n')
