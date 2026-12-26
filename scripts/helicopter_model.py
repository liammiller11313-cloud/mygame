#!/usr/bin/env python3
"""
The escape helicopter: Campaign's ride out, built in code.

A military utility helicopter in olive drab over a darker belly, with an amber
stripe and a life ring on its doors. The airframe is a rounded hull: every
long edge is a cylinder, and the nose, the tail cone and the engine cowling are
planes with rounded edges between them, so the cabin's cross-section flows
unbroken into a raked windscreen and a tail cone that tapers onto a stepped
boom. The left cabin door is slid back onto two red canvas troop seats; the
cockpit behind the windscreen has its instrument panel lit and both seats
EMPTY (the only people aboard are the players' own avatars). A searchlight
hangs under the chin; the four-blade main rotor and the four-blade tail rotor
are child models that spin about their own pivots. Rows flagged detail=True are
close-up dressing that a lean build (build(true), for a phone) leaves out; they
never carry a light or set the model's size.

    python3 scripts/helicopter_model.py --luau src/shared/Models/HelicopterModel.lua
    python3 scripts/helicopter_model.py --render helicopter.png

Edit the geometry below and regenerate; never hand-edit HelicopterModel.lua.
It lives in Shared (ReplicatedStorage.Shared.Models) because the cutscene is
played by each CLIENT on its own copy: the server never builds one.
A model saved as ReplicatedStorage > Assets > Objectives > Helicopter wins.

Origin: on the ground under the main rotor, skids standing on it. The nose
points down -Z (LookVector), so CFrame.lookAt flies it nose first.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from modelkit import CF, Kit, Ref, along, ang, at, axis_y, axis_z, emit_luau, render_frames  # noqa: E402

kit = Kit()
group = kit.group


def part(*args, **kw):
    # A cinematic prop: nothing collides and rays pass straight through.
    kw.setdefault("ghost", True)
    return kit.part(*args, **kw)


# ── Colours ─────────────────────────────────────────────────────────────────
OLIVE = kit.color("OLIVE", (78, 85, 54))
OLIVE_DARK = kit.color("OLIVE_DARK", (52, 57, 38))
OLIVE_LIGHT = kit.color("OLIVE_LIGHT", (90, 97, 64))
OLIVE_SHADE = kit.color("OLIVE_SHADE", (70, 76, 48))  # a shade darker: the fin's trailing part
FRAME = kit.color("FRAME", (33, 36, 27))
GUNMETAL = kit.color("GUNMETAL", (46, 47, 50))
STEEL = kit.color("STEEL", (128, 131, 136))
BLADE = kit.color("BLADE", (30, 31, 33))
BLACK = kit.color("BLACK", (20, 20, 22))
SOOT = kit.color("SOOT", (34, 31, 29))
GLASS = kit.color("GLASS", (30, 46, 52))  # the see-through glass's tint
GLASS_GREEN = kit.color("GLASS_GREEN", (34, 78, 54))  # the windscreen's tinted top band
# the see-through glass: as see-through as this, and as reflective, so it reads as
# glass by day (the sky in it) and as a dark gloss at night, not as an empty frame
GLASS_T, GLASS_R = 0.6, 0.3
GLASS_DARK = kit.color("GLASS_DARK", (52, 68, 78))  # opaque glass
AMBER = kit.color("AMBER", (226, 148, 44))
YELLOW = kit.color("YELLOW", (232, 188, 40))
WHITE = kit.color("WHITE", (230, 230, 226))
RED = kit.color("RED", (188, 32, 28))
RESCUE = kit.color("RESCUE", (226, 92, 30))  # a life ring's orange
FIRST_AID = kit.color("FIRST_AID", (0, 128, 76))
INTERIOR = kit.color("INTERIOR", (40, 42, 34))
PADDING = kit.color("PADDING", (62, 66, 52))
SEAT = kit.color("SEAT", (118, 36, 30))
TUBE = kit.color("TUBE", (150, 152, 150))
STRAP = kit.color("STRAP", (150, 124, 62))
NET = kit.color("NET", (92, 88, 64))
PANEL = kit.color("PANEL", (26, 28, 29))
CUSHION = kit.color("CUSHION", (54, 58, 50))
CHROME = kit.color("CHROME", (196, 198, 202))
LENS = kit.color("LENS", (230, 236, 240))
SCREEN_GREEN = kit.color("SCREEN_GREEN", (70, 230, 150))
SCREEN_AMBER = kit.color("SCREEN_AMBER", (255, 172, 56))
SCREEN_BLUE = kit.color("SCREEN_BLUE", (90, 196, 255))
FORMATION = kit.color("FORMATION", (104, 136, 74))
NAV_RED = kit.color("NAV_RED", (255, 46, 40))
NAV_GREEN = kit.color("NAV_GREEN", (48, 255, 96))
NAV_WHITE = kit.color("NAV_WHITE", (255, 248, 236))

# ── Lights ──────────────────────────────────────────────────────────────────
SEARCH_COLOR = (235, 242, 255)
kit.light(
    "search",
    "SpotLight",
    Face="Right",
    Color=Ref("HelicopterModel.SearchColor", SEARCH_COLOR),
    Range=Ref("HelicopterModel.SearchRange", 60),
    Angle=Ref("HelicopterModel.SearchAngle", 28),
    Brightness=Ref("HelicopterModel.SearchBrightness", 2),
    Shadows=True,
    Enabled=False,
)
kit.light("navred", "PointLight", Color=NAV_RED, Range=6, Brightness=1.5, Shadows=False, Enabled=True)
kit.light("navgreen", "PointLight", Color=NAV_GREEN, Range=6, Brightness=1.5, Shadows=False, Enabled=True)
kit.light("tail", "PointLight", Color=NAV_WHITE, Range=5, Brightness=1, Shadows=False, Enabled=True)
kit.light("collision", "PointLight", Color=NAV_RED, Range=12, Brightness=2, Shadows=False, Enabled=False)
kit.light("cabin", "PointLight", Color=(255, 214, 160), Range=9, Brightness=0.8, Shadows=False, Enabled=True)
# the loading light over the open door: a warm pool on the door's sitters, their
# heads to their laps, and the sill (the cockpit has no light of its own: its
# panel's Neon reads by itself, and the count stays at seven for a phone). It
# casts no shadow, so it would light through the floor: its Range ends just past
# the ground under it (8.4 down), which leaves the ground under the belly all
# but dark
kit.light("door", "SpotLight", Face="Bottom", Color=(255, 226, 180), Range=9, Angle=130, Brightness=2.4, Shadows=False,
          Enabled=True)


# ── Geometry helpers ────────────────────────────────────────────────────────
def vadd(a, b, k=1.0):
    return [a[i] + k * b[i] for i in range(3)]


def vsub(a, b):
    return [a[i] - b[i] for i in range(3)]


def vdot(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def vcross(a, b):
    return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]]


def vunit(a):
    n = math.sqrt(vdot(a, a))
    return [v / n for v in a]


def vlerp(a, b, t):
    return [a[i] + (b[i] - a[i]) * t for i in range(3)]


def frame(origin, xdir, ydir):
    """A CFrame at origin whose local X runs along xdir and local Y along ydir
    (made perpendicular to X)."""
    x = vunit(xdir)
    y = vunit(vadd(ydir, x, -vdot(ydir, x)))
    z = vcross(x, y)
    return CF([[x[0], y[0], z[0]], [x[1], y[1], z[1]], [x[2], y[2], z[2]]], origin)


def plane(normal, point):
    """A plane as (outward unit normal, offset): the points p with n.p = d."""
    n = vunit(normal)
    return (n, vdot(n, point))


def yz_plane(a, b, outward):
    """The plane through the X-parallel lines at (z, y) = a and b."""
    (za, ya), (zb, yb) = a, b
    n = [0.0, -(zb - za), yb - ya]
    if vdot(n, outward) < 0:
        n = [-v for v in n]
    return plane(n, (0.0, ya, za))


def inset(pl, r):
    return (pl[0], pl[1] - r)


def meet(p1, p2, p3):
    """The point on all three planes."""
    (a, d1), (b, d2), (c, d3) = p1, p2, p3
    det = vdot(a, vcross(b, c))
    assert abs(det) > 1e-9, "parallel planes"
    v = vadd(vadd([x * d1 for x in vcross(b, c)], [x * d2 for x in vcross(c, a)]), [x * d3 for x in vcross(a, b)])
    return [x / det for x in v]


def zcut(z):
    return plane((0, 0, 1), (0, 0, z))


def xcut(x):
    return plane((1, 0, 0), (x, 0, 0))


def tube(name, p0, p1, d, color, material="Metal", **kw):
    """A cylinder from p0 to p1."""
    fr, length = along(p0, p1)
    return part(name, (length, d, d), fr * ang(0, 0, 90), color, material, shape="Cylinder", **kw)


def zcyl(name, x, y, z0, z1, d, color, material="SmoothPlastic", **kw):
    return part(name, (abs(z1 - z0), d, d), at(x, y, (z0 + z1) / 2) * axis_z(), color, material, shape="Cylinder",
                **kw)


def ball(name, p, d, color, material="SmoothPlastic", **kw):
    return part(name, (d, d, d), at(*p), color, material, shape="Ball", **kw)


def box(name, x0, x1, y0, y1, z0, z1, color, material="SmoothPlastic", **kw):
    return part(name, (abs(x1 - x0), abs(y1 - y0), abs(z1 - z0)), at((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2),
                color, material, **kw)


def edge(name, pa, pb, r, end0, end1, color, material="SmoothPlastic", **kw):
    """The rounded edge between faces pa and pb: a cylinder of radius r tangent
    to both, from where it meets plane end0 to where it meets end1."""
    a0 = meet(inset(pa, r), inset(pb, r), end0)
    a1 = meet(inset(pa, r), inset(pb, r), end1)
    tube(name, a0, a1, 2 * r, color, material, **kw)
    return a0, a1


def corner(name, pa, pb, pc, r, color, material="SmoothPlastic", **kw):
    """The rounded corner where three faces meet: a ball tangent to all three."""
    c = meet(inset(pa, r), inset(pb, r), inset(pc, r))
    ball(name, c, 2 * r, color, material, **kw)
    return c


# A convex polygon in a plane, covered by rectangles that stay inside it.
def _extent(poly, s):
    ys = []
    n = len(poly)
    for i in range(n):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % n]
        if abs(x1 - x0) > 1e-12 and (x0 - s) * (x1 - s) <= 0:
            ys.append(y0 + (s - x0) / (x1 - x0) * (y1 - y0))
    return (min(ys), max(ys)) if ys else None


def _inside(poly, p):
    n = len(poly)
    sign = 0
    for i in range(n):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % n]
        c = (x1 - x0) * (p[1] - y0) - (y1 - y0) * (p[0] - x0)
        if abs(c) < 1e-12:
            continue
        if sign == 0:
            sign = 1 if c > 0 else -1
        elif (c > 0) != (sign > 0):
            return False
    return True


def _popcount(x):
    return bin(x).count("1")


def cover(poly, k=3, steps=18, grid=34, beam=12, target=None):
    """Up to k rectangles (centre, unit axis, length, depth) inside the convex
    2D polygon, each aligned with one of its edges: a beam search over every
    edge-aligned rectangle that fits, for the set that covers the most of it
    (or of `target`, a smaller polygon inside it, when given)."""
    tgt = target or poly
    xs = [p[0] for p in tgt]
    ys = [p[1] for p in tgt]
    pts = []
    for i in range(grid):
        for j in range(grid):
            p = (min(xs) + (max(xs) - min(xs)) * (i + 0.5) / grid, min(ys) + (max(ys) - min(ys)) * (j + 0.5) / grid)
            if _inside(tgt, p):
                pts.append(p)
    dirs = []
    for i in range(len(poly)):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % len(poly)]
        L = math.hypot(x1 - x0, y1 - y0)
        if L > 1e-6:
            u = ((x1 - x0) / L, (y1 - y0) / L)
            if all(abs(u[0] * d[1] - u[1] * d[0]) > 1e-4 for d in dirs):
                dirs.append(u)
    cands = []
    for u in dirs:
        w = (-u[1], u[0])
        local = [(p[0] * u[0] + p[1] * u[1], p[0] * w[0] + p[1] * w[1]) for p in poly]
        lp = [(p[0] * u[0] + p[1] * u[1], p[0] * w[0] + p[1] * w[1]) for p in pts]
        lo, hi = min(p[0] for p in local), max(p[0] for p in local)
        ss = [lo + (hi - lo) * min(max(i / steps, 1e-5), 1 - 1e-5) for i in range(steps + 1)]
        ext = [_extent(local, s) for s in ss]
        for a in range(len(ss)):
            for b in range(a + 1, len(ss)):
                if ext[a] is None or ext[b] is None:
                    continue
                t0, t1 = max(ext[a][0], ext[b][0]), min(ext[a][1], ext[b][1])
                if t1 - t0 < 1e-3:
                    continue
                s0, s1 = ss[a], ss[b]
                bits = 0
                for n, (ps, pt) in enumerate(lp):
                    if s0 - 1e-9 <= ps <= s1 + 1e-9 and t0 - 1e-9 <= pt <= t1 + 1e-9:
                        bits |= 1 << n
                cs, ct = (s0 + s1) / 2, (t0 + t1) / 2
                cands.append((bits, ((cs * u[0] + ct * w[0], cs * u[1] + ct * w[1]), u, s1 - s0, t1 - t0)))
    # keep only the candidates no bigger one contains (checked against the
    # biggest few hundred, which is where the containers are)
    cands.sort(key=lambda c: -_popcount(c[0]))
    kept = []
    for bits, rect in cands:
        if not any(bits & ~other == 0 for other, _ in kept[:400]):
            kept.append((bits, rect))
    states = [(0, [])]
    full = (1 << len(pts)) - 1
    for _ in range(k):
        nxt = {}
        for bits, rects in states:
            if bits == full:
                nxt.setdefault(bits, rects)
                continue
            for cb, rect in kept:
                nb = bits | cb
                if nb != bits and nb not in nxt:
                    nxt[nb] = rects + [rect]
        if not nxt:
            break
        states = sorted(nxt.items(), key=lambda kv: -_popcount(kv[0]))[:beam]
    return states[0][1]


def grown(poly, g):
    """The convex polygon with every edge pushed out by g."""
    area = sum(poly[i][0] * poly[(i + 1) % len(poly)][1] - poly[(i + 1) % len(poly)][0] * poly[i][1]
               for i in range(len(poly)))
    sign = 1 if area > 0 else -1
    lines = []
    for i in range(len(poly)):
        (x0, y0), (x1, y1) = poly[i], poly[(i + 1) % len(poly)]
        L = math.hypot(x1 - x0, y1 - y0)
        if L < 1e-6:
            continue
        d = ((x1 - x0) / L, (y1 - y0) / L)
        lines.append(((x0 + sign * d[1] * g, y0 - sign * d[0] * g), d))
    out = []
    for i in range(len(lines)):
        (p, d), (q, e) = lines[i - 1], lines[i]
        den = d[0] * e[1] - d[1] * e[0]
        if abs(den) < 1e-6:
            out.append(q)
            continue
        t = ((q[0] - p[0]) * e[1] - (q[1] - p[1]) * e[0]) / den
        out.append((p[0] + t * d[0], p[1] + t * d[1]))
    return out


COVERAGE = []  # (face, fraction of its polygon the blocks cover, blocks, transparency): checked by the preview


def _covered(poly, rects, grid=60):
    xs = [p[0] for p in poly]
    ys = [p[1] for p in poly]
    inside = hit = 0
    for i in range(grid):
        for j in range(grid):
            p = (min(xs) + (max(xs) - min(xs)) * (i + 0.5) / grid, min(ys) + (max(ys) - min(ys)) * (j + 0.5) / grid)
            if not _inside(poly, p):
                continue
            inside += 1
            for (cx, cy), u, L, h in rects:
                dx, dy = p[0] - cx, p[1] - cy
                if abs(dx * u[0] + dy * u[1]) <= L / 2 + 1e-9 and abs(-dx * u[1] + dy * u[0]) <= h / 2 + 1e-9:
                    hit += 1
                    break
    return hit / max(inside, 1)


def face(name, pts, pl, color, material="SmoothPlastic", thick=0.25, k=3, grow=0.1, fine=False, **kw):
    """Skin the flat convex polygon pts (on plane pl, whose normal points out)
    with up to k blocks whose outer faces lie in the plane. The polygon is
    first grown a little: past a rounded edge's tangent line a block sits a
    few hundredths of a stud proud of the curve at most, and it closes the
    slivers the rectangles leave in the corners. fine=True searches harder,
    scoring the blocks on the polygon itself rather than the grown one: for
    faces with acute corners."""
    n = pl[0]
    e0 = vunit(vadd(vsub(pts[1], pts[0]), n, -vdot(vsub(pts[1], pts[0]), n)))
    e1 = vcross(n, e0)
    o = pts[0]
    poly = [(vdot(vsub(p, o), e0), vdot(vsub(p, o), e1)) for p in pts]
    turns = [(poly[i][0] - poly[i - 1][0]) * (poly[(i + 1) % len(poly)][1] - poly[i][1])
             - (poly[i][1] - poly[i - 1][1]) * (poly[(i + 1) % len(poly)][0] - poly[i][0]) for i in range(len(poly))]
    assert all(t > -1e-9 for t in turns) or all(t < 1e-9 for t in turns), "%s: not convex" % name
    shape = grown(poly, grow) if grow else poly
    rects = cover(shape, k, steps=28, grid=40, beam=24, target=poly) if fine else cover(shape, k)
    COVERAGE.append((name, _covered(poly, rects), len(rects), kw.get("transparency") or 0))
    rows = []
    for (cx, cy), u, L, h in rects:
        centre = vadd(vadd(vadd(o, e0, cx), e1, cy), n, -thick / 2)
        xdir = vadd([v * u[0] for v in e0], [v * u[1] for v in e1])
        rows.append(part(name, (L, thick, h), frame(centre, xdir, n), color, material, **kw))
    return rows


GLASS_PANES = []  # (face, polygon in 3D, plane, its blocks): every see-through face, checked by the preview


def _span(poly, w0, w1):
    """The (u, w) polygon's extent in u anywhere across the strip w0..w1."""
    us = [u for u, w in poly if w0 - 1e-9 <= w <= w1 + 1e-9]
    n = len(poly)
    for wc in (w0, w1):
        for i in range(n):
            (ua, wa), (ub, wb) = poly[i], poly[(i + 1) % n]
            if abs(wb - wa) > 1e-12 and (wa - wc) * (wb - wc) <= 0:
                us.append(ua + (wc - wa) / (wb - wa) * (ub - ua))
    return min(us), max(us)


def bands(name, pts, pl, color, material, n, edge, recess, thick, grow_w=0.05, grow_u=0.0, **kw):
    """Glaze the flat convex polygon pts (on plane pl, normal out) with n blocks
    that never overlap: strips parallel to its edge pts[edge] -> pts[edge+1],
    stacked away from that edge, each as long as the polygon is anywhere
    across its strip, so every point of it is behind exactly one layer of
    glass (Roblox draws each transparent part on its own, so two coplanar
    blocks read twice as dense where they overlap). The strips stand past the
    polygon's slanted sides; they sit `recess` behind the plane so that what
    sticks out is buried in the rounded frame round the pane. grow_w pushes
    the first and last strips past the polygon's ends into the frame, and
    grow_u the strips' ends; the preview's glass check confirms none shows."""
    nrm = pl[0]
    a, b = pts[edge], pts[(edge + 1) % len(pts)]
    e0 = vunit(vadd(vsub(b, a), nrm, -vdot(vsub(b, a), nrm)))
    e1 = vcross(nrm, e0)
    o = a
    poly = [(vdot(vsub(p, o), e0), vdot(vsub(p, o), e1)) for p in pts]
    wmin, wmax = min(w for _, w in poly), max(w for _, w in poly)
    cuts = [wmin + (wmax - wmin) * i / n for i in range(n + 1)]
    rows = []
    for i in range(n):
        w0, w1 = cuts[i], cuts[i + 1]
        u0, u1 = _span(poly, w0, w1)
        u0, u1 = u0 - grow_u, u1 + grow_u
        if i == 0:
            w0 -= grow_w
        if i == n - 1:
            w1 += grow_w
        centre = vadd(vadd(vadd(o, e0, (u0 + u1) / 2), e1, (w0 + w1) / 2), nrm, -(recess + thick / 2))
        rows.append(part(name, (u1 - u0, thick, w1 - w0), frame(centre, e0, nrm), color, material, **kw))
    GLASS_PANES.append((name, [list(p) for p in pts], pl, rows))
    COVERAGE.append((name, 1.0, len(rows), kw.get("transparency") or 0))
    return rows


def side_box(name, sx, z0, z1, y0, y1, color, material="SmoothPlastic", thick=0.2, out=0.0, **kw):
    """An axis-aligned panel on the flat side wall, outer face at x = sx*(W+out)."""
    xo = sx * (W + out)
    return box(name, xo, xo - sx * thick, y0, y1, z0, z1, color, material, **kw)


# ── The hull ────────────────────────────────────────────────────────────────
W = 3.6  # half-width of the cabin, outside
# the roof, and the radius of its edges: YT - 2*RT is the cabin's clear height
# under the roof edges, kept at 8.9 so a standing avatar's head clears them
YT, RT = 9.6, 0.35
YB, RB = 2.5, 0.5  # the belly, and the radius of its edges
FLOOR = 3.5  # the cabin floor's top
CAB_Z0, CAB_Z1 = -3.6, 4.0  # the passenger cabin as the Cabin marker spans it, bulkhead to CAB_Z1
# The open left door. Its two sitters sit 3.2 apart (DOOR_ZC -/+ 1.6), which
# keeps each one's arms out of the other's 2-wide torso with 0.2 to spare, and
# each torso (seat z -/+ 1) is inside the opening with 0.05 to spare at both
# ends: an opening of 3.2 + 2 + 2 x 0.05 = 5.3 from DOOR_Z0, which cannot move
# forward (the bulkhead is at CAB_Z0)
DOOR_Z0, DOOR_Z1 = -3.5, 1.8
DOOR_Y0, DOOR_Y1 = 3.5, 8.4
DOOR_ZC = (DOOR_Z0 + DOOR_Z1) / 2
DOOR_SEAT_DZ = 1.6  # each door seat's distance from DOOR_ZC
Z_AFT = 5.0  # where the parallel cabin section ends and the tail cone begins
# The cabin's rear wall stands aft of CAB_Z1, near the end of the parallel
# section, so the rear troop seat can sit far enough back: its sitters' hands
# then clear the aft door sitter's torso, and their shins clear the side seat's
# knees (see SEATS)
REAR_Z = 4.75  # the rear wall's face
Z_TC = 12.6  # where the tail cone has shrunk inside the boom
NOSE_TAPER = 0.2  # how fast the nose's sides close in, across per along

ROOF = plane((0, 1, 0), (0, YT, 0))
BELLY = plane((0, -1, 0), (0, YB, 0))
SIDE = {1: plane((1, 0, 0), (W, 0, 0)), -1: plane((-1, 0, 0), (-W, 0, 0))}
# the nose: a raked windscreen down to a rounded lip, a lower face swept back to
# the chin, a chin rising from the belly, and sides closing in from a crease
# just ahead of the cockpit doors
WIND = yz_plane((-7.6, YT), (-11.2, 7.45), (0, 1, -1))
LOWER = yz_plane((-12.3, 6.6), (-11.05, 3.6), (0, -0.3, -1))
WIND_TOP_R = 0.3  # the windscreen's top frame, where it meets the roof
J_ROOF = {sx: meet(inset(ROOF, RT), inset(SIDE[sx], RT), inset(WIND, RT)) for sx in (1, -1)}
# the crease is placed so the roof edge, the A-pillar and the crease all meet
# in the one rounded joint
_n = vunit((1.0, 0.0, -NOSE_TAPER))
Z_CR = J_ROOF[1][2] + RT * (1 - _n[0]) / _n[2]
NOSE_SIDE = {sx: plane((sx * 1.0, 0, -NOSE_TAPER), (sx * W, 0, Z_CR)) for sx in (1, -1)}
CHIN = yz_plane((Z_CR, YB), (-10.9, 3.45), (0, -1, 0))
# the tail cone: sides closing in, the belly sweeping up, the roof flat
TC_SIDE = {1: plane((Z_TC - Z_AFT, 0, W - 1.0), (W, 0, Z_AFT)),
           -1: plane((-(Z_TC - Z_AFT), 0, W - 1.0), (-W, 0, Z_AFT))}
TC_BELLY = yz_plane((Z_AFT, YB), (Z_TC, 6.95), (0, -1, 0.5))


def tangent(p, pl, r):
    """Where a rounded edge whose axis passes through p touches face pl."""
    return vadd(p, pl[0], r)


group("Hull")
J_ROOF_AFT = {sx: meet(inset(ROOF, RT), inset(SIDE[sx], RT), inset(TC_SIDE[sx], RT)) for sx in (1, -1)}
J_CHIN = {sx: meet(inset(CHIN, RB), inset(SIDE[sx], RB), inset(NOSE_SIDE[sx], RB)) for sx in (1, -1)}
J_BELLY_AFT = {sx: meet(inset(BELLY, RB), inset(SIDE[sx], RB), inset(TC_SIDE[sx], RB)) for sx in (1, -1)}
NOSE_TOP = {sx: meet(inset(WIND, RT), inset(NOSE_SIDE[sx], RT), inset(LOWER, RT)) for sx in (1, -1)}
NOSE_EDGE_BOT = {sx: meet(inset(LOWER, RT), inset(NOSE_SIDE[sx], RT), inset(CHIN, RT)) for sx in (1, -1)}
NOSE_BOT = {sx: meet(inset(LOWER, RB), inset(NOSE_SIDE[sx], RB), inset(CHIN, RB)) for sx in (1, -1)}
for sx in (1, -1):
    # the long edges: the roof's into the A-pillars, the belly's into the chin
    tube("Roof Edge", J_ROOF[sx], J_ROOF_AFT[sx], 2 * RT, OLIVE, "SmoothPlastic", shadow=True)
    tube("Belly Edge", (sx * (W - RB), YB + RB, J_CHIN[sx][2]), J_BELLY_AFT[sx], 2 * RB, OLIVE_DARK,
         "SmoothPlastic", shadow=True)
    ball("A-Pillar Joint", J_ROOF[sx], 2 * RT, OLIVE)
    tube("A-Pillar", J_ROOF[sx], NOSE_TOP[sx], 2 * RT, OLIVE, "SmoothPlastic", shadow=True)
    ball("Nose Corner", NOSE_TOP[sx], 2 * RT, OLIVE)
    tube("Nose Edge", NOSE_TOP[sx], NOSE_EDGE_BOT[sx], 2 * RT, OLIVE, "SmoothPlastic")
    ball("Chin Corner", NOSE_EDGE_BOT[sx], 2 * RT, OLIVE)
    tube("Chin Edge", NOSE_BOT[sx], vadd(J_CHIN[sx], vunit(vsub(J_CHIN[sx], NOSE_BOT[sx])), 0.25), 2 * RB, OLIVE_DARK,
         "SmoothPlastic")
tube("Nose Lip", NOSE_TOP[-1], NOSE_TOP[1], 2 * RT, OLIVE, "SmoothPlastic", shadow=True)
tube("Chin Lip", NOSE_BOT[-1], NOSE_BOT[1], 2 * RB, OLIVE_DARK, "SmoothPlastic")
# the roof and the belly between them, and the windscreen's top frame
J_WTOP = meet(inset(ROOF, WIND_TOP_R), inset(WIND, WIND_TOP_R), xcut(0))
# (on past the cabin a little, over the front of the tail cone's top)
box("Roof", -(W - RT), W - RT, YT - 0.25, YT, J_WTOP[2] + 0.1, Z_AFT + 0.22, OLIVE, shadow=True)
box("Belly", -(W - RB), W - RB, YB, YB + 0.7, J_CHIN[1][2], Z_AFT, OLIVE_DARK, shadow=True)
part("Windscreen Frame", (2 * (W - RT), 2 * WIND_TOP_R, 2 * WIND_TOP_R), at(0, J_WTOP[1], J_WTOP[2]), FRAME,
     shape="Cylinder")

# The faces between the nose's edges.
ws = [tangent(J_ROOF[-1], WIND, RT), tangent(J_ROOF[1], WIND, RT), tangent(NOSE_TOP[1], WIND, RT),
      tangent(NOSE_TOP[-1], WIND, RT)]
# three bands across, each as wide as its top: set 0.22 behind the frame, the
# most a band stands past the A-pillar's tangent line (0.30) is inside the tube
WS_RECESS = 0.22
windscreen = bands("Windscreen", ws, WIND, GLASS, "Glass", 3, 0, WS_RECESS, 0.08, grow_w=0.05, transparency=GLASS_T,
                   reflectance=GLASS_R)
windscreen[0]["color"] = GLASS_GREEN  # the top band, along the roof: a green sun band
lw = [tangent(NOSE_TOP[-1], LOWER, RT), tangent(NOSE_TOP[1], LOWER, RT), tangent(NOSE_BOT[1], LOWER, RB),
      tangent(NOSE_BOT[-1], LOWER, RB)]
face("Lower Nose", lw, LOWER, OLIVE, k=3, shadow=True)
ch = [tangent(NOSE_BOT[-1], CHIN, RB), tangent(NOSE_BOT[1], CHIN, RB), tangent(J_CHIN[1], CHIN, RB),
      tangent(J_CHIN[-1], CHIN, RB)]
face("Chin", ch, CHIN, OLIVE_DARK, k=3, fine=True)


def on_line_at_y(a, b, y):
    t = (y - a[1]) / (b[1] - a[1])
    return vlerp(a, b, t)


def lines_meet(a0, a1, b0, b1):
    """Where the line a0-a1 meets the line b0-b1 (two lines in one plane)."""
    da, db, w = vsub(a1, a0), vsub(b1, b0), vsub(b0, a0)
    aa, ab, bb = vdot(da, da), vdot(da, db), vdot(db, db)
    t = (vdot(w, da) * bb - vdot(w, db) * ab) / (aa * bb - ab * ab)
    return vadd(a0, da, t)


SILL = 6.15  # the cockpit windows' sill
CK_Z0 = -4.2  # the back of the cockpit door's window
FLANK_T, PANE_RECESS, PANE_T = 0.2, 0.13, 0.06  # the glass lies inside the flank's thickness
pane_aft = Z_CR
for sx in (1, -1):
    ns = NOSE_SIDE[sx]
    crease_sill = [sx * W, SILL, Z_CR]
    sill_front = on_line_at_y(tangent(NOSE_TOP[sx], ns, RT), tangent(NOSE_EDGE_BOT[sx], ns, RT), SILL)
    # the nose's flank: painted below the sill, glass above it under the A-pillar.
    # Its lower front corner is where the nose edge's tangent line meets the
    # chin edge's: the two edges have different radii, so their own end points
    # do not line up, and a polygon through both is not convex (face() would
    # then skin only part of it)
    chin_t = tangent(J_CHIN[sx], ns, RB)
    corner_t = lines_meet(sill_front, tangent(NOSE_EDGE_BOT[sx], ns, RT), tangent(NOSE_BOT[sx], ns, RB), chin_t)
    flank = [crease_sill, sill_front, corner_t, chin_t]
    face("Nose Flank", flank, ns, OLIVE, thick=FLANK_T, k=3, grow=0.15, shadow=True)
    # the glass under the A-pillar: two strips along it. What they stand past
    # the pane is buried: below the sill in the flank (the glass lies inside
    # its thickness), in front in the nose edge's tube, and behind the crease
    # in the door's front post
    pane = [crease_sill, sill_front, tangent(NOSE_TOP[sx], ns, RT), tangent(J_ROOF[sx], ns, RT)]
    for row in bands("Cockpit Window", pane, ns, GLASS, "Glass", 2, 2, PANE_RECESS, PANE_T, grow_w=0.05, grow_u=0.03,
                     transparency=GLASS_T, reflectance=GLASS_R):
        pane_aft = max(pane_aft, max(p[2] for p in kit.corners(row)))
# the front of the door's window: the post ahead of it is as long as the
# panes reach past the crease
CK_Z1 = pane_aft + 0.04
for sx in (1, -1):
    # the cockpit door: painted below the sill, a big window above it, a post
    # each side (the front one over the crease)
    side_box("Cockpit Side", sx, Z_CR, -3.5 if sx < 0 else -3.55, YB + RB, SILL, OLIVE, shadow=True)
    side_box("Cockpit Side", sx, -3.5 if sx < 0 else -3.55, CK_Z0, SILL, YT - RT, OLIVE)
    # (painted like the airframe, as the rear post is: it is broad, the panes' backs are buried in it)
    side_box("Window Frame", sx, CK_Z1, Z_CR - 0.1, SILL - 0.05, YT - RT, OLIVE, thick=0.25, out=0.03)
    side_box("Cockpit Window", sx, CK_Z0, CK_Z1, SILL, YT - RT, GLASS, "Glass", thick=0.08, out=-0.04,
             transparency=GLASS_T, reflectance=GLASS_R)

# the cabin's sides: the right wall round its door's window, the left round the
# open door
RW_Z0, RW_Z1, RW_Y0, RW_Y1 = DOOR_ZC - 1.2, DOOR_ZC + 1.2, 6.9, 8.15  # the right door's window
side_box("Right Wall", 1, -3.55, Z_AFT, YB + RB, RW_Y0, OLIVE, shadow=True)
side_box("Right Wall", 1, -3.55, Z_AFT, RW_Y1, YT - RT, OLIVE, shadow=True)
side_box("Right Wall", 1, -3.55, RW_Z0, RW_Y0, RW_Y1, OLIVE)
side_box("Right Wall", 1, RW_Z1, Z_AFT, RW_Y0, RW_Y1, OLIVE)
side_box("Door Window", 1, RW_Z0, RW_Z1, RW_Y0, RW_Y1, GLASS, "Glass", thick=0.08, out=-0.03, transparency=GLASS_T,
         reflectance=GLASS_R)
side_box("Left Wall", -1, DOOR_Z1, Z_AFT, YB + RB, YT - RT, OLIVE, shadow=True)
side_box("Left Wall", -1, DOOR_Z0, DOOR_Z1, DOOR_Y1, YT - RT, OLIVE)
side_box("Door Sill", -1, DOOR_Z0, DOOR_Z1, YB + RB, DOOR_Y0, OLIVE_DARK)


# The tail boom, a stepped tube tapering aft (built with the tail, below).
def boom_y(z):
    return 8.2 + 0.018 * (z - 8.0)


def boom_r(z):
    return 1.4 if z <= Z_TC else 1.4 - (z - Z_TC) * 0.042


BOOM_END = 25.0
BOOM_CUTS = [8.0, Z_TC, 14.6, 16.6, 18.6, 20.6, 22.8, BOOM_END]


def boom_seg(z):
    """The boom segment z lies on, as built: (z0, z1, radius, axis height)."""
    for z0, z1 in zip(BOOM_CUTS, BOOM_CUTS[1:]):
        if z0 <= z < z1:
            return z0, z1, boom_r(z0), boom_y((z0 + z1) / 2)
    raise ValueError(z)


# The tail cone: the sides close in, the belly sweeps up, until it is all
# inside the boom. It is cut where even its top edges have dived in, so no
# end of a rounded edge shows on the boom.
def _tc_top_inside(z, margin=0.03):
    axis = meet(inset(ROOF, RT), inset(TC_SIDE[1], RT), zcut(z))
    _, _, r, yc = boom_seg(z)
    return math.hypot(axis[0], axis[1] - yc) + RT <= r - margin


Z_TC_CUT = Z_TC
while not _tc_top_inside(Z_TC_CUT):
    Z_TC_CUT = round(Z_TC_CUT + 0.05, 2)
TC_END = zcut(Z_TC_CUT)  # the top edges
TC_END_LOW = zcut(Z_TC)  # the bottom edges are inside the boom by here
TC_GROW = 0.15  # the faces' blocks reach this far past the edges' tangent lines, closing the corners
group("Tail cone")
TC_TOP = {}
TC_BOT = {}
for sx in (1, -1):
    a0, a1 = edge("Tail Cone Edge", ROOF, TC_SIDE[sx], RT, inset(SIDE[sx], RT), TC_END, OLIVE)
    b0, b1 = edge("Tail Cone Edge", TC_BELLY, TC_SIDE[sx], RB, inset(SIDE[sx], RB), TC_END_LOW, OLIVE_DARK)
    TC_TOP[sx], TC_BOT[sx] = (a0, a1), (b0, b1)
    ball("Tail Cone Joint", J_ROOF_AFT[sx], 2 * RT, OLIVE)
    pl = TC_SIDE[sx]
    face("Tail Cone", [tangent(a0, pl, RT), tangent(a1, pl, RT), tangent(b1, pl, RB), tangent(b0, pl, RB)], pl,
         OLIVE, k=4, grow=TC_GROW, fine=True, shadow=True)
pl = TC_BELLY
face("Tail Cone", [tangent(TC_BOT[-1][0], pl, RB), tangent(TC_BOT[1][0], pl, RB), tangent(TC_BOT[1][1], pl, RB),
                   tangent(TC_BOT[-1][1], pl, RB)], pl, OLIVE_DARK, k=4, grow=TC_GROW)
# (the top is mostly under the dorsal fairing, its narrow end inside the boom)
face("Tail Cone", [tangent(TC_TOP[-1][1], ROOF, RT), tangent(TC_TOP[1][1], ROOF, RT), tangent(TC_TOP[1][0], ROOF, RT),
                   tangent(TC_TOP[-1][0], ROOF, RT)], ROOF, OLIVE, k=4, grow=TC_GROW)
# a belly crease where the cabin's flat belly meets the tail cone's upsweep
J_TCB = meet(inset(BELLY, 0.4), inset(TC_BELLY, 0.4), xcut(0))
part("Belly Crease", (2 * (W - RB), 0.8, 0.8), at(0, J_TCB[1], J_TCB[2]), OLIVE_DARK, shape="Cylinder")


# ── Doors, windows and rails ────────────────────────────────────────────────
group("Doors")
# the left cabin door, slid back along its rails over the aft wall. It is
# shorter than the opening it closes (3.18 to 5.3): it stops where the parallel
# section does. A rigid door cannot bend round the tail cone; a flat one run on
# past Z_AFT would stand off the cone's side by a third of a stud for every stud
# aft (0.73 at full length), and one angled onto the cone would leave its side
# 0.8 aft, where the belly's sweep lifts the side above the door's bottom edge.
# So it stays flush on the wall
SLIDE_X = -W - 0.07
SLIDE_Z0 = DOOR_Z1 + 0.02  # its leading edge, just aft of the opening
SLIDE_ZC = (SLIDE_Z0 + Z_AFT) / 2
box("Sliding Door", SLIDE_X - 0.07, SLIDE_X + 0.07, DOOR_Y0 - 0.05, DOOR_Y1 + 0.1, SLIDE_Z0, Z_AFT, OLIVE,
    shadow=True)
# its window centred on it, its handle by its leading edge: as short as the
# cockpit doors' and close to the edge, so it stops clear of the cross plate
# (centred on the door too, from SLIDE_ZC - 0.8), and on the door's face
box("Sliding Door Window", SLIDE_X - 0.1, SLIDE_X - 0.06, 6.95, 8.2, SLIDE_ZC - 1.025, SLIDE_ZC + 1.025, GLASS_DARK,
    "Glass")
box("Door Handle", SLIDE_X - 0.15, SLIDE_X - 0.07, 5.8, 5.94, SLIDE_Z0 + 0.12, SLIDE_Z0 + 0.62, CHROME, "Metal")
for y0, y1 in ((DOOR_Y1 + 0.12, DOOR_Y1 + 0.26), (DOOR_Y0 - 0.2, DOOR_Y0 - 0.08)):
    box("Door Rail", -W - 0.02, -W - 0.13, y0, y1, DOOR_Z0 - 0.1, Z_AFT, GUNMETAL, "Metal")
# the closed right door: its outline, handle and top rail, round the window in the
# wall. The seams stand a hundredth proud of the stripe (outer face W + 0.02), so
# they cut across it like the panel lines they are instead of flickering with it
SEAM_OUT = W + 0.03
for zz in (DOOR_Z0, DOOR_Z1):
    box("Door Seam", W - 0.01, SEAM_OUT, DOOR_Y0, DOOR_Y1, zz - 0.03, zz + 0.03, FRAME)
for yy in (DOOR_Y0, DOOR_Y1):
    box("Door Seam", W - 0.01, SEAM_OUT, yy - 0.03, yy + 0.03, DOOR_Z0, DOOR_Z1, FRAME)
box("Door Handle", W + 0.02, W + 0.09, 5.8, 5.94, DOOR_Z1 - 0.85, DOOR_Z1 - 0.25, CHROME, "Metal")
box("Door Rail", W + 0.02, W + 0.11, DOOR_Y1 + 0.13, DOOR_Y1 + 0.25, DOOR_Z0 - 0.1, Z_AFT, GUNMETAL, "Metal")
# the cockpit doors: outline and handle
for sx in (1, -1):
    box("Door Seam", sx * (W - 0.01), sx * SEAM_OUT, 3.4, SILL, CK_Z0 + 0.25, CK_Z0 + 0.31, FRAME)
    box("Door Handle", sx * (W + 0.02), sx * (W + 0.08), 5.55, 5.67, CK_Z0 - 0.15, CK_Z0 - 0.65, CHROME, "Metal")
# the windscreen's centre post and wipers, and the chin windows
wn = WIND[0]
w_top, w_bot = vlerp(ws[0], ws[1], 0.5), vlerp(ws[2], ws[3], 0.5)
wdir = vunit(vsub(w_bot, w_top))
# (both stand on the recessed glass, their ends in the frame and the lip)
part("Windscreen Post", (math.dist(w_top, w_bot), 0.1, 0.16),
     frame(vadd(vlerp(w_top, w_bot, 0.5), wn, 0.05 - WS_RECESS), wdir, wn), FRAME)
for sx in (1, -1):
    base = vadd(vadd(w_bot, wdir, -0.3), [sx * 1.45, 0, 0])
    tip = vadd(base, vunit(vadd([-sx * 0.45, 0, 0], wdir, -0.9)), 1.5)
    part("Wiper", (math.dist(base, tip), 0.05, 0.06),
         frame(vadd(vlerp(base, tip, 0.5), wn, 0.025 - WS_RECESS), vsub(tip, base), wn), BLACK)
ln = LOWER[0]
l_top, l_bot = vlerp(lw[0], lw[1], 0.5), vlerp(lw[2], lw[3], 0.5)
for sx in (1, -1):
    part("Chin Window", (1.45, 0.06, 1.3), frame(vadd(vadd(vlerp(l_top, l_bot, 0.55), [sx * 1.2, 0, 0]), ln, 0.02),
                                                  (1, 0, 0), ln), GLASS_DARK, "Glass")

# ── Cockpit: a lit panel and two EMPTY seats ────────────────────────────────
group("Cockpit")
box("Cockpit Floor", -3.05, 3.05, 3.2, FLOOR, -8.9, CAB_Z0 - 0.02, INTERIOR, "DiamondPlate")
PANEL_CF = at(0, 5.9, -8.8) * ang(-16, 0, 0)
part("Instrument Panel", (5.5, 1.7, 0.24), PANEL_CF, PANEL)
part("Glare Shield", (5.7, 0.14, 1.0), at(0, 6.84, -8.55) * ang(-4, 0, 0), PANEL)
for x, colour in ((-2.0, SCREEN_GREEN), (-0.95, SCREEN_AMBER), (0.95, SCREEN_GREEN), (2.0, SCREEN_BLUE)):
    part("Display", (0.86, 0.66, 0.04), PANEL_CF * at(x, 0.05, 0.13), colour, "Neon")
# the console between the seats: its top climbs from seat height at the back to
# the panel's bottom edge, so the panel stands on it (its foot is in the floor)
CON_Z0, CON_Z1, CON_Y1 = -8.7, -5.6, 4.55  # its front and back, and its top at the back
_pb = PANEL_CF * [0, -0.85, 0.12]  # the panel's bottom edge, at its back
_slope = (_pb[1] - CON_Y1) / (CON_Z1 - _pb[2])
_top0 = CON_Y1 + (CON_Z1 - CON_Z0) * _slope
CONSOLE_CF = at(0, (_top0 + CON_Y1) / 2, (CON_Z0 + CON_Z1) / 2) * ang(math.degrees(math.atan(_slope)), 0, 0)
_con_len = math.hypot(CON_Z1 - CON_Z0, _top0 - CON_Y1)
part("Console", (1.0, 1.75, _con_len), CONSOLE_CF * at(0, -0.875, 0), PANEL)
part("Console Display", (0.62, 0.04, 0.9), CONSOLE_CF * at(0, 0.02, -0.15), SCREEN_GREEN, "Neon")
for sx in (1, -1):
    x = sx * 1.55
    box("Cockpit Seat", x - 0.75, x + 0.75, FLOOR, 4.92, -5.55, -4.15, CUSHION, "Fabric")  # on the floor
    part("Cockpit Seat", (1.5, 2.9, 0.3), at(x, 6.3, -4.05) * ang(8, 0, 0), CUSHION, "Fabric")
    part("Seat Armour", (0.12, 2.5, 1.05), at(x + sx * 0.82, 5.85, -4.4) * ang(8, 0, 0), OLIVE_DARK)
    for dx in (-0.32, 0.32):
        part("Harness", (0.14, 1.9, 0.04), at(x + dx, 6.35, -4.23) * ang(8, 0, 0), STRAP, "Fabric")
    tube("Cyclic", (x, FLOOR, -6.0), (x, 5.45, -6.2), 0.12, BLACK)
    # (close-up dressing, which a lean build leaves out) the cyclic's grip, a
    # headrest, the collective at the seat's left, raised a little as at a hover,
    # the pedals, their lower edges on the floor, and a headset hung over the
    # seat's back
    part("Cyclic Grip", (0.17, 0.42, 0.2), at(x, 5.62, -6.23) * ang(-6, 0, 0), BLACK, "Rubber", detail=True)
    part("Headrest", (0.95, 0.55, 0.32), at(x, 7.95, -3.83) * ang(8, 0, 0), CUSHION, "Fabric", detail=True)
    cx = x - 0.95
    tube("Collective", (cx, 4.0, -4.55), (cx, 4.62, -5.75), 0.11, BLACK, detail=True)
    part("Collective Grip", (0.2, 0.2, 0.5), at(cx, 4.68, -5.95) * ang(-27, 0, 0), BLACK, "Rubber", detail=True)
    for dx in (-0.36, 0.36):
        part("Pedal", (0.3, 0.5, 0.08), at(x + dx, 3.747, -7.7) * ang(-22, 0, 0), GUNMETAL, "DiamondPlate", detail=True)
    for dx in (-0.575, 0.575):
        part("Headset", (0.2, 0.42, 0.42), at(x + dx, 7.9, -3.86) * ang(8, 0, 0), BLACK, shape="Cylinder", detail=True)
    part("Headset", (1.25, 0.08, 0.14), at(x, 8.3, -3.8) * ang(8, 0, 0), BLACK, detail=True)
# (and dressing too) the overhead console between the seats, its switch panels
# backlit, and the compass on the glare shield
part("Overhead Console", (1.1, 0.34, 2.6), at(0, 9.18, -6.3), PANEL, detail=True)
for z, colour in ((-7.15, SCREEN_AMBER), (-6.45, SCREEN_GREEN), (-5.75, SCREEN_AMBER)):
    part("Overhead Panel", (0.86, 0.03, 0.42), at(0, 9.0, z), colour, "Neon", detail=True)
part("Compass", (0.34, 0.26, 0.26), at(0, 7.04, -8.55), BLACK, detail=True)
part("Compass Face", (0.2, 0.16, 0.03), at(0, 7.04, -8.41), WHITE, "Neon", detail=True)

# ── Cabin: two red canvas troop seats, kit on the walls ─────────────────────
group("Cabin")
# Where the boarders sit (the Seat markers, below), spaced for the previz's
# seated stand-in: its arms reach 1.93 either side of the seat, its torso 1.0,
# and in the cabin its legs run 2.08 forward, shins down to the floor. A real
# avatar's shoulders are a little wider (its arms reach 2.0), so two sitters
# side by side need 3.0 for neither one's arm to reach into the other's torso.
# The door pair is 3.2 apart (DOOR_SEAT_DZ). Inside:
#   * the side seat's two places are 3.0 apart (the stand-in's arm clears its
#     neighbour's torso by 0.075, an avatar's touches it);
#   * so are the rear seat's two, which takes the cabin's whole width: the
#     stand-in's outer arms reach 0.025 into the walls (an avatar's 0.1, still
#     inside the 0.2 wall);
#   * the rear seat stands back on REAR_Z, so its sitters' hands clear the aft
#     door sitter's torso (by 0.8) and their shins clear the side seat's aft
#     sitter's legs (by 0.025); the side seat's forward place is then as far aft
#     as that leaves room for (its outer arm still reaches 0.39 into the
#     bulkhead, where the original's reached 0.415).
SIDE_X, SIDE_Z = W - 1.1, (-1.975, 1.025)  # the side seat's places, facing -X
# the face of the rear seat's canvas backrest, on a frame 0.15 off the rear wall
# (a sitter's head, above it, is 0.125 deeper than its back)
REAR_BACK = REAR_Z - 0.15
REAR_X, REAR_SEAT_Z = (-1.5, 1.5), REAR_BACK - 0.5  # its places, a sitter's back on the canvas, facing -Z
box("Floor", -W + 0.2, W - 0.2, 3.2, FLOOR, CAB_Z0, REAR_Z, INTERIOR, "DiamondPlate")
box("Bulkhead", -W + 0.2, W - 0.2, FLOOR, YT - 0.25, CAB_Z0 - 0.02, CAB_Z0 + 0.09, INTERIOR)
box("Rear Wall", -W + 0.2, W - 0.2, FLOOR, YT - 0.25, REAR_Z, REAR_Z + 0.1, INTERIOR)
box("Ceiling", -(W - RT), W - RT, YT - 0.33, YT - 0.25, CAB_Z0 + 0.09, REAR_Z, PADDING, "Fabric")
# the rear troop seat, across the back wall: a canvas pan on a tube, a canvas backrest
REAR_PAN = REAR_SEAT_Z - 0.6  # the pan's front edge
box("Bench", -3.0, 3.0, 4.28, 4.4, REAR_PAN, REAR_Z, SEAT, "Fabric")
box("Bench Back", -3.0, 3.0, 4.4, 6.9, REAR_BACK, REAR_Z, SEAT, "Fabric")
part("Seat Tube", (6.1, 0.13, 0.13), at(0, 4.33, REAR_PAN), TUBE, "Metal", shape="Cylinder")
tube("Seat Strut", (0.0, FLOOR, REAR_PAN + 0.12), (0.0, 4.3, REAR_PAN + 0.06), 0.1, TUBE)
# the side troop seat, along the right wall, facing the door. Its frame ends at
# the aft sitter's outer hip, short of the rear sitters' shins, and the canvas
# 0.05 inside the frame's tube at both ends
SIDE_Z0, SIDE_Z1 = -3.3, SIDE_Z[1] + 0.975 - 0.05
box("Bench", 2.1, W - 0.25, 4.28, 4.4, SIDE_Z0, SIDE_Z1, SEAT, "Fabric")
box("Bench Back", W - 0.6, W - 0.2, 4.4, 6.9, SIDE_Z0, SIDE_Z1, SEAT, "Fabric")  # (the same, for seats 3 and 4)
zcyl("Seat Tube", 2.1, 4.33, SIDE_Z0 - 0.05, SIDE_Z1 + 0.05, 0.13, TUBE, "Metal")
SIDE_MID = (SIDE_Z[0] + SIDE_Z[1]) / 2
tube("Seat Strut", (2.22, FLOOR, SIDE_MID), (2.16, 4.3, SIDE_MID), 0.1, TUBE)
# seat belts hanging between the places
box("Seat Belt", W - 0.63, W - 0.6, 4.9, 6.85, SIDE_MID - 0.07, SIDE_MID + 0.07, STRAP, "Fabric")
REAR_MID = (REAR_X[0] + REAR_X[1]) / 2
box("Seat Belt", REAR_MID - 0.07, REAR_MID + 0.07, 4.9, 6.85, REAR_BACK - 0.03, REAR_BACK, STRAP, "Fabric")
# quilted padding on the right wall either side of its window
box("Wall Padding", W - 0.27, W - 0.2, 6.95, YT - RT, CAB_Z0 + 0.1, RW_Z0, PADDING, "Fabric")
box("Wall Padding", W - 0.27, W - 0.2, 6.95, YT - RT, RW_Z1, REAR_Z, PADDING, "Fabric")
# a cargo net on the bulkhead, the first-aid box and the extinguisher
QUILT_Z = CAB_Z0 + 0.09  # the bulkhead's face, which the quilting (below) stands 0.05 off
NET_Z = QUILT_Z + 0.05  # the net hangs on the quilting...
for x in (0.1, 1.05, 2.0):
    # ...its upright cords going back to the bulkhead, so a lean build, which has
    # no quilting, still has the net on the wall
    box("Cargo Net", x - 0.04, x + 0.04, 5.15, 8.55, QUILT_Z, NET_Z + 0.04, NET)
for y in (5.35, 6.75, 8.15):
    box("Cargo Net", -0.05, 2.15, y - 0.04, y + 0.04, NET_Z + 0.04, NET_Z + 0.08, NET)
# (Green with a white cross, the first-aid sign anybody may use: the red cross is a protected emblem and has no
# place in a game. The box is large enough to stand round the modeled one, with the strap over its lid, and hides that
# while it is still a red one: Effects/CutsceneHelicopter.)
box("First Aid Kit", -1.8, -0.6, 7.515, 8.435, CAB_Z0 + 0.09, CAB_Z0 + 0.46, FIRST_AID)
box("First Aid Cross", -1.32, -1.08, 7.7, 8.25, CAB_Z0 + 0.46, CAB_Z0 + 0.48, WHITE)
box("First Aid Cross", -1.48, -0.92, 7.86, 8.09, CAB_Z0 + 0.46, CAB_Z0 + 0.48, WHITE)
part("Extinguisher", (1.05, 0.38, 0.38), at(-1.75, FLOOR + 0.525, QUILT_Z + 0.19) * axis_y(), RED, "Metal",
     shape="Cylinder")
part("Cabin Light", (0.12, 0.85, 0.85), at(0, YT - 0.4, 0.2) * axis_y(), NAV_WHITE, "Neon", shape="Cylinder",
     lights=["cabin"])
# Close-up dressing, which a lean build leaves out: what the door shows of the
# cabin. The bulkhead quilted in four padded panels round its kit (the lower one
# on the door side stops short of the forward door sitter's arm, and the other
# lower one short of the arm of Seat 3's sitter beside it, which goes into the
# bulkhead there)
for x0, x1, y0, y1 in ((-2.45, -0.04, 4.9, 6.95), (-3.35, -0.04, 7.03, 9.15), (0.04, 0.85, 4.9, 6.95),
                       (0.04, 3.35, 7.03, 9.15)):
    box("Quilt", x0, x1, y0, y1, QUILT_Z, QUILT_Z + 0.05, PADDING, "Fabric", detail=True)
# three frames across the ceiling
for z in (-2.2, 0.9, 3.4):
    box("Ceiling Frame", -(W - RT) + 0.05, W - RT - 0.05, YT - 0.47, YT - 0.33, z - 0.09, z + 0.09, OLIVE_DARK,
        detail=True)
# a grab rail along the door side, hung under the frames: just inboard of the roof
# edge (any further out it would be inside it), and as high as it goes
zcyl("Grab Rail", -2.85, YT - 0.52, CAB_Z0 + 0.4, REAR_Z - 0.3, 0.1, TUBE, "Metal", detail=True)
# the troop seats' backs hung from the ceiling on straps
for z in (SIDE_Z0 + 0.1, SIDE_MID, SIDE_Z1 - 0.1):
    box("Seat Strap", W - 0.31, W - 0.27, 6.9, YT - 0.33, z - 0.07, z + 0.07, STRAP, "Fabric", detail=True)
for x in (-2.9, 0.0, 2.9):
    box("Seat Strap", x - 0.07, x + 0.07, 6.9, YT - 0.33, REAR_Z - 0.04, REAR_Z, STRAP, "Fabric", detail=True)
# two red night lamps either side of the cabin light
for z in (-1.6, 2.2):
    part("Night Lamp", (0.06, 0.36, 0.36), at(0, YT - 0.36, z) * axis_y(), NAV_RED, "Neon", shape="Cylinder",
         detail=True)
# and the left wall padded aft of the door, as the right one is
box("Wall Padding", -W + 0.2, -W + 0.27, 6.95, YT - RT, DOOR_Z1, REAR_Z, PADDING, "Fabric", detail=True)

# ── The engine cowling ──────────────────────────────────────────────────────
group("Engine")
CW, CY1, RC = 2.6, 11.7, 0.8
C_TOP = plane((0, 1, 0), (0, CY1, 0))
C_SIDE = {1: plane((1, 0, 0), (CW, 0, 0)), -1: plane((-1, 0, 0), (-CW, 0, 0))}
C_FRONT = yz_plane((-4.9, YT), (-4.3, CY1), (0, 0.3, -1))
C_BACK = yz_plane((4.7, YT), (4.0, CY1), (0, 0.3, 1))
ON_ROOF = plane((0, -1, 0), (0, YT, 0))
cf = {}
for sx in (1, -1):
    edge("Cowling", C_TOP, C_SIDE[sx], RC, inset(C_FRONT, RC), inset(C_BACK, RC), OLIVE, shadow=True)
    for key, pl in (("f", C_FRONT), ("b", C_BACK)):
        a0, a1 = edge("Cowling", C_SIDE[sx], pl, RC, ON_ROOF, inset(C_TOP, RC), OLIVE)
        cf[key, sx] = (a0, corner("Cowling", C_TOP, C_SIDE[sx], pl, RC, OLIVE))
for key, pl in (("f", C_FRONT), ("b", C_BACK)):
    edge("Cowling", C_TOP, pl, RC, inset(C_SIDE[-1], RC), inset(C_SIDE[1], RC), OLIVE, shadow=True)
top = [tangent(cf["f", -1][1], C_TOP, RC), tangent(cf["f", 1][1], C_TOP, RC), tangent(cf["b", 1][1], C_TOP, RC),
       tangent(cf["b", -1][1], C_TOP, RC)]
face("Cowling", top, C_TOP, OLIVE, k=1, shadow=True)
for sx in (1, -1):
    pl = C_SIDE[sx]
    face("Cowling", [tangent(cf["f", sx][0], pl, RC), tangent(cf["f", sx][1], pl, RC), tangent(cf["b", sx][1], pl, RC),
                     tangent(cf["b", sx][0], pl, RC)], pl, OLIVE, k=2, fine=True, shadow=True)
for key, pl in (("f", C_FRONT), ("b", C_BACK)):
    face("Cowling", [tangent(cf[key, -1][0], pl, RC), tangent(cf[key, 1][0], pl, RC), tangent(cf[key, 1][1], pl, RC),
                     tangent(cf[key, -1][1], pl, RC)], pl, OLIVE, k=1)
# the engine air intake across the cowling's face, with its grille
fn = C_FRONT[0]
fc = tangent(vlerp(vlerp(cf["f", -1][0], cf["f", 1][0], 0.5), vlerp(cf["f", -1][1], cf["f", 1][1], 0.5), 0.55),
             C_FRONT, RC + 0.01)
fup = vunit(vsub(cf["f", 1][1], cf["f", 1][0]))
part("Intake", (3.3, 1.05, 0.06), frame(fc, (1, 0, 0), fup), BLACK)
part("Intake Grille", (3.24, 0.09, 0.08), frame(vadd(fc, fn, 0.03), (1, 0, 0), fup), GUNMETAL, "Metal")
# an air intake on each of the cowling's flanks: a dark opening, and (close-up
# dressing, which a lean build leaves out) a frame standing 0.04 proud round it,
# so the opening reads as recessed, with three louvres across it
INTAKE_Y, INTAKE_Z = (10.0, 10.75), (-2.9, -1.1)
for sx in (1, -1):
    xo = sx * (CW + 0.01)
    box("Side Grille", xo, xo - sx * 0.05, INTAKE_Y[0], INTAKE_Y[1], INTAKE_Z[0], INTAKE_Z[1], BLACK)
    (y0, y1), (z0, z1), rim = INTAKE_Y, INTAKE_Z, 0.08
    for frame_y, frame_z in (((y1, y1 + rim), (z0 - rim, z1 + rim)), ((y0 - rim, y0), (z0 - rim, z1 + rim)),
                             ((y0, y1), (z0 - rim, z0)), ((y0, y1), (z1, z1 + rim))):
        box("Intake Frame", sx * (CW - 0.01), sx * (CW + 0.04), *frame_y, *frame_z, FRAME, detail=True)
    for k in range(3):
        yc = y0 + (y1 - y0) * (k + 0.5) / 3
        part("Louvre", (0.025, 0.06, z1 - z0), at(sx * (CW + 0.005), yc, (z0 + z1) / 2) * ang(0, 0, sx * 35), GUNMETAL,
             "Metal", detail=True)
# the transmission fairing round the mast, the mast and the fixed swashplate
part("Transmission Fairing", (2.3, 0.9, 2.5), at(0, CY1, 0.4), OLIVE, shape="Ellipsoid", shadow=True)
part("Mast", (1.5, 0.52, 0.52), at(0, 12.65, 0.4) * axis_y(), STEEL, "Metal", shape="Cylinder")
part("Swashplate", (0.16, 1.5, 1.5), at(0, 12.42, 0.4) * axis_y(), GUNMETAL, "Metal", shape="Cylinder")
# three servo rods from the fairing up to the fixed swashplate
for bearing in (30, 150, 270):
    rod_x, rod_z = 0.62 * math.cos(math.radians(bearing)), 0.4 + 0.62 * math.sin(math.radians(bearing))
    tube("Servo", (rod_x, 11.95, rod_z), (rod_x, 12.36, rod_z), 0.12, STEEL, detail=True)
# the exhausts, out of the cowling's back and canted up and out
for sx in (1, -1):
    p0, p1 = (sx * 0.95, 10.45, 3.7), (sx * 1.3, 11.35, 5.15)
    tube("Exhaust", p0, p1, 0.78, GUNMETAL, "CorrodedMetal")
    d = vunit(vsub(p1, p0))
    tube("Exhaust Soot", vadd(p1, d, -0.06), vadd(p1, d, 0.02), 0.56, SOOT, "SmoothPlastic")
    # (dressing) a collar where the pipe leaves the cowling's back
    out = vadd(p0, d, (C_BACK[1] - vdot(C_BACK[0], p0)) / vdot(C_BACK[0], d))
    tube("Exhaust Collar", vadd(out, d, -0.06), vadd(out, d, 0.06), 0.92, GUNMETAL, detail=True)
# the anti-collision beacon, on the cowling's back where the original had it
_tb = meet(inset(C_TOP, RC), inset(C_BACK, RC), xcut(0))
_ty = _tb[1] + math.sqrt(max(RC * RC - (3.6 - _tb[2]) ** 2, 0.0)) if 3.6 > _tb[2] else CY1
part("Anti-Collision Light", (0.42, 0.42, 0.42), at(0, _ty + 0.17, 3.6), NAV_RED, "Neon", shape="Ball",
     lights=["collision"])

# ── The tail: a dorsal fairing onto a stepped boom, fin, stabiliser ─────────
group("Tail")
# pitched nose-up so that over the cabin it stays above the roof (its belly would
# otherwise hang into the cabin over the rear seat) and aft it lands on the boom
DORSAL = at(0, 10.0, 7.6) * ang(4.8, 0, 0)
DORSAL_HALF = (2.1, 0.9, 4.9)
part("Dorsal Fairing", tuple(2 * v for v in DORSAL_HALF), DORSAL, OLIVE, shape="Ellipsoid", shadow=True)
# (dressing) soot on the fairing aft of each exhaust: a thin streak centred on
# its skin, so it stands a few hundredths proud there and its tapering edges
# dip under the curve
for sx in (1, -1):
    lx, lz = sx * 1.3, -1.25  # on the fairing, in its own frame
    a, b, c = DORSAL_HALF
    ly = b * math.sqrt(1 - (lx / a) ** 2 - (lz / c) ** 2)
    skin = DORSAL * [lx, ly, lz]
    normal = vunit(DORSAL.axis([lx / (a * a), ly / (b * b), lz / (c * c)]))
    part("Exhaust Stain", (0.42, 0.07, 1.7), frame(skin, vcross(normal, (0, 0, 1)), normal), SOOT, shape="Ellipsoid",
         detail=True)
for z0, z1 in zip(BOOM_CUTS, BOOM_CUTS[1:]):
    _, _, r, yc = boom_seg(z0)
    zcyl("Tail Boom", 0, yc, z0, z1, 2 * r, OLIVE, shadow=True)
# a darker band over each step aft of the tail cone, 0.03 proud of the wider
# segment: the riveted joints between the boom's sections
for z in BOOM_CUTS[2:-1]:
    r = max(boom_seg(z - 0.01)[2], boom_seg(z)[2])
    zcyl("Boom Joint", 0, boom_y(z), z - 0.06, z + 0.06, 2 * (r + 0.03), OLIVE_DARK)
SHAFT0 = (0, boom_y(11.0) + boom_r(11.0) - 0.08, 11.0)  # the drive shaft cover's axis, from here...
SHAFT1 = (0, boom_y(21.0) + boom_r(18.6) - 0.08, 21.0)  # ...to here
tube("Drive Shaft Cover", SHAFT0, SHAFT1, 0.44, OLIVE_LIGHT, "SmoothPlastic")
# black and yellow bands ahead of the tail rotor
for i, colour in enumerate((YELLOW, BLACK, YELLOW)):
    z0 = 18.95 + 0.45 * i
    zcyl("Warning Band", 0, boom_y(z0 + 0.225), z0, z0 + 0.45, 2 * boom_r(18.6) + 0.05, colour)
# the fin: swept, its leading edge rounded, the gearbox fairing on top. In section
# an airfoil: full thickness (0.4) for the front 60% of its chord, then a thinner
# trailing part (0.24), a shade darker, behind a hinge line. Its trailing edge is
# where it was: it is the end of the airframe's footprint (z 25.78)
FIN_LE0, FIN_LE1 = (21.1, boom_y(21.1) + boom_r(20.6) - 0.15), (23.55, 13.55)
FIN_TE0, FIN_TE1 = (BOOM_END + 0.1, boom_y(BOOM_END) + 0.15), (25.75, 13.55)
FIN_SPLIT = 0.6
le0, te0, te1, le1 = ([0.0, p[1], p[0]] for p in (FIN_LE0, FIN_TE0, FIN_TE1, FIN_LE1))
split0, split1 = vlerp(le0, te0, FIN_SPLIT), vlerp(le1, te1, FIN_SPLIT)


def fin_section(pts, thick, colour):
    """A part of the fin as thick as `thick`, centred on x = 0."""
    face("Tail Fin", [[thick / 2, p[1], p[2]] for p in pts], plane((1, 0, 0), (thick / 2, 0, 0)), colour, thick=thick,
         k=3, grow=0.05, fine=True, shadow=True)


fin_section([le0, split0, split1, le1], 0.4, OLIVE)
fin_section([split0, te0, te1, split1], 0.24, OLIVE_SHADE)
# (dressing) the hinge line, on both faces just aft of the step
along_split = vunit(vsub(split1, split0))
aft = vcross((1, 0, 0), along_split)
for sx in (1, -1):
    part("Fin Hinge", (math.dist(split0, split1), 0.06, 0.08),
         frame(vadd(vadd(vlerp(split0, split1, 0.5), aft, 0.09), (sx * 0.15, 0, 0)), along_split, (sx, 0, 0)), FRAME,
         detail=True)
tube("Fin Leading Edge", (0, FIN_LE0[1], FIN_LE0[0]), (0, FIN_LE1[1], FIN_LE1[0]), 0.5, OLIVE, "SmoothPlastic")
tube("Fin Cap", (0, FIN_LE1[1], FIN_LE1[0] - 0.05), (0, FIN_TE1[1], FIN_TE1[0]), 0.42, OLIVE_DARK, "SmoothPlastic")
# the tail rotor's gearbox: its drum stands out of the fin's left face into the
# hub, under a fairing that bulges a little either side of the fin, painted like
# it (a darker one reads as a dark disc on the right face)
part("Gearbox Fairing", (0.66, 1.05, 2.1), at(0, 12.25, 24.15), OLIVE, shape="Ellipsoid")
part("Tail Gearbox", (0.5, 0.92, 0.92), at(-0.2, 12.2, 24.0), GUNMETAL, "Metal", shape="Cylinder")
# and the intermediate gearbox, a hump where the drive shaft turns up the fin
part("Intermediate Gearbox", (0.62, 0.6, 1.3), at(0, boom_y(21.0) + boom_r(20.6) - 0.02, 20.95) * ang(-12, 0, 0),
     OLIVE_DARK, shape="Ellipsoid")
for sx in (1, -1):
    # (on the fin's trailing part, stopping short of the fairing)
    box("Formation Light", sx * 0.11, sx * 0.15, 10.4, 11.6, 24.45, 24.6, FORMATION, "Neon")
# the stabiliser, with end plates carrying the navigation lights
STAB_Z, STAB_Y = 17.6, boom_y(17.6)
part("Stabilizer", (6.8, 0.22, 1.35), at(0, STAB_Y, STAB_Z), OLIVE, shadow=True)
for sx in (1, -1):
    part("End Plate", (0.1, 1.3, 1.45), at(sx * 3.45, STAB_Y + 0.12, STAB_Z + 0.05) * ang(-10, 0, 0), OLIVE_DARK)
    ball("Nav Light", (sx * 3.52, STAB_Y, STAB_Z - 0.72), 0.32, NAV_GREEN if sx > 0 else NAV_RED, "Neon",
         lights=["navgreen" if sx > 0 else "navred"])
# under the tail: a ventral fin and the tail skid
part("Ventral Fin", (0.24, 1.6, 1.1), at(0, boom_y(24.0) - boom_r(24.0) - 0.45, 24.15) * ang(-30, 0, 0), OLIVE_DARK)
tube("Tail Skid", (0, boom_y(24.0) - boom_r(24.0) - 1.05, 24.5), (0, boom_y(24.0) - boom_r(24.0) - 1.15, 25.25),
     0.14, STEEL)
ball("Tail Light", (0, boom_y(BOOM_END), BOOM_END + 0.12), 0.3, NAV_WHITE, "Neon", lights=["tail"])

# ── Markings, formation lights, antennas ────────────────────────────────────
group("Markings")
STRIPE_Y0, STRIPE_Y1 = 4.35, 4.75
for sx in (1, -1):
    # (on the left it stops a hair short of the door, not flush with the wall's edge there)
    side_box("Stripe", sx, Z_CR, Z_AFT if sx > 0 else DOOR_Z0 - 0.01, STRIPE_Y0, STRIPE_Y1, AMBER, thick=0.04, out=0.02)
    # on round the nose's flank, as far as its rounded front edge
    ns = NOSE_SIDE[sx]
    front = on_line_at_y(tangent(NOSE_TOP[sx], ns, RT), tangent(NOSE_EDGE_BOT[sx], ns, RT), STRIPE_Y1)
    a = vadd([sx * W, (STRIPE_Y0 + STRIPE_Y1) / 2, Z_CR], ns[0], 0.02)
    b = vadd([front[0], (STRIPE_Y0 + STRIPE_Y1) / 2, front[2]], ns[0], 0.02)
    part("Stripe", (math.dist(a, b) - 0.1, STRIPE_Y1 - STRIPE_Y0, 0.04), frame(vlerp(a, b, 0.5), vsub(b, a), (0, 1, 0)),
         AMBER)
# (and on the slid door from its leading edge: the stripe never crosses the opening)
box("Stripe", SLIDE_X - 0.11, SLIDE_X - 0.07, STRIPE_Y0, STRIPE_Y1, SLIDE_Z0, Z_AFT, AMBER)
# a life ring on each door, the sign of rescue that belongs to nobody (the red cross is a protected emblem): centred on
# the closed right one and on the slid left one. A plate, and on it a dark disc, an orange one, two white bands across
# that, and the same again smaller for the hole, each 0.02 in front of the last. The bands stand on the slant and the
# hole has a dark edge: upright, or without the edge, there is a cross in it from far away.
# The plate goes a hair into the skin and is larger than the square painted on the modeled hull and door, so that it
# covers that whole while there is still a red cross on it (Effects/CutsceneHelicopter).
RING_Y, RING_R = 5.8, 0.62
for skin, front, sx in ((W, W + 0.06, 1), (SLIDE_X + 0.03, SLIDE_X - 0.11, -1)):
    zc = DOOR_ZC if sx > 0 else SLIDE_ZC
    box("Life Ring Plate", skin - sx * 0.01, front, RING_Y - 0.84, RING_Y + 0.84, zc - 0.84, zc + 0.84, WHITE)
    for layer, name, r, color in ((1, "Life Ring Edge", RING_R + 0.045, FRAME), (2, "Life Ring", RING_R, RESCUE),
                                  (4, "Life Ring Edge", 0.415, FRAME), (5, "Life Ring Hole", 0.37, WHITE)):
        part(name, (0.02 * layer, 2 * r, 2 * r), at(front + sx * 0.01 * layer, RING_Y, zc), color, shape="Cylinder")
    for tilt in (45, -45):
        part("Life Ring Band", (0.06, 2 * RING_R - 0.03, 0.24), at(front + sx * 0.03, RING_Y, zc) * ang(tilt, 0, 0), WHITE)
# lettering, as SurfaceGui text: RESCUE along each side of the tail cone, the
# tail number on the right face of the fin's front, full-thickness part (clear of
# its leading edge and of the step down to its trailing part); on the left, the
# door side, it would sit inside the tail rotor's sweep, behind its blur disc and
# its blades. Each is on an invisible plate a couple of hundredths proud of the
# skin, on the plate's side face that looks outward, so it stands upright (the
# plate's +Y) and reads left to right from outside
kit.label("rescueright", "Right", "RESCUE", WHITE)
kit.label("rescueleft", "Left", "RESCUE", WHITE)
kit.label("numberright", "Right", "FL-205", WHITE)


def lettering(key, normal, centre, length, height):
    """The plate carrying label `key` on the skin at `centre`, whose plane
    looks out along the level `normal`; `length` across and `height` tall."""
    n = vunit(normal)
    xdir = n if kit.labels[key]["face"] == "Right" else [-v for v in n]
    return part("Lettering", (0.02, height, length), frame(vadd(centre, n, 0.02), xdir, (0, 1, 0)), WHITE,
                transparency=1.0, labels=[key], detail=True)


for sx in (1, -1):
    pl = TC_SIDE[sx]
    zc, yc = 7.0, 7.15
    lettering("rescueright" if sx > 0 else "rescueleft", pl[0], ((pl[1] - pl[0][2] * zc) / pl[0][0], yc, zc), 3.4, 0.95)
lettering("numberright", (1, 0, 0), (0.2, 10.1, 22.79), 1.7, 0.55)
# formation lights: dim green strips that draw the airframe at night
for sx in (1, -1):
    # over the cabin doors, 0.2 in from each end
    side_box("Formation Light", sx, DOOR_Z0 + 0.2, DOOR_Z1 - 0.2, 8.64, 8.78, FORMATION, "Neon", thick=0.04, out=0.03)
    # along the boom: kept on the one segment it lies on, at that segment's
    # radius, so it stands proud of the skin along all its length
    z0, z1, r, yc = boom_seg(15.6)
    box("Formation Light", sx * (r - 0.02), sx * (r + 0.02), yc - 0.07, yc + 0.07, z0 + 0.1, z1 - 0.1, FORMATION,
        "Neon")
# and along the spine, for the airframe's outline from above at night: down the
# middle of the cowling's top, and along the drive shaft cover's top (in two,
# either side of the antenna standing on it)
box("Formation Light", -0.05, 0.05, CY1, CY1 + 0.03, -3.0, 3.0, FORMATION, "Neon")
for z0, z1 in ((12.0, 15.15), (16.05, 20.0)):
    ends = [vadd(vlerp(SHAFT0, SHAFT1, (z - SHAFT0[2]) / (SHAFT1[2] - SHAFT0[2])), (0, 1, 0), 0.23) for z in (z0, z1)]
    part("Formation Light", (math.dist(*ends), 0.04, 0.1), frame(vlerp(ends[0], ends[1], 0.5), vsub(ends[1], ends[0]),
                                                                  (0, 1, 0)), FORMATION, "Neon")
# and a step strip along the open door's sill, below the door rail
box("Step Strip", -W + 0.01, -W - 0.04, 3.08, 3.18, DOOR_Z0 + 0.15, DOOR_Z1 - 0.15, FORMATION, "Neon")
# the loading light, under the lintel over the middle of the door and turned 10
# degrees outboard, its wide cone taking in both sitters' heads as well as their
# laps. Its inboard top edge is in the lintel, it stops short of the door rail
# above it, and its outer face stays inside x = -3.8 (the slid door's handle sets
# the airframe's footprint there, at -3.82)
DOOR_LAMP = at(-3.68, 8.37, DOOR_ZC) * ang(0, 0, -10)
part("Door Light", (0.2, 0.16, 0.5), DOOR_LAMP, GUNMETAL, "Metal", lights=["door"])
part("Door Light Lens", (0.18, 0.03, 0.44), DOOR_LAMP * at(0, -0.095, 0), LENS, "Neon")
part("Antenna", (0.06, 0.75, 0.55), at(0, boom_y(15.6) + boom_r(14.6) + 0.33, 15.6) * ang(-18, 0, 0), GUNMETAL)
# the wire cutter over the windscreen
part("Wire Cutter", (0.08, 0.75, 1.1), at(0, YT + 0.3, J_WTOP[2] + 0.55) * ang(-30, 0, 0), GUNMETAL, "Metal")
# pitot tubes on the nose
for sx in (1, -1):
    lip, out = vadd(NOSE_TOP[sx], [-sx * 1.1, 0, 0]), vunit(vadd(WIND[0], LOWER[0]))
    tube("Pitot", vadd(lip, out, RT - 0.05), vadd(vadd(lip, out, RT), [0, 0.05, -0.85]), 0.08, CHROME)

# ── Skids ───────────────────────────────────────────────────────────────────
group("Skids")
SKID_X = 3.45
for sx in (1, -1):
    x = sx * SKID_X
    zcyl("Skid", x, 0.225, -8.0, 6.2, 0.45, GUNMETAL, "Metal", shadow=True)
    tube("Skid Tip", (x, 0.21, -7.85), (x, 0.95, -9.45), 0.45, GUNMETAL)  # its tilted end stays above y = 0
    # the bend rounded, both ends capped, and a wear shoe along the underside
    # (from y = 0 up: the skids are the model's bottom, and stay so)
    ball("Skid Elbow", (x, 0.225, -7.9), 0.45, GUNMETAL, "Metal")
    for end in ((x, 0.95, -9.45), (x, 0.225, 6.2)):
        ball("Skid Cap", end, 0.45, GUNMETAL, "Metal")
    box("Skid Shoe", x - 0.1, x + 0.1, 0.0, 0.06, -8.0, 6.2, GUNMETAL, "Metal", detail=True)
    leg_top, leg_foot = (sx * 2.12, YB + 0.08), (x, 0.4)
    for z in (-4.4, 2.6):
        tube("Cross Tube", (leg_top[0], leg_top[1], z), (leg_foot[0], leg_foot[1], z), 0.36, GUNMETAL)
    # a step bolted to the front leg, for climbing into the cockpit
    t = (leg_top[1] - 1.3) / (leg_top[1] - leg_foot[1])
    leg_x = leg_top[0] + (leg_foot[0] - leg_top[0]) * t
    box("Skid Step", leg_x, leg_x + sx * 0.6, 1.22, 1.3, -4.68, -4.12, GUNMETAL, "DiamondPlate")
for z in (-4.4, 2.6):
    part("Cross Tube", (4.6, 0.36, 0.36), at(0, YB - 0.05, z), GUNMETAL, "Metal", shape="Cylinder")

# ── Under the belly: a second beacon, the cargo hook, antennas, a wire cutter ─
group("Belly")
# the lower anti-collision beacon, aft on the belly: a red lamp with no light of
# its own, under the dark airframe. It shares the cowling's name, so whatever
# blinks every lamp of that name blinks it too, and comes after it, so a search
# for the name still finds the cowling's first
part("Anti-Collision Light", (0.36, 0.36, 0.36), at(0, YB - 0.1, 3.9), NAV_RED, shape="Ball")
# the cargo hook under the mast, slung in its frame
box("Hook Frame", -0.55, 0.55, YB - 0.22, YB, -0.15, 0.95, GUNMETAL, "Metal", detail=True)
part("Cargo Hook", (0.5, 0.16, 0.16), at(0, YB - 0.5, 0.4) * axis_y(), STEEL, "Metal", shape="Cylinder", detail=True)
part("Hook Keeper", (0.14, 0.3, 0.42), at(0, YB - 0.78, 0.48), STEEL, "Metal", detail=True)
# two blade antennas, and the lower wire cutter ahead of the front cross tube
for x, z, h in ((-1.2, -2.2, 0.62), (1.2, 1.9, 0.5)):
    part("Antenna", (0.05, h, 0.42), at(x, YB - h / 2 + 0.02, z) * ang(14, 0, 0), GUNMETAL, detail=True)
part("Wire Cutter", (0.08, 0.7, 1.0), at(0, YB - 0.3, -7.2) * ang(32, 0, 0), GUNMETAL, "Metal", detail=True)

# ── The searchlight under the chin ──────────────────────────────────────────
group("Searchlight")
CHIN_Y = meet(CHIN, xcut(0), zcut(-9.95))[1]
part("Searchlight Mount", (CHIN_Y - 2.8, 0.42, 0.42), at(0, (CHIN_Y + 2.8) / 2, -9.95) * axis_y(), GUNMETAL,
     "Metal", shape="Cylinder")
housing = at(0, 2.45, -9.95) * ang(-25, 0, 0) * axis_z()
part("Searchlight Housing", (1.1, 1.0, 1.0), housing, GUNMETAL, "Metal", shape="Cylinder", shadow=True)
part("Searchlight", (0.08, 0.88, 0.88), housing * at(0.56, 0, 0), LENS, "Glass", shape="Cylinder", lamp=True,
     lights=["search"])

# ── The main rotor: a child model spinning about its pivot's Y axis ────────
ROTOR = at(0, 13.6, 0.4)
BLADE_LEN = 19.0
kit.submodel("Main Rotor", ROTOR, "Main Rotor Hub")
group("Main rotor")
# the hub: a core on the mast, a yoke of two crossed arms the grips turn on, and
# the mast nut with its cap on top (whose top, 14.44, stays under the tail
# rotor's tip: the model's top)
part("Main Rotor Hub", (0.5, 1.05, 1.05), ROTOR * axis_y(), STEEL, "Metal", shape="Cylinder", parent="Main Rotor")
for k in range(2):
    part("Yoke", (2.3, 0.32, 0.6), ROTOR * ang(0, 45 + 90 * k, 0), GUNMETAL, "Metal", parent="Main Rotor")
part("Mast Nut", (0.34, 0.66, 0.66), ROTOR * at(0, 0.42, 0) * axis_y(), STEEL, "Metal", shape="Cylinder",
     parent="Main Rotor")
part("Hub Cap", (0.5, 0.36, 0.5), ROTOR * at(0, 0.66, 0), GUNMETAL, "Metal", shape="Ellipsoid", parent="Main Rotor")
# the rotating swashplate, just over the fixed one, and the link that turns it.
# The ring is the rotor's lowest part (12.51): the last shot's camera, beside the
# door, has to stay 1.5 under all of it (CutsceneController.resolveParts)
SWASH_Y = 12.58 - ROTOR.p[1]
part("Swashplate Ring", (0.14, 1.3, 1.3), ROTOR * at(0, SWASH_Y, 0) * axis_y(), STEEL, "Metal", shape="Cylinder",
     parent="Main Rotor")
tube("Drive Link", ROTOR * [0.18, SWASH_Y + 0.07, 0.52], ROTOR * [0.2, -0.3, 0.34], 0.1, STEEL, parent="Main Rotor",
     detail=True)
TIP = 0.7 + BLADE_LEN
for k in range(4):
    arm = ROTOR * ang(0, 45 + 90 * k, 0)
    pitch = ang(4, 0, 0)
    part("Blade Grip", (1.3, 0.44, 0.44), arm * at(1.2, 0, 0), STEEL, "Metal", shape="Cylinder", parent="Main Rotor")
    # a pitch horn off each grip's leading side, its link down to the rotating ring
    part("Pitch Horn", (0.16, 0.14, 0.46), arm * at(0.9, -0.08, -0.36), GUNMETAL, "Metal", parent="Main Rotor")
    tube("Pitch Link", arm * [0.58, SWASH_Y + 0.07, -0.56], arm * [0.9, -0.14, -0.56], 0.1, STEEL, parent="Main Rotor")
    part("Blade Root", (1.2, 0.16, 0.7), arm * at(2.4, 0, 0) * pitch, BLADE, parent="Main Rotor")
    part("Rotor Blade", (TIP - 0.75 - 3.0, 0.12, 1.05), arm * at((3.0 + TIP - 0.75) / 2, 0, 0) * pitch, BLADE,
         shadow=True, parent="Main Rotor")
    part("Blade Tip", (0.75, 0.13, 1.06), arm * at(TIP - 0.375, 0, 0) * pitch, AMBER, parent="Main Rotor")
part("Rotor Blur", (2 * TIP, 0.06, 2 * TIP), ROTOR, (40, 40, 42), shape="Ellipsoid", transparency=1.0,
     parent="Main Rotor")

# ── The tail rotor: a child model whose pivot's Y axis points across ───────
TAIL = at(-0.62, 12.2, 24.0) * ang(0, 0, 90)
kit.submodel("Tail Rotor", TAIL, "Tail Rotor Hub")
group("Tail rotor")
part("Tail Rotor Hub", (0.5, 0.62, 0.62), TAIL * axis_y(), STEEL, "Metal", shape="Cylinder", parent="Tail Rotor")
# the pitch-change plate, and a cap on the hub's outboard face
part("Pitch Plate", (0.06, 0.95, 0.95), TAIL * at(0, 0.36, 0) * axis_y(), GUNMETAL, "Metal", shape="Cylinder",
     parent="Tail Rotor")
part("Tail Rotor Cap", (0.34, 0.4, 0.4), TAIL * at(0, 0.5, 0) * axis_y(), STEEL, "Metal", shape="Cylinder",
     parent="Tail Rotor")
# four blades, each pitched 14 degrees about its own span, with a red band and a
# white tip. The tips end exactly 2.4 out: with them the model's top and its
# tail, the bounding box the camera follows (the pitch turns about the span, so
# it never reaches past that)
TR_IN, TR_BAND, TR_TIP, TR_OUT = 0.3, 1.72, 1.98, 2.4
for k in range(4):
    spoke = TAIL * at(0, 0.18, 0) * ang(0, 90 * k, 0)  # its local Z runs out along the blade
    pitch = ang(0, 0, 14)
    part("Tail Rotor Blade", (0.42, 0.07, TR_BAND - TR_IN), spoke * at(0, 0, (TR_IN + TR_BAND) / 2) * pitch, BLADE,
         parent="Tail Rotor")
    part("Tail Rotor Band", (0.43, 0.08, TR_TIP - TR_BAND), spoke * at(0, 0, (TR_BAND + TR_TIP) / 2) * pitch, RED,
         parent="Tail Rotor")
    part("Tail Rotor Tip", (0.43, 0.08, TR_OUT - TR_TIP), spoke * at(0, 0, (TR_TIP + TR_OUT) / 2) * pitch, WHITE,
         parent="Tail Rotor")
# its blur, built invisible like the main rotor's, as wide as the tips reach
part("Tail Rotor Blur", (2 * TR_OUT, 0.05, 2 * TR_OUT), TAIL * at(0, 0.18, 0), (40, 40, 42), shape="Ellipsoid",
     transparency=1.0, parent="Tail Rotor")

# ── Markers for the cutscene ────────────────────────────────────────────────
group("Markers")
part("Door", (2.0, 0.2, 2.0), at(-W - 1.0, 3.4, DOOR_ZC), WHITE, transparency=1.0)
part("Cabin", (6.4, 4.8, CAB_Z1 - CAB_Z0 - 1.6), at(0, 6.0, (CAB_Z0 + CAB_Z1) / 2 - 0.4), WHITE, transparency=1.0)
# where the original model's nose was: scripts/cutscene_previz.py tells which
# way the helicopter faces on screen from this point's offset from its centre
part("Nose", (1.0, 1.0, 1.0), at(0, 5.8, -8.3), WHITE, transparency=1.0)
# Where the people boarding sit: thin plates whose tops are the seats and whose
# fronts face the way the sitter does. 1 and 2 are on the open door's sill with
# their legs out over the side; 3 to 6 are on the two benches inside (spaced as
# the Cabin group explains).
SEATS = (
    (-W + 0.55, 3.5, DOOR_ZC - DOOR_SEAT_DZ, 90),  # 1: the door, forward
    (-W + 0.55, 3.5, DOOR_ZC + DOOR_SEAT_DZ, 90),  # 2: the door, aft
    (SIDE_X, 4.4, SIDE_Z[0], 90),  # 3: the side bench, forward
    (SIDE_X, 4.4, SIDE_Z[1], 90),  # 4: the side bench, aft
    (REAR_X[0], 4.4, REAR_SEAT_Z, 0),  # 5: the rear bench, left
    (REAR_X[1], 4.4, REAR_SEAT_Z, 0),  # 6: the rear bench, right
)
for number, (sx_, sy_, sz_, yaw) in enumerate(SEATS, 1):
    part("Seat %d" % number, (1.0, 0.2, 1.0), at(sx_, sy_ - 0.1, sz_) * ang(0, yaw, 0), WHITE, transparency=1.0)

# ── The seat ───────────────────────────────────────────────────────────────
# The invisible plate it stands on, exactly the original's, so the pivot and the
# bounding box the cutscene camera follows do not move.
group("Seat")
SEAT_Z = -0.6
part("Base", (7.2, 0.2, 18.0), at(0, 0.1, SEAT_Z), (90, 90, 90), transparency=1.0, base=True)

DOC = """\tHelicopterModel — the Campaign escape helicopter, as built when nobody has
\tsupplied one.

\tA military utility helicopter in olive drab over a darker belly, with an
\tamber stripe and a life ring on its doors. The airframe is a rounded hull:
\tthe cabin's long edges are cylinders, and the nose, the tail cone and the
\tengine cowling are flat panels with rounded edges between them, so the
\tcabin's cross-section flows into a raked windscreen and a tail cone that
\ttapers onto a stepped boom. The left cabin door is slid back onto two red
\tcanvas troop seats; behind the windscreen the instrument panel is lit and
\tboth cockpit seats are EMPTY (the only people aboard are the players' own
\tavatars). A searchlight hangs under the chin, a loading light over the open
\tdoor, and dim green formation lights draw the airframe at night. RESCUE and
\tthe tail number are lettered on the tail (SurfaceGui text).

\tGenerated by scripts/helicopter_model.py, which also renders the previews.
\tChange the geometry THERE and regenerate. A model saved as
\tReplicatedStorage > Assets > Objectives > Helicopter always wins over this one.

\t── THE NAMES OTHER CODE RELIES ON ─────────────────────────────────────────
\t  Base         the invisible plate under the skids: the PrimaryPart, and the
\t               pivot (its PivotOffset puts the pivot on the ground under the
\t               main rotor). The nose points down the pivot's -Z, so
\t               CFrame.lookAt(from, to) flies it nose first.
\t  Main Rotor   a child Model. Spin it about its OWN pivot's Y axis:
\t               rotor:PivotTo(rotor:GetPivot() * CFrame.Angles(0, step, 0)).
\t               Its "Rotor Blur" disc is built invisible; set its Transparency
\t               to about 0.8 while the blades turn fast.
\t  Tail Rotor   a child Model, spun the same way about its own pivot's Y axis
\t               (that axis points across the tail, not up). Its "Tail Rotor
\t               Blur" disc is built invisible too, for the same use
\t  Searchlight  the lens under the chin, holding a SpotLight on its Right face
\t               aimed forward and down, built DISABLED. "Searchlight Housing"
\t               is the cylinder it sits on, turned with it
\t  Door         an invisible plate just outside the open left door, level
\t               with the cabin floor: where somebody boarding steps up to
\t  Cabin        an invisible box filling the cabin, where the boarded ride
\t  Seat 1 to 6  invisible plates, the top of each a seat and its front the way
\t               the sitter faces. 1 and 2 are on the open door's sill, legs
\t               out over the side, 3.2 apart; the rest are the troop seats
\t               inside. The cutscene fills the inside first and the door last
\t  Nose         an invisible plate where the nose's middle is; the cutscene
\t               preview (scripts/cutscene_previz.py) reads it
\t  Anti-Collision Light  a red lamp on the cowling; its PointLight is built
\t               disabled so a cutscene can blink it. A second, under the belly,
\t               has no light and is built dark (SmoothPlastic); it comes second
\t               in the model, so a search for the name finds the cowling's
\tThe navigation lights, the tail light, the cabin light and the loading light
\tover the open door are built ON; the cockpit has no light of its own.

\t── WHAT IT IS ─────────────────────────────────────────────────────────────
\t{count} parts ({lean} in a lean build), {length} studs from nose to tail,
\t{height} studs to the rotor hub, {span} studs across the rotor. Everything
\tis anchored, nothing collides and nothing can be hit by a ray: it is flown
\tby PivotTo in a cutscene, never stood on or shot. The cockpit and cabin
\twindows are glass at 0.6 transparency with a 0.3 Reflectance, so what is
\tbehind them shows.

\tNothing runs at require time. build() returns a fresh, unparented Model;
\tbuild(true) a lean one, without the close-up dressing (the rows flagged
\t"detail": cockpit and cabin fittings, the cargo hook and its like), for a
\tsmall screen. Both have the same lights, the same size and every part
\tnamed above."""

CONSTANTS = """--[[ The searchlight: a cold white pencil beam, the one hard light in the
     scene. Range is capped at 60 by Roblox. As strong as it can be without
     burning out what it finds: at 8 a real picture showed whoever wore white,
     the mast and the wall behind them as blank paper. By day the film turns it
     down (CutsceneNight.search). ]]
HelicopterModel.SearchColor = rgb(235, 242, 255)
HelicopterModel.SearchRange = 60
HelicopterModel.SearchAngle = 28
HelicopterModel.SearchBrightness = 2
"""


def luau(path):
    x0, x1, y0, y1, z0, z1 = kit.bounds()
    # A lean build has the full one's lights and size: no detail row may carry a
    # light or reach past the rest
    lean = Kit()
    lean.parts = [r for r in kit.parts if not r.get("detail")]
    assert not any(r.get("lights") for r in kit.parts if r.get("detail")), "a detail row carries a light"
    assert lean.bounds(include_base=True) == kit.bounds(include_base=True), "a detail row sets the model's size"
    doc = DOC.format(
        count=len(kit.parts),
        lean=len(lean.parts),
        length="%.1f" % (z1 - z0),
        height="%.1f" % ROTOR.p[1],
        span="%.1f" % (2 * TIP),
    )
    emit_luau(
        kit,
        path,
        module="HelicopterModel",
        model_name="Helicopter",
        doc=doc,
        constants=CONSTANTS,
        pivot=at(0, -0.1, -SEAT_Z),
    )
    print("wrote %s: %d parts, %.1f long, rotor span %.1f" % (path, len(kit.parts), z1 - z0, 2 * TIP))


# The preview sheet: the four original views, then the angles the cutscene
# actually uses. "BOARDING" is CutsceneTimeline.camera's Boarding shot in the
# model's own frame (13 left of and 9 behind the ground under the Door marker,
# (-W - 1, 0, DOOR_ZC), looking at it), so it follows the door.
VIEWS = [
    (False, (-27.0, 11.0, -24.0), (0.0, 6.5, 2.0), 48, "THE RIDE OUT  -  door open"),
    (True, (-30.0, 12.0, -30.0), (0.0, 4.0, -8.0), 50, "NIGHT  -  searchlight on"),
    (False, (36.0, 8.0, 4.0), (0.0, 7.5, 5.0), 50, "RIGHT SIDE"),
    (False, (24.0, 26.0, 36.0), (0.0, 9.0, 6.0), 48, "ROTORS"),
    (False, (-W - 14.0, 4.5, DOOR_ZC + 9.0), (-W - 0.5, 4.6, DOOR_ZC - 1.0), 60, "BOARDING  -  the cutscene's camera"),
    (False, (-11.5, 6.8, -11.0), (-2.4, 5.8, 0.2), 46, "THE DOOR  -  looking back into the cabin"),
    (False, (-6.5, 11.5, -18.0), (0.0, 6.6, -7.6), 34, "COCKPIT  -  through the canopy, both seats empty"),
    (True, (-26.0, 7.0, 8.0), (0.0, 6.0, -1.0), 50, "NIGHT  -  door side"),
    (False, (7.0, 6.5, -34.0), (0.0, 6.5, -4.0), 40, "FRONT  -  coming in"),
    (False, (-13.0, 13.0, 34.0), (0.0, 9.0, 17.0), 42, "TAIL"),
]


def see_through(row):
    return abs((row.get("transparency") or 0) - GLASS_T) < 1e-9


def _to_local(row, p):
    R, c = row["cf"].R, row["cf"].p
    d = [p[i] - c[i] for i in range(3)]
    return [R[0][k] * d[0] + R[1][k] * d[1] + R[2][k] * d[2] for k in range(3)]


def _in_part(row, p):
    x, y, z = _to_local(row, p)
    sx, sy, sz = row["size"]
    if row["shape"] == "Block":
        return abs(x) <= sx / 2 and abs(y) <= sy / 2 and abs(z) <= sz / 2
    if row["shape"] == "Cylinder":
        r = min(sy, sz) / 2
        return abs(x) <= sx / 2 and y * y + z * z <= r * r
    if row["shape"] == "Ball":
        r = min(sx, sy, sz) / 2
        return x * x + y * y + z * z <= r * r
    return (2 * x / sx) ** 2 + (2 * y / sy) ** 2 + (2 * z / sz) ** 2 <= 1


def glass_report(step=0.05):
    """What the preview's blend cannot show about the see-through glass:
      * two see-through blocks in one slab (faces parallel, planes closer than
        their thicknesses) whose footprints overlap: double glazing, which
        Roblox draws twice as dense since it composites each part on its own;
      * glass that bands() let stand past its pane and that no opaque part
        buries: a glass edge showing.
    Returns notes, empty when the glass is right."""
    notes = []
    see = [r for r in kit.parts if see_through(r) and r["shape"] == "Block"]
    for i, a in enumerate(see):
        ta = min(range(3), key=lambda k: a["size"][k])
        na = [a["cf"].R[j][ta] for j in range(3)]
        for b in see[i + 1:]:
            tb = min(range(3), key=lambda k: b["size"][k])
            nb = [b["cf"].R[j][tb] for j in range(3)]
            gap = abs(vdot(vsub(b["cf"].p, a["cf"].p), na))
            if abs(vdot(na, nb)) < 0.9999 or gap > (a["size"][ta] + b["size"][tb]) / 2:
                continue
            u, v = [k for k in range(3) if k != ta]
            hits = 0
            for iu in range(int(a["size"][u] / step)):
                for iv in range(int(a["size"][v] / step)):
                    loc = [0.0, 0.0, 0.0]
                    loc[u] = -a["size"][u] / 2 + (iu + 0.5) * step
                    loc[v] = -a["size"][v] / 2 + (iv + 0.5) * step
                    q = _to_local(b, a["cf"] * loc)
                    q[tb] = 0.0
                    if all(abs(q[k]) <= b["size"][k] / 2 for k in range(3)):
                        hits += 1
            if hits:
                notes.append("%s and %s overlap over %.3f sq studs: double glazing"
                             % (a["name"], b["name"], hits * step * step))
    opaque = [r for r in kit.parts if not r.get("base") and not (r.get("transparency") or 0)]
    for name, pts, pl, rows in GLASS_PANES:
        nrm = pl[0]
        e0 = vunit(vsub(pts[1], pts[0]))
        e1 = vcross(nrm, e0)
        poly = [(vdot(vsub(p, pts[0]), e0), vdot(vsub(p, pts[0]), e1)) for p in pts]
        for row in rows:
            reach = math.hypot(*row["size"]) / 2 + 1.0
            near = [o for o in opaque if math.dist(o["cf"].p, row["cf"].p) < reach + math.hypot(*o["size"]) / 2]
            sx, sy, sz = row["size"]
            bare = 0
            for side in (-1, 1):  # the block's outer and inner faces
                for iu in range(int(sx / step)):
                    for iw in range(int(sz / step)):
                        p = row["cf"] * [-sx / 2 + (iu + 0.5) * step, side * sy / 2, -sz / 2 + (iw + 0.5) * step]
                        q = vsub(p, pts[0])
                        if _inside(poly, (vdot(q, e0), vdot(q, e1))):
                            continue  # the pane itself: meant to be seen
                        if not any(_in_part(o, p) for o in near):
                            bare += 1
            if bare:
                notes.append("%s: %.3f sq studs of glass past its pane show" % (name, bare * step * step))
    return notes


def render_preview(path, views, tile=(960, 760)):
    """The kit's renderer draws every part that is not fully clear as solid,
    which would hide the cockpit behind its windscreen. So the sheet is drawn
    twice, with and without the see-through glass (transparency GLASS_T), and
    the two blended as that glass would be: one layer of glass at the opacity
    Roblox gives it. That is only true where the glass IS one layer, which the
    blend cannot show, so glass_report() checks it (and that no glass edge
    shows) and any problem is printed as a note."""
    import contextlib
    import io
    import tempfile

    from PIL import Image

    clear = Kit()
    clear.palette, clear.lights, clear.submodels, clear.labels = kit.palette, kit.lights, kit.submodels, kit.labels
    clear.parts = [r for r in kit.parts if not see_through(r)]
    with tempfile.TemporaryDirectory() as tmp, contextlib.redirect_stdout(io.StringIO()):
        solid, open_ = os.path.join(tmp, "solid.png"), os.path.join(tmp, "open.png")
        render_frames([(kit,) + tuple(v) for v in views], solid, lit_color=SEARCH_COLOR, tile=tile)
        render_frames([(clear,) + tuple(v) for v in views], open_, lit_color=SEARCH_COLOR, tile=tile)
        Image.blend(Image.open(open_).convert("RGB"), Image.open(solid).convert("RGB"), 1 - GLASS_T).save(path)
    # a gap in an opaque skin shows as a hole; one in see-through glass hardly shows
    thin = [(n, c) for n, c, _, t in COVERAGE if c < 0.92 and t < 0.5]
    for n, c in thin:
        print("note: %s is only %.0f%% skinned" % (n, c * 100))
    glass = glass_report()
    for line in glass:
        print("note:", line)
    if not glass:
        print("glass: every see-through pane is one layer thick and no glass edge shows")
    print("rendered", path)


if __name__ == "__main__":
    args = sys.argv[1:]
    if "--luau" in args:
        luau(args[args.index("--luau") + 1])
    if "--render" in args:
        render_preview(args[args.index("--render") + 1], VIEWS)
    if not args:
        print(__doc__)
