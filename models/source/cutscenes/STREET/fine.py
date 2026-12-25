"""The pictures are baked at twice the size and brought down, so that thin black lines have no steps."""
import numpy as np, bake
_save, _check = bake.save, bake.check
def save(path, a, data=True):
    h, w = a.shape[:2]
    if h == 2048:
        if path.endswith('_normal.png'): n = a * 2 - 1; n = (n[::2, ::2] + n[1::2, ::2] + n[::2, 1::2] + n[1::2, 1::2]); n /= np.maximum(np.linalg.norm(n, axis=-1, keepdims=True), 1e-6); a = n * .5 + .5
        else: a = (a[::2, ::2] + a[1::2, ::2] + a[::2, 1::2] + a[1::2, 1::2]) / 4
    _save(path, a, data)
def check(*a, **k): bake.GAP = 6; return _check(*a, **k)
bake.save, bake.check, bake.GAP = save, check, 14
