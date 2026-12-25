"""What the helicopter is made of. Everything goes by the place in the helicopter's own axes; what is pressed, riveted and lettered comes from decal.py."""
import bpy, numpy as np, math
from geo import *
from tree import Tree, X
import decal
G_ = lambda *c: rgb(*c)
OL, DK = rgb(78, 85, 54), rgb(52, 57, 38); PRIMER, BARE = rgb(122, 124, 84), rgb(150, 152, 152); SOOT, MUD, DUST = rgb(26, 24, 23), rgb(82, 66, 46), rgb(134, 118, 90)
class T(Tree):
    def __init__(s, name):
        super().__init__(name); n = s.n('ShaderNodeNewGeometry'); a, b, c = s.split(X(s, n.outputs['True Normal'])); s.nx, s.ny, s.nz = a, c, b * -1; s.ax = s.math('ABSOLUTE', s.x)
    def mask(s, *a): return s.math('MULTIPLY', *a)
    def top(s, a, b): return s.math('MAXIMUM', a, b)
    def low(s, a, b): return s.math('MINIMUM', a, b)
    def gt(s, a, b): return s.math('GREATER_THAN', a, b)
    def pick(s, sh, key, u, v):
        n = s.n('ShaderNodeTexImage', extension='EXTEND'); n.image = image(sh, key); n.interpolation = 'Linear'; o = SHEETS[sh]; s.put(n.inputs['Vector'], s.join((u - o.u0) / (o.w / decal.D), (v - o.v0) / (o.h / decal.D), 0)); return X(s, n.outputs['Color'])
SHEETS, IMG = {}, {}
MAKE = dict(L=lambda: decal.side(-1), R=lambda: decal.side(1), T=decal.top_, B=decal.belly, F=decal.front, D=decal.slid)
def image(sh, key):
    if sh not in SHEETS: SHEETS[sh] = MAKE[sh]()
    if (sh, key) not in IMG:
        s = SHEETS[sh]; a = np.ones((s.h, s.w, 4), np.float32)
        if key == 'col': a[..., :3] = s.col * s.tone[..., None]
        else: a[..., 0] = s.high; a[..., 1] = np.maximum(s.streak * .75, s.dirt); a[..., 2] = s.wear
        i = bpy.data.images.new(sh + key, s.w, s.h, alpha=False, float_buffer=True); i.colorspace_settings.name = 'Non-Color'; i.pixels.foreach_set(a.ravel()); i.pack(); IMG[sh, key] = i
    return IMG[sh, key]

def soot(t):
    """Where the exhaust has blown for years: from the two pipes back along the fairing and the boom."""
    r = t.math('SQRT', (t.ax - 1.25) * (t.ax - 1.25) + (t.y - (11.05 - .11 * (t.z - 5))) * (t.y - (11.05 - .11 * (t.z - 5)))); w = .62 + .15 * (t.z - 5)
    streak = t.noise(t.scale(t.P, (3.2, 3.2, .35)), 1, 3, .6); a = t.S(r + (streak - .5) * .9 * w, w * 1.45, w * .45) * t.S(t.z, 22, 6.5) * t.S(t.z, 4.0, 5.0); return t.math('MINIMUM', a * (.80 + .75 * streak), .97)
def door_wear(t):
    """Hands on the front and the back of the opening, boots on its sill."""
    o = t.S(t.x, -3.2, -3.3); inz = t.S(t.z, -4.1, -3.5) * t.S(t.z, 2.2, 1.7); f = t.top(t.S(t.math('ABSOLUTE', t.z + 3.56), .40, .04) * t.S(t.y, 3.3, 3.8) * t.S(t.y, 8.6, 7.6), t.S(t.y, 3.05, 3.40) * t.S(t.y, 3.72, 3.52) * inz); return f * o
def coat(t, base, high, dirt, wear, bleach=1., rough=.50, chips=1., rubbed=.66):
    """Old flat paint over primer over sheet metal; faded on top, chipped at its edges, dirty where water stands."""
    big, mid, fine = t.noise(t.P, .55, 2), t.noise(t.P, 5.5, 3, .58), t.noise(t.P, 26, 2)
    col = t.lit(base, .86 + .20 * big + .10 * (mid - .5)); up = t.S(t.ny, .25, .95); col = t.mix(col, t.mix(t.lit(col, 1.16), rgb(112, 112, 88), .22), up * bleach * (.55 + .5 * big))
    col = t.mix(col, t.lit(col, .30), dirt * (.45 + .45 * mid)); grime = t.S(t.nook(.22) * (.6 + .6 * mid), .12, 1.) ; col = t.mix(col, rgb(30, 29, 22), grime * .62)
    old = t.noise(t.P, 1.35, 4, .6); col = t.mix(col, t.mix(t.lit(col, 1.30), rgb(108, 106, 82), .45), t.S(old, .50, .80) * .60 * bleach); col = t.mix(col, t.lit(col, .70), t.S(old, .42, .18) * .5)
    drip = t.noise(t.join(t.x * 7, t.y * .5, t.z * 7), 1, 3, .6); col = t.mix(col, rgb(38, 36, 26), t.S(drip, .60, .86) * t.S(t.math('ABSOLUTE', t.ny), .7, .3) * .42)
    e = t.edge(.05); q = e * rubbed + mid * .52 + fine * .20 + (big - .5) * .50 + wear * .80; c = t.S(q, 1.00, 1.04) * chips; m = t.S(q, 1.11, 1.15) * chips; rub = t.S(q, .70, 1.04)
    fl = t.noise(t.P, 8.5, 4, .68) * .72 + t.noise(t.P, .75, 2) * .28 + wear * .24 + t.S(t.z, -9.5, -12) * .015; c = t.top(c, t.S(fl, .742, .756) * chips); m = t.top(m, t.S(fl, .785, .799) * chips)
    col = t.mix(col, t.lit(col, 1.34), rub * .5); col = t.mix(col, PRIMER, c * .9); col = t.mix(col, t.lit(BARE, .72 + .4 * fine), m)
    s = soot(t); col = t.mix(col, SOOT, s)
    n1 = t.noise(t.P, 2.2, 3); splash = t.S(t.y + (n1 - .5) * 1.7 - t.S(t.math('ABSOLUTE', t.z + 1), 9, 3) * .5, 3.15, 2.35) * t.S(t.y, -.2, .1) * t.S(t.z, 9, 6); spots = t.S(t.cells(t.P, 5.5), .26, .12) * t.S(t.noise(t.P, .9, 2), .48, .75) * t.S(t.y, 4.3, 2.9)
    mud = t.math('MAXIMUM', splash * .75 * n1, spots * .7); col = t.mix(col, MUD, mud)
    r = t.math('ADD', rough + .16 * (mid - .5) + .10 * big + .22 * dirt, .4 * s + .35 * mud - .1 * rub); r = r * (1 - m) + (.34 + .2 * fine) * m
    return t.done(col, t.math('MINIMUM', r, .95), m * .9 * (1 - s) * (1 - mud), high + .0016 * mid - .0045 * c - .002 * m + .004 * mud)
def airframe(name='Air', left='L'):
    t = T(name); fr = t.gt(t.math('ABSOLUTE', t.nz), .72); up = t.gt(t.ny, .72); dn = t.gt(t.ny, -.72) * -1 + 1; rt = t.gt(t.x, 0); c = h = None
    for sh, u, v, k in ((left, t.z, t.y, None), ('R', t.z, t.y, rt), ('T', t.z, t.x, up), ('B', t.z, t.x, dn), ('F', t.x, t.y, fr)):
        a, b = t.pick(sh, 'col', u, v), t.pick(sh, 'map', u, v); c = a if k is None else t.mix(c, a, k); h = b if k is None else t.mix(h, b, k)
    hi, di, we = t.split(h); return coat(t, c, hi, di, we + door_wear(t) * .55, rubbed=.34 if name == 'Boom' else .66)
def slid():
    t = T('Slid'); c, (hi, di, we) = t.pick('D', 'col', t.z, t.y), t.split(t.pick('D', 'map', t.z, t.y)); k = t.S(t.nx, -.5, -.9)      # on its face; its rim is plain
    hand = t.S(t.far(t.P, (-3.75, 5.87, 2.15)), .75, .1); return coat(t, t.mix(OL, c, t.gt(k, .5)), hi * k, di * k, we * k + hand * .45 + t.S(t.z, 2.05, 1.84) * .35 + t.S(t.y, 3.75, 3.5) * .2)
def plain(name, base=None, dark=False, **k):
    """Things bolted on, in the airframe's paint."""
    t = T(name); return coat(t, DK if dark else t.mix(DK, OL, t.gt(t.y, 3.06)) if base is None else base, .0, .0, door_wear(t) * .4 + .10, **k)
def metal(name, col, rough=.42, met=.85, worn=.5, bright=(170, 172, 172), dirt=.6, bump=.002, oil=0., scale=9., mud=0.):
    t = T(name); a, b, f = t.noise(t.P, scale, 3, .6), t.noise(t.P, 1.6, 2), t.noise(t.P, scale * 5, 2); e = t.edge(.04); q = e * .75 + a * .5 + (b - .5) * .4 + worn * .35; w = t.S(q, .80, 1.12)
    c = t.lit(col, .80 + .34 * a + .12 * b); c = t.mix(c, rgb(*bright), w * .75); n = t.S(t.nook(.16) * (.6 + .6 * a), .1, 1.); c = t.mix(c, rgb(24, 21, 17), t.math('MINIMUM', n * dirt + oil * t.S(b, .4, .8) * .5, .9)); r = rough + .18 * (a - .5) - .10 * w + .3 * n; m = met * (1 - .8 * n * dirt); h = bump * a
    if mud:
        # wet earth lies on the lower half and dries out upward; the top has only dust and what boots left
        n1, n2 = t.noise(t.P, 1.7, 3, .6), t.noise(t.P, 9, 4, .65); g = t.S(t.y + (n1 - .5) * .36 + (n2 - .5) * .22, .235, .10); g = t.top(g, t.S(t.cells(t.P, 5), .20, .10) * t.S(t.y, 1.9, .5) * t.S(n1, .45, .7)) * mud; dusty = t.S(t.y, 1.3, .2) * (.05 + .55 * n1) * mud; dry = t.lit(t.mix(MUD, DUST, t.S(n2, .35, .8) * .45), .75 + .4 * n2)
        c = t.mix(c, DUST, dusty * .42); c = t.mix(c, dry, g * .92); r = r * (1 - g) + .92 * g; r = r + .2 * dusty * (1 - g); m = m * (1 - g) * (1 - dusty * .5); h = h + .016 * g * n2 + .010 * g
    return t.done(c, r, m, h)
def rail():
    """The channels the doors run in: black grease inside, the lip that carries the rollers and every hand and boot rubbed to bare steel."""
    t = T('Rail'); a, f, b = t.noise(t.P, 7, 4, .6), t.noise(t.scale(t.P, (30, 30, 1.2)), 1, 3), t.noise(t.P, 1.1, 2); lip = t.S(t.ax, 3.700, 3.722); e = t.edge(.03); q = lip * .55 + e * .55 + a * .45 + (b - .5) * .5 + t.S(t.z, 2.2, 1.6) * t.S(t.z, -4, -3) * .16
    w = t.S(q, .72, .98); c = t.lit(rgb(54, 56, 52), .7 + .5 * a); c = t.mix(c, t.lit(rgb(176, 174, 168), .62 + .55 * f), w); n = t.S(t.nook(.14), .15, .9); c = t.mix(c, rgb(16, 14, 11), n * .75); return t.done(c, .52 - .2 * w + .14 * f + .1 * n, .35 + .55 * w, .003 * a + .002 * f * w)
def reveal():
    """The metal in the openings: dark, and on the door's sill a plate that boots have polished."""
    t = T('Reveal'); a, b, f = t.noise(t.P, 7, 3, .6), t.noise(t.P, 1.5, 2), t.noise(t.scale(t.P, (3, 1, 30)), 1, 2); sill = t.gt(t.ny, .7) * t.S(t.y, 3.6, 3.55) * t.S(t.x, -3.3, -3.35); hand = door_wear(t)
    e = t.edge(.05); q = e * .5 + a * .55 + (b - .5) * .5 + hand * .55; m = t.S(q, .98, 1.06); c = t.mix(t.lit(OL, .62 + .3 * a), t.lit(BARE, .6 + .4 * f), m)
    z = t.math('PINGPONG', t.z + .85, .16) ; x = t.math('PINGPONG', t.x, .05); tread = t.S(t.math('ABSOLUTE', z - .08 + (x - .025) * 1.6), .030, .015); steel = t.lit(rgb(118, 120, 118), .55 + .5 * a + .25 * tread); steel = t.mix(steel, rgb(38, 32, 25), t.S(a * .5 + b * .5, .42, .75) * (1 - tread * .7) * .8); c = t.mix(c, steel, sill)
    n = t.S(t.nook(.2), .2, 1.); c = t.mix(c, rgb(22, 20, 16), n * .5); return t.done(c, .52 + .2 * (a - .5) - .12 * sill * tread, t.top(m * .8, sill * .85), .010 * tread * sill + .002 * a)
def flat(name, col, rough=.7, mott=.25, bump=.0015, scale=8., edge=.25, met=0.):
    t = T(name); a, b = t.noise(t.P, scale, 3), t.noise(t.P, 1.4, 2); c = t.lit(col, 1 - mott + mott * (a + b)); c = t.mix(c, t.lit(col, 2.1), t.edge(.04) * edge * a); c = t.mix(c, t.lit(col, .3), t.S(t.nook(.18), .2, 1.) * .6); return t.done(c, rough + .15 * (a - .5), met, bump * a)
def burnt():
    """Pipes that have glowed: brown and blue toward the mouth, white ash and soot at its lip."""
    t = T('Burnt'); a, b = t.noise(t.P, 6, 4, .65), t.noise(t.P, 20, 2); k = t.S(t.z + (a - .5) * .5, 3.9, 5.2); c = t.mix(rgb(92, 84, 76), rgb(112, 74, 48), t.S(k, .1, .45)); c = t.mix(c, rgb(66, 62, 78), t.S(k, .45, .68) * .7); c = t.mix(c, rgb(38, 33, 30), t.S(k, .72, 1.)); c = t.lit(c, .65 + .6 * a); c = t.mix(c, rgb(128, 72, 38), t.S(b * .5 + a * .6, .68, .8) * .6)
    return t.done(c, .5 + .3 * a + .1 * k, .55 * (1 - k * .5), .006 * a + .002 * b)
def blade():
    t = T('Blade'); c, s = math.cos(math.pi / 4), math.sin(math.pi / 4); r = t.x * c - t.z * s; f = t.x * s + t.z * c      # blade0 stands at 45 degrees: along it, across it (- is the front)
    a, b, st = t.noise(t.P, 5, 3), t.noise(t.P, .8, 2), t.noise(t.scale(t.P, (.7, 1, .7)), 1, 3); e = t.edge(.04); col = t.lit(rgb(38, 39, 40), .8 + .35 * a + .2 * b); col = t.mix(col, rgb(70, 68, 62), t.S(t.noise(t.join(r * .35, f * 9, 0), 1, 3), .5, .85) * .35)
    tip = t.gt(r, 18.95); col = t.mix(col, t.lit(rgb(226, 148, 44), .78 + .3 * a), tip); front = t.S(f + (a - .5) * .06, -.235, -.262) * t.gt(r, 3.0); col = t.mix(col, t.lit(rgb(140, 141, 140), .7 + .4 * a), front * (1 - tip * .3)); root = t.S(r, 2.65, 2.55); col = t.mix(col, rgb(60, 62, 62), root)
    pit = t.S(t.noise(t.P, 30, 2), .62, .75) * t.S(f, -.12, -.28) * t.gt(r, 9); col = t.mix(col, rgb(24, 23, 22), pit * .5)
    seam = t.S(t.math('ABSOLUTE', t.math('PINGPONG', r, 2.1) - 1.0), .03, .012) * t.gt(f, -.22); return t.done(col, .48 + .2 * (a - .5) - .1 * front, front * .8 + root * .5, .001 * a - .006 * seam + .004 * tip)
def tailblade():
    t = T('TailBlade'); a = t.noise(t.P, 9, 3); e = t.edge(.03); col = t.lit(rgb(36, 37, 39), .8 + .4 * a); col = t.mix(col, t.lit(rgb(178, 34, 30), .8 + .3 * a), t.gt(t.z, 1.72)); col = t.mix(col, t.lit(rgb(214, 213, 205), .82 + .25 * a), t.gt(t.z, 1.98)); col = t.mix(col, rgb(70, 70, 68), t.S(e * .8 + a * .5, .85, 1.1) * .7); return t.done(col, .45 + .2 * (a - .5), 0, .001 * a)
def tread():
    t = T('Tread'); a = t.noise(t.P, 4, 3); u, v = t.x + t.z, t.x - t.z; p = t.math('PINGPONG', u * 1., .075); q = t.math('PINGPONG', v, .075); d = t.top(t.S(p, .018, .006) , t.S(q, .018, .006)); c = t.lit(rgb(74, 75, 74), .7 + .5 * a); c = t.mix(c, rgb(150, 150, 146), d * t.S(a, .3, .6) * .7); c = t.mix(c, MUD, t.S(a, .45, .75) * (1 - d) * .85); return t.done(c, .5 + .3 * a - .15 * d, .8 * (1 - t.S(a, .45, .75) * (1 - d)), .010 * d)
def ribbed_glass(): return flat('Glass', rgb(30, 46, 52), .1, 0, 0)
BUILD = {'skin': airframe, 'cowl': lambda: airframe('Cowl'), 'fairing': lambda: airframe('Fair'), 'boom': lambda: airframe('Boom'), 'fin': lambda: airframe('Fin'), 'doorpaint': slid, 'reveal': reveal,
  'inside': lambda: flat('Inside', rgb(44, 47, 36), .75, .3), 'pocket': lambda: flat('Pocket', rgb(13, 16, 18), .35, .3, 0), 'dark': lambda: flat('Dark', rgb(18, 18, 16), .9), 'paint': lambda: plain('Paint'), 'boomdark': lambda: plain('BoomDark', DK), 'rim': lambda: metal('Rim', rgb(36, 38, 33), .5, .5, .30, (120, 122, 118), .5), 'rail': rail,
  'chrome': lambda: metal('Chrome', rgb(168, 169, 168), .28, .95, .4, (205, 205, 200), .5), 'steel': lambda: metal('Steel', rgb(116, 118, 120), .38, .9, .5, (178, 178, 176), .75, .003, .5), 'gun': lambda: metal('Gun', rgb(52, 53, 56), .46, .8, .45, (128, 129, 128), .7, .003, .3), 'black': lambda: flat('Black', rgb(28, 29, 30), .55, .25, .001, 8., .5), 'rubber': lambda: flat('Rubber', rgb(26, 26, 25), .85),
  'burnt': burnt, 'soot': lambda: flat('Soot', rgb(15, 13, 12), .95, .4, .004), 'duct': lambda: flat('Duct', rgb(20, 21, 19), .8, .3), 'skid': lambda: metal('Skid', rgb(54, 55, 57), .46, .8, .55, (140, 140, 136), .6, .003, 0., 7., .95), 'shoe': lambda: metal('Shoe', rgb(98, 96, 92), .42, .9, .8, (172, 170, 164), .5, .006, 0., 12., .55),
  'tread': tread, 'blade': blade, 'tailblade': tailblade, 'lamp': lambda: metal('Lamp', rgb(48, 49, 52), .44, .75, .5, (140, 141, 140), .6), 'mirror': lambda: flat('Mirror', rgb(190, 192, 190), .15, .05, 0, 8., 0, .95), 'white': lambda: flat('White', rgb(200, 200, 194), .6), 'glass': ribbed_glass}
DONE = {}
def mats(n):
    """Fills the material of that name (the cuts have made some of them empty already)."""
    if n not in DONE:
        m = BUILD[n](); old = bpy.data.materials.get(n)
        if old is not None and old is not m: old.user_remap(m); bpy.data.materials.remove(old)
        m.name = n; DONE[n] = m
    return DONE[n]
