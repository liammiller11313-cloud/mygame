"""STREET1: the cars."""
import os, sys, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [HERE, HERE + '/tool']
import bpy, numpy as np, bake, fine, paints
from mathutils import Matrix
from car import *; from wreck import *
arg = dict(a.split('=') for a in sys.argv[1:] if '=' in a)
bake.begin(2); M = paints.cars(); k = (0, 0, 0); pil = ('paint', BLACK)

def sheet(name, *does, sharp=40, dens=1.):
    """does: (what, how sharp its picture is against the others)."""
    p = Sheet(name)
    for d, w in does: p.dens = w; d(p)
    for i, m in enumerate(p.M):
        if m == 'dark': p.D[i] = min(p.D[i], .3)
    o = p.build(M, sharp); print(name, p.triangles(), flush=True); return o
def place(o, name, m, twin=None):
    n = o.copy(); n.data = o.data.copy(); n.name = name; bpy.context.scene.collection.objects.link(n)
    Q = np.array([[1, 0, 0, 0], [0, 0, -1, 0], [0, 1, 0, 0], [0, 0, 0, 1.]]); n.matrix_world = Matrix((Q @ m @ Q.T).tolist()); n['unwrap'] = 'keep'
    if twin: n['twin'] = twin
    return n
def wheels(o, tag, first, front=None):
    L_, R_ = front or (C(-2.32, HUB, -WHEEL) @ A(0, math.pi, 0), C(2.32, HUB, -WHEEL)); at = [C(2.32, HUB, WHEEL), C(-2.32, HUB, WHEEL) @ A(1.1, 0, 0) @ A(0, math.pi, 0), R_ @ A(2.3, 0, 0), L_ @ A(.7, 0, 0)]
    r = []
    for i, m in enumerate(at): t = None if first is None and i == 0 else (first or tag + '0'); r.append(place(o, tag + str(i), m, t))
    return r

def body(col, side, roof, pl, k):
    return [(lambda p: quarter(p, 'paint', col, k), 1), (lambda p: door(p, 'paint', side, k, pl), 1), (lambda p: pillars(p, *pl, k), 1), (lambda p: glasshouse(p, 'paint', roof, k, pl), .85), (lambda p: lid(p, 'paint', col, k), 1), (lambda p: tail(p, 'paint', col, k), 1), (lambda p: bumper(p, 1, 'paint', col, k), 1), (lambda p: rubline(p, DFM + .06, DR - .75, k), .8), (lambda p: well(p, WHEEL, False), .3)]
def nose(col, side, k):
    return [(lambda p: door_front(p, 'paint', side, k), 1), (lambda p: fender(p, 'paint', col, k), 1), (lambda p: header(p, 'paint', col, k), 1), (lambda p: grille(p), 1), (lambda p: bumper(p, -1, 'paint', col, k), 1), (lambda p: hood(p, 'paint', col, k), .9), (lambda p: cowl(p, k), .8), (bucket, .5), (lambda p: lamps_front(p, white=False), 1.), (lambda p: well(p, -WHEEL, True), .3)]

shared = sheet('Shared', *body(BLACK, WHITE, WHITE, pil, k), (lambda p: fittings(p, BLACK, k), .9), (lightbar, .9), (inside_, .32))
front = sheet('Front', *nose(BLACK, WHITE, k), (pushbar, .9))
steel = sheet('Steel', (wheel, 1.)); 
bentA, bentB = front_wreck()
for q in (bentA, bentB):
    for i, m in enumerate(q.M): q.D[i] = {'dark': .3, 'engine': .45, 'cloth': .45, 'fins': .5, 'crazed': 1.15, 'wreck': 1.05}.get(m, .8)
    for i in q.unseen_: q.D[i] = .5
    print(q.name, q.triangles())
bentA, bentB = bentA.build(M, 24), bentB.build(M, 28)
gp = ('paint', GREEN)
sedan = sheet('Sedan', *body(GREEN, GREEN, GREEN, gp, k), *nose(GREEN, GREEN, k), (lambda p: fittings(p, GREEN, k, spot=False), .8), (lambda p: inside_(p, False), .32))
caps = sheet('Caps', (lambda p: wheel(p, cap=True), 1.))
carglass = sheet('Glass', (glass, .15)); wreckglass = sheet('GlassLeft', (lambda p: glass(p, which='rqb'), .15))
heads = sheet('Heads', (lambda p: lamps_front(p, amber=False), 1.)); tails = sheet('Tails', (lamps_tail, 1.)); red = sheet('Red', (lambda p: barlens(p, -1, rgb(214, 28, 22)), .8)); blue = sheet('Blue', (lambda p: barlens(p, 1, rgb(26, 60, 214)), .8))

CRASH = (-46.84, -.55, -18.34); B = bake.Set('STREET1', HERE + '/final', size=2048); own = dict(alone=True, frame='own', open='below')
sw = place(shared, 'SharedW', np.eye(4), 'Shared')
B.piece('ST_Patrol', [shared, front] + wheels(steel, 'Steel', None), weight=1.0, rest=[-43.6, -.62, 20, 0, 0], **own)
B.piece('ST_PatrolWreck', [sw, bentA, bentB] + wheels(steel, 'SteelW', 'Steel0', (LEFT_WHEEL, RIGHT_WHEEL)), weight=1.05, rest=[-48.70, -.545, -11.88, 25.78, 0], roll=-1.95, rest_block=[*CRASH, round(math.degrees(.95), 2), 1.03], pole=[XP, 0, POLE[1]], **{'rest_pole_at_-21': [-48.70, -.545, -16.38, 25.78, 0]}, **own)
B.piece('ST_Sedan', [sedan] + wheels(caps, 'Caps', None), weight=.62, rest=[-37.6, -.62, 17, 1.15, 0], **own)
B.piece('ST_CarGlass', [carglass], weight=1., of=['ST_Patrol', 'ST_Sedan'], sheet=True, **own); B.piece('ST_WreckGlass', [wreckglass], weight=1., of=['ST_PatrolWreck'], sheet=True, **own)
B.piece('ST_HeadLamps', [heads], weight=1.2, of=['ST_Patrol', 'ST_Sedan'], sheet=True, **own); B.piece('ST_TailLamps', [tails], weight=1.2, of=['ST_Patrol', 'ST_PatrolWreck', 'ST_Sedan'], sheet=True, **own)
B.piece('ST_BarRed', [red], of=['ST_Patrol', 'ST_PatrolWreck'], sheet=True, **own); B.piece('ST_BarBlue', [blue], of=['ST_Patrol', 'ST_PatrolWreck'], sheet=True, **own)
for o in (steel, caps): bpy.data.objects.remove(o)
if 'count' in sys.argv: raise SystemExit
B.run(samples=int(arg.get('s', 4)), ao=.5, ao_far=1.0, floor=False, cache=HERE + '/work/cache1')
