"""The whole set from nothing with one command:  <S>/blender/venv/bin/python build.py [1|2] [s=samples]
First the painted pictures (they need PIL: <S>/venv/bin/python), then the shapes, the paints and the four pictures of each file (wallsmake.py)."""
import os, subprocess, sys
H = os.path.dirname(os.path.abspath(__file__))
if not os.path.exists(os.path.join(H, 'paint', 'marks.png')): subprocess.run([os.path.join(H, '..', '..', '..', 'venv', 'bin', 'python'), '-I', os.path.join(H, 'paint.py')], check=True)
for w in [a for a in sys.argv[1:] if a in '12'] or ['1', '2']: subprocess.run([sys.executable, os.path.join(H, 'wallsmake.py'), w] + [a for a in sys.argv[1:] if '=' in a], check=True)
