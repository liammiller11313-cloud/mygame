"""build.py: makes the PPSh-41 from nothing: shape (gun.py), surface (paint.py), the four pictures, PPSh41.glb and gun.json into final/. How to call it: families/ak.py, main()."""
import gun, paint, ak
if __name__ == '__main__': ak.main(__file__, gun, paint)
