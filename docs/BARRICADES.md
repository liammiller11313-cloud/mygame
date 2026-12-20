# Breakable barricades

Set a part's **Material** to `Wood` in Studio. That is the whole authoring
contract — no tag, no attribute, no naming convention, no script inside the
model. `WoodPlanks` counts too.

The horde will path around it if there is another way. When there is not, the
bodies pile against it and start swinging, and it comes apart.

## What arms, and what does not

A wooden part is armed when **all** of these are true:

| | |
|---|---|
| Material | `Wood` or `WoodPlanks` |
| Anchored | yes — loose wood is furniture, not a barricade |
| CanCollide | on — nothing is behind a part you can walk through |
| Transparency | below 1 — an invisible barricade is a body swinging at nothing |
| Volume | between 1.5 and 900 studs³ |
| Shape | not floor-like — see below |
| Where | not part of the objective or a protected folder — see below |

**The objective is never armed.** Wood inside anything that must never break
is left alone, whatever its size: the puzzle's props, gates and doors (the
Backrooms' `Wooden Boards` and both `Exit Door`s, Clinton's vault `Door`
inside `KFC Code Door`, Zombieville's `Lootroom Gate`, Crossroads' `Gate` and
its four beacons), the loot room and everything in it, `LostTemple`, and
anything in an `Ammo Crate`, `FL_Nodes`, `Puzzle`, `Lights`,
`EmergencyLights`, `SupplyDrops` or item folder. Otherwise the horde could
claw open a loot room, and a pipe bomb could eat its gate, before the puzzle
was solved. It is the same list that keeps those things whole against bullets
and blasts (see `DESTRUCTION.md`, *What never breaks*), matched by **name**, so
the answer is the same however the round's services happen to start. A name on
its own does not count: `Door` and `Gate` are only protected inside the keypad
assembly or the loot room they belong to, so every other door in the map can
still be a barricade.

The **floor test** is the one that is not obvious, and it exists because the
obvious guards do not cover the case that matters. A plank floor is not one big
part the volume window catches; it is forty door-sized ones, anchored, colliding
and wooden, and every other test above passes them. A horde that can eat the
floor drops the team into the void.

What separates them is which way the part is *thin*. A floor is thin
**vertically**; a door, a wall and a board nailed across a window are thin
**horizontally**, whatever their other dimensions do and however the part itself
is rotated. So the thinnest axis is taken into world space and its Y component
checked. Cubes are exempt — a crate is thin in no particular direction.

Worked examples:

| Part | Size | Armed | Health |
|---|---|---|---|
| Door leaf | 4 × 7 × 0.5 | yes | 350 |
| One plank across a window | 5 × 0.6 × 0.5 | yes | 150 |
| Shop counter | 10 × 3.5 × 1.2 | yes | 1050 |
| Crate | 4 × 4 × 4 | yes | 1200 |
| Floor plank | 4 × 0.5 × 4 | **no** | floor-like |
| Big floor slab | 50 × 1 × 50 | **no** | volume 2500 |
| Skirting trim | 8 × 0.4 × 0.2 | **no** | volume 0.64 |

Health is volume × 25, clamped to 150–1200. A door is a door-sized amount of
work and a boarded shopfront is more.

## If the scan gets it wrong

Put the parts that should be breakable in a folder called **`Barricades`**
anywhere in the map. When that folder exists, **only** what is inside it is
armed, and nothing in there is second-guessed — no material test, no size
window, no floor test, no objective test. You put it there on purpose, so a
puzzle's door you drag in is a barricade.

The material contract is the good default and it is still a heuristic: it has to
guess, on a map this code has never seen, which wooden things were meant to be
obstacles. When it guesses wrong the answer should be a folder you drag six
parts into, not a set of numbers you tune until the trim stops being edible.

Watch the Output window on the first round of a map:

```
[BarricadeService] armed 7 barricade(s) in Clinton (wooden parts, found by material, except 3 in the objective or a protected folder)
```

Past 60 it warns, because a map with that many breakable things in it is a map
where the furniture got armed along with the doors.

`studio-scripts/MapAudit.lua` gives the same two numbers in Edit mode, and on
a map with no `Barricades` folder it says where they are: the ten biggest
groups of what would arm, as `Parent > Name x count`, and one line for each
protected model whose wood is left out.

## How fast it comes down

| | dps | A 350 hp door |
|---|---|---|
| One Common | 10.7 | 33 s |
| Six Commons | 64 | 5.4 s |
| One Tank | 82 | 4.3 s |

Damage is the body's own claw damage × 3, so the roster's hierarchy carries over
without a second damage table to keep in step with the first. One Common alone
grinding for half a minute is correct: a single zombie should not get through.

## Two things it deliberately does not do

**Bullets do not damage it.** This is the horde's tool, not the team's. A
survivor who can shoot through the map's carpentry opens the flanks the level
designer closed.

**Explosions do**, on purpose: a pipe bomb at a boarded door is the team
spending a resource to open a flank, which is a different thing from a rifle
doing it by accident. `DestructionConfig.Blast.BarricadeScale = 0` turns that
off. And wood you have **tagged `FL_Destructible`** (or put in a
`Destructibles` folder) is not a barricade at all — bullets break it and the
horde ignores it. See `DESTRUCTION.md`. The objective's wood is out of reach
of claws and blasts alike: it is never armed, and nothing ever breaks it.

When a barricade breaks, every client nearby throws real planks, falling away
from whatever broke it.

**A broken barricade is hidden, not destroyed.** `MapService:ensure` is a no-op
when the team votes to replay the map they are already on — nothing reloads, so
anything a round destroys is still destroyed at the start of the next one. Three
properties are snapshotted when a part is armed and put back when the next round
arms. A replayed Clinton gets its doors back.
