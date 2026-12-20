# Destruction

Windows shatter, crates splinter, and explosions throw the furniture. Everything
is back the way it was at the start of the next round.

The design lives in the header of `src/shared/Config/DestructionConfig.lua`.
The server half is `src/server/Level/DestructionService.lua`, and the pieces you
see flying are thrown by each client's `DebrisController` from one
`WorldBroken` event.

## What breaks by itself

**Glass panes, on every map, with no setup.** A part counts as a window when
**all** of these are true:

| | |
|---|---|
| Material | `Glass` or `Ice` |
| Anchored, CanCollide | both on |
| Transparency | 0.85 or less (a fully clear "glass" wall is a map boundary) |
| Thickness | its thinnest side is 1.2 studs or less |
| Shape | the thinnest side is at most 0.35 of the next one (a pane, not a block) |
| Face | the two long sides multiplied come to 1.5–400 studs² |
| Standing up | not lying flat — skylights and glass floors never break |

| Part | Size | Breaks |
|---|---|---|
| Window | 6 × 4 × 0.3 | yes |
| Shop front | 12 × 8 × 0.5 | yes |
| Skylight | 8 × 0.3 × 8, flat | **no**, floor-like |
| Display case | 3 × 3 × 2 | **no**, a block |
| Curtain wall | 30 × 20 × 0.5 | **no**, face 600 |
| Phone screen | 0.6 × 1 × 0.05 | **no**, face 0.6 |

One hit of anything breaks a pane. A shot through a window carries on into
whatever is behind it at 85% damage. A broken window **still keeps bodies
out**: survivors and the infected cannot climb through, while bullets,
sightlines and blasts go straight through the hole (the `Shattered` collision
group).

**Barricades** are BarricadeService's, as before (see `BARRICADES.md`). Bullets
still do not hurt them. **Explosions now do.**

## Making something breakable in Studio

Either of these makes one breakable **unit**:

- give a Part, Model or Folder the tag **`FL_Destructible`** (Tag Editor, or the
  Tags section of the Properties window), or
- put it **directly inside a folder called `Destructibles`** anywhere in the map
  (matched forgivingly — case, spaces and a trailing "s" do not matter).

A Model or Folder breaks **as a whole**: every part in it shares one pool of
health, and when it runs out every part goes at once. Put each crate directly in
the folder on its own — a sub-folder of five crates is one unit of five crates.

**Health** is the number attribute **`FL_DestructibleHealth`** on the unit if
you set one, otherwise its volume × 4, kept between 40 and 1500. A 4 × 4 × 4
crate is 256 — about two shotgun blasts.

| | Damage it takes |
|---|---|
| Bullets and pellets | the weapon's damage × 1 |
| Melee | the swing × 1.5 |
| Explosions | full at the centre, 35% at the edge of the blast |
| A Charger running into it | about 88 a hit — it keeps charging if that breaks it |
| A Tank walking into it | about 96 every moment it pushes, once it has given up pathing and is coming straight at you — it walks through |

So a fence you want a Charger to smash through wants `FL_DestructibleHealth`
of 80 or less.

It breaks into pieces of its own material: wood splinters, stone chunks, metal
scraps, glass shards. Only its eight largest visible parts throw pieces; all of
it disappears.

**Wood you tag is a destructible, not a barricade**, outside a `Barricades`
folder: bullets break it and the horde does not stop to chew on it. To have the
horde claw through a part, put it in the map's `Barricades` folder instead (see
`BARRICADES.md`). A part in that folder is always a barricade, tagged or not, as
long as it is Anchored with CanCollide on. On a map with no `Barricades`
folder, untagged wood is armed only with `BarricadeConfig.ArmByMaterial` on; on
a map with one, nothing outside the folder is ever armed.

## What explosions do

Pipe bombs, both RPGs, the airstrike, the Tank's rock and the Metallic's pound:

- blow out every window in reach,
- damage destructibles and barricades (planks fly, away from the blast),
- throw loose parts of the map (unanchored, not a seat, not part of a
  character, mass 600 or less) across the room. They fly through people rather
  than into them, and are solid again once they land.

A wall shields the props and destructibles behind it, as it does for bodies —
the chairs in the next room stay put. Nearest things go first, so a window that
breaks clears the way to the crate behind it. Windows and barricades are part of
the walls and take every blast in reach: a rocket into the brickwork between two
windows blows out both. One blast breaks at most 24 things and throws at most
24 props. A molotov's fire never does any of this.

## What never breaks

- Anything tagged, or inside something tagged, with a puzzle, level or item tag
  (`DestructionConfig.ProtectedTags` — keypads, clues, generators, fuses,
  beacons, ammo crates, pickups, spawns, flow nodes, ledges, turrets, Wally).
- Anything inside a folder or model named `Ammo Crate`, `FL_Nodes`, `Puzzle`,
  `Lights`, `EmergencyLights`, `SupplyDrops`, or any item folder (`Medkits`,
  `Pain Pills`, `Adrenaline Shots`, `Molotovs`, `Pipe Bombs`,
  `Hazardous Wastes`).
- Every object the map's puzzle names in `PuzzleConfig` — the keypad assembly,
  the clues, the numbered generators/fuse boxes/beacons, the loot room and
  everything in it, both ends of every doorway, the loot.
- Anything in a model listed in `MapConfig.Indestructible` (`LostTemple`).
- `SpawnLocation`s and `TrussPart`s, and every barricade (bullets, melee).

**The objective is never a barricade either**, unless you put it in a
`Barricades` folder yourself (`BARRICADES.md`). Barricades come only from that
folder, or with `BarricadeConfig.ArmByMaterial` on from the material scan, and
that scan never arms wood inside anything *named* above (the folders, the item
folders, every object the puzzle names, `LostTemple`), so the boards sealing a
loot room cannot be clawed open or blown in before the puzzle is solved. Wood
that is only *tagged* as one of the above, like a wooden crate pad, can still
be armed by that scan, and is out of reach of explosions. So is anything in a
`Barricades` folder that sits inside one of them or carries one of their names.

Names are matched the same forgiving way, so a part called `Light` counts as
being in `Lights`. **A destructible that contains any of these does not break
at all** — the Output window names the part that stopped it, once, the first
time the game asks about that destructible.

## The reset

At the start of every round — before anybody is placed — every broken part comes
back exactly as it was (decals, lights, signs and prompts included), every
destructible is back to full health, and every thrown prop is put back where it
was and stopped. The Output says so when there was anything to put back:

```
[DestructionService] put back 14 broken part(s) and 6 thrown prop(s) in Clinton
```

Nothing is ever destroyed, so a replayed map comes back whole. A prop thrown off
the edge of the world is caught and put back before the engine deletes it.

## Tuning

Everything is in `src/shared/Config/DestructionConfig.lua`, each number
commented where it is defined:

| Table | What it decides |
|---|---|
| `Glass` | the window rules above, whether a broken window keeps bodies out (`KeepsBodiesOut`), and how much of a shot carries on through (`PierceDamageScale`) |
| `Destructible` | the tag, the folder name, health per stud³ and its clamp, how many parts of a unit throw pieces |
| `DamageScale` | what each cause does to a destructible: Bullet, Melee, Blast, Crush |
| `Power` | how violently the pieces leave, by cause |
| `Blast` | reach, falloff to the edge, breaks per blast, barricade damage, whether walls shield (`RequireSight`) |
| `Props` | how heavy a prop can be, how fast and how high it is thrown, how many per blast |
| `Network`, `Sound` | how far a break is sent, how many rows one event carries, how many crashes one blast plays |

How the pieces **look** and how many a client can afford is
`src/shared/Config/DebrisConfig.lua`. The break sounds are
`AudioConfig.Destruction` — stand-ins pitched down from the impact sounds until
real shatter and splinter samples exist.

## Turning it off

| | |
|---|---|
| Everything | `DestructionConfig.Enabled = false` |
| Windows only | `Glass.Enabled = false` |
| Designer destructibles only | `Destructible.Enabled = false` (with `BarricadeConfig.ArmByMaterial` on, on a map with no `Barricades` folder, the material rule can arm tagged wood as a barricade again) |
| Explosions touching the world | `Blast.Enabled = false` |
| Explosions throwing props | `Props.Enabled = false` |
| Explosions hurting barricades | `Blast.BarricadeScale = 0` |
| Broken windows people can climb through | `Glass.KeepsBodiesOut = false` |
