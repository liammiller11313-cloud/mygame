"""The small things: can and its band, strip, hex key, mug, oil can, rag, jar, brushes. Every place is in the bench's frame (x, y up, z to the player)."""
from stuff import *
import cloth
_m = {}
def M(k, f):
    if k not in _m: _m[k] = f()
    return _m[k]
def steel(seed=0.): return M('steel', lambda: metal('steel', (176, 178, 180), .30, 2., .6, .35))
def dark(): return M('dark', lambda: metal('darksteel', (70, 70, 74), .38, 5., .5, .3))
def brass(): return M('brass', lambda: metal('brass', (172, 142, 88), .32, 3., .6, .6))
def tin(): return M('tin', lambda: metal('tin', (164, 162, 156), .36, 8., .7, .6))
def rubber(): return M('rubber', lambda: plastic('rubber', (34, 33, 34), .62, .6, .3, 4.))
def ell(d, c, half): return d

# ── the can: its own frame, the middle of its foot at the origin, its nozzle and its label to +z ──
def can():
    n = Mix('canbody'); X = n.xyz(n.room()); st = np.array(lin(184, 186, 188)); v = n.room((1, .04, 1)); f = n.noise(70, v, 3, .6, 0, 1); g = n.noise(5, None, 5, .62, .6, 2); c = n.new_mix(st, n.add(.80, n.add(n.mul(f, .24), n.mul(g, .14)))); sm = n.step(g, .46, .66); ro = n.add(.26, n.add(n.mul(sm, .16), n.mul(f, .06))); ru = n.mul(n.step(X[1], .075, .02), n.step(n.noise(9, None, 5, .7, 0, 4), .42, .62)); c = n.mix(c, lin(120, 72, 40), n.mul(ru, .75)); met = n.sub(1., n.mul(ru, .8)); ro = n.add(ro, n.mul(ru, .3))
    u = n.add(n.math('DIVIDE', n.math('ARCTAN2', X[0], X[2]), 2 * math.pi), .5); w = n.new('ShaderNodeCombineXYZ'); n.to(u, w.inputs[0]); n.to(n.math('DIVIDE', n.sub(X[1], .062), .50), w.inputs[1]); L = n.pic('can_label', v=w.outputs[0], extend='EXTEND')
    side = n.mul(n.step(X[1], .062, .064), n.step(X[1], .562, .560)); torn = n.add(n.noise(13, None, 5, .7, .2, 7), n.mul(n.add(n.step(X[1], .10, .062), n.step(X[1], .53, .562)), .13)); q = n.mul(side, n.step(torn, .735, .715)); c = n.mix(c, L, q); met = n.mul(met, n.sub(1, q)); ro = n.mix(n.grey(ro), n.grey(n.add(.52, n.mul(g, .1))), q); ro = n.xyz(ro)[0]
    B = n.done(c, ro, met, n.add(n.mul(q, .9), n.mul(f, .06)), .004)
    prof = [(0, .03), (.168, .018), (.188, 0), (.204, .006), (.2095, .022), (.204, .040), (.204, .685), (.2095, .700), (.2085, .722), (.197, .736), (.172, .744), (.13, .800), (.10, .820), (.072, .822), (.066, .805), (0, .803)]
    a = [lathe('can', prof, np.eye(4), B, 20, 38, weight=1.0)]; dens(a[0], lambda c, k: .3 if c[1] < .03 and k[1] < -.5 else (.7 if c[1] > .75 else 1.12))
    P = plastic('nozzle', (206, 204, 198), .45, .3, .4, 3.); a.append(lathe('stem', [(.030, .80), (.030, .86), (.056, .866), (.058, .925), (.050, .938), (.036, .930), (0, .927)], np.eye(4), P, 9, 40, weight=.8)); return a
def can_band():
    """What the game tints: a collar with a notch the paint goes through, a band, three runs of paint, the crust on the nozzle. White, only light and dirt."""
    n = Mix('white'); g = n.noise(4, None, 5, .6, .4, 2); e = n.edge(.012, .03, .3); c = n.new_mix((.86, .86, .85), n.add(.90, n.mul(g, .16))); d = n.mul(n.step(n.noise(9, None, 5, .7, .3, 5), .54, .72), .34); c = n.mix(c, lin(120, 112, 102), d); c = n.mix(c, (.97, .97, .96), n.mul(e, .4)); W = n.done(c, n.add(.34, n.mul(g, .2)), 0., n.mul(n.noise(50, None, 2), .12), .003)
    notch = lambda a, r, y: (r, y - (.052 * float(S(min(a, 2 * math.pi - a), .60, .33)) if y > .93 else 0))
    o = [lathe('collar', [(.170, .752), (.187, .756), (.177, .955), (.156, .985), (.136, .87)], np.eye(4), W, 20, 60, wob=notch, weight=1.)]
    o.append(lathe('band', [(.2075, .575), (.2075, .665)], np.eye(4), W, 20, 40, weight=.85))
    def skinr(y): return float(np.interp(y, [.0, .665, .685, .700, .722, .736, .744], [.204, .204, .204, .2095, .2085, .197, .180]))
    for i, (a, ys, w) in enumerate(((-.86, (.756, .735, .700, .66, .56, .44), .017), (.74, (.756, .735, .700, .60, .52), .014), (1.12, (.756, .735, .700, .645), .014))):
        V, F = [], []; m = len(ys)
        for k, y in enumerate(ys):
            t = k / (m - 1); h = w * (1.35 - .5 * t if t < .8 else 1.25) * (1. if k < m - 1 else .7); r = max(skinr(y), .2086 if .57 < y < .668 else 0); up = .008 if t < .8 else .013
            for s, z in ((-1, -.003), (0, up), (1, -.003)): b = a + s * h / .2; V.append(((r + z) * math.sin(b), y, (r + z) * math.cos(b)))
        V.append(((skinr(ys[-1]) - .001) * math.sin(a), ys[-1] - .02, (skinr(ys[-1]) - .001) * math.cos(a)))
        for k in range(m - 1): q = k * 3; F += [[q + 3, q + 4, q + 1, q], [q + 4, q + 5, q + 2, q + 1]]
        q = (m - 1) * 3; F += [[q, len(V) - 1, q + 1], [q + 1, len(V) - 1, q + 2]]; o.append(mesh('run%d' % i, V, F, W, angle=180, weighted=False, weight=.7))
    o.append(egg('crust', (.050, .044, .034), C(0, .902, .052) @ R(.3, .2, .4), W, 5, 3, weight=.8)); return o

def strip():
    n = Mix('dymo_plain'); X = n.xyz(n.room()); c = n.new_mix(lin(178, 26, 24), n.add(.92, n.mul(n.noise(7, None, 3), .14))); az = n.math('ABSOLUTE', X[2]); c = n.mix(c, lin(214, 66, 56), n.mul(n.step(az, .088, .096), .5)); return [rbox('strip', (1, .02, .2), C(0, .01, 0), n.done(c, .30, 0., n.mul(n.step(az, .082, .076), .6), .004), .005, 1, off='y', cuts=(3, 0, 0))]

def hexkey():
    """Its short end's tip is the origin, that end points to -y; the long arm runs to +x."""
    n = Mix('blacked'); X = n.xyz(n.room()); g = n.noise(9, None, 5, .62, .5, 2); b = np.array(lin(52, 52, 56)); s_ = np.array(lin(172, 172, 174)); e = n.edge(.008, .02, .2); w = n.math('MAXIMUM', n.step(X[1], .07, .0), n.step(X[0], .80, .90)); w = n.math('MAXIMUM', n.mul(w, .9), n.mul(e, n.step(g, .40, .62))); w = n.math('MAXIMUM', w, n.mul(n.step(n.noise(5, None, 5, .7, .8, 9), .58, .70), .6)); c = n.mix(b, s_, w); band = n.mul(n.step(X[0], .598, .602), n.step(X[0], .682, .678)); c = n.mix(c, lin(214, 134, 40), n.mul(band, n.step(g, .66, .56))); B = n.done(c, n.add(.30, n.mul(g, .2)), n.sub(1., n.mul(band, .9)), n.mul(n.noise(40, None, 2), .1), .002)
    r, q, h, L = .034, .075, .30, .92; P = [(0, 0, 0), (0, .0008, 0), (0, .012, 0), (0, h - q, 0)] + [(q - q * math.cos(t), h - q + q * math.sin(t), 0) for t in np.linspace(math.pi / 10, math.pi / 2, 5)] + [(.36, h, 0), (.64, h, 0), (L - .012, h, 0), (L - .0008, h, 0), (L, h, 0)]
    o = tube('key', P, [.0015, r * .84] + [r] * (len(P) - 4) + [r * .84, .0015], B, 6, ends=False); o.data.set_sharp_from_angle(angle=math.radians(24)); return [o]

# ── the walrus mug ──
def mug(at=(-5.3, 0, -.9), turn=.42):
    A = C(*at) @ R(0, turn, 0); X_ = lambda n: n.xyz(n.room((1, 1, 1), A))
    n = Mix('glaze'); X = X_(n); b = np.array(lin(122, 72, 44)); g = n.noise(3.4, None, 5, .6, .7, 1); run = n.noise(5, n.room((1, .22, 1), A), 4, .6, .3, 4); c = n.mix(b * .72, b * 1.45, n.step(n.add(run, n.mul(X[1], .25)), .38, .82)); c = n.mix(c, b * .42, n.mul(n.step(X[1], .13, .03), .85)); lip = n.step(n.add(X[1], n.mul(n.sub(run, .5), .10)), .60, .655); c = n.mix(c, lin(206, 170, 122), n.mul(lip, .85)); foot = n.step(X[1], .026, .018); c = n.mix(c, lin(196, 176, 146), foot); sp = n.step(n.noise(42, None, 2, .6, 0, 9), .70, .76); c = n.mix(c, b * .35, n.mul(sp, .5))
    ins = n.mul(n.step(n.math('SQRT', n.add(n.math('POWER', X[0], 2.), n.math('POWER', X[2], 2.))), .283, .279), n.step(X[1], .42, .43)); c = n.mix(c, lin(218, 200, 166), ins); tide = n.mul(ins, n.mul(n.step(n.add(X[1], n.mul(n.sub(n.noise(7, None, 4, .6, 0, 3), .5), .06)), .575, .555), n.step(X[1], .50, .53))); c = n.mix(c, lin(112, 70, 40), n.mul(tide, .62))
    chip = n.step(n.math('SQRT', n.add(n.add(n.math('POWER', n.sub(X[0], .19), 2.), n.math('POWER', n.sub(X[1], .688), 2.)), n.math('POWER', n.sub(X[2], .225), 2.))), .050, .043); c = n.mix(c, lin(214, 198, 172), chip); ro = n.add(n.add(.13, n.mul(g, .10)), n.math('MAXIMUM', n.mul(chip, .6), n.mul(foot, .5))); G = n.done(c, ro, 0., n.sub(n.mul(g, .5), n.mul(chip, 1.)), .008)
    prof = [(.19, .012), (.215, 0), (.236, .006), (.252, .030), (.288, .085), (.308, .19), (.312, .34), (.306, .50), (.299, .62), (.300, .668), (.291, .684), (.278, .680), (.272, .655), (.271, .56), (.270, .505)]
    o = [lathe('mug', prof, A, G, 28, 46, weight=1.15)]; dens(o[0], lambda c, k: 1.)
    n = Mix('coffee'); X = X_(n); r = n.math('SQRT', n.add(n.math('POWER', X[0], 2.), n.math('POWER', X[2], 2.))); f = n.noise(6, None, 4, .6, 1.6, 2); c = n.mix(lin(48, 27, 16), lin(84, 50, 30), n.step(f, .50, .66)); c = n.mix(c, lin(148, 104, 66), n.mul(n.step(r, .238, .268), n.step(n.noise(16, None, 3, .6, 0, 6), .34, .6))); K = n.done(c, .07, 0., n.mul(f, .05), .003); o.append(lathe('coffee', [(.271, .528), (.262, .522), (0, .521)], A, K, 28, 60, weight=.9))
    H = R(0, -2.15, 0)                      # the handle, behind on the player's right
    P = [(0, .575, .285), (0, .600, .36), (0, .575, .455), (0, .47, .505), (0, .33, .49), (0, .21, .42), (0, .155, .340), (0, .165, .285)]; o.append(tube('handle', P, [.052, .044, .042, .043, .043, .042, .044, .056], G, 8, A @ R(0, 2.0, 0), ends=False, smooth=2, squash=(1.12, .74), weight=.8))
    # his face: muzzle, nose, eyes, tusks
    def rad(P): return np.sqrt(P[..., 0] ** 2 + P[..., 2] ** 2) - .300
    mz = lambda P: (lambda Q: melt(d_egg(Q, (.078, .405, .335), (.108, .092, .085)), d_egg(P, (0, .43, .33), (.07, .07, .075)), .02))(np.stack([np.abs(P[..., 0]), P[..., 1], P[..., 2]], -1))
    n = Mix('mugmuzzle'); X = X_(n); ax = n.math('ABSOLUTE', X[0]); dots = 0.
    for u, y in ((.070, .432), (.105, .428), (.140, .418), (.080, .392), (.118, .388), (.150, .380), (.092, .355), (.126, .352)): dots = n.math('MAXIMUM', dots, n.step(n.math('SQRT', n.add(n.math('POWER', n.sub(ax, u), 2.), n.math('POWER', n.sub(X[1], y), 2.))), .0085, .005))
    b = np.array(lin(222, 186, 142)); c = n.new_mix(b, n.add(.86, n.mul(n.noise(6, None, 4, .6, .4, 3), .28))); c = n.mix(c, lin(64, 38, 26), n.mul(dots, .9)); c = n.mix(c, lin(120, 70, 44), n.mul(n.step(ax, .013, .003), n.step(X[1], .455, .42))); o.append(skin('muzzle', mz, (-.21, .28, .21), (.21, .53, .46), .042, n.done(c, n.add(.13, n.mul(dots, .3)), 0., n.mul(dots, -1.), .004), A, keep=lambda V: rad(V) > -.02, weight=1.3))
    o.append(egg('nose', (.098, .066, .07), A @ C(0, .492, .398) @ R(-.3), M('blackglaze', lambda: Mix('blackglaze').done(lin(26, 20, 20), .10)), 9, 6, weight=1.))
    n = Mix('mugeye'); X = X_(n); sh = n.step(n.math('SQRT', n.add(n.math('POWER', n.sub(n.math('ABSOLUTE', X[0]), .098), 2.), n.math('POWER', n.sub(X[1], .582), 2.))), .012, .008); E = n.done(n.mix(lin(22, 17, 17), (.92, .92, .9), sh), .08)
    for s in (-1, 1): a = .37; o.append(egg('eye%d' % s, (.066, .080, .034), A @ R(0, s * a, 0) @ C(0, .568, .304), E, 9, 5, weight=1.2))
    n = Mix('mugivory'); X = X_(n); b = np.array(lin(240, 230, 206)); c = n.mix(b, lin(196, 158, 106), n.step(X[1], .31, .36)); c = n.new_mix(c, n.add(.9, n.mul(n.noise(8, n.room((1, .2, 1), A), 4), .2))); I = n.done(c, .14, 0., None)
    for s in (-1, 1): o.append(tube('tusk%d' % s, [(s * .062, .345, .352), (s * .070, .28, .376), (s * .078, .20, .386), (s * .080, .135, .378), (s * .078, .098, .366)], [.040, .040, .034, .024, .011], I, 8, A, smooth=2, weight=1.1, ends=2))
    return o

# ── the oil can ──
def oil(at=(-5.6, 0, .6), turn=2.55):
    A = C(*at) @ R(0, turn, 0); E = enamel('oilred', (138, 56, 40), (86, 80, 76), .40, .9, 3., dirt=.9, rust=.45, scale=6., flake=(.575, .605), r=.04); B = brass(); O = dark()
    n = Mix('oilband'); X = n.xyz(n.room((1, 1, 1), A)); o = []
    prof = [(.262, 0), (.284, .006), (.290, .022), (.280, .040), (.278, .20), (.284, .215), (.280, .232), (.25, .262), (.18, .335), (.115, .392), (.088, .415)]; o.append(lathe('drum', prof, A, E, 24, 34, weight=1.))
    o.append(lathe('collar', [(.084, .400), (.106, .405), (.108, .440), (.098, .448), (.098, .470), (.080, .482), (.060, .486), (.058, .53), (.046, .540), (.03, .542)], A, B, 12, 34, wob=lambda a, r, y: (r * (1 + .05 * math.cos(6 * a) * (.40 < y < .445)), y), weight=.9))
    P = [(0, .50, 0), (0, .60, .004), (0, .70, .045), (0, .81, .150), (0, .905, .300), (0, .985, .470), (0, 1.045, .620), (0, 1.055, .690), (0, 1.035, .740)]; o.append(tube('spout', P, [.034, .032, .029, .026, .0225, .019, .0165, .0155, .0145], M('oldtin', lambda: metal('oldtin', (150, 146, 138), .32, 12., .6, .7)), 8, A, smooth=2, ends=2, weight=1.0))
    o.append(tube('ring', [(0, .985, .470), (0, .995, .490)], .026, B, 8, A, ends=True, weight=.8))
    drop = Mix('oildrop').done(lin(58, 34, 10), .05); o.append(egg('drop', (.026, .040, .026), A @ C(0, 1.012, .752), drop, 7, 5, weight=.8))
    # a handle behind, and the thumb's lever that pumps
    H = [(0, .425, -.075), (0, .52, -.15), (0, .555, -.27), (0, .50, -.375), (0, .36, -.415), (0, .20, -.385), (0, .10, -.290)]; o.append(tube('grip', H, .026, E, 7, A, smooth=2, squash=(1.5, .55), ends=False, weight=.9))
    o.append(tube('lever', [(0, .545, -.01), (0, .605, -.06), (0, .665, -.16), (0, .690, -.26)], [.022, .024, .026, .026], O, 6, A, smooth=2, squash=(1.5, .5), weight=.8)); o.append(rbox('pad', (.105, .026, .115), A @ C(0, .702, -.285) @ R(.16), O, .011, 1, weight=.8))
    # oil that ran down his side
    return o

# ── the rag ──
def rag(at=(-4.9, 0, 1.5), turn=.5):
    V, F, U = cloth.crumpled(); n = Mix('rag'); c = n.pic('rag'); g = n.noise(5, None, 4, .6, .3, 2); c = n.new_mix(c, n.add(.88, n.mul(g, .24))); w = n.new('ShaderNodeUVMap', uv_map='paint').outputs[0]; X = n.xyz(w); th = n.mul(n.math('SINE', n.mul(X[0], 520.)), n.math('SINE', n.mul(X[1], 520.))); L = n.xyz(n.pic('rag'))[1]; h = n.add(n.mul(th, .25), n.mul(n.noise(16, None, 4, .6, .8, 5), .9)); H_ = n.done(c, n.add(.62, n.mul(L, .45)), 0., h, .008)
    # what shows its underside gets one; and a hem all round, down to the bench
    f = np.array(F); nn = np.cross(V[f[:, 1]] - V[f[:, 0]], V[f[:, 2]] - V[f[:, 0]]); nn /= np.maximum(np.linalg.norm(nn, axis=1, keepdims=True), 1e-12); m = int(round(math.sqrt(len(V)))); vn = np.zeros_like(V)
    for k in range(3): np.add.at(vn, f[:, k], nn)
    vn /= np.maximum(np.linalg.norm(vn, axis=1, keepdims=True), 1e-9); low = V - vn * .005; low[:, 1] = np.maximum(low[:, 1], .001); steep = nn[:, 1] < .62; rim = [i * m for i in range(m)] + [(m - 1) * m + j for j in range(1, m)] + [i * m + m - 1 for i in range(m - 2, -1, -1)] + [j for j in range(m - 2, 0, -1)]; N_ = len(V)
    F2 = [[a + N_ for a in q[::-1]] for q, s in zip(F, steep) if s]; H2 = [[rim[(i + 1) % len(rim)], rim[i], rim[i] + N_, rim[(i + 1) % len(rim)] + N_] for i in range(len(rim))]; V2 = np.concatenate([V, low]); U2 = np.concatenate([U, U]); G = F + F2 + H2
    q = H2[0]; e = np.cross(V2[q[1]] - V2[q[0]], V2[q[2]] - V2[q[0]]); G = G if e @ (V2[q[0]] - V.mean(0)) > 0 else F + F2 + [q[::-1] for q in H2]
    used = np.unique(np.concatenate([np.array(q) for q in G])); re = -np.ones(len(V2), int); re[used] = np.arange(len(used)); G2 = [[int(re[a]) for a in q] for q in G]; A = C(*at) @ R(0, turn, 0); o = mesh('rag', V2[used], G2, H_, A, angle=80, uv=[[U2[i] for i in q] for q in G], weighted=False, weight=1.0); hw = np.concatenate([[0], np.cumsum(np.linalg.norm(V[np.roll(rim, -1)] - V[rim], axis=1))]); flip = G[-1][0] == H2[-1][-1] or G[-1] != H2[-1]; hems = [[(hw[i + 1], 0), (hw[i], 0), (hw[i], .012), (hw[i + 1], .012)] for i in range(len(rim))]; hems = [q[::-1] for q in hems] if flip else hems
    sz = np.array((1.34, 1.12)); return [keepuv(o, [[tuple(U[i] * sz) for i in q] for q in F] + [[tuple(U[i - N_] * sz + (4., 0)) for i in q] for q in F2] + [[(x, y + 8.) for x, y in q] for q in hems])]

# ── screws, and a jar of them ──
def screw(name, at, L=.17, r=.017, head=.036, mat=None, kind=0, seg=6, **k):
    """Lies along its own +y, head at the top. kind 0 countersunk, 1 round, 2 hexagon."""
    s = 6 if kind == 2 else 7; top = {0: [(head, L - .001), (head * .98, L + .007), (head * .35, L + .008), (0, L + .0)], 1: [(head, L), (head * .92, L + .014), (head * .5, L + .025), (0, L + .020)], 2: [(head, L), (head, L + .022), (head * .85, L + .026), (0, L + .026)]}[kind]; o = lathe(name, [(0, 0), (r * .75, .022), (r, .04), (r, L - (.022 if kind == 0 else 0))] + top, at, mat or steel(), s if kind != 2 else 6, 40, **k); return o
def tufts(name, at, base, dirt, dy, dx, metal_):
    """Bristles in bundles, row by row, dark between them, used up at their ends."""
    n = Mix(name); X = n.xyz(n.room((1, 1, 1), at)); a, b = n.math('ABSOLUTE', n.math('SINE', n.mul(X[1], math.pi / dy))), n.math('ABSOLUTE', n.math('SINE', n.add(n.mul(X[0], math.pi / dx), math.pi / 2))); t = n.math('SQRT', n.mul(n.add(a, .05), n.add(b, .25))); f = n.noise(90, n.room((1, 1, .1), at), 3, .7, 0, 2); q = n.mul(n.step(t, .18, .62), 1.); c = n.mix(np.array(lin(*base)) * .16, n.new_mix(lin(*base), n.add(.6, n.mul(f, .7))), q); c = n.mix(c, lin(*dirt), n.mul(n.step(n.noise(8, None, 4, .6, .3, 5), .48, .66), .75)); return n.done(c, .6, metal_, n.add(n.mul(q, 1.), n.mul(f, .5)), .012)
def slot(name, at, L, kind, head=.038):
    """The cut for the screwdriver, a hair over the head."""
    y = L + (.0092 if kind == 0 else .0262); w = head * (.90 if kind == 0 else .52); Z = M('slot', lambda: Mix('slot').done(lin(16, 14, 13), .7)); return leaf(name, w * 2, .011, at @ C(0, y, 0) @ R(-math.pi / 2), Z, weight=.5)
def jar(at=(4.5, 0, 1.6)):
    A = C(*at); o = []; rng = np.random.default_rng(5); mats = [steel(), brass(), dark(), M('zinc', lambda: metal('zinc', (186, 176, 140), .34, 21., .5, .5))]
    # what stands behind the glass: only for the picture
    high = [lathe('back', [(.145, .03), (.145, .47)], A, M('jardark', lambda: Mix('jardark').done(lin(26, 26, 24), .6)), 24, 60)]
    for i in range(190):
        a, y, r = rng.uniform(0, 6.283), rng.uniform(.045, .40), rng.uniform(.150, .172); t = rng.uniform(-1.4, 1.4); q = A @ R(0, a, 0) @ C(0, y, r) @ R(0, 0, t + math.pi * (rng.random() < .5)) @ R(rng.uniform(-.25, .25)) @ C(0, -.08, 0); high.append(screw('hs%d' % i, q, rng.uniform(.14, .22), rng.uniform(.013, .018), rng.uniform(.030, .040), mats[rng.integers(0, 4)], int(rng.integers(0, 3))))
    G = M('glassrim', lambda: (lambda n: n.done(n.mix(lin(120, 142, 134), lin(196, 212, 204), n.step(n.noise(9, n.room((1, .3, 1)), 3, .5, .6, 1), .42, .64)), .06, 0., n.mul(n.noise(12, None, 2), .3), .004))(Mix('glassrim')))
    wall = lathe('jarwall', [(.206, .055), (.209, .20), (.206, .400)], A, G, 24, 60, weight=1.3); wall['cage'] = .035
    o.append(wall); o.append(lathe('jarfoot', [(.165, .006), (.184, 0), (.200, .012), (.207, .034), (.206, .055)], A, G, 24, 50, weight=.8))
    o.append(lathe('jarneck', [(.206, .400), (.200, .425), (.180, .445), (.178, .455), (.187, .463), (.187, .474), (.178, .482), (.180, .500), (.190, .510), (.186, .524), (.172, .526), (.164, .515), (.164, .45), (.172, .41)], A, G, 24, 46, weight=.8))
    Z = M('heapdark', lambda: Mix('heapdark').done(lin(38, 37, 35), .5, .4)); heap = lathe('heap', [(.185, .395), (.12, .425), (.05, .445), (0, .45)], A, M('heapm', lambda: Mix('heapm').done(lin(60, 58, 54), .4, .8)), 12, 180, weight=.9); heap['cage'] = .05; o.append(heap); hh = [lathe('heapback', [(.19, .375), (.12, .405), (.05, .425), (0, .43)], A, Z, 24, 180)]
    for i in range(60): a, r = rng.uniform(0, 6.283), .165 * math.sqrt(rng.random()); hh.append(screw('ht%d' % i, A @ C(r * math.sin(a), .448 - .30 * r + rng.uniform(-.02, 0), r * math.cos(a)) @ R(rng.uniform(-.25, .25), rng.uniform(0, 6.3), rng.uniform(1.3, 1.85)) @ C(0, -.07, 0), rng.uniform(.10, .16), .014, .031, mats[rng.integers(0, 4)], int(rng.integers(0, 3))))
    # the real ones on top, some with their heads out of the neck
    P = [((.05, .455, .06), 1.35, .3, .16, 0, 1), ((-.07, .458, .03), 1.5, 2.0, .15, 1, 0), ((.0, .47, -.06), 1.2, 4.0, .17, 0, 2), ((.03, .49, .01), 1.05, 1.1, .16, 1, 3), ((-.03, .485, .07), 1.3, 5.2, .14, 2, 1), ((-.09, .47, -.06), .95, 3.3, .17, 0, 0), ((.09, .475, -.03), .9, 5.7, .16, 2, 3)]
    first = {}
    for i, (p, tip, yaw, L, kind, mm) in enumerate(P):
        q = A @ C(*p) @ R(0, yaw, 0) @ R(tip) @ C(0, -L / 2, 0); o.append(screw('js%d' % i, q, L, .018, .038, mats[mm], kind, weight=.75))
        if kind < 2: o.append(slot('jt%d' % i, q, L, kind))
    # masking tape with a word on it
    n = Mix('sparestape'); T = n.done(n.new_mix(n.pic('tape_spares'), n.add(.9, n.mul(n.noise(7, None, 3), .2))), .68, 0., n.noise(40, None, 2), .003); V, F, U = [], [], []; m = 8
    for k, (y, d) in enumerate(((.150, .0035), (.290, .0035))):
        for j in range(m + 1): a = -.92 + 1.84 * j / m + .25; V.append(((.2085 + d) * math.sin(a), y + .010 * math.sin(a * 1.2), (.2085 + d) * math.cos(a)))
    for j in range(m): F.append([j, j + 1, m + 2 + j, m + 1 + j]); U.append([(j / m, 0), ((j + 1) / m, 0), ((j + 1) / m, 1), (j / m, 1)])
    o.append(mesh('spares', V, F, T, A, angle=60, uv=U, weight=1.35))
    # its lid beside it, upside down, three screws in it
    Lp = A @ C(-.36, 0, .28) @ R(0, .7, 0); lid = tin(); o.append(lathe('lid', [(.185, .0), (.200, .006), (.203, .075), (.198, .082), (.192, .076), (.190, .016), (0, .014)], Lp, lid, 20, 44, wob=lambda a, r, y: (r * (1 + (.012 * math.cos(10 * a) if .19 < r and y > .003 else 0)), y), weight=.8))
    for i, (x, z, yaw, tip, kind, mm) in enumerate(((.03, .05, .4, 1.57, 2, 1), (-.08, -.02, 2.2, 1.57, 1, 0), (.06, -.08, 4.4, 1.50, 0, 3))): o.append(screw('ls%d' % i, Lp @ C(x, .044, z) @ R(0, yaw, 0) @ R(tip) @ C(0, -.08, 0), .15, .017, .036, mats[mm], kind, weight=.75))
    o.append(screw('one', C(4.92, .032, 1.98) @ R(0, 1.1, 0) @ R(1.55) @ C(0, -.08, 0), .17, .018, .037, mats[1], 1, weight=.75)); return o, {wall.name: high, heap.name: hh}

# ── brushes in an old tin ──
def brushes(at=(5.9, 0, 1.3)):
    A = C(*at); rng = np.random.default_rng(3); o = []
    n = Mix('oldcan'); X = n.xyz(n.room((1, 1, 1), A)); st = np.array(lin(170, 168, 160)); g = n.noise(5, None, 5, .62, .6, 2); c = n.new_mix(st, n.add(.72, n.mul(g, .45))); ru = n.step(n.add(n.noise(7, None, 6, .7, .3, 5), n.mul(n.step(X[1], .12, .0), .12)), .58, .68); c = n.mix(c, lin(116, 64, 34), n.mul(ru, .8)); wv = n.math('SINE', n.mul(X[1], 2 * math.pi / .042)); ribs = n.mul(n.step(X[1], .10, .13), n.step(X[1], .40, .37)); met = n.sub(1., n.mul(ru, .85)); ro = n.add(.30, n.add(n.mul(ru, .4), n.mul(g, .12)))
    for i, (col, s, th) in enumerate((((206, 132, 44), 11, .665), ((96, 146, 158), 23, .68), ((228, 220, 200), 37, .68))): q = n.step(n.noise(9, n.room((1, .35, 1), A), 4, .6, .5, s), th, th + .012); c = n.mix(c, lin(*col), q); met = n.mul(met, n.sub(1, q)); ro = n.add(ro, n.mul(q, .12))
    T = n.done(c, ro, met, n.add(n.mul(n.mul(wv, ribs), .5), n.mul(g, .1)), .012)
    dent = lambda a, r, y: (r * (1 - .10 * math.exp(-((a - .7) / .5) ** 2 - ((y - .30) / .16) ** 2)) , y); o.append(lathe('oldtin', [(.186, .0), (.200, .004), (.204, .016), (.197, .030), (.197, .15), (.197, .30), (.197, .45), (.204, .462), (.203, .476), (.194, .478), (.190, .466), (.189, .30)], A, T, 22, 44, wob=dent, weight=1.)); o.append(lathe('tinin', [(.19, .30), (0, .28)], A, M('tindark', lambda: Mix('tindark').done(lin(30, 27, 24), .7)), 12, 80, weight=.3))
    woodm = lambda k, col, s: M(k, lambda: wood(k, col, 'y', .55, 1.4, 0, .38, .8, s, None, .3))
    def bristle(k, col, tip, h0, h1, B, along):
        n = Mix(k); X = n.xyz(n.room((1, 1, 1), B)); f = n.noise(46, n.room((1, .05, 1), B), 3, .7, .1, 3); b = np.array(lin(*col)); c = n.new_mix(b, n.add(.45, n.mul(f, 1.05))); c = n.mix(c, lin(*tip), n.step(n.add(X[1], n.mul(n.sub(f, .5), .16)), h0 + (h1 - h0) * .30, h0 + (h1 - h0) * .55)); return n.done(c, .75, 0., f, .014)
    def flat(k, B, w, col, handle, tip, s):
        """A flat paint brush, bristles up; its own y along it, y = 0 where the metal begins."""
        a = [rbox(k + 'f', (w, .15, w * .30), B @ C(0, .075, 0), M('ferrule', lambda: metal('ferrule', (184, 172, 140), .3, 31., .6, .7)), .016, 1, off='yY', weight=.85)]
        def bend(V): t = np.clip((V[:, 1] + .12) / .24, 0, 1); V = V.copy(); V[:, 0] *= 1 + .16 * t; V[:, 2] *= 1 - .45 * t ** 2; V[:, 1] += -.018 * np.cos(V[:, 0] / w * 9 + s) * t; V[:, 0] += .02 * t * t; return V
        a.append(rbox(k + 'b', (w * .94, .24, w * .28), B @ C(0, .265, 0), bristle(k + 'br', col, tip, .15, .385, B, 'y'), .02, 1, off='y', cuts=(3, 2, 0), bend=bend, weight=.95)); a.append(rbox(k + 'h', (w * .62, .34, w * .24), B @ C(0, -.165, 0), handle, .02, 1, off='y', weight=.6)); return a
    o += flat('b1', A @ C(.055, .50, -.04) @ R(0, -.25, 0) @ R(-.08, 0, -.22), .20, (196, 170, 120), woodm('hwood', (190, 140, 84), 3.), (208, 128, 44), 1.); o += flat('b2', A @ C(-.075, .46, -.06) @ R(0, .5, 0) @ R(-.16, 0, .17), .14, (60, 50, 44), woodm('hwood2', (150, 52, 38), 7.), (96, 142, 156), 4.)
    # a thin one with its handle down, a tooth brush, and one of brass wire
    B = A @ C(.0, .10, .09) @ R(.13, 0, -.05); o.append(tube('thin', [(0, .1, 0), (0, .45, 0), (0, .62, 0), (0, .70, 0)], [.017, .021, .024, .020], woodm('hwood3', (58, 74, 104), 5.), 6, B, ends=False, weight=.7)); o.append(tube('thinf', [(0, .695, 0), (0, .79, 0), (0, .80, 0)], [.022, .024, .021], M('ferrule', None), 7, B, ends=False, weight=.7)); o.append(tube('thinb', [(0, .79, 0), (0, .85, .002), (0, .91, .008), (0, .955, .018)], [.022, .029, .021, .004], bristle('thinbr', (78, 50, 34), (226, 216, 196), .79, .95, B, 'y'), 7, B, ends=False, weight=.9))
    B = A @ C(.02, .04, .02) @ R(.13, 0, .30) @ R(0, .5, 0); TB = M('tooth', lambda: plastic('tooth', (92, 160, 176), .26, .15, .4, 5.)); o.append(tube('tb', [(0, .2, 0), (0, .5, .0), (0, .64, .006), (0, .76, -.006), (0, .86, 0), (0, 1.0, 0)], [.020, .024, .016, .014, .026, .024], TB, 7, B, squash=(1.3, .62), smooth=2, ends=2, weight=.8)); W = tufts('tbb', B, (214, 210, 196), (70, 62, 56), .026, .0245, 0.)
    o.append(rbox('tbh', (.050, .17, .07), B @ C(0, .92, .042) @ R(.0), W, .012, 1, off='z', cuts=(0, 3, 0), bend=lambda V: V * np.stack([1 + .25 * (V[:, 2] > 0), np.ones(len(V)), 1 + .12 * np.sin(V[:, 1] * 60)], 1), weight=.9))
    B = A @ C(-.02, .04, -.01) @ R(.10, 0, -.31) @ R(0, -.6, 0); o.append(rbox('wh', (.078, .74, .032), B @ C(0, .50, 0), woodm('hwood', None, 0), .014, 1, off='y', cuts=(0, 3, 0), bend=lambda V: V * np.stack([1 - .25 * np.exp(-((V[:, 1] + .02) / .12) ** 2), np.ones(len(V)), np.ones(len(V))], 1), weight=.8)); BW = tufts('bwire', B, (190, 158, 98), (96, 72, 40), .033, .030, .75)
    o.append(rbox('wb', (.060, .26, .065), B @ C(0, .72, .045), BW, .014, 1, off='z', cuts=(0, 4, 0), bend=lambda V: V * np.stack([1 + .22 * (V[:, 2] > 0), np.ones(len(V)), 1 + .10 * np.sin(V[:, 1] * 45 + 1)], 1), weight=.9)); return o
