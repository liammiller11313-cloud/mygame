"""build.py: makes the AKS-74U from nothing: shape (gun.py, families/ak.py), surface (paint.py), the four pictures, AKS74U.glb and gun.json into final/. How to call it: families/ak.py, main()."""
import gun, paint, ak
if __name__ == '__main__': ak.main(__file__, gun, paint)
