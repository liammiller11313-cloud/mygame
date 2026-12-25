"""rough.py: every gun part as a plain gray shape with its final name, frame and size, for those who build against them. -> final/rough.glb, final/pieces.json"""
import sys, os, json, math
H = os.path.dirname(os.path.abspath(__file__)); K = os.path.join(H, '..', '..', '..', 'blender', 'kit'); sys.path.insert(0, K)
import numpy as np, bpy, shape as sh, studio_bl as st
st.reset(2); sh.begin(H, 'rough', 'Rifle'); f = sh.through; se = sh.soft_edge
F, R, U = (0, 1, 0), (1, 0, 0), (0, 0, 1)
def P(n): return sh.Obj(n)
def ring(o, r, z0, z1, wall, z=0, x0=None): pass
def bx(o, lo, hi, holes=(), axis='y', bev=.008): sh.box(o, lo, hi, 'g', bev, axis, holes, seg=1)
def win(w, h, z): return [sh.Hole(sh.rect(w, h, .02, 3, (0, z)), .002)]
o = P('GP_RedDot'); bx(o, (-.1, -.18, 0), (.1, .18, .185)); bx(o, (-.1, .08, .18), (.1, .17, .4), win(.16, .182, .281))
o = P('GP_Holo'); bx(o, (-.12, -.31, 0), (.12, .31, .172)); bx(o, (-.12, 0, .165), (.12, .27, .46), win(.2, .24, .3))
def pipe(o, pts, bore, z, seg=18): sh.turned(o, pts, 'g', (0, 0, z), F, seg, bore=bore)
o = P('GP_Prism'); L = [(-.49, .12), (-.35, .12), (-.3, .105), (.3, .105), (.35, .13), (.49, .13)]; k = o.mark(); sh.grid(o, [[(math.cos(a) * r, y, .28 + math.sin(a) * r) for a in np.arange(18) * math.pi / 9] for y, r in L + [(.49, .08), (-.49, .08), (-.49, .12)]], 'g'); bx(o, (-.1, -.25, 0), (.1, .25, .19)); bx(o, (-.05, -.1, .37), (.05, .1, .44))
o = P('GP_Scope'); sh.turned(o, [(-.95, .11), (-.7, .11), (-.62, .072), (.4, .072), (.62, .15), (.95, .15)], 'g', (0, 0, .3), F, 20); [bx(o, (-.09, y - .06, 0), (.09, y + .06, .38)) for y in (-.33, .3)]; sh.turned(o, [(0, .06), (.2, .06)], 'g', (0, -.05, .3), U, 14); sh.turned(o, [(0, .05), (.15, .05)], 'g', (0, -.05, .3), R, 14)
o = P('GP_RailBase'); bx(o, (-.075, -.4, 0), (.075, .4, .07))
for n, r, l, b in (('FlashHider', .066, .34, .036), ('Comp', .078, .42, .036), ('Suppressor', .098, 1.05, .032), ('Choke', .10, .30, .072)): o = P('GP_' + n); sh.turned(o, [(0, r), (l, r)], 'g', (0, 0, 0), F, 20, bore=[(l, b), (.05, b)])
o = P('GP_Vertical'); bx(o, (-.085, -.12, -.11), (.085, .12, 0)); sh.turned(o, [(.1, .07), (.74, .07)], 'g', (0, 0, 0), (0, 0, -1), 14)
o = P('GP_Angled'); sh.prism(o, sh.rounded([(-.32, -.08), (-.32, 0), (.32, 0), (.32, -.2), (.2, -.36), (.1, -.36)], .02, 2), f('x'), se(-.09, .09, .01), 'g')
o = P('GP_Laser'); bx(o, (-.1, -.21, -.2), (.1, .21, 0))
o = P('GP_Light'); bx(o, (-.07, -.15, -.12), (.07, .15, 0)); sh.turned(o, [(-.26, .075), (.12, .075), (.16, .11), (.26, .11)], 'g', (0, 0, -.15), F, 16)
o = P('GP_Clamp'); sh.grid(o, [[(math.cos(a) * r, y, math.sin(a) * r) for a in np.arange(20) * math.pi / 10] for y, r in ((-.09, .21), (-.09, .235), (.09, .235), (.09, .21), (-.09, .21))], 'g'); bx(o, (-.063, -.09, -.265), (.063, .09, -.215))
o = P('GP_LongMag'); bx(o, (-.5, -.5, -1), (.5, .5, 0)); o = P('GP_QuickMag'); bx(o, (-.5, -.5, -.42), (.5, .5, 0)); sh.prism(o, sh.rect(.62, .62, .2, 4, (0, -.69)), f('x'), se(-.22, .22, .02, seg=1), 'g', [sh.Hole(sh.rect(.4, .36, .14, 4, (0, -.69)), .01)])
o = P('GP_ShellHolder'); bx(o, (-.05, -.37, -.2), (0, .37, .2)); [sh.turned(o, [(-.22, .046), (.22, .046)], 'g', (-.093, -.31 + i * .124, 0), U, 10) for i in range(6)]
o = P('GP_ButtPad'); bx(o, (-.5, -.15, -.5), (.5, 0, .5)); o = P('GP_CheekRest'); bx(o, (-.5, -.35, 0), (.5, .35, .16))
o = P('GP_Trigger'); bx(o, (-.25, -.35, -.06), (.25, .35, .06)); o = P('GP_Spring'); [sh.turned(o, [(-.35, r), (.35, r)], 'g', (x, 0, 0), F, 14) for x, r in ((-.16, .06), (.16, .06))]; o = P('GP_Bolt'); sh.turned(o, [(-.35, .06), (.35, .06)], 'g', (-.1, 0, 0), F, 14); bx(o, (.1, -.2, -.03), (.2, .2, .03))
for q in sh.NOW.objs.values(): q.met = q.uv
objs = sh.to_blender(); m = bpy.data.materials.new('Rough'); m.use_nodes = True; b = m.node_tree.nodes['Principled BSDF']; b.inputs['Base Color'].default_value = (.2, .2, .2, 1); b.inputs['Roughness'].default_value = .5; T = {}
MORE = dict(GP_RedDot=dict(line=[0, .28, 0]), GP_Holo=dict(line=[0, .28, 0]), GP_Prism=dict(line=[0, .28, 0]), GP_Scope=dict(line=[0, .30, 0]), GP_Laser=dict(lens=[-.045, -.10, -.21]), GP_Light=dict(lens=[0, -.15, -.25]), GP_Clamp=dict(foot=[0, -.265, 0], inside=.21), GP_RailBase=dict(top=.07))
for o in objs:
    o.data.materials.append(m); o.select_set(True); v = np.array([q.co for q in o.data.vertices])[:, (0, 2, 1)] * (1, 1, -1); lo, hi = v.min(0), v.max(0); T[o.name] = dict(center=[round(float(c), 4) for c in (lo + hi) / 2], size=[round(float(c), 4) for c in hi - lo], triangles=sum(len(p.vertices) - 2 for p in o.data.polygons), file='rough', frame='own', **MORE.get(o.name, {}))
bpy.ops.export_scene.gltf(filepath=os.path.join(H, 'final', 'rough.glb'), export_format='GLB', use_selection=True, export_yup=True, export_animations=False)
open(os.path.join(H, 'final', 'pieces.json'), 'w').write('{\n' + ',\n'.join('  %s: %s' % (json.dumps(k), json.dumps(x)) for k, x in sorted(T.items())) + '\n}\n'); print(open(os.path.join(H, 'final', 'pieces.json')).read())
