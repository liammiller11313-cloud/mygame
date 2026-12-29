import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from lib import *
import glob
reset(); 
for f in sorted(glob.glob('/home/user/mygame/models/Guns-*.glb')):
    old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f); new=[o for o in bpy.data.objects if o not in old]
    bpy.context.view_layer.update()
    for r in [o for o in new if o.type=='EMPTY']:
        pts=[c.matrix_world@Vector(v) for c in r.children if c.type=='MESH' for v in c.bound_box]
        if pts: print('G',os.path.basename(f),r.name,[round(min(p[i] for p in pts),2) for i in range(3)],[round(max(p[i] for p in pts),2) for i in range(3)],[c.name for c in r.children if 'Shell' in c.name or 'Shot' in c.name or 'Loader' in c.name])
