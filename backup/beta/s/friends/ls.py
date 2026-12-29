import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath='/home/user/mygame/models/Gunsmith-1.glb')
for o in bpy.data.objects:
    if o.name.startswith('GC') : print(o.name,o.type,[round(v,3) for v in o.dimensions],[round(v,2) for v in o.location],o.parent and o.parent.name,len(o.data.vertices) if o.type=='MESH' else '')
