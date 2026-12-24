"""build.py: makes the AKM from nothing: shape (gun.py, families/ak.py), surface (paint.py), the four pictures, AKM.glb and gun.json into final/. How to call it: families/ak.py, main()."""
import gun, paint, ak
if __name__ == '__main__': ak.main(__file__, gun, paint)
