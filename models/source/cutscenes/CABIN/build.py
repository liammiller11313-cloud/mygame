"""The whole CABIN set from nothing: /usr/bin/python3 paint.py, then python build.py [fresh]. Writes final/."""
import sys, os, shutil; H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, 'tool')]
import bake; from stuff import *; import cabin, seats, cockpit, kit
CACHE = os.path.join(H, 'work', 'cache')
if __name__ == '__main__':
    if 'fresh' in sys.argv: shutil.rmtree(CACHE, ignore_errors=True)
    bake.begin(); B = bake.Set('CABIN1', os.path.join(H, 'final')); c = cockpit.build()
    B.piece('HC_Cabin', cabin.build(), weight=1.); B.piece('HC_Seats', seats.build(), weight=.95); B.piece('HC_Cockpit', c['cockpit'], weight=.62); B.piece('HC_Panel', c['panel'], weight=1.75); B.piece('HC_Kit', kit.build(), weight=1.15)
    B.run(samples=int(next((a[8:] for a in sys.argv if a.startswith('samples=')), 8)), ao=.55, ao_far=.9, floor=False, cache=CACHE)
