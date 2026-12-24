"""build.py: makes the TeslaRifle from nothing: shape (gun.py), surface (paint.py), the four pictures, TeslaRifle.glb and gun.json into final/.
build.py clay right,hip | all | paint | check | see hero,hip,aim@phone lit=2 | way Trigger | finals      (families/ak.py, main(), says more). Pictures show the lights as the game puts them there; lit= how many strips still burn."""
import os, sys, json
import gun, paint, ak, files as fi, shape as sh, firstperson as fp
LIT = next((int(q.split('=')[1]) for q in sys.argv if q.startswith('lit=')), None)
make0, stage0, draw0 = fi.make, sh.stage, fp.Scene.draw
def make(*a, **k):
    n = make0(*a, **k); p = os.path.join(gun.OUT, 'gun.json'); d = json.load(open(p)); d['lights'] = gun.LIGHTS; d['always'] = gun.ALWAYS; json.dump(d, open(p, 'w'), indent=1); return n
fi.make = make
COLOUR = dict(yellow=(1.0, .86, .0), white=(1.0, .96, .90), violet=(.55, .25, 1.0), blue=(.2, .4, 1.0))
def neon(put, strength=1.3):
    """The glowing plates as the game draws them. put: gun's own place -> the scene's."""
    import bpy; from mathutils import Matrix, Vector
    out = []; n = len(gun.LIGHTS) if LIT is None else LIT
    for q in gun.LIGHTS[len(gun.LIGHTS) - n:] + gun.ALWAYS:
        a, f = Vector(q['along']).normalized(), Vector(q['faces']).normalized(); b = f.cross(a); l, w, t = q['size']; bpy.ops.mesh.primitive_cube_add(size=1); o = bpy.context.object; m = bpy.data.materials.new('Neon'); m.use_nodes = True; s = m.node_tree.nodes['Principled BSDF']; s.inputs['Base Color'].default_value = (0, 0, 0, 1); s.inputs['Emission Color'].default_value = (*COLOUR[q['color']], 1); s.inputs['Emission Strength'].default_value = strength * (.80 if q['color'] == 'yellow' else 1); o.data.materials.append(m); c = q['at']
        o.matrix_world = put @ Matrix(((a[0], b[0], f[0], c[0]), (a[1], b[1], f[1], c[1]), (a[2], b[2], f[2], c[2]), (0, 0, 0, 1))) @ Matrix.Diagonal((l, w, t, 1)); o.name = 'Neon'; out.append(o)
    return out
def stage(objs, *a, **k):
    from mathutils import Matrix
    f = stage0(objs, *a, **k); z = f((0, 0, 0)); neon(Matrix(((f.k, 0, 0, z[0]), (0, f.k, 0, z[1]), (0, 0, f.k, z[2]), (0, 0, 0, 1)))); return f
sh.stage = stage
def draw(s, out, size=(1920, 1080), aim=False, *a, **k):
    import bpy; from mathutils import Matrix
    g = neon(s.C @ Matrix(fp.view(s.klass, s.k, s.about['points']['Sight'], aim, s.hip, s.tilt).tolist())); draw0(s, out, size, aim, *a, **k); [bpy.data.objects.remove(o) for o in g]; return out
fp.Scene.draw = draw
if __name__ == '__main__': ak.main(os.path.join(gun.HERE if os.path.basename(gun.HERE) != 'final' else os.path.dirname(gun.HERE), 'build.py'), gun, paint)
