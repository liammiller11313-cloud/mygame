import bpy,glob
for f in ("Guns-1","Guns-2","Guns-3","Guns-4","Guns-5","Sawn-Off"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=f"/home/user/mygame/models/{f}.glb")
    print("==",f,[o.name for o in bpy.data.objects if o.parent is None])
