"""The finished files in the helicopter: python final.py view=ride,board sit=0,1 [real] [day] [cock] out=..."""
import sys, os; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bake, look, scene
o = dict(a.split('=', 1) for a in sys.argv[1:] if '=' in a); w = {a for a in sys.argv[1:] if '=' not in a}; bake.begin(); got = look.load([os.path.join(H, 'final')], set(o['only'].split(',')) if 'only' in o else None)
if 'HC_Panel' in got: scene.glow(got['HC_Panel'], 1.4)
if 'tint' in w: pass
scene.shoot(list(got.values()), o, w)
