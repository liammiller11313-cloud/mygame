"""What the street is made of. K on sheet metal: how burnt, how black (gaps and rubber), how scraped."""
from nodes import *

GRIME = rgb(98, 88, 76)
def black(t, col): return t.mix(col, rgb(9, 9, 10), t.S(t.k1, .02, .30))
def dirt(t, a):
    """Road spray: thick at the foot, thin above, more behind the wheels; run down by the rain."""
    run = t.noise(t.join(t.x * 7 + 3, t.y * .55, t.z * 7), 1, 3, .6); low = t.S(t.y + (a - .5) * .9 + (run - .5) * .5, 1.75, .5); back = lambda z0: t.S(t.z, z0 - .2, z0 + .5) * t.S(t.z, z0 + 2.6, z0 + .6) * t.S(t.y + (a - .5) * .7, 2.3, .9)
    return t.math('MINIMUM', low * .85 + (back(-3.2) + back(5.1)) * .4 + t.S(run, .60, .95) * .16 + .05, 1), run
def paint(name='Paint', wreck=False):
    t = Tree(name); a = t.noise(t.P, 2.2, 4, .6); w = t.noise(t.P, .8, 2); d, run = dirt(t, a); fine = t.noise(t.P, 13, 3, .6)
    col = t.lit(t.T, .92 + .16 * w); e = t.edge(.05); col = t.mix(col, t.lit(t.T, 1.5), e * .35 * a)
    col = t.mix(col, GRIME, d * .62); dull = d * .5; h = .0012 * fine * d; met = 0.
    if wreck:
        b = t.k0; q = b + (a - .5) * .5 + (fine - .5) * .25; char = t.S(q, .42, .75); brown = t.S(q, .22, .5); blister = t.S(t.noise(t.P, 9, 3, .65), .45, .62) * t.S(q, .25, .45)
        scr = t.noise(t.join(t.x * 2.2 + t.y * 4.1, t.y * 15 - t.x * 3 + t.z * 3, t.z * 1.1), 1, 4, .7, .6); bare = t.math('MAXIMUM', t.S(e * .9 + fine * .55, .80, .98), t.S(scr * (.45 + .55 * a), .60, .70) * .7) * t.k2
        col = t.mix(col, t.mix(rgb(132, 131, 128), rgb(104, 82, 66), t.S(fine, .5, .9)), bare); met = bare * .55 * (1 - char); col = t.mix(col, rgb(54, 44, 38), brown * .7 * (1 - bare * .5)); col = t.mix(col, t.mix(rgb(17, 16, 16), rgb(98, 95, 92), t.S(fine * .6 + a * .5, .62, .95) * .5), char)
        dull = t.math('MAXIMUM', dull, t.math('MAXIMUM', brown * .4, char * .6)); h = h + .005 * blister - .003 * bare
    n = t.S(t.nook(.16), .25, 1.) * .5; col = t.mix(col, t.lit(col, .3), n)
    return t.done(black(t, col), .30 + dull + .06 * w + t.S(t.k1, .25, .5) * .3, met, h)

def trim():
    t = Tree('Trim'); a = t.noise(t.P, 3, 4, .6); d, run = dirt(t, a); f = t.noise(t.P, 24, 2); col = t.lit(t.T, .85 + .3 * a); col = t.mix(col, t.lit(t.T, 2.4), t.edge(.04) * .3 * a); col = t.mix(col, GRIME, d * .55); col = t.mix(col, rgb(14, 13, 13), t.S(t.k0 + (a - .5) * .4, .3, .7) * .9)
    return t.done(col, .58 + .2 * d + .1 * f, 0, .0015 * f)
def soot(t, col, a): return t.mix(col, t.mix(rgb(15, 13, 13), rgb(74, 58, 48), t.S(a, .6, .95) * .6), t.S(t.k0 + (a - .5) * .5, .25, .7) * .92)
def metal(name, rough, m, mott=.15, rust=.0):
    t = Tree(name); a = t.noise(t.P, 3.4, 4, .62); f = t.noise(t.P, 17, 3); col = t.lit(t.T, 1 - mott + 2 * mott * (a * .6 + f * .4)); e = t.edge(.04); col = t.mix(col, t.lit(t.T, 1.7), e * .35 * f)
    r = t.S(a * .7 + f * .4 + e * .25, .78, 1.0) * rust; col = t.mix(col, rgb(108, 62, 38), r); col = t.mix(col, t.lit(col, .35), t.S(t.nook(.15), .2, 1.) * .6); col = soot(t, col, a)
    s = t.S(t.k0, .2, .7); return t.done(col, rough + .15 * a + .4 * r + .4 * s, m * (1 - r) * (1 - s), .002 * f + .004 * r)
def dark(): t = Tree('Dark'); a = t.noise(t.P, 2, 2); return t.done(t.lit(t.T, .7 + .6 * a), .92, 0)
def grille():
    """Black bars across, seen a little before the dark."""
    t = Tree('Grille'); f = t.math('FRACT', t.y / .092); b = t.S(t.math('ABSOLUTE', f - .5), .34, .26); v = t.S(t.math('ABSOLUTE', t.math('FRACT', t.x / .38 + .5) - .5), .06, .03); q = t.math('MAXIMUM', b, v); a = t.noise(t.P, 5, 3); return t.done(t.mix(rgb(5, 5, 6), t.mix(rgb(44, 45, 48), GRIME, a * .3), q), .5, 0, .03 * q)
def lens():
    """Ribbed plastic over a lamp that is off."""
    t = Tree('Lens'); r = t.math('SINE', t.y * 62) * .5 + .5; v = t.math('ABSOLUTE', t.math('FRACT', t.x / .47) - .5); bar = t.S(v, .03, .015); a = t.noise(t.P, 3, 3); up = t.S(t.math('ABSOLUTE', t.y - 2.14), .05, .03)
    col = t.lit(t.T, .5 + .45 * r + .2 * a); col = t.mix(col, t.lit(t.T, .28), bar * .7); col = t.mix(col, t.mix(rgb(168, 160, 156), t.T, .35), up * t.S(t.math('ABSOLUTE', t.math('ABSOLUTE', t.x) - 1.62), .22, .2) * .8 * t.S(t.z, 0, 1)); col = t.mix(col, GRIME, t.S(t.y + (a - .5) * .5, 2.0, 1.7) * .35)
    return t.done(col, .16 + .2 * a, 0, .006 * r)
def lampglass():
    t = Tree('LampGlass'); x, y, z = t.x, t.y, t.z; r = t.math('SINE', x * 58) * .5 + .5; a = t.noise(t.P, 3, 3); c = t.S(t.math('ABSOLUTE', y - 1.99), .22, .02); col = t.mix(rgb(120, 126, 130), rgb(226, 228, 222), .25 + .5 * r * c + .25 * c); col = t.mix(col, rgb(70, 74, 78), t.S(t.math('ABSOLUTE', t.math('ABSOLUTE', x) - 1.72), .03, .015) * .5); return t.done(t.mix(col, GRIME, t.S(a, .5, 1) * .3), .14 + .15 * a, .1, .005 * r)
def barlens():
    t = Tree('BarLens'); r = t.math('SINE', t.x * 40) * .5 + .5; h = t.math('ABSOLUTE', t.math('FRACT', t.y / .135) - .5); col = t.lit(t.T, .55 + .5 * r + .2 * t.S(h, .1, .5)); return t.done(col, .16, 0, .008 * r)
def ring(t):
    """On a wheel K is the place on it: up, back, how far from the middle."""
    return t.math('ARCTAN2', t.k0, t.k1), t.k2
def rim(cap=False):
    t = Tree('Cap' if cap else 'Rim'); an, r = ring(t); a = t.noise(t.P, 4, 4, .6); f = t.noise(t.P, 18, 3); n = 16 if cap else 10; u = (t.math('FRACT', an / math_tau * n + 50) - .5) * (math_tau / n); c = u * .47
    if cap: slot = t.S(t.math('ABSOLUTE', u), .11, .075) * t.S(r, .26, .30) * t.S(r, .60, .56)
    else: d = t.math('SQRT', c * c * 1.0 + (r - .475) * (r - .475) * 1.6); slot = t.S(d, .098, .075)
    nut = t.math('FRACT', an / math_tau * 5 + 50.2) - .5; q = nut * (math_tau / 5) * .135; d = t.math('SQRT', q * q + (r - .135) * (r - .135)); nuts = t.S(d, .034, .022) * (0 if cap else 1)
    col = t.lit(t.T, .8 + .35 * a); col = t.mix(col, rgb(148, 146, 142), nuts * .8 + (0 if cap else 1) * t.S(t.math('ABSOLUTE', r - .69), .03, .012) * .35); rust = t.S(a * .7 + f * .5, .72, .95) * (.15 if cap else .5); col = t.mix(col, rgb(116, 72, 46), rust); col = t.mix(col, GRIME, t.S(r + (a - .5) * .5, .35, .8) * .45 + .12); col = t.mix(col, rgb(4, 4, 5), slot)
    return t.done(col, .42 + .25 * a + .2 * slot, (.65 if cap else .25) * (1 - slot) * (1 - rust), -.045 * slot + .02 * nuts + .002 * f)
import math; math_tau = math.tau
def tire():
    t = Tree('Tire'); an, r = ring(t); a = t.noise(t.P, 4, 4, .6); side = t.S(r, HUB_ - .02, HUB_ - .035); l = t.S(t.math('ABSOLUTE', r - .80), .012, .005) + t.S(t.math('ABSOLUTE', r - .93), .012, .005); tr = t.S(t.math('SINE', an * 46), -.3, .3) * (1 - side); gx = t.math('ABSOLUTE', t.math('FRACT', (t.math('ABSOLUTE', t.x) - 2.0) / .16) - .5); tr = tr * .6 + t.S(gx, .12, .2) * (1 - side)
    col = t.lit(t.T, .8 + .4 * a); col = t.mix(col, GRIME, t.S(a + side * .1, .35, .95) * .42); col = t.mix(col, rgb(8, 8, 8), t.S(tr, .9, .2) * (1 - side) * .7); return t.done(col, .8, 0, .02 * tr * (1 - side) + .008 * l)
HUB_ = 1.03
def cloth(): t = Tree('Seat'); a = t.noise(t.P, 3, 3); f = t.noise(t.P, 30, 2); return t.done(t.lit(t.T, .75 + .5 * a), .85, 0, .004 * f)
def plate():
    """Letters stay out of it: pale metal, dirty, two bolts."""
    t = Tree('Plate'); a = t.noise(t.P, 5, 4); x, y = t.x, t.y; b = t.S(t.math('ABSOLUTE', t.math('ABSOLUTE', x) - .40), .03, .02) * t.S(t.math('ABSOLUTE', t.math('ABSOLUTE', y - 2.03) - .18), .03, .02); band = t.S(y, 2.18, 2.19); col = t.mix(t.T, rgb(70, 92, 130), band * .7); col = t.mix(col, rgb(60, 60, 60), b); return t.done(t.mix(col, GRIME, t.S(a, .3, .9) * .55), .5, 0, .006 * b)
def crazed():
    """The windscreen after it: held by its film, white with cracks, round where a head or the hood met it. G: across, up."""
    t = Tree('Crazed'); x, y, _ = t.split(t.K); hit = lambda cx, cy: t.math('SQRT', (x - cx) * (x - cx) + (y - cy) * (y - cy)); an = lambda cx, cy: t.math('ARCTAN2', y - cy, x - cx); warp = t.noise(t.join(x, y, 0), 2.2, 3)
    out = None
    for cx, cy, s in ((-.95, .95, 1.), (.75, 1.25, .75)):
        d = hit(cx, cy); f = lambda n, o: t.math('ABSOLUTE', t.math('FRACT', an(cx, cy) / math_tau * n + warp * .5 + o) - .5) * d; ray = t.math('MAXIMUM', t.S(f(13, 0), .024, .008), t.S(f(7, .37), .028, .010)); rg = t.math('ABSOLUTE', t.math('FRACT', t.math('SQRT', d) * 3.4 + warp * .7) - .5); rings = t.S(rg, .07, .03) * t.S(d, 1.3 * s, .3); core = t.S(d + (warp - .5) * .25, .42 * s, .10)
        q = t.math('MAXIMUM', t.math('MAXIMUM', ray * t.S(d, 2.6, .9), rings * .8), core); out = q if out is None else t.math('MAXIMUM', out, q)
    c1 = t.S(t.cells(t.join(x, y, 0), 2.6, edge=True), .05, .015); c2 = t.S(t.cells(t.join(x, y, 3), 6., edge=True), .11, .03); w = t.math('MINIMUM', t.math('MAXIMUM', out, t.math('MAXIMUM', c1 * .8, c2 * .42)) + .0, 1)
    haze = .22 + .25 * t.S(warp, .3, .8); base = t.mix(rgb(22, 27, 32), rgb(160, 168, 172), haze); col = t.mix(base, rgb(236, 240, 240), w); a = t.noise(t.P, 3, 4); col = t.mix(col, rgb(24, 20, 19), t.S(y + (a - .5) * .9, .55, .05) * .85)
    return t.done(col, .22 + .3 * w, 0, .010 * w)
def fins():
    t = Tree('Fins'); f = t.math('SINE', t.y * 60) * .5 + .5; a = t.noise(t.P, 3, 3); col = t.mix(t.lit(t.T, .35), t.lit(t.T, 1.2), f); return t.done(soot(t, t.mix(col, rgb(110, 80, 56), t.S(a, .6, .9) * .5), a), .7, .2, .012 * f)
def lamp():
    t = Tree('Lamp'); g = t.noise(t.P, 3, 3); r = t.math('SINE', t.x * 50) * .5 + .5; return t.done(t.mix(t.lit(t.T, .55 + .4 * r), rgb(60, 62, 64), t.S(g, .5, .9) * .5), .2, .1, .004 * r)
def pane(): t = Tree('Pane'); return t.done(t.T, .06, 0)

def cars():
    return dict(paint=paint(), wreck=paint('Wreck', True), trim=trim(), dark=dark(), grille=grille(), lens=lens(), lampglass=lampglass(), barlens=barlens(), rim=rim(), cap=rim(True), tire=tire(), cloth=cloth(), plate=plate(), crazed=crazed(), fins=fins(), lamp=lamp(), pane=pane(),
                chrome=metal('Chrome', .22, .85, .1), mirror=metal('Mirror', .05, 1., .02), iron=metal('Iron', .45, .3, .2, .5), engine=metal('Engine', .55, .35, .3, .6))

# ── the rest of the street ──
MOSS = rgb(74, 82, 52)
def siding():
    """Boards one over the other, by their height; the rain has run down them. K0: 1 on the front."""
    t = Tree('Siding'); f = t.math('FRACT', t.y / .46); row = t.math('FLOOR', t.y / .46); n = t.n('ShaderNodeTexWhiteNoise'); t.put(n.inputs['Vector'], t.join(row, t.math('FLOOR', (t.z + t.x) / 5.3 + row * .37), 2)); one = X(t, n.outputs['Value']); a = t.noise(t.P, .8, 4, .6); run = t.noise(t.join(t.x * 2.4, t.y * .16, t.z * 2.4), 1, 4, .65); grain = t.noise(t.join(t.x * .8, t.y * 14, t.z * .8), 1, 2)
    under = t.S(f, .90, .985); col = t.lit(t.T, .82 + .16 * one + .18 * a + .06 * grain); col = t.mix(col, t.lit(t.T, .52), t.S(run, .48, .9) * .55); col = t.mix(col, t.mix(rgb(70, 66, 56), MOSS, a), t.S(t.y + (a - .5) * 2.4, 2.6, .8) * .5); col = t.mix(col, t.lit(t.T, .26), under * .85); col = t.mix(col, t.lit(t.T, .3), t.S(t.nook(.7), .15, 1.) * .55)
    peel = t.S(t.noise(t.P, 5, 4, .65) + t.S(run, .5, .9) * .2, .80, .84) * .55; col = t.mix(col, rgb(120, 108, 92), peel); return t.done(col, .52 + .15 * a, 0, .10 * (1 - f) + .01 * grain)
def shingle():
    """Roof: G across the slope and up it."""
    t = Tree('Shingle'); x, y, _ = t.split(t.G); row = t.math('FLOOR', y / .52); f = t.math('FRACT', y / .52); u = x / .62 + t.math('FRACT', row * .5) + row * .13; c = t.math('FLOOR', u); g = t.math('ABSOLUTE', t.math('FRACT', u) - .5); n = t.n('ShaderNodeTexWhiteNoise'); t.put(n.inputs['Vector'], t.join(row, c, 1)); one = X(t, n.outputs['Value']); a = t.noise(t.P, .7, 4, .6)
    gap_ = t.S(g, .44, .485); low = t.S(f, .12, .02); col = t.lit(t.T, .62 + .55 * one + .2 * a); col = t.mix(col, MOSS, t.S(a, .62, .95) * .45); col = t.mix(col, t.lit(t.T, .2), t.math('MAXIMUM', gap_, low) * .8); return t.done(col, .44 + .2 * one, 0, .06 * (1 - f) * (1 - gap_))
def brick():
    t = Tree('Brick'); u = t.x + t.z; row = t.math('FLOOR', t.y / .26); f = t.math('ABSOLUTE', t.math('FRACT', t.y / .26) - .5); v = u / .74 + t.math('FRACT', row * .5); g = t.math('ABSOLUTE', t.math('FRACT', v) - .5); m = t.math('MAXIMUM', t.S(f, .38, .46), t.S(g, .45, .48)); n = t.n('ShaderNodeTexWhiteNoise'); t.put(n.inputs['Vector'], t.join(row, t.math('FLOOR', v), 5)); one = X(t, n.outputs['Value']); a = t.noise(t.P, 2, 3)
    col = t.lit(t.T, .6 + .6 * one + .15 * a); col = t.mix(col, rgb(124, 116, 106), m * .8); col = t.mix(col, rgb(34, 30, 28), t.S(a, .55, 1.) * .5); return t.done(col, .8, 0, -.03 * m)
def stone():
    t = Tree('Stone'); c = t.cells(t.join(t.x, t.y * 1.5, t.z), 1.5, edge=True); a = t.noise(t.P, 3, 4); col = t.lit(t.T, .6 + .7 * a); col = t.mix(col, t.lit(t.T, .35), t.S(c, .10, .03)); return t.done(t.mix(col, MOSS, t.S(t.y + a, 1.0, .3) * .35), .75, 0, .05 * t.S(c, .02, .14))
def boards():
    """Painted trim and doors."""
    t = Tree('Boards'); a = t.noise(t.P, 1.7, 4, .6); run = t.noise(t.join(t.x * 5, t.y * .4, t.z * 5), 1, 3); f = t.noise(t.P, 12, 3); col = t.lit(t.T, .80 + .25 * a); col = t.mix(col, t.lit(t.T, .5), t.S(run, .5, .95) * .45); col = t.mix(col, rgb(112, 96, 78), t.S(f * .6 + a * .5, .74, .8) * .55); col = t.mix(col, t.lit(t.T, .3), t.S(t.nook(.35), .15, 1.) * .55); return t.done(col, .5 + .15 * a, 0, .006 * f)
def drape():
    t = Tree('Drape'); x, y, z = t.x, t.y, t.z; f = t.math('SINE', z * 17) * .5 + .5; a = t.noise(t.P, 2, 2); return t.done(t.lit(t.T, .55 + .45 * f + .15 * a), .95, 0, .02 * f)
def leaves(): t = Tree('Leaves'); c = t.cells(t.P, 7); a = t.noise(t.P, 3, 4, .7); return t.done(t.lit(t.T, .35 + .9 * a - .3 * c), .6, 0, .06 * a + .03 * c)
def galvan():
    """The lamp's post: grey paint over steel, streaked, scuffed at the foot."""
    t = Tree('Galvan'); a = t.noise(t.P, 2.4, 4, .6); f = t.noise(t.P, 14, 3); run = t.noise(t.join(t.x * 11, t.y * .5, t.z * 11), 1, 3); col = t.lit(t.T, .72 + .5 * a); col = t.mix(col, t.lit(t.T, 1.9), t.edge(.05) * .3 * f); r = t.S(a * .5 + f * .35 + t.S(t.y, 1.3, .1) * .25, .66, .84); col = t.mix(col, rgb(104, 62, 40), r * .85); col = t.mix(col, rgb(92, 70, 54), t.S(run, .58, .9) * .4); col = t.mix(col, t.lit(t.T, .3), t.S(t.nook(.2), .2, 1.) * .6)
    return t.done(col, .42 + .2 * a + .3 * r, .45 * (1 - r), .003 * f + .004 * r)
def pole():
    """Weathered wood along G.x, with long splits; dark with tar at the foot."""
    t = Tree('PoleWood'); gx, gy, _ = t.split(t.G); w = t.noise(t.join(gx * .5, gy * 9, 0), 1, 4, .65); s = t.S(t.math('ABSOLUTE', t.noise(t.join(gx * .16, gy * 5.5, 7), 1, 2) - .5), .035, .008); a = t.noise(t.P, 1.6, 3); col = t.lit(t.T, .55 + .8 * w); col = t.mix(col, rgb(112, 106, 98), t.S(a, .5, .95) * .45); col = t.mix(col, t.lit(t.T, .16), s * .85); col = t.mix(col, rgb(30, 26, 24), t.S(t.y + (a - .5) * 1.5, 4.2, 1.2) * .55 * t.k0); return t.done(col, .66 + .15 * w, 0, .02 * w - .05 * s)
def bark():
    t = Tree('Bark'); gx, gy, _ = t.split(t.G); w = t.noise(t.join(gx * 1.3, gy * 5, 0), 1, 4, .65, .8); r = t.math('ABSOLUTE', w - .5) * 2; a = t.noise(t.P, .9, 3); big = t.S(t.k0, 0, 1); col = t.lit(t.T, .45 + .55 * r + .35 * a); col = t.mix(col, rgb(72, 72, 54), t.S(a * .8 + w * .3 + t.S(t.y, 6, .5) * .25, .7, 1.25) * .45 * big); return t.done(col, .62 + .2 * r, 0, (.012 + .05 * big) * r)
def coat():
    """Thick paint on cast iron: the hydrant."""
    t = Tree('Coat'); a = t.noise(t.P, 3.5, 4, .6); f = t.noise(t.P, 15, 3); e = t.edge(.05); col = t.lit(t.T, .75 + .4 * a); chip = t.S(e * .7 + f * .5 + (a - .5) * .5, .74, .80); rim = t.S(e * .7 + f * .5 + (a - .5) * .5, .66, .78); col = t.mix(col, t.lit(t.T, 1.5), rim * .4); col = t.mix(col, rgb(82, 52, 38), chip * .9); col = t.mix(col, GRIME, t.S(t.y + (a - .5), .9, .1) * .5); col = t.mix(col, t.lit(t.T, .25), t.S(t.nook(.16), .2, 1.) * .6); return t.done(col, .40 + .3 * chip, 0, .004 * f - .01 * chip)
def street(): return dict(siding=siding(), shingle=shingle(), brick=brick(), stone=stone(), boards=boards(), drape=drape(), leaves=leaves(), galvan=galvan(), pole=pole(), bark=bark(), coat=coat(), dark=dark(), cable=metal('Cable', .6, 0, .1, 0), iron=metal('Iron', .5, .4, .2, .6), porcelain=metal('Porcelain', .25, 0, .1, 0))
