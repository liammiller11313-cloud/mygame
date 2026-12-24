"""build.py: makes the Flamethrower from nothing: shape (gun.py), surface (paint.py), the four pictures, Flamethrower.glb and gun.json into final/.
build.py clay right,hip | all | paint | check | see hero,hip,aim@phone | way Trigger | finals      (families/ak.py, main(), says more)"""
import os, sys
import gun, paint, ak, files as fi
ak.REF = gun.HERE if os.path.basename(gun.HERE) != 'final' else os.path.dirname(gun.HERE)                      # outline.py there knows how this gun lay in the sheet
make0 = fi.make
def make(*a, **k):
    import json
    n = make0(*a, **k); p = os.path.join(gun.OUT, 'gun.json'); d = json.load(open(p)); d['lights'] = []; json.dump(d, open(p, 'w'), indent=1); return n
fi.make = make
if __name__ == '__main__': ak.main(os.path.join(ak.REF, 'build.py'), gun, paint)
