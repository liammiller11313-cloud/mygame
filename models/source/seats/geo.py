"""geo.py: the triangles of every gun, in the game's axes, kept in work/geo.pkl. import geo; geo.G['M4A1']['Body'] is (n, 3, 3).
work/ can be deleted: it is written again out of models/*.glb and models/source/guns (do that when a gun has changed)."""
import json, os, pickle, subprocess, sys, numpy as np
H = os.path.dirname(os.path.abspath(__file__)); W = H + '/work'; os.makedirs(W, exist_ok=True)
if not os.path.exists(W + '/guns.json'): subprocess.run([sys.executable, H + '/guns_table.py'], check=True, stdout=subprocess.DEVNULL)
if not os.path.exists(W + '/ras.so'): subprocess.run(['cc', '-O3', '-shared', '-fPIC', '-o', W + '/ras.so', H + '/ras.c', '-lm'], check=True)
src = open(H + '/guns_table.py').read().rsplit('main()', 1)[0]; ns = {'__file__': H + '/guns_table.py'}; exec(src, ns)
c = W + '/geo.pkl'
if not os.path.exists(c):
    g = {i: {n: p['tri'].astype(np.float32) for n, p in v['pieces'].items()} for i, v in ns['gather']().items()}; pickle.dump(g, open(c, 'wb'))
G = pickle.load(open(c, 'rb')); J = json.load(open(W + '/guns.json'))
