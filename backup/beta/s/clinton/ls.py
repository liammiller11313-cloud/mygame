import bpy,sys
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='/home/user/mygame/models/LivingRoom-1.glb')
for o in sorted(bpy.data.objects,key=lambda o:o.name):
    if o.type!='MESH': print(o.type,o.name);continue
    c=[o.matrix_world@Vector(b) for b in o.bound_box]
    mn=[min(v[i] for v in c) for i in range(3)];mx=[max(v[i] for v in c) for i in range(3)]
    print(o.name,o.parent and o.parent.name,'min',[round(x,2) for x in mn],'size',[round(b-a,2) for a,b in zip(mn,mx)],len(o.data.polygons),[m.name if m else None for m in o.data.materials])
