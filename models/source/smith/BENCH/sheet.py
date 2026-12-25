"""pics/sheet.png: every piece by itself. python sheet.py shoot  (Blender) ; python -I sheet.py lay (with PIL)"""
import os, sys; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H]
V = [('GS_Top', 20, 42, 1.), ('GS_Mat', 15, 45, 1.), ('GS_Shelf', 15, 28, 1.), ('GS_Board', 8, 6, 1.), ('GS_BoardTools', 8, 6, 1.), ('GS_DrawerFront', 18, 26, 1.), ('GS_DrawerBox', 22, 42, 1.), ('GS_Divider', 55, 30, 1.), ('GS_Face', 14, 14, 1.), ('GS_Legs', 24, 14, 1.), ('GS_Block', 24, 36, 1.), ('GS_Round', 30, 24, 1.)]
if sys.argv[1] == 'shoot':
    sys.path[:0] = [os.path.join(H, 'tool'), os.path.join(H, '..', '..', '..', 'film71', 'blend', 'tool')]; import bake, look, math
    want = sys.argv[2:]
    for n, turn, up, far in V:
        out = os.path.join(H, 'pics', 'alone_%s.png' % n[3:])
        if want and n[3:] not in want: continue
        bake.begin(2); got = look.load([os.path.join(H, 'final', 'BENCH1.glb')], {n}, (), 0, False); c, r = look.studio(list(got.values())); a, u = math.radians(turn), math.radians(up); D = got[n].dimensions; w = D.x * math.cos(a) + D.y * abs(math.sin(a)); h = D.z * math.cos(u) + (D.y * math.cos(a) + D.x * abs(math.sin(a))) * math.sin(u); d = max(w / 2 / .443, h / 2 / .249) * 1.12 + (D.y * math.cos(a) + D.x * math.sin(a)) / 2 * far
        look.shoot(out, (c[0] + d * math.sin(a) * math.cos(u), c[1] + d * math.sin(u), c[2] + d * math.cos(a) * math.cos(u)), c, fov=28, size=(640, 360), samples=14, exposure=.35)
else:
    from PIL import Image, ImageDraw
    o = Image.new('RGB', (1920, 1440)); d = ImageDraw.Draw(o)
    for i, (n, *_) in enumerate(V): o.paste(Image.open(os.path.join(H, 'pics', 'alone_%s.png' % n[3:])), ((i % 3) * 640, i // 3 * 360)); d.text(((i % 3) * 640 + 12, i // 3 * 360 + 10), n, fill=(255, 255, 255))
    o.save(os.path.join(H, 'pics', 'sheet.png'))
