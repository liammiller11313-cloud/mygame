"""fast.py: gets the helper in C ready, once for whoever asks."""
import os, ctypes, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); W = os.path.join(HERE, 'work'); os.makedirs(W, exist_ok=True); _so, _c = os.path.join(W, 'fast.so'), os.path.join(HERE, 'fast.c')
if not os.path.exists(_so) or os.path.getmtime(_so) < os.path.getmtime(_c): subprocess.check_call(['gcc', '-O3', '-march=native', '-ffast-math', '-fopenmp', '-shared', '-fPIC', _c, '-o', _so, '-lm'])
C = ctypes.CDLL(_so)
