"""python build.py 1|2 : makes final/HELI1 or HELI2 from nothing."""
import sys, os; HERE = os.path.dirname(os.path.abspath(__file__)); os.chdir(HERE); sys.path[:0] = [HERE, os.path.join(HERE, '../../film71/blend/tool')]
import bake; bake.begin(2)
from machine import *
import paint
bake.MOST_SET = 34000; W_ = paint.mats
def EMPTY(n): return bpy.data.materials.get(n) or bpy.data.materials.new(n)
class Set(bake.Set):
    def piece(s, name, objects, weight=1., high=None, alone=False, **more): s.pieces.append(dict(name=name, objects=list(objects), weight=weight, high=high, alone=alone, more=more))
def dens(o, f):
    """f(middle, normal in the helicopter's axes, material's name) -> how sharp that face is painted."""
    me = o.data; a = me.attributes.get('dens') or me.attributes.new('dens', 'FLOAT', 'FACE'); names = [m.name for m in me.materials]
    for p in me.polygons: a.data[p.index].value = f(V(p.center.x, p.center.z, -p.center.y), V(p.normal.x, p.normal.z, -p.normal.y), names[p.material_index])
def paint_all():
    for o in list(bpy.data.objects):
        if o.type == 'MESH':
            for i, m in enumerate(o.data.materials): o.data.materials[i] = W_(m.name.split('.')[0])
def split(o, tests):
    """The faces of o into several objects, so that the unwrap keeps their flats whole."""
    return [o]
def hull_dens(c, n, m):
    x, y, z = c
    if m == 'inside': return .42 if z > -3.7 or y > 5.8 else .25
    if m == 'pocket': return .5
    if m == 'reveal': return 1.6 if (x < -3.2 and -3.6 < z < 1.9) else .8
    if n[1] < -.6: return .55
    if n[1] > .75: return .8 if x < 0 else .7
    if x < -3 and z > -7.6: return 1.75 if z < 1.9 else .5                       # round the open door; behind the slid one nobody looks
    return 1.0 if x < 0 or n[2] < -.6 else .95
def cowl_dens(c, n, m): return .5 if m == 'duct' else .95 if n[1] > .8 else 1.15 if c[0] < 0 else 1.
def make(which):
    if which == 1:
        o, skin = shell(); smooth(o, 30); dens(o, hull_dens); t = hull_things(skin).object('things', EMPTY); d = door().object('slid', EMPTY); g = glass(skin).object('glass', EMPTY, dens=0); c, cs = cowl(); smooth(c, 30); dens(c, cowl_dens); r = roof_things(cs).object('roofthings', EMPTY); paint_all()
        B_ = Set('HELI1', 'final'); B_.piece('HC_Hull', [o, t], 1.); B_.piece('HC_DoorSlid', [d], 1.); B_.piece('HC_Cowling', [c, r], .85); B_.piece('HC_Glass', [g], .05, alone=True)
    else:
        B_ = Set('HELI2', 'final'); b = boom().object('boomall', EMPTY); s = skids().object('skids', EMPTY); L = searchlight().object('light', EMPTY); H = []
        for q in (main_rotor(), tail_rotor()): H.append([m.object(n, EMPTY, **({'twin': t} if t else {})) for n, m, t in q])
        dens(b, lambda c, n, m: (.62 if n[1] < -.6 else .9) * (1.15 if c[2] < 13 else 1.)); paint_all()
        B_.piece('HC_Boom', [b], 1.); B_.piece('HC_Skids', [s], 1.15); B_.piece('HC_MainRotor', H[0], 1.1, alone=True, frame='own', rest=[0, 13.6, .4], hinge=[0, 13.6, .4], axis=[0, 1, 0]); B_.piece('HC_TailRotor', H[1], 1.5, alone=True, frame='own', rest=[-.62, 12.2, 24.0], hinge=[-.62, 12.2, 24.0], axis=[-1, 0, 0], turned='CFrame.Angles(0, 0, math.rad(90)): its own +Y lies along the helicopter\'s -X')
        B_.piece('HC_Searchlight', [L], 1.6, alone=True, frame='own', rest=[0, 2.45, -9.95], hinge=[0, 2.45, -9.95], axis=[0, 1, 0], turned='CFrame.Angles(math.rad(-25), 0, 0): the beam goes down its own -Z')
    return B_
if __name__ == '__main__':
    w = int(sys.argv[1]); B_ = make(w); B_.run(samples=int(sys.argv[2]) if len(sys.argv) > 2 else 8, ao=.5, ao_far=1.4, floor=False)
