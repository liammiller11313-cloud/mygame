# the guns of the shop on a clear ground, seen from the side: guns.py <out folder> <width> <samples> gun[:dir] ...
import bpy,sys,math
from mathutils import Vector
out,W,S=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]); want=sys.argv[4:]
FILES={'Guns-2':['Shotgun'],'Guns-3':['DAO12','M249','M60E4'],'Guns-4':['AK12','M1AEBR','M24'],'Guns-5':['M1014','MK11','Mk18CQBR','TacticalShotty','ScopedMk18'],'Guns-6':['Crossbow','LeverAction'],'Guns-7':['Lamplighter']}
for f,gs in FILES.items():
    gs=[g for g in gs if g in want]
    if not gs: continue
    bpy.ops.wm.read_factory_settings(use_empty=True); bpy.ops.import_scene.gltf(filepath=f'/home/user/mygame/models/{f}.glb'); sc=bpy.context.scene
    sc.render.engine='CYCLES'; sc.cycles.samples=S; sc.cycles.use_denoising=True; sc.cycles.max_bounces=5; sc.render.threads_mode='FIXED'; sc.render.threads=2
    sc.render.film_transparent=True; sc.render.image_settings.color_mode='RGBA'; sc.view_settings.look='AgX - Medium High Contrast'
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; w.node_tree.nodes['Background'].inputs[0].default_value=(.34,.31,.29,1); w.node_tree.nodes['Background'].inputs[1].default_value=.8
    cam=bpy.data.objects.new('c',bpy.data.cameras.new('c')); sc.collection.objects.link(cam); sc.camera=cam; cam.data.lens=85
    ls=[]
    for n in range(3):
        l=bpy.data.objects.new(f'l{n}',bpy.data.lights.new(f'l{n}','AREA')); sc.collection.objects.link(l); ls.append(l)
    for g in gs:
        ms=[o for o in bpy.data.objects if o.type=='MESH' and o.parent and o.parent.name==g]
        for o in bpy.data.objects:
            if o.type=='MESH': o.hide_render=not(o in ms) or o.name.endswith(('Shot','_Shell'))
        bpy.context.view_layer.update(); P=[o.matrix_world@Vector(c) for o in ms if not o.hide_render for c in o.bound_box]
        lo=Vector([min(p[i] for p in P) for i in range(3)]); hi=Vector([max(p[i] for p in P) for i in range(3)]); mid=(lo+hi)/2; L=(hi-lo).length
        big=W>800; D=Vector((1,.42,.30) if big else (1,.12,.10)).normalized()
        cam.location=mid+D*L*3; cam.rotation_euler=(-D).to_track_quat('-Z','Y').to_euler(); sc.render.resolution_x=W; sc.render.resolution_y=int(W*(.52 if big else .44))
        bpy.context.view_layer.update(); M=cam.matrix_world.inverted(); q=[M@p for p in P]; hx=max(abs(v.x/v.z) for v in q); hy=max(abs(v.y/v.z) for v in q)
        cam.data.sensor_width=36; cam.data.lens=min(18/hx, 18*(.52 if big else .44)/hy)*.95
        for l,(d,e,c,s) in zip(ls,(((.8,.1,1.8),260,(1,.80,.56),1.0),((.9,1.6,-.1),90,(.75,.85,1),.8),((1.2,-1.6,.5),130,(1,.72,.42),.8))):
            l.location=mid+Vector(d)*L; l.data.energy=e*L*L/6; l.data.color=c; l.data.size=s*L; l.rotation_euler=(mid-l.location).to_track_quat('-Z','Y').to_euler()
        sc.render.filepath=f'{out}/{g}.png'; bpy.ops.render.render(write_still=True); print('done',g,flush=True)
