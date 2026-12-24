"""paint.py: what every part of the M9 is made of, and what a holster and hands have done to it."""
import math, numpy as np, surface as su, marks as mk
import gun as g_
from surface import S, V, nz, mix, f32
L = su.look; at = g_.at; K = g_.K; LEFT, RIGHT, BACK = (-1, 0, 0), (1, 0, 0), (0, -1, 0)
STEEL, ALU = np.array((.40, .40, .39), f32), np.array((.47, .47, .465), f32)
old = lambda p: p / K + np.asarray(g_.O, f32)                                              # a place in the frame gun.py is written in
def kind(f, name, colour=None): f.kind, f.colour = name, colour; return f
def over(f0, *then):
    def f(g, k): m = f0(g, k); [q(m, g, k) for q in then]; return m
    return kind(f, getattr(f0, 'kind', 'phosphate'), getattr(f0, 'colour', None))
def blob(p, c, r): return np.exp(-(((p - np.asarray(c, f32)) / np.asarray(r, f32)) ** 2).sum(1))

def coat(colour, metal, rough, seed, under=STEEL, wear=1.0, grain=1.0, scratches=26, dirt=.45, handled=(), along=(0, 1, 0), brushed=0.0, shine=.42, blotch=0.0):
    """A skin on metal: its own shade, its own grain; gray where it wears thin, bright only at the edges a holster rubs. handled: (place, reach, how much) in gun.py's frame."""
    def f(g, k):
        p, n = g.P[k], g.N[k]; q = old(p); m = su.Mat(len(p), colour, metal, rough); f1, _, id_ = su.cells(p, 330, seed + 3); fine, cloud, big = nz(p, 160, 2, seed + 1), nz(p, 11, 4, seed), nz(p, 3.2, 3, seed + 2)
        m.c *= (1 + .07 * cloud + .06 * big + grain * (.07 * fine + .14 * (id_ - .5)))[:, None]; m.r += (.04 * cloud + .04 * fine * grain).astype(f32); m.h += (grain * (.00006 * (id_ - .5) + .00003 * fine)).astype(f32)
        if blotch:                                                                                         # what years of oil, sweat and wiping leave on plain steel: broad darker clouds, pale rubbed ones with a breath of straw in them
            w = V(p[:, 0] * 11, p[:, 1] * 8, p[:, 2] * 17); b = nz(w, 1, 4, seed + 41, gain=.58); y = nz(w * .8, 1, 3, seed + 42); d_ = S(b, .10, .62) * blotch; l_ = S(-b, .06, .60) * blotch
            m.c *= (1 - .20 * d_)[:, None]; m.c = mix(m.c, m.c * [1.40, 1.38, 1.33], .70 * l_); m.c = mix(m.c, m.c * [1.03, 1.01, .96], .5 * S(y, .15, .7) * blotch); m.r += (.07 * d_ - .05 * l_).astype(f32)
        if brushed: a, x, h = su.frame_of(p, along); line = nz(V(a * 4, x * 150, h * 150), 1, 2, seed + 9); m.c *= (1 + .12 * brushed * line)[:, None]; m.r += (.05 * brushed * line).astype(f32); m.h += (.00005 * brushed * line).astype(f32)
        gray = np.asarray(colour) * 1.55 + .030; thin = S(nz(p, 15, 4, seed + 6) + 1.15 * g.halo[k], .36, 1.25) * wear; m.c = mix(m.c, gray, .45 * thin); m.r = mix(m.r, shine + .10, .4 * thin); m.m = np.maximum(m.m, .75 * thin)
        for c, r, much in handled:
            d = blob(q, c, r); a = np.clip(d * (.60 + .50 * nz(p, 48, 4, seed + 11, gain=.6) + .25 * nz(V(p[:, 0] * 90, p[:, 1] * 12, p[:, 2] * 90), 1, 2, seed + 12)) + .6 * g.halo[k] * d, 0, 1) * much; m.c = mix(m.c, np.asarray(under) * .50, a); m.m = np.maximum(m.m, .9 * a); m.r = mix(m.r, shine, .8 * a)
        su.line_wear(m, g, k, seed + 7, scratches, (.21, .21, .21), .42, (.012, .06)); e = S(1.10 * g.edge[k] * (.72 + .50 * nz(p, 46, 3, seed + 9) + .40 * nz(p, 7, 2, seed + 10)), .34, .70) * wear
        for c, r, much in handled: e = np.maximum(e, S(g.edge[k] * 1.4, .25, .7) * blob(q, c, r) * much)
        m.c = mix(m.c, under, .90 * e); m.m = np.maximum(m.m, .97 * e); m.r = mix(m.r, .36, e); su.grime(m, g, k, p, dirt, (.022, .021, .0185)); return m
    return kind(f, 'blued', None)
SLIDE, FRAME, SMALL, GUN = (.1270, .1225, .1125), (.1160, .1125, .1035), (.1040, .1005, .0920), (.1400, .1355, .1255)      # plain worn gray steel, dead matt: nothing blue on it
holster = [((0, .72, .34), (.12, .050, .09), .95), ((.098, .30, .345), (.02, .30, .012), .55), ((-.098, .30, .345), (.02, .30, .012), .60), ((0, .68, .45), (.03, .05, .012), .8), ((0, -.35, .42), (.06, .22, .01), .45), ((0, -.60, .355), (.13, .05, .06), .28)]
lower = [((0, .59, .18), (.10, .035, .06), .85), ((0, .118, .0), (.07, .030, .07), .60), ((0, -.09, -.08), (.06, .15, .015), .60), ((0, -.73, .175), (.09, .05, .03), .55)]

def straps(m, g, k):
    """Fine lines down the front and the back of the grip, cut so that it does not turn in a wet hand."""
    q = old(g.P[k]); f = g.N[k]; c = (1 - S(su.near(q[:, 0], .0122), .0016, .0040)) * S(np.abs(f[:, 1]), .72, .88) * (np.abs(q[:, 0]) < .052) * S(q[:, 2], -.440, -.432) * np.where(f[:, 1] > 0, 1 - S(q[:, 2], -.088, -.080), 1 - S(q[:, 2], -.030, -.020)); m.h -= .0014 * c; m.c *= (1 - .50 * c)[:, None]; m.r = mix(m.r, .70, c)
    z = np.array([a[0] for a in g_.STRAPS])[::-1]; back = np.interp(q[:, 2], z, np.array([a[2] for a in g_.STRAPS])[::-1]); t = q[:, 1] - back; on = S(np.abs(f[:, 0]), .55, .80) * S(q[:, 2], -.450, -.435) * (1 - S(q[:, 2], .02, .05))                       # two lines down each side of the back strap
    for w in (.050, .064): c = (1 - S(np.abs(t - w), .0018, .0042)) * on; m.h -= .0016 * c; m.c *= (1 - .60 * c)[:, None]
def finger(m, g, k):
    """The same across the front of the guard, for the other hand's finger."""
    q = old(g.P[k]); c = (1 - S(su.near(q[:, 2], .0125), .0018, .0042)) * S(g.N[k][:, 1], .70, .86) * (np.abs(q[:, 0]) < .036) * S(q[:, 2], -.026, -.018) * (1 - S(q[:, 2], .050, .058)); m.h -= .0013 * c; m.c *= (1 - .45 * c)[:, None]
def topline(m, g, k):
    """The slide's top is blasted dull, so that nothing shines into the eye."""
    q = old(g.P[k]); a = S(g.N[k][:, 2], .90, .985) * S(q[:, 2], .400, .412); m.r = mix(m.r, .66, a); m.c = mix(m.c, np.asarray(SMALL) * .95, .55 * a)
def ridges(m, g, k):
    """The slide's serrations: every ridge drawn a little brighter along its top, dark between them."""
    p = g.P[k]; a = S(g.halo[k], .05, .40) * (.55 + .30 * nz(p, 24, 3, 331)); m.c = mix(m.c, STEEL * .52, np.clip(a, 0, 1) * .60); m.r = mix(m.r, .42, .5 * np.clip(a, 0, 1)); d = np.clip(1.05 - g.ao2[k], 0, 1); m.c *= (1 - .85 * d)[:, None]
def knurl(m, g, k):
    """The magazine's button: small squares, their tops bright from a thumb."""
    q = old(g.P[k]); c = np.maximum(1 - S(su.near(q[:, 1] + q[:, 2], .0125), .0012, .0032), 1 - S(su.near(q[:, 1] - q[:, 2], .0125), .0012, .0032)) * S(np.abs(g.N[k][:, 0]), .85, .97); m.h -= .0013 * c; m.c = mix(m.c, m.c * .4, c)
def spur(m, g, k):
    """Cuts across the hammer's ring, where a thumb pulls it."""
    q = old(g.P[k]); a = np.arctan2(q[:, 2] - g_.HC[1], q[:, 1] - g_.HC[0]); c = (1 - S(su.near(a, .20), .028, .066)) * (np.hypot(q[:, 1] - g_.HC[0], q[:, 2] - g_.HC[1]) > .0315) * (np.abs(q[:, 0]) < .0155) * S(a, .75, .85); m.h -= .0014 * c; m.c *= (1 - .55 * c)[:, None]
def spring(g, k):
    """Wire turn by turn, black between."""
    p = old(g.P[k]); w = np.arctan2(p[:, 0], p[:, 2] - g_.ROD) / (2 * np.pi); q = su.frac(p[:, 1] / .0170 + w) - .5; h = np.sqrt(np.clip(1 - (q / .36) ** 2, 0, 1)); m = su.Mat(len(p), (.40, .39, .37), 1.0, .32); m.c = mix(np.array((.010, .009, .008), f32), m.c * (.35 + .65 * h)[:, None], S(h, .05, .45)); m.r = mix(np.full(len(p), .7, f32), m.r, S(h, .05, .4)); m.h += .0025 * h; return m
def throat(g, k):
    """The chamber, looked into from behind with the slide back: bright only at its very mouth, then even matt black, so that no face of it shows."""
    q = old(g.P[k]); d = q[:, 1] - g_.BREECH; a = 1 - S(d, .008, .040); m = su.Mat(len(q), (.012, .0115, .0105), .10, .80); m.c = mix(m.c, (.150, .145, .130), .8 * a); return m
# the panels: a field of small pointed squares, a smooth rim, a smooth ring round each screw
IN = g_.sh.rounded(g_.PANEL, g_.ROUND, 4)
net = mk.Canvas(-.80, -.28, -.48, .21, 1700)
for s_ in (1, -1):
    d_ = np.array([math.sin(math.radians(14 + s_ * 33)), math.cos(math.radians(14 + s_ * 33))]); n_ = np.array([-d_[1], d_[0]]); [net.stroke([np.array((-.54, -.13)) + n_ * i * .0122 - d_ * .6, np.array((-.54, -.13)) + n_ * i * .0122 + d_ * .6], .0036, .0036) for i in range(-40, 41)]
net.keep_inside(IN, .0125)
U_, V_ = net.grid()
for q_ in g_.SCREWS: net.a *= S(np.hypot(U_ - q_[0], V_ - q_[1]), .0325, .0350).reshape(net.a.shape)
d_ = np.hypot(U_ - g_.DISC[0], V_ - g_.DISC[1]); net.a *= S(d_, .0590, .0610).reshape(net.a.shape); net.a = np.maximum(net.a, ((1 - S(np.abs(d_ - .0565), .0018, .0036))).reshape(net.a.shape))          # the smooth round disc in the middle
mk.bordered(net, IN, .0110, .0026)
def panels(g, k):
    m = su.polymer(g, k, seed=41, colour=(.0315, .0305, .0288), grain_=.8, scratches=20, dirt=.6); q = old(g.P[k]); c = net.at(q[:, 1], q[:, 2]) * S(np.abs(g.N[k][:, 0]), .80, .94); m.h -= .0019 * c; m.c *= (1 - .46 * c)[:, None]; m.r = mix(m.r, .78, c); o = (1 - S(np.hypot(q[:, 1] - g_.DISC[0], q[:, 2] - g_.DISC[1]), .0530, .0550)) * S(np.abs(g.N[k][:, 0]), .8, .94); m.c = mix(m.c, (.062, .060, .056), .8 * o); m.r = mix(m.r, .46, o)
    d = blob(q, (0, -.57, -.05), (.3, .10, .17)); field_ = S(net.at(q[:, 1] + .004, q[:, 2]) + net.at(q[:, 1] - .004, q[:, 2]), -.1, .1); m.c = mix(m.c, (.080, .078, .071), .40 * d * (1 - c) * S(nz(g.P[k], 20, 3, 43), -.5, .5)); m.r = mix(m.r, .46, .6 * d * (1 - c)); return m
serial = mk.Canvas(-.16, .16, -.03, .03); mk.text(serial, '1204718', (0, 0), .0300, 'stamp', middle=True, w=.0027)
calib = mk.Canvas(-.10, .10, -.03, .03); mk.text(calib, '9 MM', (0, 0), .0340, 'stamp', middle=True, w=.0040)
on_frame = mk.flat(at(-g_.FW, .30, .2130), LEFT); on_slide = mk.flat(at(-g_.SW, .200, .3040), LEFT)
small = lambda seed, **kw: coat(kw.pop('c', SMALL), .60, .56, seed, scratches=8, wear=kw.pop('wear', 1.15), **kw)
slide = coat(SLIDE, .42, .57, 3, brushed=.5, handled=holster, blotch=1.0); frame = coat(FRAME, .30, .60, 13, under=ALU, handled=lower, blotch=.9)
DARK, BRIGHT = (.0300, .0290, .0265), (.46, .455, .435)
LOOKS = dict(slide=over(slide, topline, mk.cut(calib, on_slide, .0026, filled=(.012, .0115, .0105))), slidecut=coat(SLIDE, .42, .54, 23, brushed=.5, handled=holster, blotch=.8), dovetail=coat(DARK, .6, .6, 44, wear=.8), recess=coat((.040, .038, .034), .5, .64, 45, wear=.5, dirt=1.0), firingpin=coat(BRIGHT, .95, .34, 46, scratches=2), serr=over(coat(SLIDE, .42, .56, 33, brushed=.3, wear=.35, blotch=.8), ridges), housing=slide, channel=coat((.052, .050, .046), .7, .48, 43, wear=.7), extractor=small(53),
             frame=over(frame, mk.cut(serial, on_frame, .0018)), strap=over(coat(FRAME, .30, .60, 14, under=ALU, handled=lower, blotch=.9), straps), boss=coat(FRAME, .30, .60, 47, under=ALU, blotch=.5), guard=over(coat(FRAME, .30, .60, 15, under=ALU, handled=lower, blotch=.9), finger), inside=coat((.050, .049, .046), .45, .50, 16, under=ALU, dirt=1.0), well=L('dark', light=2.2),
             lever=small(18, wear=1.35), safety=small(19, wear=1.35, c=(.148, .143, .132)), steelbar=coat(BRIGHT, .95, .36, 48, scratches=3), pin=coat((.10, .10, .10), .95, .36, 20, scratches=2), button=over(coat(BRIGHT, .95, .40, 21, scratches=4), knurl), bar=coat((.105, .102, .094), .85, .48, 22, brushed=1, wear=1.2), sight=small(24, wear=.8, grain=1.6, c=(.046, .0445, .040)), dot=L('white', over='phosphate', colour=(.78, .77, .70), worn=.03, seed=25), reddot=L('sheet', colour=(.430, .015, .010), seed=26, wear=.1, scratches=0, dirt=.2),
             barrel=coat(GUN, .85, .44, 27, brushed=1, handled=[((0, .76, .368), (.08, .05, .08), .7), ((0, .45, .42), (.03, .20, .02), .5)]), chamber=coat((.125, .121, .110), .90, .40, 28, brushed=1), chamberbore=kind(throat, 'bore'), breech=L('bright', seed=29, light=.8), crown=L('cutout', seed=30), block=coat((.15, .15, .148), .95, .36, 31, brushed=1), rod=coat((.11, .112, .115), .95, .32, 32, brushed=1), spring=kind(spring, 'bright'),
             hammer=over(small(34, wear=1.6, c=(.140, .135, .125)), spur), trigger=small(35, wear=1.3, c=DARK, handled=[((0, -.135, .03), (.05, .035, .05), .55)]), panel=kind(panels, 'polymer'), screw=coat(BRIGHT, .95, .38, 36, scratches=6), mag=coat((.070, .068, .061), .8, .48, 37, brushed=.8), maginside=L('dark', light=2.2), magfoot=coat(FRAME, .30, .60, 38, under=ALU, blotch=.7), case=L('brass', seed=39, polish=.95, dirt=.3), bullet=L('copper', seed=40, polish=.95, dirt=.3))
f = g_.at
CAMS = {'close': (f(-1.15, -1.55, .85), f(0, -.50, .28), 80), 'hero': (f(2.7, 3.7, 1.6), f(0, .0, -.01), 80), 'right': (f(5, .0, .05), f(0, 0, -.03), 78), 'left': (f(-5, .0, .05), f(0, 0, -.03), 78), 'back34': (f(-2.9, -2.6, 1.7), f(0, -.06, -.04), 60), 'open': (f(.95, -.9, 1.25), f(0, -.22, .30), 70), 'top': (f(-.35, -1.5, 1.25), f(0, -.1, .36), 60), 'tail': (f(-1.15, -1.55, .85), f(0, -.50, .28), 80), 'control': (f(-1.7, .15, .75), f(0, -.25, .22), 80), 'nose': (f(1.0, 1.9, .75), f(0, .55, .30), 75), 'panelr': (f(2.0, -.2, .15), f(0, -.45, -.10), 75), 'under': (f(1.2, .9, -.45), f(0, -.2, .05), 62), 'foot': (f(-1.4, -1.6, -.35), f(0, -.55, -.32), 75), 'mside': (f(6, -.1, .1), f(0, -.15, -.15), 62), 'mbelow': (f(2.4, .9, -2.2), f(0, -.2, -.15), 58)}
HANDS, ALONE = [(at(0, -.54, -.12), .17)], ('Slide', 'SightRear', 'Hammer', 'Mag', 'Trigger', 'Grip')
