"""python sheet.py out.png a.png b.png ... : pictures two side by side"""
import bpy, sys, numpy as np
out, *P = sys.argv[1:]; I = []
for p in P: i = bpy.data.images.load(p); w, h = i.size; a = np.empty(w * h * 4, np.float32); i.pixels.foreach_get(a); I.append(a.reshape(h, w, 4))
h, w = max(i.shape[0] for i in I), max(i.shape[1] for i in I); n = (len(I) + 1) // 2; A = np.zeros((n * h, 2 * w, 4), np.float32); A[..., 3] = 1
for k, i in enumerate(I): r, c = k // 2, k % 2; y = (n - 1 - r) * h; A[y:y + i.shape[0], c * w:c * w + i.shape[1]] = i
o = bpy.data.images.new('o', 2 * w, n * h); o.pixels.foreach_set(A.ravel()); o.filepath_raw = out; o.file_format = 'PNG'; o.save()
