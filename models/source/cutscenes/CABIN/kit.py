"""HC_Kit: what hangs and stands on the bulkhead, and two things under the benches."""
from shapes import *
from seats import plate, at3
from soft import noise2
W0 = -3.51
def bag(name, c, half, mat, seed, tilt=0., n=(12, 7), dent=.08, power=.72, **k):
    """A stuffed thing: an egg pushed toward a box, with dents."""
    a = np.linspace(0, 2 * math.pi, n[0], endpoint=False); b = np.linspace(-math.pi / 2, math.pi / 2, n[1] + 1); p = lambda q: np.sign(q) * np.abs(q) ** power; V = []; F = []
    for t in b[1:-1]: V += [(p(math.cos(t)) * p(math.cos(s)), p(math.sin(t)), p(math.cos(t)) * p(math.sin(s))) for s in a]
    V = np.array(V + [(0, -1, 0), (0, 1, 0)]); V = V * np.array(half); V = V * (1 + dent * noise2(V[:, 0] * 3 + V[:, 2] * 2, V[:, 1] * 3 + V[:, 2], 1., seed, 2)[:, None]); m = n[0]; q = len(V)
    for i in range(n[1] - 2): F += [(i * m + s, i * m + (s + 1) % m, (i + 1) * m + (s + 1) % m, (i + 1) * m + s) for s in range(m)]
    F += [((s + 1) % m, s, q - 2) for s in range(m)] + [((n[1] - 2) * m + s, (n[1] - 2) * m + (s + 1) % m, q - 1) for s in range(m)]; e = V[list(F[0][:3])]
    if np.cross(e[1] - e[0], e[2] - e[0]) @ e[0] < 0: F = [f[::-1] for f in F]
    return mesh(name, V, F, mat, C(*c) @ R(0, 0, tilt), angle=180, weighted=False, **k)
def roll(name, c, r, l, mat, tilt=0., **k):
    """A rolled blanket: round, a little out of round, its end a spiral."""
    prof = [(0, -l / 2 + .015), (r * .55, -l / 2 + .02), (r * .95, -l / 2 + .02), (r * 1.02, -l / 2 + .07), (r * .98, -l * .22), (r * .90, -l * .17), (r * 1.02, -l * .11), (r * 1.02, l * .11), (r * .90, l * .17), (r * .98, l * .22), (r * 1.02, l / 2 - .07), (r * .95, l / 2 - .02), (r * .55, l / 2 - .02), (0, l / 2 - .015)]
    return lathe(name, prof, C(*c) @ R(0, 0, tilt) @ R(0, 0, math.pi / 2), mat, 12, 70, wob=lambda a, q, y: (q * (1 + .05 * math.sin(2 * a + y * 3)), y), **k)
def build():
    o = []; st = once('steel', paint, STEEL, .38, .5, 5, (178, 178, 172), 0); wb = once('web', web, STRAP, 3); bk = once('blk', plastic, (30, 30, 31), .5, .6, .4, 6, .4)
    # ── first aid ──
    kx, ky = -1.2, 7.975; green = once('kit', kitbox, kx, ky); o.append(rbox('box', (1.10, .85, .24), C(kx, ky, W0 + .115), green, .05, 2, off='z', weight=1.4)); o.append(rbox('lid', (1.13, .88, .10), C(kx, ky, W0 + .285), green, .06, 2, off='z', weight=1.6))
    for s in (-1, 1): o.append(rbox('latch%d' % s, (.13, .17, .05), C(kx + s * .33, ky - .435, W0 + .245) @ R(math.pi / 2, 0, 0), st, .015, 1, weight=.9, **({} if s < 0 else dict(twin='latch-1')))); o.append(rbox('ear%d' % s, (.10, .16, .03), C(kx + s * .60, ky + .1, W0 + .03), st, .01, 1, off='z', weight=.6, **({} if s < 0 else dict(twin='ear-1'))))
    o.append(cord('khandle', [(kx - .20, ky + .43, W0 + .20), (kx - .19, ky + .53, W0 + .22), (kx - .10, ky + .57, W0 + .23), (kx + .10, ky + .57, W0 + .23), (kx + .19, ky + .53, W0 + .22), (kx + .20, ky + .43, W0 + .20)], .03, bk, 6, 1, weight=.8)); o.append(ribbon('kstrap', [(kx - .565, ky - .24, W0 + .01), (kx - .575, ky - .24, W0 + .30), (kx - .53, ky - .24, W0 + .345), (kx + .53, ky - .24, W0 + .345), (kx + .575, ky - .24, W0 + .30), (kx + .565, ky - .24, W0 + .01)], Y_, .10, wb, .02, weight=.9))
    # ── the extinguisher in its clip ──
    ex, ez = -1.75, -3.29; er = once('ext', extpaint, ex); r = .185; o.append(lathe('ext', [(0, .02), (r * .8, .0), (r, .05), (r, .78), (r * .92, .86), (r * .62, .95), (r * .36, .99), (r * .34, 1.06), (0, 1.07)], C(ex, 3.505, ez), er, 16, 50, weight=1.3))
    o.append(lathe('valve', [(.075, 0), (.075, .10), (.05, .13), (0, .13)], C(ex, 4.55, ez), st, 10, 50, weight=.9)); o.append(rbox('lever', (.06, .035, .30), C(ex, 4.72, ez + .07) @ R(-.18, 0, 0), bk, .012, 1, weight=.9)); o.append(rbox('lever2', (.05, .03, .26), C(ex, 4.64, ez + .08) @ R(.05, 0, 0), bk, .012, 1, weight=.8)); o.append(cord('hose', [(ex + .06, 4.60, ez + .02), (ex + .20, 4.62, ez + .05), (ex + .29, 4.48, ez + .06), (ex + .27, 4.20, ez + .07), (ex + .235, 4.0, ez + .06)], .032, bk, 6, 2, weight=.8)); o.append(cord('horn', [(ex + .237, 4.03, ez + .06), (ex + .225, 3.9, ez + .06), (ex + .215, 3.72, ez + .06)], [.04, .05, .075], bk, 8, weight=.8)); o.append(lathe('gauge', [(.05, 0), (.05, .025), (.04, .03), (0, .03)], C(ex - .07, 4.61, ez + .02) @ R(0, 0, math.pi / 2), st, 8, 50, weight=.8))
    t = np.linspace(-.35 * math.pi, 1.35 * math.pi, 10)
    for i, y in enumerate((3.78, 4.18)): o.append(ribbon('clip%d' % i, np.concatenate([[(ex + .16, y, W0 + .0)], np.stack([ex + (r + .012) * np.cos(t), y + 0 * t, ez + (r + .012) * np.sin(t)], 1), [(ex - .16, y, W0 + .0)]]) if False else np.stack([ex + (r + .012) * np.cos(t), y + 0 * t, ez + (r + .012) * np.sin(t)], 1), Y_, .07, st, .018, weight=.8, **({} if i == 0 else dict(twin='clip0'))))
    # ── a net on the bulkhead with what the crew left in it ──
    x0, x1, y0, y1 = -.06, 2.14, 5.12, 8.55
    con = [('rollA', (1.05, 5.52, -3.27), .25, 1.72, (96, 104, 78), .02), ('rollB', (.96, 5.99, -3.28), .23, 1.62, (142, 122, 88), -.06)]
    for n, c, r_, l, col, ti in con: o.append(roll(n, c, r_, l, once(n, blanket, col, 3 if n == 'rollA' else 5), ti, weight=.85))
    o.append(bag('sack', (.52, 6.52, -3.27), (.36, .33, .23), once('sack', cloth, (178, 84, 36), 5), 3, .1, weight=.95)); o.append(cord('sackneck', [(.50, 6.80, -3.27), (.47, 6.92, -3.26), (.44, 7.02, -3.24)], [.09, .05, .11], once('sack', cloth, (178, 84, 36), 5), 7, 2, weight=.7)); o.append(ring('sacktie', (.473, 6.91, -3.26), .062, .02, (-.2, 1, 0), once('rope', rope), 7, 4, weight=.7))
    o.append(bag('pack', (1.45, 6.62, -3.27), (.46, .42, .22), once('pack', cloth, (74, 82, 60), 9, ('y', 6.72, .035, (150, 124, 62))), 6, -.05, power=.55, weight=.95)); o.append(bag('pocket', (1.45, 6.44, -3.05), (.27, .20, .08), once('pack', cloth, (74, 82, 60), 9), 7, -.05, (10, 6), power=.5, weight=.9))
    shp = [((1.05, 5.52), (.92, .27), .29), ((.96, 5.99), (.86, .25), .29), ((.52, 6.52), (.40, .37), .28), ((1.45, 6.62), (.50, .45), .30), ((1.45, 6.44), (.30, .24), .385)]
    def dep(x, y):          # how far the net is pushed out
        z = np.zeros(np.broadcast(x, y).shape)
        for (cx, cy), (hx, hy), d in shp: q = (np.abs((x - cx) / hx)) ** 3 + (np.abs((y - cy) / hy)) ** 3; z = np.maximum(z, (d + .13) * np.clip(1.25 - q * .55, 0, 1) ** .5 * (q < 2.2))
        return z
    gx, gy = np.meshgrid(np.linspace(x0, x1, 45), np.linspace(y0, y1, 70), indexing='ij'); Z = dep(gx, gy); hang = .10 * np.sin(np.pi * (gx - x0) / (x1 - x0)) * np.sin(np.pi * (gy - y0) / (y1 - y0)); Z = np.maximum(Z, hang)
    for _ in range(26): Q = np.pad(Z, 1); Q = (Q[:-2, 1:-1] + Q[2:, 1:-1] + Q[1:-1, :-2] + Q[1:-1, 2:]) / 4; Z = np.maximum(np.where(dep(gx, gy) > .3, dep(gx, gy), 0), Q); Z[0] = Z[-1] = 0; Z[:, 0] = Z[:, -1] = 0
    def zed(x, y):
        i = np.clip((x - x0) / (x1 - x0) * 44, 0, 43.999); j = np.clip((y - y0) / (y1 - y0) * 69, 0, 68.999); a, b = i.astype(int), j.astype(int); u, v = i - a, j - b; return (Z[a, b] * (1 - u) + Z[a + 1, b] * u) * (1 - v) + (Z[a, b + 1] * (1 - u) + Z[a + 1, b + 1] * u) * v
    nt = once('net', rope, (132, 122, 84), 5, .06); nv, nh = 8, 12
    for i in range(1, nv):
        x = x0 + (x1 - x0) * i / nv; y = np.linspace(y0, y1, 15); xs = x + .035 * np.sin(y * 3 + i) * np.sin(np.pi * (y - y0) / (y1 - y0)); o.append(cord('nv%d' % i, np.stack([xs, y, W0 + .125 + .8 * zed(xs, y)], 1), .026, nt, 3, weight=.7, **({} if i == 1 else dict(twin='nv1'))))
    for j in range(1, nh):
        y = y0 + (y1 - y0) * j / nh; x = np.linspace(x0, x1, 11); ys = y - .05 * np.sin(np.pi * (x - x0) / (x1 - x0)) + .012 * np.sin(5 * x + j); o.append(cord('nh%d' % j, np.stack([x, ys, W0 + .130 + .8 * zed(x, ys)], 1), .026, nt, 3, weight=.7, **({} if j == 1 else dict(twin='nh1'))))
    e = W0 + .125; o.append(cord('nedge', [(x0, y0, e), (x0 - .01, (y0 + y1) / 2, e), (x0, y1, e), ((x0 + x1) / 2, y1 - .03, e), (x1, y1, e), (x1 + .01, (y0 + y1) / 2, e), (x1, y0, e), ((x0 + x1) / 2, y0 + .02, e), (x0, y0, e)], .042, nt, 5, weight=.8))
    for i, (x, y) in enumerate([(x0, y0), (x1, y0), (x0, y1), (x1, y1), ((x0 + x1) / 2, y1 - .03), ((x0 + x1) / 2, y0 + .02), (x0, (y0 + y1) / 2), (x1, (y0 + y1) / 2)]): o.append(rbox('hook%d' % i, (.13, .16, .17), C(x, y, W0 + .09), st, .03, 0, off='z', weight=.7, **({} if i == 0 else dict(twin='hook0'))))
    # ── the headset on its hook under the intercom box, its curly cord ──
    hx = -2.78; hz = W0 + .16; box = once('ibox', paint, (64, 68, 62), .45, 1., 71, rows=[('x', 'y', 8.33, .12)]); o.append(rbox('ibox', (.40, .46, .17), C(hx, 8.17, W0 + .08), box, .03, 2, off='z', weight=1.)); o.append(lathe('ikn', [(.06, 0), (.055, .05), (.035, .06), (0, .06)], C(hx - .08, 8.10, W0 + .165) @ R(math.pi / 2, 0, 0), bk, 9, 50, weight=.9)); o.append(egg('ired', (.06, .06, .04), C(hx + .10, 8.10, W0 + .168), once('red_btn', plastic, (170, 40, 32), .35, .3), 8, 4, weight=.9))
    o.append(cord('hhook', [(hx, 7.80, W0), (hx, 7.80, W0 + .20), (hx, 7.84, W0 + .27), (hx, 7.90, W0 + .28)], .028, st, 6, weight=.8)); o.append(lathe('hhookp', [(.09, 0), (.09, .02), (.07, .03), (0, .03)], C(hx, 7.80, W0) @ R(math.pi / 2, 0, 0), st, 10, 50, weight=.6))
    a = np.linspace(-.16 * math.pi, 1.16 * math.pi, 11); hb = np.stack([hx + .27 * np.cos(a), 7.565 + .27 * np.sin(a), hz + 0 * a], 1); o.append(ribbon('hband', hb, Z_, .12, bk, .045, weight=1.)); o.append(ribbon('hpad', hb[3:8] * (1, 1, 1) - (0, .035, 0), Z_, .14, once('hpad', cloth, (52, 50, 46), 15), .05, weight=.9))
    for s in (-1, 1): m = C(hx + s * .15, 7.36, hz + .0) @ R(0, 0, -s * (math.pi / 2 - .12)); o.append(lathe('hcup%d' % s, [(.10, -.05), (.165, -.04), (.175, .0), (.165, .02)], m, once('hpad', cloth, (52, 50, 46), 15), 12, 60, weight=1., **({} if s < 0 else dict(twin='hcup-1')))); o.append(lathe('hsh%d' % s, [(.165, .015), (.18, .05), (.17, .12), (.11, .16), (0, .165)], m, once('hshell', plastic, (96, 106, 78), .4, .5, .5, 16, .7), 12, 60, weight=1.1, **({} if s < 0 else dict(twin='hsh-1'))))
    o.append(cord('hmic', [(hx - .33, 7.30, hz + .05), (hx - .32, 7.12, hz + .12), (hx - .18, 7.0, hz + .18), (hx - .04, 6.98, hz + .19)], .018, bk, 5, 2, weight=.7)); o.append(egg('hmich', (.13, .09, .08), C(hx + .01, 6.98, hz + .19), once('hpad', cloth, (52, 50, 46), 15), 6, 4, weight=.8))
    o.append(cord('hcord', [(hx + .33, 7.28, hz), (hx + .37, 7.02, hz + .02), (hx + .40, 6.72, hz + .02), (hx + .47, 6.55, hz + .02), (hx + .54, 6.70, hz + .02), (hx + .54, 7.2, hz + .02), (hx + .49, 7.75, hz + .01), (hx + .36, 8.06, W0 + .15), (hx + .18, 8.10, W0 + .10)], .024, bk, 5, 3, weight=.8)); o.append(lathe('hplug', [(.05, 0), (.05, .09), (.03, .12), (0, .12)], C(hx + .19, 8.10, W0 + .10) @ R(0, 0, -math.pi / 2), st, 8, 50, weight=.8))
    # ── a coil of rope on a hook ──
    rx, ry = -.92, 6.32; ro = once('rope', rope); rng = np.random.default_rng(8); t = np.linspace(0, 2 * math.pi * 4, 53); wob = np.interp(t, np.linspace(0, t[-1], 24), rng.uniform(-1, 1, 24)); ra = .40 + .06 * wob; dz = .07 + .07 * (np.arange(53) // 13 % 3) + .02 * np.sin(t * 3); fall = np.where(np.cos(t) < 0, 1.16, 1.); o.append(cord('coil', np.stack([rx + (ra * .86 + .02 * np.sin(t / 2.3)) * np.sin(t), ry + .30 + ra * np.cos(t) * fall - .36, W0 + .10 + dz], 1), .048, ro, 4, weight=1.05))
    o.append(cord('coilwrap', [(rx + .07 * math.cos(q), ry + .36 + .012 * q, W0 + .19 + .125 * math.sin(q)) for q in np.linspace(0, 2 * math.pi * 3, 22)][::1], .046, ro, 4, weight=.9)); o.append(cord('coilend', [(rx + .08, ry + .34, W0 + .30), (rx + .14, ry + .16, W0 + .335), (rx + .10, ry - .20, W0 + .34), (rx + .15, ry - .52, W0 + .30), (rx + .13, ry - .82, W0 + .25)], .046, ro, 6, 2, weight=.9)); o.append(lathe('coilknot', [(0, -.07), (.075, -.05), (.085, 0), (.07, .05), (0, .07)], C(rx + .13, ry - .84, W0 + .245), ro, 8, 60, weight=.9))
    o.append(cord('chook', [(rx, ry + .40, W0), (rx, ry + .40, W0 + .30), (rx, ry + .44, W0 + .37), (rx, ry + .52, W0 + .38)], .032, st, 6, weight=.7)); o.append(lathe('chookp', [(.10, 0), (.10, .02), (.08, .03), (0, .03)], C(rx, ry + .40, W0) @ R(math.pi / 2, 0, 0), st, 10, 50, weight=.6))
    # ── strapped under the benches ──
    cs = once('case', paint, (84, 90, 62), .5, 1.1, 74, rows=[('x', 'y', 4.02, .3)], dirt=.4, seams=[('y', 3.93)]); o.append(rbox('case', (1.35, .56, .72), C(-1.55, 3.785, 4.22) @ R(0, .06, 0), cs, .06, 2, off='y', weight=.8))
    for s in (-1, 1): o.append(rbox('cl%d' % s, (.12, .17, .05), C(-1.55 + s * .42, 3.92, 3.855 + s * -.025) @ R(0, .06, 0), st, .015, 1, weight=.7, **({} if s < 0 else dict(twin='cl-1')))); o.append(ribbon('cstr%d' % s, [(-1.55 + s * .24, 3.51, 3.845), (-1.55 + s * .24, 4.03, 3.845), (-1.55 + s * .24, 4.085, 3.90), (-1.55 + s * .24, 4.085, 4.5)], X_, .10, wb, .02, weight=.6, **({} if s < 0 else dict(twin='cstr-1'))))
    o.append(bag('duffel', (2.75, 3.80, .55), (.38, .30, .95), once('duffel', cloth, (70, 74, 62), 19, ('z', .15, .05, (150, 124, 62))), 12, 0, (12, 8), .06, .6, weight=.7))
    return o
def blanket(name, base, seed):
    n = N(name); b = A(base); x, y, z = n.X; g = n.noise(3, n.R, 5, .6, .4, seed); f = n.noise(34, n.R, 2, .7, 0, seed + 1); r = n.len2(n.sub(y, 5.52 if seed == 3 else 5.99), n.sub(z, -3.27)); sp = n.math('SINE', n.mul(r, 2 * math.pi / .055)); end = n.step(n.abs(n.xyz(n.geo.outputs['Normal'])[0]), .7, .9); c = n.new_mix(b, n.add(.50, n.add(n.mul(g, .5), n.mul(f, .4)))); c = n.new_mix(c, n.sub(1, n.mul(end, n.add(.25, n.mul(sp, .25))))); st = n.max(n.line(x, 1.05 - .29, .05), n.line(x, 1.05 + .29, .05)); c = n.mix(c, A(STRAP, .8), n.mul(st, .8)); return n.done(c, .93, 0., n.add(n.mul(f, .3), n.mul(n.mul(end, sp), .5)), .02)
def extpaint(name, ex):
    """Red, a paper label toward the cabin, scratched where the clip goes round."""
    n = N(name); x, y, z = n.X; g = n.noise(2.4, n.R, 5, .6, .4, 1); lab = n.mul(n.mul(n.step(n.abs(n.sub(x, ex)), .125, .118), n.step(z, -3.27, -3.26)), n.mul(n.step(y, 3.83, 3.84), n.step(y, 4.14, 4.13))); c = n.new_mix(A(RED, .85), n.add(.72, n.mul(g, .5))); pa = n.new_mix(A((214, 206, 184)), n.add(.7, n.mul(g, .4))); ln = n.mul(n.step(n.abs(n.sub(n.frac(n.mul(y, 17)), .5)), .22, .18), n.step(n.abs(n.sub(x, ex)), .095, .088)); hd = n.mul(n.step(y, 4.05, 4.06), n.step(n.abs(n.sub(x, ex)), .10, .095)); pa = n.mix(pa, A((60, 60, 58)), n.mul(ln, .6)); pa = n.mix(pa, A(RED, .7), n.mul(hd, .9)); c = n.mix(c, pa, lab)
    m = n.step(n.noise(5, n.R, 6, .72, 0, 4), .64, .67); m = n.mul(m, .8); c = n.mix(c, A((124, 120, 116)), m); return n.done(c, n.add(n.add(.30, n.mul(g, .22)), n.mul(lab, .3)), n.mul(m, .6), n.mul(m, -.2), .01)
