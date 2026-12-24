import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..', 'tool')]
import bake, build, things, wally; from stuff import *; bake.begin(); tot = 0
tri = lambda o: sum(len(p.vertices) - 2 for p in o.data.polygons)
for n in build.SETS['1'] + build.SETS['2']:
    if n == 'Wally': a, b, g = wally.build(build.WALLY_AT, build.CORD); ob = a + b + g
    else: ob = things.ALL[n]()['objects']
    t = sum(map(tri, ob)); tot += t; print(n, t, sorted(((tri(o), o.name) for o in ob), reverse=True)[:7])
print(tot)
