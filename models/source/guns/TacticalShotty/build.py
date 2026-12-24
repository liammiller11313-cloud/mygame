"""build.py: makes the TacticalShotty from nothing: shape (gun.py), surface (paint.py), the four pictures, TacticalShotty.glb and gun.json into final/. How to call it: families/belt.py, main()."""
import sys, os
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
for up in (('..', '..'), ('..', '..', '..')):
    for q in ('kit', 'families'):
        p = os.path.join(HERE, *up, q)
        if os.path.isdir(p): sys.path.insert(1, p)
import gun, paint, shot
if __name__ == '__main__': shot.main(__file__, gun, paint)
