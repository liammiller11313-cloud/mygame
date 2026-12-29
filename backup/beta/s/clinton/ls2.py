import bpy,sys
from mathutils import Vector
for f in sys.argv[1:]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath='/home/user/mygame/models/'+f)
    print('==',f)
    for o in sorted(bpy.data.objects,key=lambda o:o.name):
        if o.type!='MESH': print('E',o.name);continue
        c=[o.matrix_world@Vector(b) for b in o.bound_box]
        mn=[min(v[i] for v in c) for i in range(3)];mx=[max(v[i] for v in c) for i in range(3)]
        print('M',o.name,[round(x,1) for x in mn],[round(b-a,2) for a,b in zip(mn,mx)])
