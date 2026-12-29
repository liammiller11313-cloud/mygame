"""the measuring tour against houses whose every door and window is known (test/truth.json)"""
import json, sys, os, math; H = os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0, H+'..'); import tour
T = json.load(open(H+'truth.json')); T = [dict(q, name=k) for k, v in T.items() for q in v]; ok = bad = 0; seen = {}
for m in ('Zombieville', 'Clinton', 'Crossroads'): seen[m] = tour.tour(H+f'tmp/{m}.json')['buildings']
for t in T:
    b = min((b for v in seen.values() for b in v if b['name'] == t['name']), key=lambda b: math.dist((b['center'][0], b['center'][2]), (t['x'], t['z'])), default=None)
    if not b or math.dist((b['center'][0], b['center'][2]), (t['x'], t['z'])) > 14: print('NOT FOUND', t); bad += 1; continue
    f = b['floors']; got = (len(f), sum(len(x['doors']) for x in f), sum(x['windows'] for x in f)); want = (t['floors'], t['doors'], t['windows']); a = (t['w']-2)*(t['d']-2); area = f[0]['area']/a; g = got == want and .9 < area < 1.06; ok += g; bad += not g
    if not g: print(t['name'], (t['x'], t['z']), 'floors, doors, windows: got', got, 'want', want, 'area', round(area, 2), 'turned', b['yaw'])
print(ok, 'right,', bad, 'wrong')
