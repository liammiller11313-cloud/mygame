"""build.py: makes the M249 from nothing: shape (gun.py, families/belt.py), surface (paint.py), the four pictures, M249.glb and gun.json into final/. How to call it: families/belt.py, main()."""
import gun, paint, belt
if __name__ == '__main__': belt.main(__file__, gun, paint)
