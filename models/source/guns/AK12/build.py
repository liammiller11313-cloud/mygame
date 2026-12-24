"""build.py: makes the AK-12 from nothing: shape (gun.py, families/ak.py), surface (paint.py), the four pictures, AK12.glb and gun.json into final/. How to call it: families/ak.py, main()."""
import gun, paint, ak
if __name__ == '__main__': ak.main(__file__, gun, paint)
