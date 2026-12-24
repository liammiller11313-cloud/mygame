# The kit

What made the Sawn-Off, sorted so that every gun can use it. Props for a game: the outside only. Python with Blender in it: `pip install bpy==5.0.1 numpy pillow`, and `gcc` for `fast.c`. A gun's folder goes under `source/guns/`; nothing in here changes when a gun is built, and two guns can be built at once.

`shape.py` shells made of rings, unwrap, blender · `surface.py` materials, wear, the four pictures · `marks.py` engraving, letters, drawings · `files.py` make, check, shoot · `firstperson.py` the picture that counts · the guns under `../guns` show how a thing is called.

## How a gun is put together

1. `shape()` calls `sh.begin(folder, 'Name', 'Class')`, makes one `sh.Obj` for each piece (with where it turns or starts and how it moves) and builds shells into it. Every part has a **name**; the name is all the painter goes by.
2. `LOOKS` says for each part name what it is made of: `su.look('blued', seed=3, then=...)`, or a function `(g, k) -> Mat` of your own. `then=` lays engraving, letters or paint over it.
3. `fi.main(__file__, shape, LOOKS, points, ...)` is the last line. Then: `build.py clay hero,fp` (shape only, seconds) · `build.py` (all) · `build.py paint` · `build.py check` · `build.py shoot hero,right` · `build.py hands both phone lit=5 moves=Slide:1` · `build.py sheet`.

```python
import sys, os, math
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, os.path.join(HERE, '..', '..', 'kit'))
import numpy as np, shape as sh, surface as su, marks as mk, files as fi
UP, BACK, RIGHT = (0, 0, 1), (0, -1, 0), (1, 0, 0)

def shape():
    G = sh.begin(HERE, 'Example', 'Pistol')
    b = sh.Obj('Body')                                              # the frame: an outline from the side (y, z), pushed through x
    F = sh.rounded([(-.16, -.30), (.02, -.32), (.09, .10), (.62, .10), (.62, .19), (-.20, .19), (-.20, .12), (-.10, .06)], (.02, .02, .05, .01, .01, .01, .03, .06), 4)
    sh.prism(b, F, sh.through('x'), sh.soft_edge(-.055, .055, .010), 'frame')
    m = b.mark(); sh.prism(b, sh.rounded([(-.13, -.26), (.0, -.28), (.05, .06), (-.09, .06)], .02), sh.through('x'), sh.soft_edge(.053, .075, .010, 0), 'grips'); sh.screw(b, (.075, -.03, -.10), RIGHT, .016, 30, 'star')
    sh.mirror(b, m)                                                 # what was added since the mark, once more on the left
    r = sh.Obj('Barrel'); sh.turned(r, [(0, .036), (.80, .036), (.806, .032)], 'barrel', (0, -.05, .27), (0, 1, 0), 24, bore=[(.806, .024), (.55, .024)], mouth_pid='crown')
    s = sh.Obj('Slide', at=(0, -.20, .27), slides=(0, -1, 0), far=.31)          # a piece that moves: where it starts, which way, how far
    m = s.mark(); sh.prism(s, sh.rect(.135, .15, .02, 4, (0, .27)), sh.through('y'), sh.soft_edge(-.21, .72, .008), 'slide', [sh.Hole(sh.circle(.0365, 16) + (0, .27), .002, .80, 'bore')])
    t = sh.Obj('tool', loose=True); sh.box(t, (.0, .16, .285), (.2, .36, .5), 'port', .006, 'x'); sh.carve(s, t, m)       # the window
    m = s.mark(); sh.serrations(s, lambda a, z, h: np.array([.0675 + h, -.18 + a, .215 + z]), .15, .10, 9, 'slide'); sh.mirror(s, m)
    for i in range(5): w = math.radians(180 - 45 * i); sh.vial(s, (.043 * math.cos(w), -.21, .262 + .043 * math.sin(w)), BACK, .019, rim=.004)     # goes dark from the left
    return G

cv = mk.Canvas(-.2, .2, -.05, .05); mk.text(cv, 'NORTH 4', (-.06, .0), .035)
side = mk.flat((.0675, .50, .26), RIGHT)
LOOKS = dict(frame=su.look('phosphate'), grips=su.look('walnut', along=(0, -.25, -.97)), screw=su.look('blued'), barrel=su.look('bright'), crown=su.look('cutout'),
             slide=su.look('blued', seed=4, then=mk.cut(cv, side)), port=su.look('bright'))
if __name__ == '__main__':
    fi.main(__file__, shape, LOOKS, dict(Grip=(0, 0, 0), Muzzle=(0, .78, .27), Sight=(0, -.15, .37), Support=(0, .1, -.1)), hands=[((0, 0, -.08), .16)], alone=('Slide',))
```

## shape.py

Outlines (points in a, b): `rect(w, h, r, n, at)` · `rounded(P, r, n)` corners rounded, one r for each if you like · `stadium(p, q, r, n)` long hole · `circle(r, n)` · `star(r, n)` · `trace(f, angles)` with `rbox`, `oval`, `smin`: outlines that melt into each other · `spline`, `pchip`, `resample`, `by_turn`: lines · `inward_normals(L)`.
Places (a, b, h) -> point: `through('x', at)` an outline from the side, pushed · `look_frame(c, n, up)` standing in front of a face: right, up, toward you · `frame_at(c, n, turn)` · `bent(place, dh)`; or a lambda of your own, also a curved one.
Shells: `grid(o, rings, part)` anything from rings · `cap` · `relief`, `plate` a flat thing with an outline · `sweep(o, path (y, z), half width, half thickness, bevel, part)` a bar in the middle plane: guards, triggers, levers · `turned(o, [(along, radius)], part, at, axis, seg, bore=, flute=)` the lathe · `prism(o, L, place, soft_edge(lo, hi, bev), part, [Hole(...)])` an outline pushed through, with holes, slots and pockets (`Hole(L, bev, deep)`) · `box(o, lo, hi, part, bev, axis, holes)` · `carve(o, tool, since)` cuts any closed tool out of any closed shell.
Details: `rail` · `serrations` · `ribs` bars · `stamp` pressed sheet · `screw(..., kind='slot' | 'hex' | 'star')` · `pin(kind='solid' | 'roll')` · `tube(o, points, r, part)` · `coil(o, at(s, angle), s0, s1, turns, r, part)` cord round anything · `spring` · `hang`, `chain`, `tag` · `cartridge` · `magazine(...)` straight or curved; gives back `.side(±1)`, `.front`, `.back`, `.at(s)` to put things on it · `vial(o, at, look, size, long, along)` bead or rod with its socket; it notes itself in `G.lights`, first built = first dark (or sort them).
Around them: `o.mark()`, then `moved(o, mark, matrix or function)`, `turn_about(c, axis, deg)`, `mirror(o, mark)` · `Twins()`: things of one shape share one place in the picture · `shading(part, f)` normals from a formula · `cull`, `count`, `pack`, `to_blender`, `clay`, `stage`, `shots`: called by files.py.

## surface.py

Materials, all with `seed`, `wear` (1 = used, .5 = little): `phosphate blued bright stainless` (`along=` the way it was brushed) · `anodized` (`colour='black' | 'sand' | (r, g, b)`) · `sheet` painted (`colour`, `chips`) · `polymer rubber bakelite` (`colour`) · `walnut birch laminated` (`along=` where the grain runs, `dents`, `story=mk.cuts(...)`) · `end_grain` · `brass copper` (`polish`) · `tape cord` · `white` (`over=`) · `vial` (`colour='green' | 'amber'`) · `socket dark bore case cutout`. Parts named slot, bore, maginside, socket, vial have a look already.
For your own: `g.P g.N g.M g.ao g.ao2 g.edge g.halo`, `Mat`, `nz(p, f, octaves, seed)` noise, `cells`, `S(x, a, b)` a soft step, `mix`, `ramp`, `scatter` + `strokes`, `knock` + `dents`, `edges`, `worn_edges`, `rust`, `grime`, `soot`, `rub`, `line_wear`, `hand(g, k)`, `checker`, `engrave`, `fill`, `paint_on`, `ink`, `soft`. Colours are linear, heights in studs. `hands=` in main says where hands polish.

## marks.py

`Canvas(u0, u1, v0, v1)` in studs, then draw on it: `stroke dot fill keep_inside` · `bordered leaf comma scroll running rays` engraving · `text(cv, 'LOT 4', at, size, hand='stamp' | 'brush')` · `tally` · `selector` · `bullet` · `drawing(cv, what, at, size)`: sun moon0..4 star candle lighthouse pine house bird heart arrow wave fish flower bolt anchor compass.
Where: `flat(at, look, up)` or `rolled(at, axis, r, zero)` (letters stand along the axis; `turn=-90` or `90` lays them along the tube). How: `cut(cv, where, deep, filled=colour)`, `painted(cv, where, colour, worn)`, `penned(cv, where)`; each is a `then=`, a list of them works too. `cuts(place, at, n, size)`: tally marks cut into wood, for `story=`.

## firstperson.py

`Scene(folder, name).draw(out, size, aim=False, lit=5, moves={'Slide': 1}, crop=(x0, y0, x1, y1), bigger=2)`. `lit=5`: the last five of gun.json still burn. `eye(...)`: where the player's eye is in the gun's own studs. Sizes by name: computer, ipad, phone.

## What costs time

Measured with two threads: a small gun of 2,200 triangles 35 to 60 s from nothing, 9 s when only the paint is new, the board (13,700 triangles, 250 islands) 115 s. `cull` 3 to 50 s and `pack` are remembered in `work/` as long as the shape stays, the baked shadows too (four passes, 6 to 20 s each); painting is 5 to 10 s. A studio picture of 960 x 540 with 24 samples 40 s, 1280 x 720 with 40 samples 90 s, first person 1280 x 720 about 40 s, `clay` a few seconds and its pictures. So: shape in clay first; then paint with `build.py paint`. Triangles: a vial 90 to 110, a rail 28 a tooth, a coil 80 a turn, a ball of a chain 50, a round 100, a magazine with three ribs a side 460.

## What to look out for

- **Outlines**: a corner with less than a bevel's room folds over itself. Keep `bev` under half of the thinnest place; round corners by at least `bev`.
- **carve** needs both things closed all round, and parts that only touch are not one thing. Never let a face of the tool lie exactly in a face of what it cuts. Then `check`.
- Things that stand on a surface reach .002 to .003 into it. Two faces at the same height flicker: give them .0015 or more. `check` names them.
- **Twins** share paint: no writing, no wear of their own.
- `dens` is the lever for sharpness: what the player looks at 1.3 to 1.6, the inside of things .2 to .5, undersides .6. One very long island holds the whole gun back; the unwrap says so (`longest=` in prism, `split=` in turned, `parts=` in grid).
- `alone=` in main: pieces that move. Otherwise what lies under a slide is painted as black as its shadow.
- Letters under .028 studs turn to mush; the smallest line is one texel to each side.
- `vial()` wants .030 between middles after the game's scaling; its rim takes .0067 round the glass.
- `check` finds: triangles, names, pieces, places, one material, 1024 pictures, faces seen from behind (first person at the hip and aiming, from outside, and all of it again with everything moved), faces in one another, islands nearer than 6 texels or on one another, texels a stud, lights. A piece that is open by itself is only told, not a fault: where two pieces meet, look yourself.
- `check` does not see: a wrong outline, stretched texture, two parts that should touch and do not.
