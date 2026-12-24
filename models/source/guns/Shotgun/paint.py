"""paint.py: what every part of the Shotgun is made of, and what the years have done to it."""
import math, numpy as np, surface as su, marks as mk
import gun as g_
from surface import S, V, nz, mix, f32
L = su.look; O = np.asarray(g_.SHIFT, f32); at = g_.at; LEFT, RIGHT, BACK, UP = (-1, 0, 0), (1, 0, 0), (0, -1, 0), (0, 0, 1)
GREEN, STEEL, GREY = (.126, .160, .144), np.array((.36, .365, .345), f32), np.array((.200, .228, .216), f32)
WOOD = [(0.0, (.150, .0400, .0170)), (.24, (.235, .0720, .0320)), (.50, (.325, .1120, .0530)), (.76, (.420, .1650, .0850)), (1.05, (.510, .2250, .1250))]
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return f
def blob(p, c, r): return np.exp(-(((p - np.asarray(c, f32)) / np.asarray(r, f32)) ** 2).sum(1))

# ── the steel ────────────────────────────────────────────────────────────────
def green(seed=3, light=1.0, wear=1.0, scratches=30, dirt=.7, handled=()):
    """The owner's gray-green: a phosphate that took the green of its oil, dead matt, a grain one sees close up; thin and gray where hands go, steel at the edges."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; q = p - O; m = su.Mat(len(p), np.asarray(GREEN) * light, .46, .40); f1, _, id_ = su.cells(p, 210, seed + 3); fine, cloud, big = nz(p, 95, 2, seed + 1), nz(p, 6, 4, seed), nz(p, 1.7, 3, seed + 2)
        m.c *= (1 + .07 * cloud + .07 * big + .07 * fine + .13 * (id_ - .5))[:, None]; m.r += (.05 * cloud + .05 * fine).astype(f32); m.h += .00012 * (id_ - .5) + .00005 * fine; m.c = mix(m.c, m.c * [1.06, .97, .92], .5 * S(nz(p, 3.3, 3, seed + 4), .1, .9))          # greener here, grayer there
        thin = S(nz(p, 9, 4, seed + 6) + .9 * g.halo[k], .42, 1.35) * wear; m.c = mix(m.c, GREY * .8, .50 * thin); m.r = mix(m.r, .44, .5 * thin); m.m = np.maximum(m.m, .75 * thin)
        for c, r, much in handled:
            d = blob(q, c, r); a = np.clip(d * (.62 + .50 * nz(p, 30, 4, seed + 11, gain=.60) + .22 * nz(V(p[:, 0] * 60, p[:, 1] * 7, p[:, 2] * 60), 1, 2, seed + 12)) + .45 * g.halo[k] * d, 0, 1) * much; m.c = mix(m.c, GREY * 1.15, a); m.m = np.maximum(m.m, .9 * a); m.r = mix(m.r, .36, .8 * a)
        su.line_wear(m, g, k, seed + 7, scratches, (.23, .25, .235), .50); su.line_wear(m, g, k, seed + 8, scratches // 3, (.020, .026, .022), .5)
        e = S(1.10 * g.edge[k] * (.72 + .55 * nz(p, 30, 3, seed + 9) + .35 * nz(p, 4.5, 2, seed + 10)), .30, .62) * wear; m.c = mix(m.c, STEEL, .92 * e); m.m = np.maximum(m.m, .97 * e); m.r = mix(m.r, .30, e); su.rust(m, p, .06, seed + 5); su.grime(m, g, k, p, dirt); return m
    return kind(f, 'sheet', (.118, .158, .146))
def racked(m, g, k):
    """The tube, where the pump's sleeve has gone back and forth for years: still green, with fine bright lines drawn lengthwise."""
    p = g.P[k]; q = p - O; t = np.arctan2(q[:, 0], g_.TUBE - q[:, 2]); line = nz(V(p[:, 1] * 1.6, t * 14, 0), 1, 3, 71) * .5 + nz(V(p[:, 1] * 3, t * 46, 0), 1, 2, 72) * .5; a = S(q[:, 1], -.30, -.27) * (1 - S(q[:, 1], .24, .34)); a = np.clip(a * (.10 + .80 * line), 0, .80); m.c = mix(m.c, STEEL * .80, a); m.m = np.maximum(m.m, .95 * a); m.r = mix(m.r, .36, a)
def ridden(m, g, k):
    """The bars that go into the receiver with every shot: rubbed along their middle."""
    q = g.P[k] - O; a = np.clip(np.exp(-((q[:, 2] - g_.TUBE) / .013) ** 2) * (.30 + .75 * nz(V(q[:, 1] * 2.4, q[:, 2] * 210, 0), 1, 3, 87)), 0, .8); m.c = mix(m.c, STEEL * .85, a); m.m = np.maximum(m.m, .9 * a); m.r = mix(m.r, .34, a)
def crossed(m, g, k):
    """The rib's top, cut across so that it does not shine into the eye."""
    q = g.P[k] - O; c = (1 - S(su.near(q[:, 1], .0230), .0028, .0062)) * S(g.N[k][:, 2], .85, .97); m.h -= .0016 * c; m.c *= (1 - .45 * c)[:, None]; m.r = mix(m.r, .74, c)
def lines(m, g, k):
    """Along the receiver's top: a band of fine lines, cut lengthwise, as a line for the eye to the rib."""
    q = g.P[k] - O; c = (1 - S(su.near(q[:, 0], .0110), .0016, .0036)) * S(g.N[k][:, 2], .93, .99) * (np.abs(q[:, 0]) < .0365) * S(q[:, 1], -1.040, -1.034) * (1 - S(q[:, 1], g_.FACE - .050, g_.FACE - .044))
    for y in (-.985, -.905, -.475, -.395): c = c * S(np.hypot(q[:, 0], q[:, 1] - y), .0150, .0175)
    m.h -= .0015 * c; m.c *= (1 - .42 * c)[:, None]; m.r = mix(m.r, .72, c)
def smoke(m, g, k):
    q = g.P[k] - O; su.soot(m, g.P[k], .55 * S(q[:, 1] + .02 * nz(g.P[k], 9, 3, 91), g_.MUZZLE - .10, g_.MUZZLE))
number = mk.Canvas(-.16, .16, -.04, .04); mk.text(number, 'S 604 117', (0, 0), .0400, 'stamp', middle=True, w=.0034)
gauge = mk.Canvas(-.20, .20, -.05, .05); mk.text(gauge, '12 GA', (0, 0), .0480, 'stamp', middle=True, w=.0040)
on_left = mk.flat(at(-g_.W, -.480, .118), LEFT); on_barrel = mk.flat(at(-.085, -.100, .322), LEFT, depth=.06, facing=.4)

# ── the wood ─────────────────────────────────────────────────────────────────
def wood(seed, along, strong=1.0, wear=1.0, dents=26, tint=(1, 1, 1), figure=None):
    """Red-brown and warm: a soft grain that runs from end to end in slow waves, pale broad places between darker lines, fine pores. figure: where the wood shows bands across, as a butt cut near the root does."""
    d = np.asarray(along, float); d /= np.linalg.norm(d)
    def f(g, k):
        m, a, x, h = su._wood(g, k, seed, tuple(d), WOOD, 1.0, wear, dents, None, .45, (.520, .290, .150), .72, .7, .30); p = g.P[k]; wave = .030 * np.sin(a * 5.2 + 1.7 * nz(p, 1.6, 2, seed + 30)) + .016 * np.sin(a * 12.5 + 2.2 * nz(p, 2.4, 2, seed + 35)); hh = h + wave
        w = V(a * .60, x * 9 + .25 * nz(V(a * 2.2, x * 3, h * 3), 1, 2, seed + 31), hh * 17); s = nz(w, 1, 3, seed + 32); fine = nz(V(a * 2.4, x * 70, hh * 95), 1, 2, seed + 33); dark = S(s + .22 * fine, .08, .62) * strong
        m.c = mix(m.c * np.asarray(tint, f32), m.c * [.50, .42, .38], .72 * dark); m.c *= (1 + .11 * fine)[:, None]; pale = S(-s + .2 * fine, .10, .60); m.c = mix(m.c, m.c * [1.24, 1.34, 1.40], .70 * pale); m.h -= (.00040 * dark + .00016 * fine).astype(f32)
        if figure is not None: q = p - O; on = S(-q[:, 1], *figure); b = nz(V(a * 7.5 + 1.6 * h + .8 * nz(p, 3, 2, seed + 36), x * 1.4, h * 1.1), 1, 3, seed + 37); m.c *= np.exp(on[:, None] * np.clip(b, -.8, .8)[:, None] * [.52, .70, .80])
        m.r = np.clip(m.r + .08 + .05 * dark, .40, 1).astype(f32); su.grime(m, g, k, p, .40, (.040, .017, .009)); return m
    return kind(f, 'walnut')
STOCK = (0, .961, .275)
CHECK = [(-1.405, .172), (-1.560, .118), (-1.690, .118), (-1.745, .020), (-1.738, -.150), (-1.690, -.215), (-1.640, -.120), (-1.560, -.020), (-1.440, .032)]
hold = mk.Canvas(-1.80, -1.36, -.26, .22)
for s_ in (1, -1):
    d_ = np.array([math.cos(math.radians(16 + s_ * 29)), math.sin(math.radians(16 + s_ * 29))]); n_ = np.array([-d_[1], d_[0]]); [hold.stroke([np.array((-1.58, -.02)) + n_ * i * .0215 - d_ * .5, np.array((-1.58, -.02)) + n_ * i * .0215 + d_ * .5], .0052, .0052) for i in range(-18, 19)]
hold.keep_inside(CHECK, .006); mk.bordered(hold, CHECK, .0045, .0040)
def checkered(m, g, k):
    """Cut into the wrist on both sides, where the hand is; its points worn flat and dark."""
    q = g.P[k] - O; c = hold.at(q[:, 1], q[:, 2]) * S(np.abs(g.N[k][:, 0]), .55, .75); m.h -= .0026 * c; m.c *= (1 - .62 * c)[:, None]; m.r = mix(m.r, .70, c)
def grooves(m, g, k):
    """Dirt in the pump's long grooves, and the ridges between them polished by a palm."""
    a = np.clip(1.15 - g.ao2[k] * 1.1, 0, 1); m.c *= (1 - .45 * a)[:, None]; m.r = mix(m.r, .66, a); e = S(g.halo[k], .10, .45); m.c = mix(m.c, m.c * [1.22, 1.20, 1.15], .5 * e); m.r = mix(m.r, .30, .5 * e)

# ── the rest ─────────────────────────────────────────────────────────────────
def polished(name, much=.6, to=(.30, .305, .295), **kw):
    f0 = su.LOOKS[name]
    def f(g, k): m = f0(g, k, **kw); p = g.P[k]; a = np.clip(S(g.ao[k], .45, .95) * (.62 + .55 * nz(p, 16, 3, 201)) + .5 * g.halo[k], 0, 1) * much; m.c = mix(m.c, to, a); m.r = mix(m.r, .30, .8 * a); m.m = np.maximum(m.m, a); return m
    return kind(f, name)
def knurled(m, g, k):
    """The cap's grip: two sets of fine cuts that cross, their points bright."""
    q = g.P[k] - O; t = np.arctan2(q[:, 0], q[:, 2] - g_.TUBE) * .066; on = S(q[:, 1], 1.3375, 1.3400) * (1 - S(q[:, 1], 1.4085, 1.4110)); r = 2 * np.pi * .066 / 30; a, b = t + q[:, 1] * .8, t - q[:, 1] * .8; c = np.maximum(1 - S(su.near(a, r), .0012, .0050), 1 - S(su.near(b, r), .0012, .0050)) * on
    m.h -= .0032 * c; m.c *= (1 - .55 * c)[:, None]; m.r = mix(m.r, .66, c); e = on * (1 - c) * S(np.minimum(su.near(a, r), su.near(b, r)), .0042, .0066); m.c = mix(m.c, STEEL * .75, .55 * e)
PAD = (.128, .0420, .0230)                          # the red-brown rubber of old butt pads: from afar the stock is wood to its very end
def golden(m, g, k):
    """The fore-end is a lighter piece of wood than the stock: honey below, where a palm has kept it clean."""
    q = g.P[k] - O; a = 1 - S(q[:, 2] + .012 * nz(V(q[:, 0] * 3, q[:, 1] * 2.2, q[:, 2] * 9), 1, 3, 95), .120, .190); m.c = mix(m.c, m.c * [.98, 1.16, .80], a)
def ribbed(m, g, k):
    """The pad's face and its rim: grooves from side to side, so that it stays on a shoulder."""
    q = g.P[k] - O; s = q[:, 2] * .961 - q[:, 1] * .02; c = (1 - S(su.near(s, .0330), .0040, .0085)) * S(-g.N[k][:, 1], .45, .75); m.h -= .0042 * c; m.c *= (1 - .55 * c)[:, None]
def hull(g, k):
    """The red plastic of a shell, ribbed lengthwise."""
    p = g.P[k]; q = p - O; m = su.polymer(g, k, seed=51, colour=(.330, .017, .013), grain_=.2, dirt=.3); t = np.arctan2(q[:, 0], q[:, 2] - g_.TUBE) / (2 * np.pi) * 40; r = np.abs(su.frac(t) - .5) * 2; m.h += .0010 * r * (np.abs(g.N[k][:, 1]) < .5); m.c *= (.86 + .2 * r)[:, None]; m.r[:] = .42; return m
def ventdark(g, k): m = su.dark(g, k, light=1); m.c[:] = np.asarray(PAD) * .22; m.m[:] = 0; return m
body = green(3, handled=[((0, -.62, .06), (.13, .34, .05), .75), ((-.10, -.80, .30), (.03, .20, .10), .55), ((0, -1.10, .41), (.09, .12, .03), .8), ((0, -.31, .43), (.10, .035, .05), .7)])
LOOKS = dict(receiver=over(body, lines, mk.cut(number, on_left, .0018)), guard=green(13, wear=1.15, handled=[((0, -.95, -.15), (.07, .16, .03), .9), ((0, -.75, -.03), (.06, .04, .06), .6)]), tube=over(green(23), racked), cap=over(green(33, wear=1.1, scratches=8), knurled), ring=green(43, wear=1.1, scratches=12),
             barrel=over(green(53, scratches=46, handled=[((0, 2.90, .39), (.07, .10, .02), .55)]), smoke, mk.cut(gauge, on_barrel, .0018)), rib=over(green(63, light=.80, wear=.50, scratches=12), crossed), post=green(73, light=.9), crown=L('cutout', seed=5), breech=L('bright', seed=6),
             inside=L('dark', light=4.0), cutedge=polished('phosphate', .70, seed=7), pinhole=L('dark', light=1.4), pin=polished('blued', .55, seed=8), screw=polished('blued', .35, seed=9), button=polished('blued', .5, seed=10), redring=L('sheet', colour=(.380, .022, .014), seed=11, wear=.5), lifter=L('bright', seed=12, light=.80, stain=.8), stud=polished('blued', .55, seed=14),
             bead=L('brass', seed=15, polish=1.0, dirt=.2), beadfoot=L('brass', seed=16, polish=.5), stock=over(wood(11, STOCK, tint=(1.10, 1.10, 1.10), figure=(1.75, 2.15)), checkered), endgrain=L('end_grain', seed=11, along=STOCK), spacer=L('polymer', colour=(.040, .022, .015), seed=17, grain_=.2, dirt=.8), pad=over(L('rubber', seed=18, colour=PAD), ribbed), padface=over(L('rubber', seed=18, colour=PAD), ribbed), ventinside=kind(ventdark, 'dark'), padscrew=polished('blued', .4, seed=19),
             pump=over(wood(29, (0, 1, 0), strong=1.0, tint=(1.24, 1.26, 1.12)), golden, grooves), pumpend=over(wood(31, (0, 1, 0), strong=1.0, wear=.5), lambda m, g, k: m.c.__imul__(.80)), sleeve=polished('blued', .35, seed=20), bar=over(green(83, light=.92, wear=1.1, scratches=40), ridden), bolt=L('bright', seed=22, light=1.22, stain=.25, scratches=50, dirt=.6), boltcut=L('dark'), extractor=polished('blued', .45, seed=24), trigger=polished('blued', .65, seed=25),
             brass=L('brass', seed=26, polish=.9), primer=L('copper', seed=27, polish=.8), hull=kind(hull, 'polymer', (.33, .017, .013)))
f = g_.at
CAMS = {'close': (f(2.2, -1.3, 1.2), f(.05, -.60, .25), 62), 'mside': (f(9, -.2, .6), f(0, -.2, .1), 125), 'mbelow': (f(4.0, -.4, -6), f(0, -.2, .1), 105), 'hero': (f(5.6, 6.6, 2.7), f(0, .34, .06), 60), 'right': (f(12, 0, .5), f(0, 0, -.05), 70), 'left': (f(-12, 0, .5), f(0, 0, -.05), 70), 'back34': (f(-5.2, -6.0, 3.0), f(0, -.55, -.02), 50), 'port': (f(2.2, -1.3, 1.2), f(.05, -.60, .25), 62), 'under': (f(1.5, -1.5, -.42), f(0, -.60, .06), 70), 'rear': (f(-1.6, -2.4, 1.5), f(0, -.85, .22), 62), 'pump': (f(-2.6, 1.4, .9), f(0, .70, .2), 58), 'nose': (f(1.6, 4.3, 1.1), f(0, 2.7, .33), 70), 'cap': (f(1.4, 2.5, .3), f(0, 1.25, .2), 70), 'butt': (f(-1.9, -4.4, .8), f(0, -2.7, -.25), 60), 'top': (f(-.6, -1.9, 1.7), f(0, -.6, .40), 60), 'grip': (f(-2.6, -1.9, .9), f(0, -1.6, .02), 58), 'action': (f(2.7, -1.75, 1.35), f(0, -.55, .16), 60), 'below': (f(.9, -1.0, -1.1), f(0, -.50, .06), 60)}
HANDS, ALONE = [(at(0, -1.58, .04), .20), (at(0, .42, .10), .22), (at(0, .80, .10), .22)], ('Pump', 'Bolt', 'Shell', 'Trigger', 'Barrel', 'Stock')
