"""build.py: makes the M60E4 from nothing: shape (gun.py, families/belt.py), surface (paint.py), the four pictures, M60E4.glb and gun.json into final/. How to call it: families/belt.py, main()."""
import gun, paint, belt
if __name__ == '__main__': belt.main(__file__, gun, paint)
