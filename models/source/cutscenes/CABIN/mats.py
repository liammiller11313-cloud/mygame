"""What the cabin is made of. Everything is painted by where it is, in the helicopter's axes (x right, y up, z aft)."""
from stuff import *
INTERIOR, PADDING, OLIVE_DARK, OLIVE = (40, 42, 34), (62, 66, 52), (52, 57, 38), (78, 85, 54)
SEAT, STRAP, TUBE, NET, PANEL, CUSHION = (118, 36, 30), (150, 124, 62), (150, 152, 150), (92, 88, 64), (26, 28, 29), (54, 58, 50)
RED, WHITE, GUN, BLACK, AMBER, STEEL = (188, 32, 28), (230, 230, 226), (46, 47, 50), (20, 20, 22), (226, 148, 44), (128, 131, 136)
MUD, GREEN = (92, 78, 56), (0, 128, 76)
_m = {}
def once(name, f, *a, **k):
    if name not in _m: _m[name] = f(name, *a, **k)
    return _m[name]
A = lambda c, k=1.: np.minimum(np.array(lin(*c)) * k, 1)

class N(Mix):
    def __init__(s, name): super().__init__(name); s.R = s.room(); s.X = s.xyz(s.R)
    def abs(s, a): return s.math('ABSOLUTE', a)
    def frac(s, a): return s.math('FRACT', a)
    def max(s, a, b): return s.math('MAXIMUM', a, b)
    def min(s, a, b): return s.math('MINIMUM', a, b)
    def line(s, x, at, w, soft=.4): return s.step(s.abs(s.sub(x, at)), w, w * soft)            # 1 on a line w to each side
    def len2(s, a, b): return s.math('SQRT', s.add(s.mul(a, a), s.mul(b, b)))
    def dots(s, a, b, pa, r, at=0.):
        """1 on dots of radius r every pa along a, on the line b = at"""
        fa = s.mul(s.sub(s.frac(s.math('DIVIDE', a, pa)), .5), pa); return s.step(s.len2(fa, s.sub(b, at)), r, r * .55)

def quilt(name, ax, org, size, base=PADDING, pitch=.46, stain=None, seed=0., dirt=.35):
    """Padding sewn in diamonds, a tape round its edge. ax: which two axes run along it; org, size: its lower corner and how big. stain: (a, b, r)."""
    n = N(name); a, b = (n.sub(n.X['xyz'.index(q)], o) for q, o in zip(ax, org)); b_ = A(base)
    w = n.noise(1.3, n.R, 2, .5, 0, seed + 3); a2 = n.add(a, n.mul(n.sub(w, .5), .05)); u, v = n.math('DIVIDE', n.add(a2, b), pitch), n.math('DIVIDE', n.sub(a2, b), pitch)
    fu, fv = (n.mul(n.abs(n.sub(n.frac(q), .5)), 2.) for q in (u, v)); g = n.max(fu, fv)      # 1 on the seams
    puff = n.math('SQRT', n.math('MAXIMUM', n.mul(n.sub(1, n.mul(fu, fu)), n.sub(1, n.mul(fv, fv))), 0.))
    e = n.min(n.min(a, n.sub(size[0], a)), n.min(b, n.sub(size[1], b))); tape = n.step(e, .115, .095); puff = n.mul(puff, n.sub(1, tape)); puff = n.mul(puff, n.step(e, .09, .22))
    st = n.max(n.mul(n.step(fu, .90, .95), n.step(n.abs(n.sub(n.frac(n.mul(v, 4.)), .5)), .34, .28)), n.mul(n.step(fv, .90, .95), n.step(n.abs(n.sub(n.frac(n.mul(u, 4.)), .5)), .34, .28))); st = n.mul(st, n.sub(1, tape))
    st2 = n.mul(n.line(e, .078, .014), n.step(n.abs(n.sub(n.frac(n.mul(n.add(a, b), 8.)), .5)), .33, .27))
    big = n.noise(1.1, n.R, 5, .62, .6, seed + 5); fine = n.noise(30, n.R, 2, .6, 0, seed + 6); wr = n.noise(5.5, n.R, 3, .55, 1.6, seed + 7)
    c = n.new_mix(b_ * 1.65, n.add(.50, n.add(n.mul(puff, .38), n.mul(fine, .24)))); c = n.mix(c, b_ * np.array((1.55, 1.42, 1.15)), n.mul(n.step(big, .5, .72), n.mul(puff, .45)))
    c = n.mix(c, b_ * .62, tape); c = n.new_mix(c, n.add(.85, n.mul(n.noise(3, n.R, 3, .6, 0, seed + 8), .3))); c = n.mix(c, A((150, 144, 112), .75), n.mul(n.max(st, st2), .55))
    low = n.mul(n.step(b, .9, 0.), n.step(n.noise(2.6, n.R, 5, .65, .4, seed + 9), .38, .68)); c = n.mix(c, A(MUD, .55), n.mul(low, dirt)); ro = n.add(.72, n.mul(fine, .16))
    if stain:
        for (sa, sb, r, col, k) in stain:
            d = n.len2(n.sub(a, sa), n.mul(n.sub(b, sb), .8)); d = n.add(d, n.mul(n.sub(n.noise(1.7, n.R, 3, .55, .5, seed + 11 + sa), .5), r * 1.3)); q = n.step(d, r, r * .84); rim = n.line(d, r * .93, r * .10); c = n.mix(c, n.mix(c, A(col), .9), n.mul(n.add(n.mul(q, .60), n.mul(rim, .40)), k)); ro_s = n.mul(q, k)
    h = n.add(n.mul(puff, 1.), n.add(n.mul(n.step(g, .86, .97), n.mul(n.sub(1, tape), -.12)), n.add(n.mul(tape, .42), n.mul(n.sub(wr, .5), n.mul(puff, .35))))); h = n.add(h, n.mul(fine, .035))
    return n.done(c, ro, 0., h, .085)

def paint(name, base, rough=.55, wear=.7, seed=0., bare=(136, 138, 136), dirt=0., low=3.5, rows=(), dots=None, seams=(), r=.03, grease=.0):
    """Paint on sheet metal, gone at the edges. rows: rivets as (along axis, across axis, at, every). seams: (axis, at)."""
    n = N(name); b = A(base); big = n.noise(1.5, n.R, 5, .62, .5, seed); f = n.noise(24, n.R, 3, .6, 0, seed + 1); c = n.new_mix(b, n.add(.74, n.add(n.mul(big, .34), n.mul(f, .18)))); h = n.mul(f, .06); ro = n.add(rough - .08, n.mul(big, .22)); met = 0.
    for ax, at in seams: s_ = n.line(n.X['xyz'.index(ax)], at, .022, .3); c = n.mix(c, b * .25, n.mul(s_, .8)); h = n.sub(h, n.mul(s_, .9)); hi = n.line(n.X['xyz'.index(ax)], at + .035, .014); c = n.mix(c, b * 1.7, n.mul(hi, .3))
    for al, ac, at, ev in rows:
        q = n.dots(n.X['xyz'.index(al)], n.X['xyz'.index(ac)], ev, .042, at); q2 = n.dots(n.X['xyz'.index(al)], n.X['xyz'.index(ac)], ev, .07, at); c = n.mix(c, b * .55, n.mul(n.sub(q2, q), .55)); c = n.mix(c, b * 1.45, n.mul(q, .45)); h = n.add(h, n.mul(q, .9))
    e = n.mul(n.edge(r, .02, .25), n.step(n.noise(6, n.R, 5, .66, 0, seed + 2), .34, .58)); ch = n.step(n.noise(3.4, n.R, 6, .72, .3, seed + 3), .665, .69); ch = n.mul(ch, .7); m = n.math('MAXIMUM', e, ch); m = n.mul(m, wear); c = n.mix(c, A(bare, .8), m); met = n.mul(m, .85); ro = n.add(ro, n.mul(m, -.12)); h = n.sub(h, n.mul(ch, .10))
    if dirt: d = n.mul(n.step(n.X[1], low + 1.1, low), n.step(n.noise(2.4, n.R, 6, .66, .5, seed + 5), .32, .62)); c = n.mix(c, A(MUD, .6), n.mul(d, dirt)); ro = n.add(ro, n.mul(d, .25 * dirt)); met = n.mul(met, n.sub(1, n.mul(d, dirt)))
    if grease: d = n.step(n.noise(1.9, n.R, 5, .6, 1.4, seed + 6), .55, .7); c = n.mix(c, b * .45, n.mul(d, grease)); ro = n.sub(ro, n.mul(d, .22 * grease))
    return n.done(c, ro, met, h, .03)

RINGS = [(-3.0, -.85), (-1.35, -2.75), (-1.35, .9), (.75, -2.75), (.75, .9), (-2.6, 2.6)]
def floor(name):
    """Tread plate under what is left of its dark paint: bright where boots come in over the sill and go to the seats."""
    n = N(name); x, y, z = n.X; p = .27; b = A((58, 60, 50)); bare = A((150, 151, 147)); u, v = n.math('DIVIDE', x, p), n.math('DIVIDE', z, p); i = n.math('FLOOR', u); j = n.math('FLOOR', v); par = n.math('PINGPONG', n.add(i, j), 1.); fx, fz = n.sub(n.frac(u), .5), n.sub(n.frac(v), .5)
    r1, r2 = n.mul(n.add(fx, fz), .7071), n.mul(n.sub(fx, fz), .7071); la = n.add(n.mul(r1, par), n.mul(r2, n.sub(1, par))); sh = n.add(n.mul(r2, par), n.mul(r1, n.sub(1, par))); d = n.len2(n.math('DIVIDE', la, .47), n.math('DIVIDE', sh, .15)); bar = n.step(d, 1., .62)
    big = n.noise(.9, n.R, 6, .64, .4, 3); mid = n.noise(3.2, n.R, 5, .66, .3, 4); fine = n.noise(26, n.R, 3, .6, 0, 5)
    door = n.mul(n.step(x, -.6, -3.2), n.step(n.abs(n.add(z, .85)), 3.1, 1.6)); path = n.mul(n.step(n.abs(n.add(x, .6)), 2.3, .5), .75); traffic = n.math('MAXIMUM', door, path)
    w = n.add(n.mul(traffic, .55), n.add(n.mul(n.sub(big, .5), 1.1), n.mul(n.sub(mid, .5), .8))); flat = n.step(w, .30, .62); top = n.step(w, -.05, .25); bare_ = n.add(n.mul(bar, top), n.mul(n.sub(1, bar), n.mul(flat, .85)))
    c = n.new_mix(b, n.add(.62, n.add(n.mul(big, .4), n.mul(fine, .3)))); mc = n.new_mix(bare, n.add(.55, n.add(n.mul(mid, .5), n.mul(fine, .25)))); c = n.mix(c, mc, n.mul(bare_, .9)); c = n.new_mix(c, n.add(.80, n.mul(bar, .22))); ring = n.mul(n.step(d, 1.45, 1.05), n.sub(1, bar)); c = n.new_mix(c, n.sub(1, n.mul(ring, .4)))
    # where boxes were dragged in over the sill
    scr = n.step(n.abs(n.sub(n.noise(2.1, n.room((.22, 1, 3.2)), 2, .5, .25, 9), .5)), .007, .0); scr = n.mul(scr, n.mul(n.step(x, .8, -1.8), n.step(n.noise(1.4, n.R, 2, .5, 0, 8), .42, .55))); c = n.mix(c, bare * 1.05, n.mul(scr, .7))
    met = n.math('MAXIMUM', n.mul(bare_, .85), n.mul(scr, .8)); ro = n.add(.44, n.add(n.mul(n.sub(1, bare_), .22), n.mul(n.sub(mid, .5), .25))); h = n.add(n.mul(bar, 1.), n.add(n.mul(fine, .06), n.mul(scr, -.2)))
    for ax, at in ((2, -.95), (2, 1.98), (0, -.3)):
        g = n.line(n.X[ax], at, .026, .4); c = n.mix(c, b * .12, n.mul(g, .9)); h = n.mix(n.grey(h), n.grey(-.6), g); h = n.xyz(h)[0]; band = n.line(n.X[ax], at, .13, .9); h = n.mul(h, n.sub(1, n.mul(n.sub(band, g), .8)))
        for s in (-.085, .085): q = n.dots(n.X[2 - ax], n.X[ax], .34, .036, at + s); c = n.mix(c, bare * .8, n.mul(q, .7)); h = n.add(h, n.mul(q, .8)); met = n.math('MAXIMUM', met, n.mul(q, .6))
        met = n.mul(met, n.sub(1, g))
    for rx, rz in RINGS:                                    # the dishes the tie-down rings lie in
        d = n.len2(n.sub(x, rx), n.sub(z, rz)); q = n.step(d, .225, .205); lip = n.line(d, .235, .028); depth = n.step(d, .21, .08); c = n.mix(c, n.new_mix(b * .5, n.add(.6, n.mul(mid, .6))), q); c = n.mix(c, bare * .9, n.mul(lip, .75)); h = n.mul(h, n.sub(1, n.step(d, .27, .25))); h = n.sub(h, n.mul(depth, 1.6)); h = n.add(h, n.mul(lip, .5)); met = n.add(n.mul(met, n.sub(1, q)), n.mul(lip, .4)); ro = n.add(ro, n.mul(q, .12))
    mud = n.mul(n.step(n.add(n.mul(door, .16), n.noise(2.0, n.R, 6, .68, .8, 14)), .60, .74), n.step(n.noise(11, n.R, 3, .7, 0, 15), .3, .6)); mud = n.mul(mud, n.sub(1, n.mul(bar, .55))); c = n.mix(c, A(MUD, .75), n.mul(mud, .62)); ro = n.add(ro, n.mul(mud, .3)); met = n.mul(met, n.sub(1, n.mul(mud, .8)))
    return n.done(c, ro, met, h, .022)

def canvas(name, base=SEAT, seed=0., seams=(), wear=(), fold=1., patch=None, flat=False):
    """Heavy cotton duck. seams: (axis, at) double stitched; wear: (x, y, z, r) paler where people sat."""
    n = N(name); b = A(base); big = n.noise(1.2, n.R, 5, .6, .4, seed); w1 = n.noise(20, n.room((1, .25, 1)), 2, .5, 0, seed + 1); w2 = n.noise(20, n.room((.25, 1, .25)), 2, .5, 0, seed + 2); f = n.mul(n.add(w1, w2), .5); c = n.new_mix(b, n.add(.60, n.add(n.mul(big, .45), n.mul(f, .40)))); fade = b * np.array((1.55, 1.9, 1.9)) + .012
    e = n.mul(n.edge(.05, .015, .16), n.step(n.noise(7, n.R, 4, .6, 0, seed + 3), .25, .6)); c = n.mix(c, fade * 1.2, n.mul(e, .55)); cr = n.noise(1.5, n.room((1, .5, 1) if not flat else (1, 1, 1)), 3, .5, 2.6, seed + 4); cr = n.mul(n.abs(n.sub(cr, .5)), 4.); cr = n.math('POWER', n.math('MINIMUM', cr, 1.), .6); h = n.add(n.mul(f, .06), n.mul(cr, .55 * fold)); c = n.new_mix(c, n.add(.74, n.mul(cr, .30))); c = n.mix(c, fade, n.mul(n.step(big, .42, .75), .30)); c = n.mix(c, b * np.array((.34, .42, .42)), n.mul(n.step(n.noise(.9, n.R, 5, .66, .7, seed + 9), .50, .72), .55))
    for x, y, z, r in wear: d = n.math('SQRT', n.add(n.add(n.math('POWER', n.sub(n.X[0], x), 2.), n.math('POWER', n.sub(n.X[1], y), 2.)), n.math('POWER', n.sub(n.X[2], z), 2.))); q = n.mul(n.step(n.add(d, n.mul(n.sub(big, .5), .8)), r, r * .3), n.add(.35, n.mul(f, .7))); c = n.mix(c, fade, n.mul(q, .55))
    along = n.add(n.add(n.X[0], n.X[1]), n.X[2])
    for ax, at in seams:
        q = n.X['xyz'.index(ax)]; g = n.line(q, at, .03, .3); c = n.mix(c, b * .4, n.mul(g, .6)); h = n.sub(h, n.mul(g, .3))
        for s in (-.055, .055): t = n.mul(n.line(q, at + s, .013), n.step(n.abs(n.sub(n.frac(n.mul(along, 7.5)), .5)), .34, .28)); c = n.mix(c, A((206, 176, 120), .8), n.mul(t, .6)); h = n.sub(h, n.mul(t, .1))
    if patch:                                                # somebody sewed this up once
        ax, a0, a1, ay, b0, b1 = patch; p, q = n.X['xyz'.index(ax)], n.X['xyz'.index(ay)]; d = n.min(n.min(n.sub(p, a0), n.sub(a1, p)), n.min(n.sub(q, b0), n.sub(b1, q))); on = n.step(d, -.012, .012); c = n.mix(c, n.new_mix(A((74, 78, 58)), n.add(.7, n.mul(f, .6))), on); t = n.mul(n.line(d, .045, .016), n.step(n.abs(n.sub(n.frac(n.mul(along, 6.5)), .5)), .34, .27)); c = n.mix(c, A((206, 190, 140), .85), n.mul(t, .8)); h = n.add(h, n.mul(on, .35))
    sp = n.step(n.noise(2.7, n.R, 5, .66, .4, seed + 7), .60, .70); c = n.mix(c, b * np.array((.42, .5, .5)), n.mul(sp, .32)); return n.done(c, n.add(.84, n.mul(f, .12)), 0., h, .055)

def web(name, base=STRAP, seed=0., stripe=None, rough=.78):
    """Woven strap; its paint layer runs along (u, studs) and across (v, 0..1)."""
    n = N(name); uv = n.new('ShaderNodeUVMap', uv_map='paint').outputs[0]; u, v, _ = n.xyz(uv); b = A(base); rib = n.math('SINE', n.mul(v, 2 * math.pi * 5)); wv = n.math('SINE', n.mul(u, 2 * math.pi / .05)); g = n.noise(3.5, n.R, 5, .62, .2, seed); c = n.new_mix(b, n.add(.48, n.add(n.mul(g, .72), n.add(n.mul(rib, .10), n.mul(wv, .05))))); ed = n.step(n.abs(n.sub(v, .5)), .36, .5); c = n.new_mix(c, n.sub(1, n.mul(ed, .35)))
    if stripe is not None: s_ = n.line(n.abs(n.sub(v, .5)), .22, .06, .8); c = n.mix(c, A(stripe), n.mul(s_, .8))
    return n.done(c, rough, 0., n.add(n.mul(rib, .35), n.mul(wv, .25)), .008)

def cushion(name, base=CUSHION, seed=0., cx=0.):
    """The pilots' cushions: ribbed cloth, a seam round the edge, a hollow where somebody always sat."""
    n = N(name); b = A(base); big = n.noise(1.6, n.R, 5, .6, .4, seed); f = n.noise(28, n.R, 2, .6, 0, seed + 1); rib = n.abs(n.math('SINE', n.mul(n.sub(n.X[0], cx), math.pi / .21))); rib = n.math('POWER', rib, .5); mid = n.step(n.abs(n.sub(n.X[0], cx)), .56, .52); up = n.math('MAXIMUM', n.step(n.xyz(n.geo.outputs['Normal'])[2], .5, .8), n.step(n.xyz(n.geo.outputs['Normal'])[1], -.5, -.8)); r = n.mul(rib, n.mul(mid, up)); k = n.add(n.mul(n.sub(1, n.mul(mid, up)), .85), r)
    c = n.new_mix(b, n.add(.45, n.add(n.mul(k, .45), n.add(n.mul(big, .25), n.mul(f, .2))))); st = n.mul(n.line(n.abs(n.sub(n.X[0], cx)), .555, .013), n.step(n.abs(n.sub(n.frac(n.mul(n.add(n.X[1], n.X[2]), 7.)), .5)), .33, .27)); c = n.mix(c, A((150, 144, 112), .8), n.mul(st, .5)); e = n.mul(n.edge(.06, .02, .2), n.step(big, .4, .6)); c = n.mix(c, b * 2., n.mul(e, .35)); return n.done(c, n.add(.74, n.mul(f, .16)), 0., n.add(n.mul(k, .8), n.mul(f, .06)), .035)

def rope(name, base=(168, 144, 98), seed=0., turns=.075):
    """Laid rope: paint u along, v round."""
    n = N(name); u, v, _ = n.xyz(n.new('ShaderNodeUVMap', uv_map='paint').outputs[0]); t = n.math('PINGPONG', n.add(n.math('DIVIDE', u, turns), n.mul(v, 3.)), .5); t = n.mul(t, 2.); g = n.noise(5, n.R, 5, .6, 0, seed); c = n.new_mix(A(base), n.add(.42, n.add(n.mul(t, .45), n.mul(g, .35)))); return n.done(c, .86, 0., t, .02)

def cloth(name, base, seed=0., stripe=None):
    n = N(name); b = A(base); g = n.noise(1.8, n.R, 5, .6, .6, seed); f = n.noise(26, n.R, 3, .7, 0, seed + 1); c = n.new_mix(b, n.add(.55, n.add(n.mul(g, .5), n.mul(f, .35))))
    if stripe: ax, at, w, col = stripe; c = n.mix(c, n.new_mix(A(col), n.add(.6, n.mul(f, .6))), n.line(n.X['xyz'.index(ax)], at, w, .8))
    return n.done(c, .88, 0., n.add(n.mul(f, .2), n.mul(n.noise(3.2, n.R, 4, .55, 1.6, seed + 2), .8)), .03)

def kitbox(name, cx, cy):
    """Green paint with a white cross on it, which is the first-aid sign anybody may use (the red one is not), chipped at the corners."""
    n = N(name); x, y = n.abs(n.sub(n.X[0], cx)), n.abs(n.sub(n.X[1], cy)); wob = n.mul(n.sub(n.noise(16, n.R, 3, .6, 0, 2), .5), .012); arm = lambda p, q: n.mul(n.step(n.add(p, wob), .125, .108), n.step(n.add(q, wob), .295, .278)); cr = n.math('MAXIMUM', arm(x, y), arm(y, x)); fr = n.step(n.X[2], -3.24, -3.22); cr = n.mul(cr, fr); big = n.noise(2, n.R, 5, .6, .4, 3); f = n.noise(26, n.R, 3, .6, 0, 4)
    c = n.new_mix(A(GREEN, .95), n.add(.70, n.add(n.mul(big, .36), n.mul(f, .16)))); c = n.mix(c, n.new_mix(A(WHITE, .82), n.add(.76, n.mul(big, .3))), n.mul(cr, n.step(n.noise(5, n.R, 6, .72, 0, 6), .30, .36))); e = n.mul(n.edge(.05, .015, .16), n.step(n.noise(7, n.R, 5, .66, 0, 5), .32, .52)); ch = n.step(n.noise(4.2, n.R, 6, .72, 0, 8), .635, .66); m = n.math('MAXIMUM', e, n.mul(ch, .8)); gr = n.step(n.noise(1.7, n.R, 5, .66, .6, 12), .48, .72); c = n.mix(c, A((70, 44, 34)), n.mul(gr, .38)); c = n.mix(c, A((120, 118, 114)), n.mul(m, .85)); return n.done(c, n.add(.36, n.mul(big, .22)), n.mul(m, .7), n.add(n.mul(f, .05), n.mul(ch, -.15)), .02)

def screens(name): n = N(name); return n.done(n.pic('panel'), .25, 0.)
def dash(name):
    """The dashboard's front: black crackle paint, white marks under the switches."""
    n = N(name); f = n.noise(38, n.R, 2, .7, .3, 1); g = n.noise(1.7, n.R, 5, .6, .4, 2); c = n.new_mix(A((44, 46, 47)), n.add(.6, n.add(n.mul(f, .5), n.mul(g, .4)))); e = n.mul(n.edge(.03, .02, .22), n.step(n.noise(6, n.R, 5, .65, 0, 3), .35, .55)); c = n.mix(c, A((112, 112, 108)), n.mul(e, .55)); return n.done(c, n.add(.55, n.mul(g, .2)), n.mul(e, .5), n.mul(f, .5), .010)
def lettered(name, pic):
    n = N(name); return n.done(n.pic(pic), .5, 0., n.noise(30, n.R, 2), .004)
