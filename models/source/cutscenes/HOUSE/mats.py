"""What the house is made of. The small language over Blender's nodes is nodes.py (from the living room's walls).
G: place on its own board, x along the grain; T: its color; K: k0 how worn, k1 how dirty, k2 as each paint says. t.x, t.y, t.z: the place in the room's frame."""
from nodes import Tree, X, plain, cloth, BARE
from geo import rgb

def ab(t, v): return t.math('ABSOLUTE', v)
def coat(name, rough=.45, under=(BARE, rgb(150, 156, 146)), peel=0., grime=(94, 82, 60), wet=0.):
    """House paint over old wood: brushed along the board, gone at the edges, grey-brown where water stands."""
    t = Tree(name); streak = t.noise(t.G, (1.4, 26, 26), 2); wide = t.noise(t.P, .55, 2); lumps = t.noise(t.P, 5.5, 3, .58)
    col = t.lit(t.T, .92 + .12 * wide + .06 * (streak - .5)); e = t.edge(.05)
    q = e * .55 + lumps * .60 + (t.noise(t.P, 1.1, 2) - .5) * .9 + t.k0 * .20 + peel; c = t.S(q, 1.16, 1.22); rim = t.S(q, 1.06, 1.18)
    wood = t.lit(t.mix(under[0], under[1], t.S(t.noise(t.P, 17, 2), .5, .62)), .72 + .45 * streak)
    dirt = t.S(t.nook(.2) * (.55 + .7 * t.noise(t.P, 4, 3)), .15, 1.1) * (.35 + .65 * t.k1)
    run = t.S(t.noise(t.join(t.x * 5.5, t.y * .35, t.z * 5.5), 1, 3, .6), .52, .95) * t.k1
    col = t.mix(col, rgb(*grime), dirt * .5); col = t.mix(col, t.lit(col, .70), run * .55); col = t.mix(col, t.lit(col, .80), rim * .5); col = t.mix(col, wood, c)
    return t.done(col, (rough + .12 * wide - wet) * (1 - c) + .8 * c, 0, .0035 * streak - .012 * c)

def siding():
    """Lapped boards. K: how worn, place along the wall (studs), how far up the board (0 below .. 1 above)."""
    t = Tree('Siding'); g = t.noise(t.G, (1.1, 34, 34), 3, .6); streak = t.noise(t.G, (.8, 16, 16), 2); wide = t.noise(t.P, .28, 3); lumps = t.noise(t.scale(t.P, (3.2, 6.5, 3.2)), 1, 3, .6)
    col = t.lit(t.T, .90 + .14 * wide + .10 * (streak - .5) + .05 * (g - .5)); up = t.k2; along = t.k1
    # rain has run down it for years: thin grey lines, heavy under the eave's leak and under the ends of the sills
    line = t.S(t.noise(t.join(t.x * 5, t.y * .22, t.z * 5.), 1, 3, .62), .50, .92); fine = t.S(t.noise(t.join(t.x * 13, t.y * .5, t.z * 13.), 1, 2, .6), .5, .95)
    def under(z, top, w, l): return t.S(ab(t, t.z - z + (t.noise(t.P, 2.2, 2) - .5) * .16), w, w * .25) * t.S(t.y, top - l, top - l * .25) * t.S(t.y, top + .02, top - .02, False)
    leak = under(-6.35, 2.2, .30, 2.) + under(1.4, 2.2, .30, 1.9) + under(8.75, 3.45, .24, 2.4) + under(12.25, 3.45, .22, 2.6) + under(5.4, 10.5, .34, 5.5) + under(-9.8, 10.5, .28, 3.6)
    eave = t.S(t.y, 8.2, 10.4) * t.S(t.y, 10.95, 10.9, False); foot = t.S(t.y + (t.noise(t.P, 1.6, 3) - .5) * 1.1, 1.9, .5)
    dirt = t.math('ADD', line * (.30 + .45 * eave + .35 * foot), leak * (.45 + .55 * fine), clamp=True)
    col = t.mix(col, rgb(84, 78, 62), dirt * .55); col = t.mix(col, rgb(82, 88, 58), foot * t.S(lumps, .35, .9) * .55); col = t.mix(col, rgb(112, 84, 56), t.S(t.y, 1.0, .4) * lumps * .45)
    # dark where one board lies over the next, and what the brush has left at the lower edge
    col = t.mix(col, t.lit(col, .58), t.S(up, .90, 1.0) * .75); col = t.mix(col, t.lit(col, 1.14), t.S(up, .10, .02) * .6)
    # paint gone from the lower edge, in some places and not in others
    where = t.S(t.noise(t.P, .42, 2), .52, .86) + t.k0 * .7 + foot * .28; q = t.S(up, .55, 0.) * .34 + lumps * .62 + where * .36 + (g - .5) * .20; c = t.S(q, .92, .97); rim = t.S(q, .84, .95)
    wood = t.mix(t.lit(BARE, .52 + .55 * g), rgb(136, 134, 122), t.S(t.noise(t.P, 9, 2), .42, .6) * .75); col = t.mix(col, t.lit(col, .72), rim * .5); col = t.mix(col, wood, c)
    # nails, and the rust out of a few of them
    d = ab(t, t.math('FRACT', along / 1.33) - .5) * 1.33; nail = t.S(t.math('SQRT', d * d + (up - .16) * (up - .16) * .25), .035, .018); rust = t.S(d, .045, .012) * t.S(up, .17, .15) * t.S(t.noise(t.G, (.7, .2, .2), 1), .62, .7)
    col = t.mix(col, rgb(98, 92, 80), nail * .6); col = t.mix(col, rgb(122, 74, 40), rust * .6)
    return t.done(col, (.50 + .16 * wide - .08 * dirt) * (1 - c) + .85 * c, 0, .005 * g + .004 * streak - .012 * c - .006 * nail)

def stone():
    """A foundation of field stones in mortar, damp at its foot."""
    t = Tree('Stone'); v = t.join(t.z * 1.25 + t.x * 1.25, t.y * 2.0, .3); w = t.shift(v, t.scale(t.join(t.noise(t.P, 1.6, 2), t.noise(t.P, 1.9, 2), 0), .35)); d = t.cells(w, 1, True, .85); m = t.S(d, .035, .085)
    n = t.n('ShaderNodeTexVoronoi', feature='F1'); t.put(n.inputs['Vector'], w); n.inputs['Scale'].default_value = 1; n.inputs['Randomness'].default_value = .85; r, g, b = t.split(X(t, n.outputs['Color'])); a = t.noise(t.P, 7, 4, .62)
    col = t.lit(t.T, .62 + .55 * r + .25 * (a - .5)); col = t.mix(col, rgb(128, 104, 82), t.S(g, .62, .8) * .5); col = t.mix(rgb(96, 90, 80), col, m); wet = t.S(t.y + a * .3, .05, -.45); col = t.mix(col, t.lit(col, .52), wet * .8); col = t.mix(col, rgb(66, 74, 44), t.S(t.noise(t.P, 1.4, 3), .55, .9) * .5)
    return t.done(col, .84 - .35 * wet, 0, .05 * t.S(d, .02, .25) + .012 * a)

def shingles():
    """G: along the course, up it. The tabs are cut by the picture."""
    t = Tree('Shingles'); x, y, _ = t.split(t.G); n = t.n('ShaderNodeTexWhiteNoise'); row = t.k0; u = x / .85 + row * .5; t.put(n.inputs['Vector'], t.join(t.math('FLOOR', u), row, 0)); one = X(t, n.outputs['Value']); f = ab(t, t.math('FRACT', u) - .5); gap = t.S(f, .475, .49); a = t.noise(t.P, 16, 3, .7); big = t.noise(t.P, .6, 3)
    col = t.lit(t.T, .62 + .5 * one + .5 * (a - .5) + .25 * (big - .5)); col = t.mix(col, rgb(70, 78, 48), t.S(big + (a - .5) * .4, .66, .95) * .7); col = t.mix(col, t.lit(t.T, .22), gap)
    return t.done(col, .62 + .2 * a, 0, .014 * a - .03 * gap)

def brick():
    t = Tree('Brick'); n = t.n('ShaderNodeTexBrick'); t.put(n.inputs['Vector'], t.join(t.x + t.z, t.y, 0)); n.inputs['Color1'].default_value = (*rgb(128, 70, 52), 1); n.inputs['Color2'].default_value = (*rgb(98, 52, 42), 1); n.inputs['Mortar'].default_value = (*rgb(128, 116, 104), 1); n.inputs['Scale'].default_value = 1; n.inputs['Mortar Size'].default_value = .022; n.inputs['Brick Width'].default_value = .66; n.inputs['Row Height'].default_value = .24
    a = t.noise(t.P, 5, 3); col = t.lit(X(t, n.outputs['Color']), .7 + .5 * a); col = t.mix(col, rgb(36, 30, 28), t.S(t.y + a * .8, 19.6, 21.4) * .75); return t.done(col, .85, 0, .02 * a - .03 * X(t, n.outputs['Fac']))

def deck():
    """Boards of the porch floor side by side across it, their paint walked off down the middle. G: along the board, across the boards."""
    t = Tree('Deck'); x, y, _ = t.split(t.G); w = .62; u = y / w; n = t.n('ShaderNodeTexWhiteNoise'); t.put(n.inputs['Vector'], t.join(t.math('FLOOR', u), 3.3, 0)); one = X(t, n.outputs['Value']); gap = t.S(ab(t, t.math('FRACT', u) - .5), .465, .485); g = t.noise(t.join(x * .8, y * 14, one * 40), 1, 3, .6, .6); a = t.noise(t.P, 1.1, 3)
    path = t.S(ab(t, t.z + 14.9 + (a - .5) * 1.2), 1.9, .5) * t.S(g * .5 + t.noise(t.P, 4, 3) * .7, .30, .75)
    col = t.lit(t.T, .72 + .4 * one + .25 * (g - .5)); col = t.mix(col, t.lit(rgb(150, 122, 92), .6 + .55 * g), path * .6); col = t.mix(col, t.lit(t.T, .16), gap); wet = t.S(t.x + a * 2.2, -11.2, -14.2); col = t.mix(col, t.lit(col, .55), wet * .7)
    return t.done(col, .58 - .3 * wet + .1 * g, 0, .008 * g - .03 * gap)

def timber(name='Timber', rough=.62, wet=0.):
    """Bare or oiled wood that has stood outside: silver on the ridges, dark in the cracks."""
    t = Tree(name); g = t.noise(t.G, (.7, 15, 15), 3, .62, .7); fine = t.noise(t.G, (2.4, 60, 60), 2); a = t.noise(t.P, 1.3, 3); crack = t.S(t.noise(t.G, (.45, 9, 9), 2, .5, .3), .74, .82) * t.S(a, .3, .6)
    col = t.lit(t.T, .62 + .62 * g + .2 * (fine - .5)); col = t.mix(col, rgb(136, 128, 116), t.S(g + a * .5, .75, 1.25) * .42); col = t.mix(col, t.lit(t.T, 1.7), t.edge(.05) * .35); col = t.mix(col, t.lit(t.T, .2), crack * .8); col = t.mix(col, t.lit(t.T, .32), t.S(t.nook(.2), .2, 1.) * .5)
    return t.done(col, rough - wet + .15 * g, 0, .010 * g + .003 * fine - .02 * crack)

def steel(name, rust=.0, rough=.38, metal=.0, spots=1., nookd=.15):
    """Painted (metal 0) or bare sheet that rusts from its edges and where water stands. k0: more of it."""
    t = Tree(name); a = t.noise(t.P, 6, 4, .62); b = t.noise(t.P, 1.6, 2); e = t.edge(.05); f = t.noise(t.P, 22, 3, .6); run = t.noise(t.join(t.x * 9, t.y * .9, t.z * 9), 1, 3)
    q = e * .42 + a * .58 + (b - .5) * .6 + t.k0 * .3 + rust; r = t.S(q, .95, 1.06) * spots; rim = t.S(q, .80, 1.0) * spots; col = t.lit(t.T, .84 + .22 * b + .12 * (a - .5)); col = t.mix(col, t.lit(col, .74), t.S(run, .5, .95) * .5); col = t.mix(col, rgb(120, 70, 38), rim * .45)
    col = t.mix(col, t.mix(rgb(62, 32, 20), rgb(142, 78, 38), f), r); col = t.mix(col, t.lit(col, .42), t.S(t.nook(nookd), .2, 1.) * .55)
    return t.done(col, (rough + .14 * a) * (1 - r) + .85 * r, metal * (1 - r) if metal else 0., .003 * f * r - .003 * r + .0012 * a)

def zinc():
    """Galvanized iron: grey flowers of zinc, ribs pressed into it. G: around, up. k1: 1 where there are ribs."""
    t = Tree('Zinc'); x, y, _ = t.split(t.G); n = t.n('ShaderNodeTexVoronoi', feature='F1'); t.put(n.inputs['Vector'], t.scale(t.P, 9)); r, g, b = t.split(X(t, n.outputs['Color'])); a = t.noise(t.P, 3, 4, .6); rib = t.math('SINE', y * 6.2832 / .213) * t.k1; f = t.noise(t.P, 20, 3); run = t.S(t.noise(t.join(t.x * 8, t.y * .6, t.z * 8), 1, 3), .5, .9)
    q = a * .72 + t.edge(.05) * .3 + t.k0 * .45; r2 = t.S(q, .88, 1.02); col = t.lit(t.T, .78 + .22 * r + .2 * (a - .5) + .16 * rib); col = t.mix(col, rgb(104, 88, 70), run * .45); col = t.mix(col, t.mix(rgb(70, 38, 24), rgb(138, 78, 42), f), r2 * .85); col = t.mix(col, t.lit(col, .4), t.S(t.nook(.2), .2, 1.) * .55)
    return t.done(col, .42 + .16 * a + .3 * r2, .62 * (1 - r2), .016 * rib + .002 * f * r2)

def pane():
    """The dark window: glass before a drawn curtain. K: x and y on the pane, -1..1."""
    t = Tree('Pane'); fold = t.math('SINE', t.k0 * 21 + t.noise(t.P, .9, 2) * 4) * .5 + .5; top = t.S(t.k1, -1.1, .9); drop = t.S(t.cells(t.P, 5.5), .075, .05); r = t.noise(t.join(t.z * 7, t.y * .8, 0), 1, 3); side = t.S(ab(t, t.k0), .30, .36)
    col = t.mix(rgb(9, 11, 16), t.lit(rgb(38, 40, 48), .35 + .65 * fold), side * .8); col = t.lit(col, .55 + .45 * top); col = t.mix(col, rgb(96, 106, 120), drop * .30); return t.done(col, .07 + .10 * t.S(r, .55, .9) + .1 * drop, 0, .004 * drop)

def leaf():
    """G: along the leaf, across it (-1..1)."""
    t = Tree('Leaf'); x, y, _ = t.split(t.K); rib = t.S(ab(t, y), .14, .0); a = t.noise(t.P, 5, 2); col = t.lit(t.T, .62 + .55 * x + .3 * (a - .5)); col = t.mix(col, rgb(136, 152, 88), rib * .45); return t.done(col, .42 + .12 * a, 0, -.01 * rib)

def soil():
    t = Tree('Soil'); a = t.noise(t.P, 7, 4, .7); f = t.cells(t.P, 5.); col = t.mix(rgb(34, 24, 18), rgb(84, 60, 42), a); chip = t.S(f, .16, .10) * t.S(t.noise(t.P, 2.2, 2), .3, .6); col = t.mix(col, rgb(128, 92, 58), chip * .7); return t.done(col, .74 - .2 * a, 0, .05 * a + .03 * chip)

def flag():
    """Slabs of slate, wet, their edges mossy. """
    t = Tree('Flag'); a = t.noise(t.P, 3.2, 4, .62); b = t.noise(t.P, .8, 2); f = t.noise(t.P, 18, 2); e = t.S(t.k0, .25, .0); layer = t.S(t.noise(t.scale(t.P, (1.4, 1, 1.4)), 1, 4, .6), .48, .54)
    col = t.lit(t.T, .56 + .35 * a + .35 * (b - .5) + .14 * layer); col = t.mix(col, rgb(108, 92, 78), t.S(b, .6, .9) * .4); col = t.mix(col, rgb(62, 76, 40), e * t.S(a, .25, .7) * .8); pool = t.S(a, .42, .28); col = t.lit(col, 1 - .4 * pool)
    return t.done(col, .52 - .36 * pool + .1 * f, 0, .02 * a + .012 * layer + .003 * f)

def tread():
    """A bicycle's tire: G along, around."""
    t = Tree('Tread'); x, y, _ = t.split(t.G); r = t.math('SINE', x * 60); a = t.noise(t.P, 7, 3); return t.done(t.mix(rgb(22, 22, 25), rgb(84, 72, 56), t.S(a, .55, .95) * .6), .85, 0, .006 * r)

def make():
    m = dict(cloth=cloth(), siding=siding(), white=coat('Trim', .46), shutter=coat('Shutter', .48, (rgb(120, 104, 84), rgb(120, 132, 128)), .02, (30, 34, 30)), porchwood=coat('PorchWood', .5, peel=.03), stone=stone(), shingles=shingles(), brick=brick(), deck=deck(), timber=timber(), wetwood=timber('WetWood', .5, .18),
             mail=steel('Mail', -.05), red=steel('RedPaint', .0, .4), bike=steel('BikePaint', .0, .3), black=steel('BlackIron', -.12, .5), gutter=steel('Gutter', -.04, .42), chrome=steel('Chrome', -.02, .25, .85), zinc=zinc(), pane=pane(), leaf=leaf(), soil=soil(), flag=flag(), tread=tread(),
             rubber=plain('Rubber', .8, 0, .1, .1, .3), dark=plain('Dark', .95, 0, 0, 0, 0.), card=plain('Card', .85, 0, .1, .1, .5, .001, 12.), paper=plain('Paper', .8, 0, .05, .05, .2), clay=plain('Clay', .85, 0, .16, .1, .3, .004, 7.), berry=plain('Berry', .25, 0, .05, .05, .2), plastic=plain('Plastic', .42, 0, .1, .1, .3), bag=plain('Bag', .46, 0, .2, .25, .2, .05, 5.))
    return m
