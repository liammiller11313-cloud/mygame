"""The whole street from nothing:  <S>/blender/venv/bin/python build.py [1|2]     (1: the cars, 2: the rest; about four minutes each)
Shapes: body.py (the car's surfaces), car.py, wreck.py, street.py on sheet.py and geo.py. Paint: paints.py on nodes.py. Pictures: see.py, pics.sh. tool/ is the living room's bake.py with the names, the numbers and
two rules of this set (a single sheet and a house without a back may be open behind); fine.py bakes at 2048 and brings it down to 1024."""
import os, shutil, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__))
for w in [a for a in sys.argv[1:] if a in '12'] or ['1', '2']:
    shutil.rmtree(os.path.join(H, 'work', 'cache' + w), ignore_errors=True); subprocess.run([sys.executable, os.path.join(H, 'make%s.py' % w)], check=True)
