import sys, os, re, collections; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bake, importlib, numpy as np; from stuff import *; bake.begin(); 
import cabin, seats, cockpit, kit
for k, q, W in (('cabin', cabin.build(), 1), ('seats', seats.build(), .95), ('cockpit', cockpit.build()['cockpit'], .62), ('kit', kit.build(), 1.15)):
    c = collections.Counter(); a = collections.Counter()
    for o in q:
        if o.get('twin'): continue
        n = re.sub(r'[-\d]+$', '', o.name); m = bake._plain(o); me = m.data; ar = sum(p.area for p in me.polygons)
        bake._alone([m]); bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); me.uv_layers.new(name='UV') if 'UV' not in me.uv_layers else 0; bpy.ops.object.mode_set(mode='OBJECT'); me.uv_layers.active = me.uv_layers['UV']; bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.smart_project(angle_limit=math.radians(m.get('angle', 66)), island_margin=.001); bpy.ops.object.mode_set(mode='OBJECT')
        uv = np.empty(len(me.loops) * 2, np.float32); me.uv_layers['UV'].data.foreach_get('uv', uv); f = np.array([p.vertices[:] for p in me.polygons]); c[n] += bake.islands(f, uv.reshape(-1, 3, 2).astype(float)).max() + 1; a[n] += ar * (m.get('weight', 1) * W) ** 2
    print(k, sum(c.values()), 'islands', dict(c.most_common(26))); print('   area', round(sum(a.values()), 1), {n: round(v, 1) for n, v in a.most_common(14)}, flush=True)
