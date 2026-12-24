"""fast.py: gets the helper in C ready, once for whoever asks. Two guns may ask in the same second: each builds its own file and puts it in place in one step. (Not named .so: python would take it for the module.)"""
import os, ctypes, subprocess
HERE = os.path.dirname(os.path.abspath(__file__)); _so, _c = os.path.join(HERE, 'fast.lib'), os.path.join(HERE, 'fast.c')
if not os.path.exists(_so) or os.path.getmtime(_so) < os.path.getmtime(_c):
    _t = f'{_so}.{os.getpid()}'; subprocess.check_call(['gcc', '-O3', '-march=native', '-ffast-math', '-fopenmp', '-shared', '-fPIC', _c, '-o', _t, '-lm']); os.replace(_t, _so)
C = ctypes.CDLL(_so)
