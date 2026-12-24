# bake.py and look.py (ready; tried in try/)

    import sys; sys.path.insert(0, '<S>/film71/blend/tool'); import bake
    bake.begin(); ... make objects, each with one or more Principled node materials (image, noise, anything) ...
    B = bake.Set('CLOTH1', '<S>/film71/blend/CLOTH/final')
    B.piece('LR_Couch', [base, seat, back], weight=1.2)                    # many objects become one mesh; weight 2 = twice as sharp both ways
    B.piece('LR_CurtainL', [low], high=[folds], weight=.7)                 # fine shape and colour from `folds` onto `low` (low['cage']=.06: how far apart they may lie)
    B.piece('LR_Remote', parts, alone=True, frame='own', rest=[x,y,z,turn,tip], grip=[0,0,0])    # moved in the film; anything named goes into pieces.json
    B.run(samples=8)                                                       # unwrap, pack, bake, write .glb + four .png + pieces.json, check (<SET>_check.txt)

- Build in place, Blender's axes (x, -Z, Y). Modifiers are done for you. Shade smooth / custom normals / sharp edges are kept. Twenty small objects bake as fast as one. On the busy machine a set takes 2 to 5 minutes: `nohup nice -n 10 $P build.py > log.txt 2>&1 &`.
- `Set.run(ao=.5, ao_far=1.2, floor=True, touch=f)`: soft shadow in the colour, how far it reaches in studs, whether the floor throws one; `f(color, normal, metal, rough, where)` has the last word on the arrays.
- `run(cache='work')` keeps each finished picture and goes on from there after a stop, as long as the shapes are the same. It does not see a change of paint: empty the folder then.
- On an object: `o['weight']`, `o['unwrap']='smart'|'keep'|'seams'`, `o['angle']=66`, `o['twin']='other object'` (same faces, same place in the picture: legs, cans, books). Face attribute `dens` (float) weighs single faces: undersides .4.
- Your own UVs for a painted picture: a layer named `paint...` is kept beside the bake's, read it with a UV Map node (`uv_map='paint'`).
- One Principled straight into the output, no Mix Shader; mix colours in front of it instead. Colour is linear in the nodes. Bump nodes go into the normal picture.
- Only the first of two objects in the same place is seen when a `high` is given. Delete faces nobody sees yourself.

Look (960x540, a minute or two; `threads=2`, always one at a time, `nice -n 10`):

    P=<S>/blender/venv/bin/python; $P look.py final/CLOTH1.glb studio only=Couch turn=30 up=20 out=a.png       # quiet studio; turn 0 = from the room (+Z), 90 = from +X; far=.6 nearer
    $P look.py ../CLOTH/final ../TABLE/final ../WALLS/final people eye=8,4.2,.5 look=-3,3,2.5 fov=50 out=b.png  # in the room, its lamp, the TV, night; the film's eyes and looks as in IntroConfig.Shots
    $P look.py ../TABLE/final dark ...                                                                        # nothing lit but Wally. Also: glass=picture.png (on the TV) hide=A,B bulb=0..1 tv= lamp= exposure= samples= size=
- `check` looks at what stands in the room all together, at an `own` piece from every side; `open='below'` in the piece's words: its underside is never seen.
