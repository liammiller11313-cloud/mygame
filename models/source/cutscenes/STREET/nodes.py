"""What things are made of: Principled materials out of nodes, fed by G, T, K (geo.py) and by the place in the room.
A tiny language over the nodes, so that a paint is a few lines."""
import bpy, os
import numpy as np
from geo import rgb

class X:
    """A socket one can reckon with."""
    def __init__(s, t, o): s.t, s.o = t, o
    def _m(s, op, *a): return s.t.math(op, s, *a)
    def __add__(s, b): return s._m('ADD', b)
    __radd__ = __add__
    def __sub__(s, b): return s._m('SUBTRACT', b)
    def __rsub__(s, b): return s.t.math('SUBTRACT', b, s)
    def __mul__(s, b): return s._m('MULTIPLY', b)
    __rmul__ = __mul__
    def __truediv__(s, b): return s._m('DIVIDE', b)

class Tree:
    def __init__(s, name):
        s.m = bpy.data.materials.new(name); s.m.use_nodes = True; s.nt = s.m.node_tree; s.nt.nodes.clear(); s.memo = {}
        s.G, s.T, s.K, s.Q = (s.attr(a) for a in 'GTKP')
        geo = s.n('ShaderNodeNewGeometry'); p = X(s, geo.outputs['Position']); x, y, z = s.split(p); s.P = s.join(x, z, y * -1); s.x, s.y, s.z = x, z, y * -1
        s.k0, s.k1, s.k2 = s.split(s.K)
    def n(s, kind, **k):
        n = s.nt.nodes.new(kind)
        for a, b in k.items(): setattr(n, a, b)
        return n
    def put(s, sock, v):
        if isinstance(v, X): s.nt.links.new(v.o, sock)
        elif hasattr(v, '__len__'):
            sock.default_value = tuple(v) + ((1,) if len(sock.default_value) == 4 and len(v) == 3 else ())
        else:
            try: sock.default_value = v
            except (TypeError, ValueError): sock.default_value = (v, v, v, 1) if len(sock.default_value) == 4 else (v, v, v)
    def attr(s, a): return X(s, s.n('ShaderNodeAttribute', attribute_name=a).outputs['Vector'])
    def math(s, op, *a, clamp=False):
        n = s.n('ShaderNodeMath', operation=op, use_clamp=clamp)
        for i, v in enumerate(a): s.put(n.inputs[i], v)
        return X(s, n.outputs[0])
    def split(s, v): n = s.n('ShaderNodeSeparateXYZ'); s.put(n.inputs[0], v); return [X(s, o) for o in n.outputs]
    def join(s, *a):
        n = s.n('ShaderNodeCombineXYZ')
        for i, v in enumerate(a): s.put(n.inputs[i], v)
        return X(s, n.outputs[0])
    def scale(s, v, k):
        n = s.n('ShaderNodeVectorMath', operation='MULTIPLY'); s.put(n.inputs[0], v); s.put(n.inputs[1], k if hasattr(k, '__len__') or isinstance(k, X) else (k, k, k)); return X(s, n.outputs[0])
    def shift(s, v, k):
        n = s.n('ShaderNodeVectorMath', operation='ADD'); s.put(n.inputs[0], v); s.put(n.inputs[1], k); return X(s, n.outputs[0])
    def far(s, v, c): n = s.n('ShaderNodeVectorMath', operation='DISTANCE'); s.put(n.inputs[0], v); s.put(n.inputs[1], c); return X(s, n.outputs['Value'])
    def noise(s, v, k=1., detail=2., rough=.5, bend=0.):
        """0..1, spread wide enough to use."""
        n = s.n('ShaderNodeTexNoise'); s.put(n.inputs['Vector'], s.scale(v, k)); n.inputs['Scale'].default_value = 1; n.inputs['Detail'].default_value = detail; n.inputs['Roughness'].default_value = rough; n.inputs['Distortion'].default_value = bend
        return s.S(X(s, n.outputs[0]), .22, .78, soft=False)
    def cells(s, v, k=1., edge=False, rnd=1.):
        n = s.n('ShaderNodeTexVoronoi', feature='DISTANCE_TO_EDGE' if edge else 'F1'); s.put(n.inputs['Vector'], s.scale(v, k)); n.inputs['Scale'].default_value = 1; n.inputs['Randomness'].default_value = rnd; return X(s, n.outputs['Distance'])
    def S(s, x, a, b, soft=True):
        n = s.n('ShaderNodeMapRange', interpolation_type='SMOOTHSTEP' if soft else 'LINEAR', clamp=True); s.put(n.inputs['Value'], x); s.put(n.inputs['From Min'], a); s.put(n.inputs['From Max'], b); return X(s, n.outputs[0])
    def mix(s, a, b, f, kind='MIX'):
        n = s.n('ShaderNodeMix', data_type='RGBA', blend_type=kind); c = [i for i in n.inputs if i.type == 'RGBA']; s.put(n.inputs[0], f); s.put(c[0], a); s.put(c[1], b); return X(s, next(o for o in n.outputs if o.type == 'RGBA'))
    def lit(s, c, k):
        """A color times a number."""
        return s.scale(c, s.join(k, k, k) if isinstance(k, X) else k) if isinstance(c, X) else s.scale(s.join(*c), s.join(k, k, k) if isinstance(k, X) else k)
    def edge(s, d=.05):
        """1 where two faces meet outward."""
        if ('e', d) not in s.memo: n = s.n('ShaderNodeAmbientOcclusion', inside=True, only_local=True, samples=2); n.inputs['Distance'].default_value = d; s.memo['e', d] = s.S(X(s, n.outputs['AO']), .97, .45, soft=False)
        return s.memo['e', d]
    def nook(s, d=.2):
        """1 where dust stays."""
        if ('n', d) not in s.memo: n = s.n('ShaderNodeAmbientOcclusion', samples=2); n.inputs['Distance'].default_value = d; s.memo['n', d] = s.S(X(s, n.outputs['AO']), .9, .3, soft=False)
        return s.memo['n', d]
    def image(s, path, v=None):
        n = s.n('ShaderNodeTexImage', extension='EXTEND'); n.image = path; n.interpolation = 'Cubic'; s.put(n.inputs['Vector'], v if v is not None else s.Q); return X(s, n.outputs['Color'])
    def done(s, color, rough=.5, metal=0., high=None, strong=1.):
        """high: a height in studs."""
        b = s.n('ShaderNodeBsdfPrincipled'); o = s.n('ShaderNodeOutputMaterial'); s.nt.links.new(b.outputs[0], o.inputs[0])
        s.put(b.inputs['Base Color'], color); s.put(b.inputs['Roughness'], rough); s.put(b.inputs['Metallic'], metal)
        if high is not None:
            u = s.n('ShaderNodeBump'); u.inputs['Strength'].default_value = strong; u.inputs['Distance'].default_value = 1; s.put(u.inputs['Height'], high); s.nt.links.new(u.outputs[0], b.inputs['Normal'])
        return s.m

