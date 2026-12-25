"""Every piece on its own by a quiet studio light, seen from the street's side:  python alone.py [names]"""
import math, os, sys
H = os.path.dirname(os.path.abspath(__file__)); sys.path.append(os.path.join(H, '..', '..', 'film71', 'blend', 'tool'))
import bpy, bake, look
VIEW = dict(House=(-75, 6, 1.0), Roof=(-70, -4, .9), Porch=(-108, 8, .8), PorchLantern=(-100, 5, 1), Bench=(-150, 16, 1), Bushes=(-80, 14, .8), Mailbox=(-62, 14, 1.45), Bicycle=(-85, 10, .85), Path=(-90, 30, .62), Bin=(-85, 14, .9))
for n, (turn, up, far) in VIEW.items():
    if len(sys.argv) > 1 and n not in sys.argv[1:]: continue
    bake.begin(2); got = look.load([os.path.join(H, 'final', 'HOUSE1.glb')], only={n}); c, r = look.studio(list(got.values())); a, u = math.radians(turn), math.radians(up); d = r / math.sin(math.radians(13)) * .8 * far
    if n == 'Roof':
        for o in list(bpy.data.objects):
            if o.type == 'MESH' and not o.name.startswith('ST_'): o.location.z -= 12
    look.shoot(os.path.join(H, 'pics', 'ST_' + n + '.png'), (c[0] + d * math.sin(a) * math.cos(u), c[1] + d * math.sin(u), c[2] + d * math.cos(a) * math.cos(u)), c, 26, (960, 540), 12, 2, .7)
