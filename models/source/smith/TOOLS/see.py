"""The finished files, drawn: see.py out.png mode ... modes: alone=GS_X [turn up near], home, flat, paint, board, eye=x,y,z look=x,y,z fov=  [warm] [size=960x540] [samples=] [hide=] [only=] [head=degrees] [gun]"""
import sys, os, math, json; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H]
import bpy, numpy as np, bake, view, stuff; from mathutils import Vector, Matrix; B = view.B
def load():
    m = bake.material(os.path.join(H, 'final'), 'TOOLS1'); t = json.load(open(os.path.join(H, 'final', 'pieces.json'))); g = {}
    for o in bake.read(os.path.join(H, 'final', 'TOOLS1.glb')): o.data.materials.clear(); o.data.materials.append(m); g[o.name.split('.')[0]] = o
    return g, t, m
WALLY = 'bench'; UP = 0.
PAINTS = [(232, 222, 200), (196, 164, 116), (92, 108, 70), (158, 78, 44), (40, 46, 58), (142, 50, 42), (176, 206, 220), (226, 148, 44), (92, 108, 70), (120, 160, 60)]
def tinted(m, c):
    """As the game does it: the picture times a color."""
    q = m.copy(); nt = q.node_tree; b = next(n for n in nt.nodes if n.type == 'BSDF_PRINCIPLED'); l = b.inputs['Base Color'].links[0].from_socket; x = nt.nodes.new('ShaderNodeMix'); x.data_type = 'RGBA'; x.blend_type = 'MULTIPLY'; x.inputs[0].default_value = 1; nt.links.new(l, x.inputs[6]); x.inputs[7].default_value = (*stuff.lin(*c), 1); nt.links.new(x.outputs[2], b.inputs['Base Color']); return q
def put(o, x, y, z, turn=0., up=0.): o.matrix_world = Matrix.Translation(B((x, y, z))) @ Matrix.Rotation(turn, 4, 'Z') @ Matrix.Rotation(-up, 4, 'X')
def bench(g, t, m, head=0., gun=True):
    """Everything in its place; a real bench if BENCH has one, boxes else."""
    real = None
    for d in ('final',):
        p = os.path.join(H, '..', 'BENCH', d, 'BENCH1.glb')
        if os.path.exists(p) and os.path.exists(p[:-4] + '_roughness.png'):
            mb = bake.material(os.path.dirname(p), 'BENCH1'); tb = json.load(open(os.path.join(os.path.dirname(p), 'pieces.json'))); real = bake.read(p)
            for o in real:
                o.data.materials.clear(); o.data.materials.append(mb); k = o.name.split('.')[0]
                if tb.get(k, {}).get('frame') == 'own' and k not in ('GS_DrawerFront', 'GS_DrawerBox'): o.hide_render = True
                if k in ('GS_DrawerFront', 'GS_DrawerBox') and tb.get(k, {}).get('frame') == 'own': put(o, -.35, -.36, 2.5)
    if not real:
        w = stuff.wood('w', (128, 78, 44), 'x', plank=1.0); w2 = stuff.wood('w2', (104, 64, 38), 'x', seed=3.); mt = stuff.plastic('mat', (52, 66, 54), .8); bd = stuff.plastic('bd', (150, 124, 92), .85)
        for n, s, c, q in (('top', (14.4, .3, 5.02), (0, -.15, -.09), w), ('mat', (7.4, .05, 2.76), (-.35, .025, 0), mt), ('shelf', (14.4, .08, 1.0), (0, .59, -2.75), w2), ('lip', (14.4, .32, .06), (0, .51, -2.23), w2), ('board', (16, 6.5, .1), (0, 3.25, -3.45), bd), ('front', (14.4, .9, .1), (0, -.75, 2.37), w2)): stuff.rbox(n, s, stuff.C(*c), q, .015, 1)
    for i in range(18 if WALLY == 'bench' else 10):
        for k in ('GS_Can', 'GS_CanBand'):
            o = g[k].copy(); bpy.context.scene.collection.objects.link(o); o.data = o.data.copy(); j = i % 9; w = [.2, -.35, .1, .5, -.2, 0, .3, -.5, .15, -.1][i % 10]
            put(o, *((-4.1 + j * .46 + (.23 if i > 8 else 0), .63, -2.5 if i < 9 else -2.9) if WALLY == 'bench' else (-6.1 + i * .5, .63, -2.72)), w); o.data.materials.clear(); o.data.materials.append(tinted(m, PAINTS[(i * 7 + i // 9) % 10]) if k == 'GS_CanBand' else m)
    for k in ('GS_Can', 'GS_CanBand', 'GS_HexKey', 'GS_LabelStrip'): g[k].hide_render = True
    n = np.array(t['GS_Wally']['neck']); at = np.array(t['GS_Wally']['at']); W2 = np.array((2.75, 0, -1.82)) - at if WALLY == 'bench' else np.zeros(3); put(g['GS_Wally'], *W2); put(g['GS_WallyHead'], *(n + W2), math.radians(head), math.radians(UP))
    if WALLY == 'bench': put(g['GS_LabelMaker'], -.95, 0, 0)
def light(real=False):
    """As LEAD has it: a warm sun from where the lamp is, the lamp's own warm pool, a little cold from the window, a weak fill."""
    d = bpy.data.lights.new('sun', 'SUN'); d.energy = 2.6; d.color = (1, .80, .55); d.angle = .05; o = bpy.data.objects.new('sun', d); bpy.context.scene.collection.objects.link(o); o.rotation_euler = (-B((-.4, .88, -.24))).to_track_quat('-Z', 'Y').to_euler()
    d = bpy.data.lights.new('lamp', 'SPOT'); d.energy = 420; d.color = (1, .78, .50); d.spot_size = math.radians(140); d.spot_blend = .9; d.shadow_soft_size = .3; o = bpy.data.objects.new('lamp', d); bpy.context.scene.collection.objects.link(o); o.location = B((-.4, 5.2, .3)); o.rotation_euler = (0, 0, 0)
    view.lamp((7, 3.5, 3), 90, (.55, .68, 1), (2, 0, -1), .5, 'POINT'); view.lamp((-3, 6, 7), 110, (1, .88, .74), (0, 0, 0), 3.)
    w = bpy.context.scene.world; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.44, .46, .56, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .22
    for o in bpy.context.scene.objects:
        if o.name.split('.')[0] in ('GS_Board', 'GS_BoardTools', 'board', 'GS_Lamp'): o.visible_shadow = False
def main(a):
    out, mode = a[0], a[1]; kw = dict(x.split('=', 1) for x in a[1:] if '=' in x); size = tuple(int(x) for x in kw.get('size', '960x540').split('x')); samples = int(kw.get('samples', 24)); bake.begin(2); g, t, m = load(); v = lambda s: tuple(float(x) for x in s.split(','))
    if 'alone' in kw:
        ks = kw['alone'].split(','); 
        for k, o in g.items():
            if k not in ks: bpy.data.objects.remove(o)
        if len(ks) == 2 and 'GS_WallyHead' in ks: put(g['GS_WallyHead'], *t['GS_Wally']['neck'], math.radians(float(kw.get('head', 0))), math.radians(float(kw.get('pitch', 0))))
        if 'GS_CanBand' in ks: g['GS_CanBand'].data.materials.clear(); g['GS_CanBand'].data.materials.append(tinted(m, v(kw.get('tint', '226,148,44'))))
        view.studio([g[k] for k in ks], float(kw.get('turn', 20)), float(kw.get('up', 35)), float(kw.get('near', 1)), size, samples, out); return
    global WALLY, UP; UP = float(kw.get('pitch', 14)); WALLY = 'shelf' if 'shelf' in a else 'bench'; bench(g, t, m, float(kw.get('head', -28))); light(); C = {'home': ((-.35, 8.0, 4.9), (-.35, .0, -.1), 34), 'flat': ((0, 3.6, 6), (0, .9, -2), 40), 'paint': ((-.35, 6.4, 5.4), (-.35, .3, -.9), 34), 'board': ((0, 3.6, 7.5), (0, 3.6, -3), 50)}.get(mode, ((0, 5, 8), (0, 0, 0), 40)); e, l, f = C
    view.cam(v(kw['eye']) if 'eye' in kw else e, v(kw['look']) if 'look' in kw else l, float(kw.get('fov', f))); view.render(out, size, samples, float(kw.get('exposure', 0)))
main(sys.argv[1:])
