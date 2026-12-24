"""pistols.py: what the pistols with a molded or a forged frame share (Glock18, DualBerettasL, DualBerettasR). Props for a video game: the outside only."""
import math, numpy as np, shape as sh
def tool(*build):
    """A closed thing for carve(), built by the given functions."""
    t = sh.Obj('tool', loose=True)
    for q in build: q(t)
    return t
def hull(o, L0, L1, w, r, pid, n=3, parts=None, dens=1.0, cap_dens=1.0):
    """A frame as one shell. L0: its outline seen from the side; L1: the same points where the flat flank begins; w: half its width; r: how far in from the flank its rounding begins (one number a point); parts: islands along the outline."""
    L0, L1 = np.asarray(L0, float), np.asarray(L1, float); r = np.broadcast_to(np.asarray(r, float), (len(L0),)); G = []
    for s in (-1, 1):
        for i in (range(n, -1, -1) if s < 0 else range(n + 1)):
            t = math.radians(90 * i / n); q = L1 + (L0 - L1) * math.cos(t); G.append([(s * (w - r[k] + r[k] * math.sin(t)), q[k, 0], q[k, 1]) for k in range(len(q))])
    I = sh.grid(o, G, pid, parts=[(a, b, dens) for a, b in parts] if parts else None, dens=dens); sh.cap(o, I[0], pid, (-1, 0, 0), cap_dens); sh.cap(o, I[-1], pid, (1, 0, 0), cap_dens); return I

def magazine(g, place, lean, hw, hd, long, base, foot=None):
    """A double-row magazine that narrows to one row at its lips, open above and in front, one round in it. place(across, toward the front, down): its leaning frame; its lips and its lower end lie level, not at a right angle to the lean; long: down to the top of its foot.
    base: the middle of the uppermost round's back end (y, z)."""
    m = g.mark(); tl = math.tan(lean); w = lambda a: 1 - float(sh.smooth(a, .0, .11)); top = lambda k=1.0: (lambda x, f, a: place(x * (1 - .40 * w(a)) * k, f, a - f * tl * max(w(a), float(sh.smooth(a, long - .11, long)))))
    sh.prism(g, sh.rect(2 * hw, 2 * hd, .024, 3), top(), [(0, long + .003), (0, long), (0, long - .037), (0, long - .073), (0, long - .11), (0, .112), (0, .075), (0, .036), (0, -.012), (.004, -.018)], 'mag', longest=.5, dens=.75)
    t = tool(lambda t: sh.prism(t, sh.rounded([(-hw + .012, -hd + .012), (hw - .012, -hd + .012), (hw - .012, hd + .05), (-hw + .012, hd + .05)], .008, 2), top(), [(0, .080), (0, .036), (0, -.08)], 'maginside', dens=.6)); sh.carve(g, t, m)
    ax = np.array([0, .996, .085]); c = np.array([0, *base]); sh.turned(g, [(0, .0300), (.006, .0310), (.009, .0275), (.014, .0310), (.124, .0302), (.126, .0292)], 'case', c, ax, 14, caps=(True, False), dens=1.3); sh.turned(g, [(.124, .0288), (.146, .0270), (.168, .0212), (.182, .0126), (.187, .0036)], 'bullet', c, ax, 14, caps=(False, True), dens=1.3)
    sh.turned(g, [(-.0002, .0105), (.0006, .0100)], 'primer', c, -ax, 12, caps=(False, True), dens=1.4)

def mag_paint(place, hw, hd, counts, holes, steel, catch):
    """What a magazine shows when it comes out: the row of counting holes down its back with their numbers, brass behind the upper ones; a shallow pressed field on both sides; the notch its catch holds it by (catch: how far down, on which side); a lip of bare steel at the top.
    place, hw, hd: as in magazine(); holes: (the first one's distance from the top, from one to the next)."""
    import surface as su, marks as mk
    from surface import S, mix, nz
    o, fa, fb = (np.asarray(place(*q), float) for q in ((0, 0, 0), (0, 1, 0), (0, 0, 1))); F, D = fa - o, fb - o; F, D = F / np.linalg.norm(F), D / np.linalg.norm(D); a0, da = holes; n = len(counts); mid = a0 + da * (n - 1) / 2
    cv = mk.Canvas(-hw, hw, -da * n / 2 - .02, da * n / 2 + .02); [mk.text(cv, c, (.0175, da * (n - 1) / 2 - da * i), .0285, 'stamp', middle=True, w=.0027) for i, c in enumerate(counts)]; at = mk.flat(o + F * -hd + D * mid, -F, -D, depth=.03)
    def f(m, g, k):
        p, nn = g.P[k], g.N[k]; q = p - o; x, u, a = q[:, 0], q @ F, q @ D; back = S(-(nn @ F), .80, .95); flank = S(np.abs(nn[:, 0]), .80, .95)
        lip = (1 - S(a + u * abs(D[1] / D[2]) + .0012 * nz(p, 40, 3, 5), .0270, .0310)) * .80; m.c = mix(m.c, steel, lip); m.r = mix(m.r, .42, lip); m.m = np.maximum(m.m, .85 * lip)
        for i in range(n):
            d = np.hypot(x + .0275, a - (a0 + da * i)); c = (1 - S(d, .0092, .0112)) * back; b = (1 - S(np.hypot(x + .0275, a - (a0 + da * i) - .003), .0040, .0075)) * back; m.c = mix(m.c, (.010, .0095, .009), c); m.r = mix(m.r, .75, c); m.m *= (1 - c); m.h -= .0030 * c
            m.c = mix(m.c, (.42, .27, .085), .75 * b * c); m.m = np.maximum(m.m, .9 * b * c); m.r = mix(m.r, .36, b * c)
        e = np.maximum(np.abs(u) - hd * .56, np.maximum(a0 - .01 - a, a - mid * 2 + a0 - .045)); r = e; m.h -= .0020 * (1 - S(r, -.004, .004)) * flank; m.c *= (1 - .26 * (1 - S(np.abs(r), .0012, .0050)) * flank)[:, None]
        c = (1 - S(np.maximum(np.abs(u - hd * .80) / .0150, np.abs(a - catch[0]) / .0200), .82, 1.0)) * S(nn[:, 0] * -catch[1], .3, .7); m.c = mix(m.c, (.009, .0085, .008), c); m.r = mix(m.r, .8, c); m.m *= (1 - c); m.h -= .0030 * c
        mk.painted(cv, at, (.52, .51, .47), .25)(m, g, k)
    return f
