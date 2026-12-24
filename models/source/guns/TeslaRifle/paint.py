"""paint.py: what every part of the Tesla Rifle is made of. Colours linear, heights in studs. The owner's colours: a bright red box, a pale lavender one with a dark blue window, violet rails, gray plastic, a pale battery, one red wire."""
import math, numpy as np, surface as su, marks as mk, ak, gun
from ak import steel
from surface import S, V, nz, mix, f32
L = su.look; A = lambda c: np.asarray(c, f32); FRONT, UP, LEFT, RIGHT = (0, 1, 0), (0, 0, 1), (-1, 0, 0), (1, 0, 0)
HANDS = [((0, 0, 0), .30), (gun.at(0, .95, .10), .25)]
RED, PALE, VIOLET, GRAY, CREAM = (.440, .0085, .0065), (.225, .218, .285), (.225, .120, .385), (.120, .112, .119), (.460, .452, .425)
old = lambda p: p - np.asarray(gun.SHIFT, f32)                                               # a place in the sheet's measures, as gun.py is written

def metal(seed, c=(.300, .300, .312), rough=.38, wear=1.1, **kw):
    kw = dict(dict(matte=.25, dirt=.9, scratches=26, plum=.12, rusty=.28, to=A(c) * 1.3 + .03, hand=.35), **kw)
    def f(g, k): m = steel(g, k, seed, c, rough, wear, **kw); p = g.P[k]; b = S(nz(p, 7, 5, seed + 60), .10, 1.0); m.c = m.c * (1 - .22 * b)[:, None]; m.r += (.07 * b).astype(f32); return m
    return f
def filed(m, p, n, along, across, much=1.0, seed=91):
    """File marks: a sheet cut out by hand and dressed with a coarse file."""
    a, b = p @ A(along), p @ A(across); f = nz(V(a * 230, b * 8, 0 * a), 1, 2, seed); m.c = m.c * (1 + .12 * much * f)[:, None]; m.h += (.00022 * much * f).astype(f32)

def knocks(m, g, k, seed, much):
    """Where it has been dragged over concrete and dropped: scrapes and clusters of chips, gray primer first, bare steel in their middle; along every edge."""
    p, n = g.P[k], g.N[k]; rng = np.random.default_rng(seed); count = int(24 * much * min(su.area(g, k), 3)); t = np.zeros(len(p), f32)
    if count: q, w = su.strokes(p, n, su.scatter(rng, p, n, count, (.05, .26), (.0022, .0048), (.0004, .0010), (.1, 1, .3), .6, .05)); t = S(q, .0001, .0006) * S(nz(p, 60, 3, seed + 1), -.55, .25)
    m.c = mix(m.c, (.165, .160, .155), t); m.r = mix(m.r, .60, t); e = t * S(nz(p, 26, 3, seed + 2), .0, .4); m.c = mix(m.c, (.36, .355, .35), e); m.m = np.maximum(m.m, .9 * e); m.h -= (.0006 * t).astype(f32)
    q = .85 * nz(p, 24, 5, seed + 3, gain=.6) + .55 * nz(p, 3.0, 3, seed + 4) + .55 * g.halo[k] + 1.1 * g.edge[k] * S(nz(p, 9, 3, seed + 5), -.5, .4); a = S(q, .84, .91) * min(1, 1.3 * much); m.c = mix(m.c, (.165, .158, .152), a); m.r = mix(m.r, .7, a); b = S(q, .97, 1.03) * min(1, 1.3 * much); m.c = mix(m.c, (.36, .355, .35), b); m.m = np.maximum(m.m, .9 * b); m.r = mix(m.r, .38, b); m.h -= .0007 * a

# ── enamel on sheet ──────────────────────────────────────────────────────────
def enamel(seed, colour, chips=1.0, wear=1.0, gloss=.0, then=()):
    """Sprayed out of a can over gray primer, thick in the corners, polished by sleeves, chipped at every edge."""
    def f(g, k):
        m = su.sheet(g, k, seed, colour, wear, .85, chips, 26, (.170, .165, .160)); p = g.P[k]; a = S(nz(p, 4.5, 4, seed + 20), .05, 1.0); m.c = mix(m.c, A(colour) * 1.12 + .006, .24 * a); m.r = (m.r - .12 - gloss + .08 * a).astype(f32); b = S(nz(p, (12, 5, 6), 4, seed + 21), .30, 1.1); m.c = m.c * (1 - .15 * b)[:, None]
        run = S(nz(V(p[:, 0] * 14, p[:, 1] * 22, p[:, 2] * 2.4), 1, 3, seed + 23), .5, 1.2) * S(np.abs(g.N[k][:, 0]), .7, .9); m.c = m.c * (1 - .16 * run)[:, None]                 # what has run down its sides
        knocks(m, g, k, seed + 30, .62 * chips); [q(m, g, k) for q in then]
        return m
    f.kind, f.colour = 'sheet', tuple(float(q) for q in colour); return f
volt = mk.Canvas(-.22, .22, -.06, .06); mk.text(volt, '40 KV', (0, 0), .078, 'stamp', middle=True, w=.0105)
poles = mk.Canvas(-.10, .10, -.10, .10); poles.stroke([(-.020, -.040), (.020, -.040)], .0075, None, 1, True); poles.stroke([(-.020, .040), (.020, .040)], .0075, None, 1, True); poles.stroke([(0, .020), (0, .060)], .0075, None, 1, True)
def lettered(m, g, k):
    for s, n in ((1, RIGHT), (-1, LEFT)): su.paint_on(m, g, k, mk.on(volt, mk.flat(gun.at(s * gun.W, .505, .262), n, depth=.02))(g, k), (.030, .030, .038), .42)
def polesigns(m, g, k): su.paint_on(m, g, k, mk.on(poles, mk.flat(gun.at(.010, -.795, gun.TOP + .010), UP, FRONT, depth=.01))(g, k), (.62, .60, .56), .30)
def welds(m, g, k):
    """The box is welded together out of sheet: a ground seam under the paint along its lower edges, spots along the top."""
    q = old(g.P[k]); n = g.N[k]; side = S(np.abs(n[:, 0]), .8, .95); d = np.full(len(q), 9., f32)
    for a in np.arange(-1.36, .86, .155): d = np.minimum(d, np.hypot(q[:, 1] - a, q[:, 2] - (gun.TOP - .036)))
    w = (1 - S(d, .006, .012)) * side; ring = np.clip(1 - np.abs(d - .0125) / .004, 0, 1) * side; m.h -= .0014 * w; m.c = m.c * (1 - .20 * ring)[:, None]
def handcut(m, g, k): filed(m, g.P[k], g.N[k], (0, .8, .6), (0, -.6, .8), .8, 92)

# ── what the current runs through ────────────────────────────────────────────
def turns(q, pitch): t = su.frac(q / pitch) - .5; return np.sqrt(np.clip(1 - (t / .47) ** 2, 0, 1))
def winding(g, k):
    """Copper wire under clear varnish, turn beside turn; brown where it got hot."""
    p = old(g.P[k]); r = np.where(p[:, 1] > .5, p[:, 1], p[:, 2] + .12 * p[:, 1]); h = turns(r + .0010 * nz(p, 40, 2, 11), .0112); m = su.Mat(len(p), (.560, .215, .095), .95, .30); m.c *= (1 + .16 * nz(p, 22, 3, 12))[:, None]; m.c = mix(m.c, (.150, .050, .026), .55 * S(nz(p, 9, 3, 13), .0, 1.0)); m.c = mix(A((.020, .010, .007)), m.c, S(h, .15, .60)); m.r = mix(np.full(len(p), .7, f32), m.r, S(h, .1, .5)); m.h += .0026 * h; m.c = m.c * (.35 + .65 * S(g.ao[k], .15, .75))[:, None]; return m
def coil(g, k):
    """The same with blue enamel: that is what is blue in the window."""
    p = old(g.P[k]); h = turns(p[:, 1] + .0008 * nz(p, 40, 2, 15), .0128); m = su.Mat(len(p), (.016, .060, .135), .55, .24); m.c *= (1 + .20 * nz(p, 18, 3, 16))[:, None]; m.c = mix(A((.004, .008, .014)), m.c, S(h, .15, .6)); m.r = mix(np.full(len(p), .6, f32), m.r, S(h, .1, .5)); m.h += .0028 * h; e = S(nz(p, 30, 3, 17) + .3 * h, .55, .9) * S(h, .8, 1); m.c = mix(m.c, (.45, .19, .09), .7 * e); return m
def blue(g, k): p = g.P[k]; m = su.Mat(len(p), (.0100, .0310, .0640), .1, .22); m.c *= (1 + .18 * nz(p, 12, 3, 18))[:, None]; su.grime(m, g, k, p, .8); m.r = np.maximum(m.r, .22); return m
def ceramic(g, k):
    """Brown-white glaze, dirt in every groove, a hairline here and there."""
    p, n = g.P[k], g.N[k]; m = su.Mat(len(p), (.600, .555, .465), 0, .17); m.c *= (1 + .06 * nz(p, 14, 3, 21))[:, None]; line = np.clip(1 - np.abs(nz(p, 16, 3, 22)) / .035, 0, 1) * S(nz(p, 6, 2, 23), .1, .5); m.c = m.c * (1 - .45 * line)[:, None]; d = np.clip(1.10 - g.ao2[k], 0, 1) * .8 + np.clip(.9 - g.ao[k], 0, 1) * .7; m.c = mix(m.c, (.085, .062, .040), np.clip(d, 0, .85)); m.r = mix(m.r, .55, np.clip(d, 0, 1)); m.r += (.05 * S(nz(p, 9, 3, 24), 0, 1)).astype(f32); return m
def violet(seed, spark, base=None):
    """Violet, as titanium goes when current has run through it: deeper and bluer here, straw there; pitted and burnt where the arc sits."""
    def f(g, k):
        p = g.P[k]; q = old(p); m = steel(g, k, seed, base or VIOLET, .33, .9, matte=.1, dirt=.75, scratches=26, plum=0, rusty=0, to=(.36, .24, .52), hand=.4); a = nz(V(p[:, 1] * 3, p[:, 0] * 9, p[:, 2] * 9), 1, 4, seed + 1); m.c = mix(m.c, m.c * A((.74, .84, 1.12)), .50 * S(a, .0, 1.0)); m.c = mix(m.c, m.c * A((1.35, 1.0, .80)), .50 * S(-a, .15, 1.0)); m.m = np.minimum(m.m, .85) * .55; m.r = np.clip(m.r + .06, 0, 1)
        s = spark(q); burn = np.clip(s * (.8 + .6 * nz(p, 13, 4, seed + 2)), 0, 1); m.c = mix(m.c, (.050, .040, .060), .80 * burn); m.r = mix(m.r, .62, .8 * burn); pit = S(nz(p, 90, 2, seed + 3), .45, .75) * S(s, .15, .6); m.c = mix(m.c, (.62, .58, .66), .8 * pit); m.h -= .0012 * pit; return m
    return f
near = lambda q, P, r: np.exp(-np.min([((q[:, 1] - a) ** 2 + (q[:, 2] - u) ** 2) for a, u in P], 0) / r ** 2)
on_rail = lambda q: .75 * near(q, [(1.181, .585), (1.789, .585), (1.496, .280), (2.077, .280)], .055) + .5 * S(q[:, 1], 2.10, 2.20)
on_plate = lambda q: .85 * np.exp(-((np.abs(q[:, 2] - (gun.RT + gun.RB) / 2) - .11) / .045) ** 2 - (q[:, 0] / .07) ** 2)
def sheet(g, k):
    """The plate between the rails: violet board with a copper lattice etched on it."""
    p, n = g.P[k], g.N[k]; q = old(p); m = su.Mat(len(p), (.150, .066, .290), .05, .30); m.c *= (1 + .12 * nz(p, 6, 4, 31))[:, None]; w = np.minimum(su.near(q[:, 1] + q[:, 2], .0620), su.near(q[:, 1] - q[:, 2], .0620)); l = (1 - S(w, .0022, .0040)) * S(np.abs(n[:, 0]), .7, .9); m.c = mix(m.c, (.300, .150, .330), .75 * l); m.m = mix(m.m, .8, l); m.h += .0006 * l
    b = near(q, gun.ZIG, .06) * (.7 + .6 * nz(p, 12, 4, 32)); m.c = mix(m.c, (.020, .012, .026), np.clip(.75 * b, 0, 1)); m.r = mix(m.r, .6, np.clip(b, 0, 1)); su.grime(m, g, k, p, .7); return m
def milk(seed, c, rough=.22):
    """What a light looks like when it is out."""
    def f(g, k): p = g.P[k]; m = su.Mat(len(p), c, 0, rough); m.c *= (1 + .08 * nz(p, 7, 4, seed) + .05 * nz(p, 30, 3, seed + 1))[:, None]; su.grime(m, g, k, p, .6, (.030, .026, .022)); return m
    return f

# ── plastic, rubber, tape, wire ──────────────────────────────────────────────
def plate(g, k):
    """Gray plastic, sawn out of a thick sheet by hand: the saw's steps on its cut sides, corners bruised pale, scratches that go every way, dust and oil in what is let in."""
    m = su.polymer(g, k, 41, GRAY, 1.1, .8, .35, 40); p, n = g.P[k], g.N[k]; e = S(1 - np.abs(n[:, 0]), .5, .9); f = nz(V(p[:, 1] * 95 + p[:, 2] * 30, p[:, 0] * 9, 0 * p[:, 0]), 1, 3, 42); m.c = m.c * (1 + .30 * f * e)[:, None]; m.h += (.0009 * f * e).astype(f32)
    m.c = mix(m.c, A(GRAY) * 1.45, .35 * S(nz(p, 8, 4, 43), .1, 1.1)); m.c = m.c * (1 - .34 * S(nz(p, (5, 7, 5), 4, 46), .05, .95))[:, None]                                          # sleeves have greased it here, left it dull there
    t = S(.60 * g.edge[k] + .30 * g.halo[k] + .30 * nz(p, 30, 4, 49), .34, .62); m.c = mix(m.c, A((.335, .325, .330)), .80 * t); m.r = mix(m.r, .62, t); m.h -= (.0006 * t).astype(f32)
    rng = np.random.default_rng(50); q, w = su.strokes(p, n, su.scatter(rng, p, n, int(34 * min(su.area(g, k), 3)), (.04, .30), (.0016, .0038), (.0003, .0008), (.2, 1, .5), .8, .06)); u = S(q, .0001, .0005) * S(nz(p, 55, 3, 54), -.6, .2); m.c = mix(m.c, A((.300, .290, .295)), .75 * u); m.h -= (.0005 * u).astype(f32)
    d = np.clip(1.05 - g.ao[k], 0, 1); m.c = m.c * (1 - .55 * S(d, .10, .60) * (.7 + .3 * nz(p, 20, 3, 55)))[:, None]; m.r = np.clip(m.r - .06 + .10 * S(nz(p, 6, 3, 56), 0, 1), .3, 1); return m
def pad(g, k): m = su.rubber(g, k, 45, (.020, .0195, .020), 1.0, .9); q = old(g.P[k]); t = q[:, 1] * .573 - q[:, 2] * .819; r = (1 - S(su.near(t, .030), .0035, .0065)) * S(-g.N[k][:, 1] - g.N[k][:, 2] * .3, .2, .5); m.h -= .003 * r; m.c = m.c * (1 - .6 * r)[:, None]; return m
def wrap(g, k):
    """Cloth tape wound round the pipe, each turn over the last one."""
    p = old(g.P[k]); d = A((0, .276, -.2235)) / .3551; a = p @ d; o = p - A((0, -1.762, .2895)); o = o - (o @ d)[:, None] * d; w = np.arctan2(o[:, 0], o[:, 2] * .78 + o[:, 1] * .63) / (2 * np.pi); t = su.frac(a / .034 + w); m = su.tape(g, k, 47, (.040, .038, .041)); m.h += (.0022 * t).astype(f32); m.c = m.c * (.62 + .50 * t)[:, None]; e = np.clip(1 - np.abs(t - .96) / .05, 0, 1); m.c = mix(m.c, (.120, .115, .115), .45 * e); m.c = mix(m.c, m.c * .55, .6 * su.hand(g, k) * S(nz(g.P[k], 9, 3, 48), -.2, .8)); return m
def insulated(seed, c, rough=.30):
    def f(g, k): p = g.P[k]; m = su.Mat(len(p), c, 0, rough); m.c *= (1 + .10 * nz(p, 18, 3, seed))[:, None]; m.r += (.08 * S(nz(p, 12, 4, seed + 1), 0, 1)).astype(f32); m.c = mix(m.c, A(c) * 1.5 + .01, .3 * S(nz(p, 26, 3, seed + 2), .3, 1.0)); su.grime(m, g, k, p, .7); return m
    return f
cells_ = mk.Canvas(-1.0, .3, -1.3, .1, 900)
for (a_, u_), t_, l_, w_ in gun.STRIPS:                                                      # a black gasket round every strip, its number stamped before it
    c_, s_ = math.cos(math.radians(t_)), math.sin(math.radians(t_)); q_ = gun.sh.rect(l_ + .020, w_ + .020, .010, 3); q_ = np.r_[q_, q_[:1]]; cells_.stroke([(a_ + x * c_ - y * s_, u_ + x * s_ + y * c_) for x, y in q_], .0125, .0125, 1, True)
def battery(g, k):
    """An ivory steel case, stamped in two halves: a seam down its front and back, black gaskets round the strips."""
    m = enamel(51, CREAM, 1.0, 1.1, .02)(g, k); p, n = g.P[k], g.N[k]; q = old(p); side = S(np.abs(n[:, 0]), .85, .97); a = S(cells_.at(q[:, 1], q[:, 2]), .25, .65) * side; m.c = mix(m.c, (.016, .0155, .016), a); m.m *= 1 - a; m.r = mix(m.r, .72, a); m.h += (.0012 * a).astype(f32)
    seam = (1 - S(np.abs(q[:, 0]), .0022, .0044)) * (1 - side); m.c = m.c * (1 - .75 * seam)[:, None]; m.h -= (.0022 * seam).astype(f32); m.c = mix(m.c, A((.36, .32, .235)), .30 * S(nz(p, 2.6, 3, 53), .1, 1.0)); return m
battery.kind, battery.colour = 'sheet', CREAM

LOOKS = dict(red=enamel(1, RED, 1.0, 1.0, .03, [welds]), redplate=enamel(2, A(RED) * .92, 1.15, 1.1, .0, [handcut, polesigns]), pale=enamel(3, PALE, .95, 1.0, .02, [welds, lettered]), palplate=enamel(4, A(PALE) * .90, 1.1, 1.1, .0, [handcut]), frame=metal(5, (.255, .250, .285)), flange=metal(6, rusty=.4), deadbar=milk(7, (.560, .550, .520)), plate=plate, pad=pad, pipe=metal(8, (.250, .248, .262), .36, 1.1, scratches=30), wrap=wrap, washer=metal(9, (.36, .36, .365), .34), bolt=metal(10, (.270, .270, .280), .38, 1.3, rusty=.45),
    ceramic=ceramic, brass=L('brass', seed=11, polish=.7), copper=L('copper', seed=12, polish=.7), winding=winding, coil=coil, blue=blue, black=L('polymer', seed=13, colour=(.020, .020, .021)), switch=L('polymer', seed=14, colour=(.034, .033, .034), wear=1.3), redwire=insulated(15, (.480, .012, .009)), graywire=insulated(18, (.190, .185, .190), .4), rail=violet(20, on_rail, (.300, .195, .440)), endplate=violet(24, on_plate), sheet=sheet, deadzig=milk(33, (.430, .415, .460)), slotwall=milk(35, (.030, .016, .050), .5),
    mag=battery, deadyellow=milk(37, (.115, .096, .018), .26), edgecut=metal(38, (.26, .26, .265), .42), dark=L('dark'), foot=metal(39, (.300, .298, .290), .42, matte=.5), trigger=metal(40, (.22, .22, .23), .34, 1.4, hand=.8), slot=L('dark'), screw=metal(44, (.30, .30, .305), .36, 1.3, rusty=.4))
s = lambda r, g, b, m=0, ro=.45: (r, g, b, m, ro); st = s(.3, .3, .31, 1, .35)
FLAT = dict(red=s(*RED), redplate=s(*RED), pale=s(*PALE), palplate=s(*PALE), frame=st, flange=st, deadbar=s(.6, .6, .57), plate=s(*GRAY), pad=s(.02, .02, .02, 0, .8), pipe=s(.3, .3, .31, 1), wrap=s(.03, .03, .03, 0, .8), washer=st, bolt=st, ceramic=s(.7, .66, .58, 0, .2), brass=s(.6, .4, .15, 1, .3), copper=s(.6, .27, .15, 1, .3), winding=s(.5, .2, .1, 1, .3), coil=s(.02, .05, .12, .5, .3), blue=s(.012, .03, .07, 0, .2), black=s(.02, .02, .02), switch=s(.03, .03, .03), redwire=s(.5, .01, .01, 0, .35), graywire=s(.2, .2, .2), rail=s(*VIOLET, .8, .35), sheet=s(.10, .045, .19, 0, .3), deadzig=s(.5, .5, .5), slotwall=s(.03, .02, .05), endplate=s(*VIOLET, .8, .35), mag=s(*CREAM), deadyellow=s(.12, .10, .02), edgecut=st, dark=s(.01, .01, .01), foot=s(.3, .3, .3), trigger=st)
for _f in LOOKS.values(): _f.kind = getattr(_f, 'kind', 'dark'); _f.colour = getattr(_f, 'colour', None)
