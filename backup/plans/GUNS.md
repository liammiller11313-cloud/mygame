# Five new guns for alpha 80b

`$N` = /tmp/claude-0/s/685061719814/scratchpad. The game's tree to build on is named in your order. Read only, never change: /home/user/mygame.

| id | on screen | what it is in this game |
|---|---|---|
| `MAC10` | MAC-10 | a cheap Primary, SMG: very fast, very loose, up close only. The second gun a new player can pay for |
| `P90` | P90 | a Primary, SMG: 50 rounds in the clear magazine on top, easy to hold on target, slow to reload. The dearest SMG |
| `DesertEagle` | DESERT EAGLE | a Secondary: seven heavy rounds, kicks, slow. Between the pistols and the .357 Magnum |
| `LeverAction` | LEVER-ACTION | a Primary, rifle: hits hard, goes through two, the lever is worked after every shot, loaded round by round through the gate |
| `Crossbow` | CROSSBOW | a Primary: one bolt that goes through several in a row, nearly without a sound, drawn again after every shot |

## The look (binding)
Real guns, recognized at a glance, realistic and full of detail, as good as the best ones of `models/source/guns` (look at pictures of the finished ones first: KrissVector, M1911A1,
Magnum357, M24, Shotgun). Used, not new: worn edges, scratches, a repair. A small thing on each that tells whose it was (a strip of tape, a tally, a charm of its own), nothing silly.
No real maker's marks, names or logos anywhere: invented stamps as on the other guns (`NORTH 4`, lot numbers). Nothing for grown-ups only (Teen rating): no skulls with blood, no slogans. No red cross and no white cross on red.
About 9,000 triangles each, 10,000 at the very most (`models/pack.py` refuses more). One set of 1024 pictures a gun. The kit's `check` without a fault.

## Moving pieces (names as on the finished guns, the game moves them by these)
New to the game are `Lever`, `Arrow`, `String` and `Limbs`: whoever does the wiring teaches `models/pack.py` (its list MOVING) and the client to move them. Everything else moves on the finished guns already.
- MAC10: Body, Barrel, Bolt (the knob on top, runs back), Mag, Trigger, Stock (the wire stock folded), Strap at the muzzle.
- P90: Body, Barrel, Mag (clear, 50 rounds to be seen across it; comes off upward and back), Bolt (handles on both sides), Trigger, Sight.
- DesertEagle: Body, Slide (with a chamber to be seen behind it), Barrel, Hammer, Trigger, Mag.
- LeverAction: Body, Barrel, Tube, Stock, Guard, Lever (swings down and forward round its pin), Bolt (runs back while the lever is down), Hammer, Trigger. Loading gate on the right.
- Crossbow: Body, Limbs (bent with the string drawn; the string is its own piece `String` with a drawn and a loose state, or two pieces of which the game shows one), Arrow (the bolt that lies in it), Trigger, Sight, Quiver with spare bolts.
Aim points (Grip, Muzzle, Sight, Support) as `fi.main` wants them. Grip = (0, 0, 0), barrel to +Y in Blender, up +Z. Sizes: in studs like the finished guns (compare a finished one of the same class side by side in a picture).

## Not imported = not there
There is no older model for these five, so without `models/Guns-6.glb` in the place they must not exist for the player at all: not in the shop, the loadouts, the inventory, the gunsmith, the loot,
a quest, a tip or a random pick. With it, all five are there like any other gun. When the file goes missing later, somebody who owns or carries one falls back to their next gun and loses nothing: it is theirs again as soon as the file is back.

## Manners
Blender: `$N/blender/venv311/bin/python` (bpy 5.0.1). Every command that takes longer than two or three seconds of computing goes through `$N/b80/guns/slot.sh <command ...>`: the machine has four cores and other tests run on it. Look at every picture yourself (Read).
No git writes. Python with `-I` where it is not Blender's. Format Lua with `/root/.cargo/bin/stylua` (your own files only). Comments and documents: plain words, American spelling, no pronoun guesses for people (they/them), no model or tool names. Nothing outside `$N` is written.

## Where things lie
- `$N/b80/guns/models/`: the kit (`source/kit`, its README is the way in), five finished guns as examples (`source/guns/{KrissVector,M1911A1,Magnum357,M24,Shotgun}`: gun.py = the shape, paint.py = the looks, build.py, gun.json), `pack.py`, `pack_coats.py`, `pack_gold.py`.
- Each new gun is built in `$N/b80/guns/models/source/guns/<id>/`, in the same four files. Its pictures go to `$N/b80/guns/pics/<id>/`.
- All finished guns as files: `/home/user/mygame/models/Guns-1.glb` to `Guns-5.glb` (for a picture side by side; import one, take the meshes of one gun by their names, `KrissVector_Body` ...).
- The game's tree for the wiring: `$N/a80/att/guns/tree` (its base, untouched, is `$N/a80/t9base`). `$N/a80/att/guns/NOTES.md`: what has to go into the documents.
- The test engine: from `$N/rigb`: `python3 -I tests/rig/server.py <tree> <scenario.luau> [seed= signals=deferred|immediate]`, `python3 -I tests/rig/screens.py <tree> <scene.luau> <pc1080|ipad10|iphone14> [draw=1] [out=<folder>] [boot=0]`; the tree's own scenarios and scenes are in `<tree>/tests/rig/`; `tests/rig/README.md` is the way in. `$N/pcheck.sh <tree> <out folder>` runs all check scripts of `scripts/`.
