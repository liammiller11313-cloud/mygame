# Breakable barricades

A map asks for barricades with a folder called **`Barricades`**, anywhere in
the map: every anchored, colliding part inside it is one. A map without the
folder has none.

The horde will path around a barricade if there is another way. When there is
not, the bodies pile against it and start swinging, and it comes apart.

## Why a folder, not the material

The game used to arm every qualifying wooden part by its material alone
(`BarricadeConfig.ArmByMaterial`, now off). On the maps it ships with, that
armed scenery and never a barricade: the Backrooms' 144 maze walls (all Wood),
Clinton's house walls, beds, shelves and loose planks, and every wooden ammo
crate on every map. A horde clawing through a maze wall is the maze coming
apart. Set `ArmByMaterial` to true to bring the old rule back for a map built
around it. MapAudit lists what that rule would arm either way, which is the
list to pick a map's real barricades from.

## In the Barricades folder

Everything anchored with CanCollide on is armed, and nothing in there is
second-guessed: no material test, no size window, no floor test, no objective
test. You put it there on purpose, so a puzzle's door you drag in is a
barricade. A folder whose parts are all loose or non-colliding arms nothing,
and the Output says so: loose or non-colliding parts are furniture, not
obstacles.

## The material rule (only with ArmByMaterial on)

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

**The material rule never arms the objective.** Wood inside anything *named*
on the never-break list is left alone, whatever its size: the puzzle's props,
gates and doors (the Backrooms' `Wooden Boards` and both `Exit Door`s,
Clinton's vault `Door` inside `KFC Code Door`, Zombieville's `Lootroom Gate`,
Crossroads' `Gate` and its four beacons), the loot room and everything in it,
`LostTemple`, and anything in an `Ammo Crate`, `FL_Nodes`, `Puzzle`, `Lights`,
`EmergencyLights`, `SupplyDrops` or item folder. Otherwise the horde could
claw open a loot room, and a pipe bomb could eat its gate, before the puzzle
was solved. It is the same list that keeps those things whole against bullets
and blasts (see `DESTRUCTION.md`, *What never breaks*), matched by **name**, so
the answer is the same however the round's services happen to start. A name on
its own does not count: `Door` and `Gate` are only protected inside the keypad
assembly or the loot room they belong to, so every other door in the map can
still be a barricade. Wood that is only *tagged* as protected (a crate pad, a
spawn marker) can still be armed; see `DESTRUCTION.md`.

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

## What the Output says

On the first round of a map with no `Barricades` folder (once per map):

```
[BarricadeService] Clinton has no "Barricades" folder, so it has no barricades (BarricadeConfig.ArmByMaterial is off)
```

With a folder, every round:

```
[BarricadeService] armed 7 barricade(s) in Clinton (everything in the "Barricades" folder)
```

With the material rule on:

```
[BarricadeService] armed 7 barricade(s) in Clinton (wooden parts, found by material, except 3 in the objective or a protected folder)
```

Past 60 the material rule warns, because a map with that many breakable things
in it is a map where the furniture got armed along with the doors.

`studio-scripts/MapAudit.lua` gives the same armed count in Edit mode. On a map
with no `Barricades` folder it says what the material rule would arm (the ten
biggest groups, as `Parent > Name x count`), whether `ArmByMaterial` is on or
off, and lists every protected model whose wood is left out. Its left-out count
can differ from the round's where the round anchors or de-collides props as it
loads (an indestructible map, item pickups, the puzzle's props). With
`BarricadeConfig.Enabled` off the round arms nothing at all, folder or not,
and MapAudit says only `0 barricade(s): BarricadeConfig.Enabled is off`.

## How fast it comes down

| | dps | A 350 hp door |
|---|---|---|
| One Common | 10.7 | 33 s |
| Six Commons | 64 | 5.4 s |
| One Tank | 82 | 4.3 s |

Damage is the body's own claw damage × 3, so the roster's hierarchy carries over
without a second damage table to keep in step with the first. One Common alone
grinding for half a minute is correct: a single zombie should not get through.

A set of boards nailed across a doorway in Classic is four planks of 100 each,
torn off one by one: a Common alone needs about forty seconds for all of it,
five of them about ten.

## How the horde tears it down (Classic)

`Infected/Tearing.lua`, switched by `ClassicConfig.Tear`. A Common no longer
swipes at the wood: it takes a place in front of it, turns to it, gets both
hands on the plank, hauls twice, and rips. The blow lands with the rip.

- **It finds the wood on its way**, not only on the straight line to whoever it
  is after: a door round the corner counts.
- **Places.** Five at one set of boards, three at one plank, the second row
  behind the first. The others wait, or take another way when one is open.
- **It lets go** when it is shoved, staggers, dies, or when somebody stands
  within its reach: people come before planks.
- **A Tank, a Charger's rush and the big ones** take a whole set in one blow.

With the switch off, and in every other mode, it is the claw it always was.
What hangs on a plank (a sign, a poster) goes with it in any case, and is back
with it in the next round.

## The map's own wood (off)

`ClassicConfig.Wild`, `Level/WildWood.lua`. With it on, a Common that walks on
the spot may tear down the wooden door or fence right in front of it, up to
eight of them a round, though nobody put it in a `Barricades` folder. Only thin,
upright wood no longer than 9 studs, with room for a body and a floor behind it,
and nothing the puzzle, a loot room or a tag of the game's owns.

It ships **off**. Run `MapAudit` first: the line `wood the horde could tear: N`
says how much that is on each map, with the ten biggest groups under it. Tag
whatever should stay `FL_Keep`, then switch it on.

## Two things it deliberately does not do

**Bullets do not damage it.** This is the horde's tool, not the team's. A
survivor who can shoot through the map's carpentry opens the flanks the level
designer closed.

**Explosions do**, on purpose: a pipe bomb at a boarded door is the team
spending a resource to open a flank, which is a different thing from a rifle
doing it by accident. `DestructionConfig.Blast.BarricadeScale = 0` turns that
off.

Outside a `Barricades` folder, wood you have **tagged `FL_Destructible`** (or
put in a `Destructibles` folder) is a destructible, not a barricade: bullets
break it and the horde ignores it (see `DESTRUCTION.md`). With `ArmByMaterial`
on, the material rule leaves it alone while destructibles are switched on (it
asks `DestructionService:isBreakable`). Switch them off, or build a unit that
holds something that never breaks, and the rule can arm it
(`DESTRUCTION.md`, *Turning it off*). The objective's wood outside the folder is out of reach of
claws and blasts alike: the material rule never arms it, and nothing ever
breaks it. Inside the folder both are barricades like anything else there
(see *In the Barricades folder*): the horde can claw through them and bullets
cannot, and a blast cannot hurt one that sits inside anything on the
never-break list or carries one of its names (`DESTRUCTION.md`).

When a barricade breaks, every client nearby throws real planks, falling away
from whatever broke it.

**A broken barricade is hidden, not destroyed.** `MapService:ensure` is a no-op
when the team votes to replay the map they are already on — nothing reloads, so
anything a round destroys is still destroyed at the start of the next one. Three
properties are snapshotted when a part is armed and put back when the next round
arms. A replayed Clinton gets its doors back.

## The players' own boards (Classic)

`Level/BoardService` puts them up; what a player sees of it is in docs/CLASSIC.md.

- `BarricadeService:add(part, health)` and `:remove(part)` are for wood that is put up in the middle of a round. It is a
  barricade like any other from then on. Whoever adds takes away.
- A set is a Model with the tag `FL_Boards`, in `Workspace.FL_Classic.Boards`, whose planks are its children
  (`ClassicConfig.Boards.Planks`, `Health`). One hit of `Blow` (40) or more takes all of them.
- Every plank, and the floor round a set, carries a PathfindingModifier with `PassThrough = true` and the label `FL_Boards`,
  so the horde has a path through it, and whoever makes a path gives `Costs = { FL_Boards = ClassicConfig.Boards.Cost }`: another
  way that is not much longer is taken first.
- Explosions reach them: `DestructionService` looks in `Workspace.FL_Classic.Boards` besides the map.
- **To keep boards off a place of your map**, put an unseen part there and tag it `FL_NoBoards`. `FL_NoBoardsReach` is how
  far round it, `FL_NoBoardsWhy` one of the words of `Openings.Why` (`Goal`, for one), by which the prompt says why.
