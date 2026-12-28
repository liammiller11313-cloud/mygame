"""make_seats.py: writes src/shared/Config/GunSeats.lua: where every part sits on every gun, out of the guns' own meshes. python3 make_seats.py
What is measured here: heights of rails, faces, feet. What is a judgement of the eye stands in HAND (the z of things, which rail, which clamp): change it there and run again.
Every frame is (x, y, z, (right), (up), (back)) in the gun's own space: barrel -Z, top +Y, right +X, 0 = the middle of the closed hand."""
import os, sys, ctypes, json, re, numpy as np
H = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, H)
import geo
G, J = geo.G, geo.J
TREE = os.environ.get('TREE', os.path.normpath(H + '/../../..'))
L = ctypes.CDLL(H + '/work/ras.so').ras
def field(tris, axis, sign, u0, u1, v0, v1, res=.01):
    """The outermost of these triangles along `sign * axis` over a grid of the other two axes (in the order x, y, z). nan where there is nothing."""
    o = [a for a in range(3) if a != axis]; W, Hh = max(int(round((u1 - u0) / res)), 1), max(int(round((v1 - v0) / res)), 1)
    T = np.stack([(tris[:, :, o[0]] - u0) / res, (tris[:, :, o[1]] - v0) / res, -sign * tris[:, :, axis]], -1); T = np.ascontiguousarray(T, np.float32)
    out = np.zeros((Hh, W, 3), np.float32); z = np.full((Hh, W), 1e9, np.float32); c = np.zeros((len(T), 3), np.float32); p = lambda q: q.ctypes.data_as(ctypes.POINTER(ctypes.c_float))
    L(len(T), p(T), p(c), W, Hh, p(out), p(z)); return np.where(z > 1e8, np.nan, -sign * z)      # [v][u]
# ---- what the eye decided ------------------------------------------------------------------------------------------------
# sight: z of its middle, hide: what comes off for it, on: what it rides on, base: length of a RailBase under it, eye: z of the point that is put on the middle of the screen (None: the gun's own, or the sight's if that is farther back)
# muzzle: ('hide',) for a gun with a Muzzle piece, or how far over the bare barrel's end the part starts; size
# grip: z of Vertical, z of Angled, base (length of a rail under the guard) or clamp (radius of a ring)
# side: the lamps: z, y, base or clamp; under=True: below and not at the left
# comb: a LOW cheek rest lies half in the stock, is shorter and a little narrower than it: on these the eye is right over it, and a full one hid the ground in front of the target
R = dict(hide=['SightRear', 'SightFront'])
LOW = dict(long=.55, high=.09, sink=.04, thin=.9)
HAND = {
 'M4A1':     dict(sight=dict(z=-.6, hide=['Sight'], base=.8), muzzle={}, grip=dict(v=-1.82, a=-1.82, clamp=.216, y=.585), side=dict(z=-2.12, y=.585, clamp=.216), comb=LOW, butt={}, shells=None),
 'HK416D':   dict(sight=dict(z=-.75, hide=['Sight']), muzzle={}, grip=dict(v=-1.945, a=-1.95, hide=['Foregrip']), side=dict(z=-2.2, y=.6), comb=LOW, butt={}),
 'HK416A5':  dict(sight=dict(z=-.55, **R), muzzle={}, grip=dict(v=-1.8, a=-1.8), side=dict(z=-2.12, y=.59), comb=LOW, butt={}),
 'HK417':    dict(sight=dict(z=-.6, hide=['Sight']), muzzle={}, grip=dict(v=-1.9, a=-1.9), side=dict(z=-2.3, y=.59), comb=LOW, butt={}),
 'Mk18CQBR': dict(sight=dict(z=-.55, **R), muzzle={}, grip=dict(v=-1.8, a=-1.8), side=dict(z=-2.25, y=.585), comb=LOW, butt={}),
 'AK12':     dict(sight=dict(z=-.75, hide=['SightRear']), muzzle={}, grip=dict(v=-2.05, a=-2.05), side=dict(z=-2.3, y=.6), comb={}, butt={}),
 'AKM':      dict(sight=dict(z=-.55, hide=['SightRear'], base=.8), muzzle={}, grip=dict(v=-1.85, a=-1.88, base=.55), side=dict(z=-1.98, y=.45, base=.42), comb={}, butt={}),
 'M16A4':    dict(sight=dict(z=-.6, hide=['Sight']), muzzle={}, grip=dict(v=-2.0, a=-2.0, clamp=.182, y=.58), side=dict(z=-2.5, y=.58, clamp=.182), comb=LOW, butt={}),
 'MK11':     dict(sight=dict(z=-.6, **R), muzzle=dict(over=.02), grip=dict(v=-2.05, a=-2.05, base=.7), side=dict(z=-2.8, y=.59), comb=LOW, butt={}),
 'ScopedMk18': dict(sight=dict(z=-.6, **R), muzzle={}, grip=dict(v=-2.05, a=-2.05, base=.7), side=dict(z=-2.9, y=.6, base=.42), comb=LOW, butt={}),
 'M1AEBR':   dict(sight=dict(z=-1.85, hide=['SightRear']), muzzle=dict(z=-3.97), grip=dict(v=-2.3, a=-2.3), side=dict(z=-2.8, y=.7), comb=dict(high=.08), butt={}),
 'M24':      dict(muzzle=dict(over=.02), comb={}, butt={}),
 'UMP45':    dict(sight=dict(z=-.55, hide=['Sight'], base=.8), muzzle=dict(over=.02), grip=dict(v=-1.45, a=-1.45, base=.7), side=dict(z=-2.03, y=.475, clamp=.085)),
 'AKS74U':   dict(sight=dict(z=-.55, hide=['SightRear'], base=.8), muzzle={}, grip=dict(v=-1.72, a=-1.72, base=.45), side=dict(z=-1.75, y=.45, base=.42), butt={}),
 'KrissVector': dict(sight=dict(z=-.6, **R), muzzle={}, grip=dict(v=-1.62, a=-1.6, asize=.72), side=dict(z=-1.6, y=.35), comb=LOW, butt={}),
 'MP7A1':    dict(sight=dict(z=-.35, **R), muzzle={}, side=dict(z=-1.0, y=.5, base=.42), butt={}),
 'PPSh41':   dict(comb={}, butt={}),
 'M249':     dict(sight=dict(z=-.68, on='Cover'), muzzle={}, grip=dict(v=-2.05, a=-2.05, base=.7, hide=['Bipod']), side=dict(z=-2.4, y=.55, base=.42), butt={}),
 'M60E4':    dict(sight=dict(z=-.05, hide=['SightRear'], on='Cover'), muzzle={}, grip=dict(v=-2.05, a=-2.05), side=dict(z=-2.6, y=.6), butt={}),
 'Shotgun':  dict(sight=dict(z=-.95, base=.6), muzzle=dict(over=.02), side=dict(z=-3.0, y=.55), comb={}, butt={}, shells=dict(z=-.95, y=.6)),
 'TacticalShotty': dict(sight=dict(z=-.7, hide=['SightRear']), muzzle=dict(over=.02), side=dict(z=-3.2, y=.45), comb={}, butt={}, shells=dict(z=-1.0, y=.5)),
 'M1014':    dict(sight=dict(z=-1.05, hide=['SightRear']), muzzle=dict(over=.02), side=dict(z=-3.0, y=.4), comb={}, butt={}, shells=dict(z=-.85, y=.5)),
 'DAO12':    dict(sight=dict(z=-.82, hide=['Sight'], base=.7), muzzle={}, side=dict(z=-2.4, y=.429, clamp=.105), butt={}),
 'SawnOff':  dict(),
 'M1911A1':  dict(muzzle=dict(over=.02, size=.85)),
 'M9':       dict(sight=dict(z=-.03, hide=['SightRear'], on='Slide', size=.6), muzzle=dict(over=.02, size=.7)),
 'Glock18':  dict(sight=dict(z=.05, hide=['SightRear'], on='Slide', size=.6), muzzle=dict(size=.85), side=dict(z=-.73, under=True, size=.6)),
 'Magnum357': dict(sight=dict(z=-.42, hide=['SightRear'], base=.42, size=.6), muzzle=dict(over=.02)),
 'DualBerettas': {}, 'FlareGun': {}, 'RPG7': {},
 'MAC10':    dict(muzzle=dict(over=.02, size=1.25), quiet=dict(over=.225, size=1.25)),                     # the suppressor swallows the thread
 'P90':      dict(muzzle=dict(over=.19, size=1.12), side=dict(z=-.96, y=.385, base=.36)),                   # over its flash hider, which is one with the barrel
 'DesertEagle': dict(sight=dict(z=-.66, hide=['SightRear'], size=.7), muzzle=dict(over=.02, size=1.1)),
 'LeverAction': dict(comb=dict(high=.09, long=.6), butt=dict(into=.055)),                # its plate is hollow: the pad goes over the two tips
 'Crossbow': dict(stock=('Body', .2), sight=dict(z=-.6, hide=['Sight'], base=.5, size=1.25, eye=-.35), far=dict(z=-.46, long=.98, eye=-.21), comb=dict(high=.09), butt={}),
}
MAGS = {'P90': dict(at=(0, .52, -1.116), way=(0, 0, -1), wide=.29, deep=.22, size=.8),                    # it lies along the top: the loop is on its front end
        'MAC10': dict(size=.8, way=(-1, 0)), 'M16A4': dict(way=(-.954, -.299)), 'PPSh41': dict(wide=.16), 'M249': dict(wide=.3, deep=.5), 'M60E4': dict(wide=.3, deep=.5)}
# where the charm hangs and where the name sticks: z, y (x is measured). A charm hangs high and well forward: lower down it is in the player's own left sleeve, farther back in the right hand. charm at: 3 numbers when it hangs free
CHARM = {'M4A1': (-1.05, .75), 'HK416A5': (-.97, .73), 'HK417': (-1.0, .7), 'Mk18CQBR': (-.75, .65), 'AKM': (-1.0, .7), 'M16A4': (-1.05, .7), 'MK11': (-1.0, .7), 'ScopedMk18': (-1.0, .75), 'M1AEBR': (-1.05, .7),
         'AKS74U': (-1.05, .7), 'PPSh41': (-1.05, .72), 'UMP45': (-.09, .66, .2), 'KrissVector': (-1.1, .5), 'MP7A1': (-.5, .6), 'M249': (.55, .72), 'M60E4': (.5, .85), 'DAO12': (-.22, .64), 'Shotgun': (-1.2, .53),
         'TacticalShotty': (-1.25, .4), 'M1014': (-1.15, .45), 'SawnOff': (-.5, .27), 'M1911A1': (-.68, .25), 'DualBerettas': (-.7, .24), 'Glock18': (-.5, .2), 'Magnum357': (-.72, .3), 'FlareGun': (-.62, .2), 'RPG7': (-1.0, .6),
         'MAC10': (-.66, .26), 'P90': (-.99, .3), 'DesertEagle': (-.98, .22), 'LeverAction': (-1.3, .66), 'Crossbow': (-1.0, .42)}
# a little larger than life: it is there to be seen. Smaller where a hand or a sleeve is right beside it
HUNG = {'M249': 1, 'M60E4': 1, 'UMP45': .9, 'DAO12': 1, 'PPSh41': 1, 'SawnOff': .8, 'MAC10': .9, 'P90': 1.0, 'LeverAction': 1.2, 'Crossbow': 1.2}
PLATE = {'Shotgun': dict(only=['Stock'], near=.55), 'TacticalShotty': dict(only=['Stock'], near=.75), 'M1014': dict(only=['Stock'], near=.8), 'Magnum357': dict(at=(-1.36, .5), wide=.42), 'SawnOff': dict(at=(-.82, .24), wide=.46, high=.1), 'FlareGun': dict(at=(-.62, .3)), 'UMP45': dict(at=(-.42, .5)), 'M9': dict(near=-.45), 'M249': dict(at=(-.3, .486)), 'MAC10': dict(at=(.18, .3), wide=.5, high=.1), 'LeverAction': dict(at=(-2.47, .825), high=.1)}
# ---- measuring -----------------------------------------------------------------------------------------------------------
def gun(i): return G['DualBerettasR' if i == 'DualBerettas' else i]
def some(i, without=(), only=None):
    return np.concatenate([t for n, t in gun(i).items() if n not in ('Shell', 'Loader') and n not in without and (only is None or n in only)])
def stock(i):
    """What lies at the shoulder: a piece of its own, or what of the named one is that far behind the hand."""
    who, z = HAND[i].get('stock', ('Stock', None)); t = gun(i)[who]; return t if z is None else t[t[:, :, 2].min(1) > z]
def top(t, z, half=.17, wide=.04): return float(np.nanmax(field(t, 1, 1, -wide, wide, z - half, z + half)))
def under(t, z, half=.1, wide=.05):
    f = field(t, 1, -1, -wide, wide, z - half, z + half); return float(np.nanpercentile(f, 35))
def left(t, z, y, dz, dy, q=5): f = field(t, 0, -1, y - dy, y + dy, z - dz, z + dz); return float(np.nanpercentile(f, q)), f
def hull(p):
    p = np.unique(p.round(4), axis=0); p = p[np.lexsort((p[:, 1], p[:, 0]))]; out = []
    for s in (p, p[::-1]):
        h = []
        for q in s:
            while len(h) > 1 and (h[-1] - h[-2])[0] * (q - h[-2])[1] - (h[-1] - h[-2])[1] * (q - h[-2])[0] <= 0: h.pop()
            h.append(q)
        out += h[:-1]
    return np.array(out)                                                          # counterclockwise
def foot(t, own=None):
    """The end of a magazine: middle of its foot, the way it points, how deep and how wide it is there."""
    p = t.reshape(-1, 3); h = hull(p[:, [2, 1]]); best = None                       # (z, y)
    for a, b in zip(h, np.roll(h, -1, 0)):
        e = b - a; l = np.linalg.norm(e); n = np.array([e[1], -e[0]]) / max(l, 1e-9)
        if n[1] < -.45 and (best is None or l > best[0]): best = (l, n, a, b)
    _, n, a, b = best
    if own: n = np.array([own[1], own[0]]); p = p[np.abs(p[:, 0]) > .06]             # (its own loop hangs in the middle)
    way = np.array([0, n[1], n[0]]); q = p[(p @ way) > (p @ way).max() - .12]; along = np.array([0, -n[0], n[1]]); m = p[(p @ way) > (p @ way).max() - .3]
    d = m @ along; mid = way * (p @ way).max() + along * (q @ along).mean() * 0 + along * ((q @ along).max() + (q @ along).min()) / 2
    mid[0] = (q[:, 0].max() + q[:, 0].min()) / 2; return mid, way, float((q @ along).max() - (q @ along).min()), float(q[:, 0].max() - q[:, 0].min())
def frame(at, up=None, back=None):
    """12 numbers of a CFrame. up and back at right angles."""
    if up is None: return tuple(at) + (1, 0, 0, 0, 1, 0, 0, 0, 1)
    u, b = np.array(up, float), np.array(back, float); u /= np.linalg.norm(u); b = b - u * (b @ u); b /= np.linalg.norm(b); r = np.cross(u, b); return tuple(at) + tuple(np.stack([r, u, b], 1).ravel())
SIDE = ((1, 0, 0), (0, 0, 1))                                                       # its foot against the left side
def seats(i):
    h = HAND[i]; d = J[i]; g = gun(i); out = {}; full = some(i)
    s = h.get('sight')
    if s:
        t = some(i, without=s.get('hide', []), only=None if s.get('on') is None else [s['on']]); y = top(t, s['z'], .15 if not s.get('size') else .1); size = s.get('size', 1)
        o = {'at': frame((0, y - .012 * size, s['z'])), 'hide': s.get('hide', []), 'eye': s.get('eye', max(s['z'], min(d['points']['sight'][2], max(s['z'] + .25, d['points']['sight'][2] - .35))))}
        if s.get('on'): o['on'] = s['on']
        if s.get('base'): o['base'], o['long'] = 'RailBase', s['base']
        if size != 1: o['size'] = size
        out['Sight'] = o
        if h.get('far'): k = h['far']; out['Scope'] = {**o, 'at': frame((0, o['at'][1], k['z'])), 'long': k['long'], 'eye': k['eye']}     # the scope is longer than its rail there
    m = h.get('muzzle')
    if m is not None:
        y = d['points']['muzzle'][1]; size = m.get('size', 1)
        if 'Muzzle' in g: z = float(g['Muzzle'][:, :, 2].max()); o = {'at': frame((0, y, z)), 'hide': ['Muzzle']}
        else: b = g['Barrel'].reshape(-1, 3); z = float(b[np.hypot(b[:, 0], b[:, 1] - y) < .12][:, 2].min()) + m.get('over', .02); o = {'at': frame((0, y, z)), 'hide': []}
        if 'z' in m: o['at'] = frame((0, y, m['z']))
        if size != 1: o['size'] = size
        out['Muzzle'] = o
        if h.get('quiet'): k = h['quiet']; out['Suppressor'] = {'at': frame((0, y, z - m.get('over', .02) + k['over'])), 'hide': o['hide'], 'size': k.get('size', 1)}
    q = h.get('grip')
    if q:
        for key, z in (('Vertical', q['v']), ('Angled', q['a'])):
            o = {'hide': q.get('hide', [])}
            if q.get('clamp'): o['at'], o['clamp'] = frame((0, q['y'], z)), q['clamp']
            else: o['at'] = frame((0, under(some(i, without=q.get('hide', [])), z) + .012, z))
            if q.get('base'): o['base'], o['long'] = 'RailBase', q['base']
            if key == 'Angled' and q.get('asize'): o['size'] = q['asize']
            out[key] = o
    q = h.get('side')
    if q:
        o = {}
        if q.get('under'): o['at'] = frame((0, under(some(i), q['z'], .08) + .006, q['z']))
        elif q.get('clamp'): o['at'], o['clamp'] = frame((0, q['y'], q['z']), *SIDE), q['clamp']
        else: o['at'] = frame((left(full, q['z'], q['y'], .16, .05)[0] + .012, q['y'], q['z']), *SIDE)
        if q.get('base'): o['base'], o['long'] = 'RailBase', q['base']
        if q.get('size'): o['size'] = q['size']
        out['Side'] = o
    if 'Mag' in g and i not in ('DualBerettas', 'DAO12'):
        k = MAGS.get(i, {}); c, way, deep, wide = foot(g['Mag'], k.get('way')) if 'at' not in k else (np.array(k['at'], float), np.array(k['way'], float), 0, 0)
        size = k.get('size', .6 if d['class'] == 'Pistol' else 1)
        o = {'at': frame(c, -way, (0, way[2], -way[1])), 'wide': k.get('wide', wide), 'deep': k.get('deep', deep), 'on': 'Mag'}
        if size != 1: o['size'] = size
        out['Mag'] = o
    if h.get('shells'): q = h['shells']; out['Shells'] = {'at': frame((left(full, q['z'], q['y'], .3, .12)[0], q['y'], q['z']))}
    if h.get('butt') is not None:
        t = stock(i); p = t.reshape(-1, 3); y0, y1 = p[:, 1].min(), p[:, 1].max(); f = np.nanmax(np.where(np.isnan(q_ := field(t, 2, 1, p[:, 0].min(), p[:, 0].max(), y0, y1)), -9, q_), 1); ys = y0 + (np.arange(len(f)) + .5) * .01
        ok = f > f.max() - h['butt'].get('deep', .13); lo, hi = ys[ok].min(), ys[ok].max(); A, B = np.polyfit(ys[ok], f[ok], 1); A = h['butt'].get('tilt', A); B = np.median(f[ok] - A * ys[ok]); over = (f[ok] - A * ys[ok] - B).max()   # the line down its back, a curved one half way into the pad
        n = np.array([0, -A, 1]) / np.hypot(1, A); al = np.array([0, 1, A]) / np.hypot(1, A); ym = (lo + hi) / 2; k = p[p[:, 2] > f.max() - .15]; at = np.array([(k[:, 0].min() + k[:, 0].max()) / 2, ym, A * ym + B]) + n * (max(over - .05, 0) - h['butt'].get('into', 0))
        out['Butt'] = {'at': frame(at, al, n), 'wide': float(k[:, 0].max() - k[:, 0].min()), 'high': float((hi - lo) * np.hypot(1, A))}
    if h.get('comb') is not None:
        q = h['comb']; t = stock(i); p = t.reshape(-1, 3); z0, z1 = max(p[:, 2].min(), .3), p[:, 2].max(); f = np.nanmax(field(t, 1, 1, -.03, .03, z0, z1), 1); n = int(q.get('long', .7) * 100); best = None
        for k in range(0, max(len(f) - n, 1)):
            w = f[k:k + n]
            if np.isnan(w).any(): continue
            x = np.arange(len(w)) * .01; a, b = np.polyfit(x, w, 1); e = np.abs(w - a * x - b).max() + max(0, abs(a) - .05) * .3 - w.mean() * .15
            if 'z' in q: e = abs(z0 + k * .01 + len(w) * .005 - q['z'])
            if best is None or e < best[0]: best = (e, z0 + k * .01 + len(w) * .005, a, a * x[-1] / 2 + b)
        _, z, a, y = best; k = p[(np.abs(p[:, 2] - z) < .35) & (p[:, 1] > y - .16)]; k = np.nanmax(np.abs(field(t, 0, -1, y - .1, y - .03, z - .3, z + .3)))
        out['Comb'] = {'at': frame((0, y - q.get('sink', .012), z), (0, 1, -a), (0, a, 1)), 'wide': float(2 * k) * q.get('thin', 1), 'high': .12}
        for n_ in ('high', 'wide', 'long'):
            if n_ in q: out['Comb'][n_] = q[n_]
    # the charm and the name
    size = .6 if d['class'] == 'Pistol' else 1
    c = CHARM.get(i)
    if c is None: c = (-1.05, .6) if d['class'] != 'Pistol' else (-.6, .2)
    out['Charm'] = {'at': frame(c if len(c) == 3 else (left(full, c[0], c[1], .02, .02)[0] - .012, c[1], c[0]))}
    out['Charm']['size'] = .72 if size != 1 else HUNG.get(i, 1.3)
    n = PLATE.get(i) or {}; w, hi = n.get('wide', .62 if size == 1 else .4), n.get('high', .13 if size == 1 else .085)
    if 'at' in n: z, y = n['at'][0], n['at'][1]
    else:
        best = None; t = some(i, only=n.get('only', ['Body', 'Gun', 'Slide', 'Stock']), without=['Barrel']); a, b = d['box']['low'], d['box']['high']; f = field(full, 0, -1, a[1], b[1], -2.2 if size == 1 else a[2], b[2]); z00 = -2.2 if size == 1 else a[2]; own = field(t, 0, -1, a[1], b[1], z00, b[2])
        f = np.where(np.abs(f - own) > .002, np.nan, f); W, Hh = int(w * 100), int(hi * 100)
        for v in range(0, f.shape[0] - W, 2):
            for u in range(0, f.shape[1] - Hh, 2):
                q = f[v:v + W, u:u + Hh]
                if np.isnan(q).any(): continue
                e = q.max() - q.min()
                e = e + .02 * abs(z00 + v * .01 + w / 2 - n.get('near', .0 if size == 1 else -.3))
                if best is None or e < best[0]: best = (e, z00 + v * .01 + w / 2, a[1] + u * .01 + hi / 2, q.min())
        z, y = best[1:3]
    x = left(full, z, y, w / 2 - .02, hi / 2 - .01, 2)[0]
    out['Plate'] = {'at': frame((x - .004, y, z), (0, 1, 0), (1, 0, 0)), 'wide': w, 'high': hi}
    if 'Slide' in g:                                                                # which of the two it is on
        a, b = (left(np.concatenate([q for k, q in g.items() if (k == 'Slide') == w_]), z, y, w / 2, hi / 2, 50)[0] for w_ in (True, False))
        if np.isnan(b) or a <= b: out['Plate']['on'] = 'Slide'
    return out
import warnings; warnings.simplefilter('ignore')
plain = lambda v: {k: plain(q) for k, q in v.items()} if isinstance(v, dict) else [plain(q) for q in v] if isinstance(v, (list, tuple)) else v if isinstance(v, (str, int)) else float(v)
ALL = {i: plain(seats(i)) for i in HAND}
# ---- writing -------------------------------------------------------------------------------------------------------------
def num(v): assert v == v, 'nothing measured there'; s = ('%.4f' % v).rstrip('0').rstrip('.'); return '0' if s in ('-0', '') else s
def lua():
    head = open(H + '/head.lua').read(); o = [head]
    order = ['Sight', 'Scope', 'Muzzle', 'Suppressor', 'Vertical', 'Angled', 'Side', 'Mag', 'Shells', 'Butt', 'Comb', 'Charm', 'Plate']
    for i, s in ALL.items():
        bad = [k for k in s if any(q != q for q in s[k]['at'])]
        if bad: sys.exit(f'{i}: nothing is there for {bad}')
        o.append('\t%s = {' % i)
        for k in order:
            if k not in s: continue
            r = []
            for f in ('at', 'hide', 'on', 'base', 'long', 'clamp', 'eye', 'wide', 'deep', 'high', 'size'):
                if f not in s[k]: continue
                v = s[k][f]
                if f == 'at':
                    a = [num(q) for q in v]; plain = a[3:] == ['1', '0', '0', '0', '1', '0', '0', '0', '1']; v = ('at(%s)' if plain else 'turned(%s)') % ', '.join(a[:3] if plain else a)
                elif f == 'hide':
                    if not v: continue
                    v = '{ %s }' % ', '.join('"%s"' % q for q in v)
                elif isinstance(v, str): v = '"%s"' % v
                else: v = num(v)
                r.append('%s = %s' % (f, v))
            o.append('\t\t%s = { %s },' % (k, ', '.join(r)))
        o.append('\t},')
    o.append('}\n\n' + open(H + '/tail.lua').read()); return '\n'.join(o)
if __name__ == '__main__':
    json.dump(ALL, open(H + '/work/seats.json', 'w')); p = TREE + '/src/shared/Config/GunSeats.lua'; open(p, 'w').write(lua()); os.system('cd %s && stylua src/shared/Config/GunSeats.lua' % TREE)
    for i in sys.argv[1:]: print(i, json.dumps({k: {f: ([round(q, 3) for q in w[:3]] if f == 'at' else (round(w, 3) if isinstance(w, float) else w)) for f, w in v.items()} for k, v in ALL[i].items()}))
