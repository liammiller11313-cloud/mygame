# The Generator Grid — what to put in Zombieville

The side objective for **Zombieville**, and the counterpart to Clinton's vault.
Five generators powered in numerical order, five mini-puzzles dealt fresh every
round, and a loot room whose gate rolls up when the last machine turns over.

Nothing about Zombieville changes. No streets, no buildings, no rebuild. This is
five props, one room and one gate — and the room and the gate are already yours.

---

## Where everything goes

```
Zombieville
├── Puzzle                     ← the folder the generators live in
│   ├── Generator 1
│   ├── Generator 2
│   ├── Generator 3
│   ├── Generator 4
│   └── Generator 5
└── Lootroom                   ← stays exactly where it is
    ├── Lootroom Gate          ← must be INSIDE Lootroom
    ├── Tesla Rifle            ← on the floor
    └── Dollar Stackpile
```

`Lootroom` **stays where it is**, and as you built it: the game furnishes the copy that is played
(see *The room itself*). It does not move into the folder — the folder
is only where the generators are looked for first, and everything else is found
by searching the whole map.

Naming is forgiving: case, spaces, punctuation and a trailing plural are folded
away, so `generator1`, `Generator  1` and `GENERATOR 1` are the same object.
Digits are **not** folded, so `Generator 1` never matches `Generator 2`.

You do not tag anything. The game tags what it finds when a round starts and
untags it when the round ends.

### The gate has to be inside the room

`Lootroom Gate` is looked for **inside `Lootroom` only**, never across the map.
That is deliberate: a map has any number of things that could answer to "Gate",
and lifting the wrong one while the loot room stayed shut is a bug that looks
like the objective being broken.

If the room is missing, or the gate is not inside it, the generators still power
and the console says so — the objective just does not open anything.

### All five or none

A missing generator turns the whole objective **off** for the round, loudly, with
the model name it could not find printed in the output. Four machines against a
counter that needs five is a round where the gate can never open and the loot
room is sealed for reasons nobody can see, which is worse than no objective at
all.

So if the counter never appears, check the output — it will name the prop.

---

## How a round plays

1. A card appears down the left, under the orders card. In Classic it reads **LOOT ROOM 0/5,
   POWER GENERATOR 1** with an arrow and the way there, and a sign stands over the machine
   (`docs/PUZZLE_CLUES.md`, the guide to the loot room). With the guide turned off, and in
   the other modes, it is **GENERATORS 0/5**.
2. Walk to **Generator 1**. It is the only one lit in the interact prompt; the
   other four are dimmed, so you can tell from across a street which is yours.
3. Press interact. One of five panels opens.
4. Solve it. The counter moves to 1/5 and everybody on the team is told.
5. Repeat to 5/5.
6. The gate vanishes, the light in the room comes on, the loot room arms, the team is paid, and **an arrow
   appears** pointing at the loot room from wherever you are standing —
   unless the Last Light flare is already up, in which case the arrow stays on
   EVAC until the bell.
7. A horde spawns around the loot room. It is guarded from the moment it exists.

Interacting with the wrong generator is refused by name:

> Wrong generator, find the third one!

The refusal lands on the counter card, not in a panel. A player who has just been
told to go somewhere else does not need a screen in front of them.

---

## The five panels

One per generator, and **which puzzle lands on which generator is reshuffled
every round**. The route never moves — Generator 1 is always first — because the
route is what a team learns about the map. The puzzle at the end of each leg is
the half nobody can memorise.

With five puzzles and five generators, every round deals each one exactly once.

| Panel | What you do | The verb |
|---|---|---|
| **LOOM SPLICE** | Press the terminal matching each lit wire, top to bottom | match |
| **BREAKER PANEL** | Throw five breakers in order of amperage — lowest first, or highest, and the line tells you which | sort |
| **BUS VOLTAGE** | Select three cells that add up to the bus target | add |
| **FUEL PRESSURE** | Stop a sweeping needle inside a green band, three times, band narrowing | time |
| **PHASE ALIGN** | Turn four dials to a target — but a dial turns its right-hand neighbour too | reason |

Every one of them is **presses**. No dragging, no holding, no aiming — a drag is
a mouse, and a controller and a phone are two thirds of the audience. The wire
panel still reads as connecting wires; you press the terminal instead of
dragging to it.

Wire colours are drawn **and named**, because a puzzle whose only channel is hue
is a puzzle a colourblind player cannot do, and this is optional content in a
co-op game — the version of "inaccessible" where your team goes and does it
without you.

A wrong answer is a **fault and a 1.5-second cooldown**, not a lockout. The horde
is the punishment; the panel stays open on the board you were working.

**CLEAR** starts the current puzzle again from the board it was dealt. It never
re-rolls the puzzle — a CLEAR that changed the picture would look like the
machine resetting itself.

### Phase align can always be finished

The board is generated by starting at the answer and pressing a few times, so
every deal is reachable — at worst nine presses, against a limit of twenty-four.
There is no such thing as a dealt board that cannot be solved.

---

## What is in the loot room

**Tesla Rifle** — a primary, and deliberately the opposite of Clinton's
flamethrower rather than a recolour of it.

| | Flamethrower | Tesla Rifle |
|---|---|---|
| shape | wide short cone | narrow long bolt |
| kills | mostly after you stop | all at once |
| trick | sets things alight | goes through six bodies |
| suits | a building full of doorways | a street with a sightline |

Forty shots, **no reserve**, and no ammo crate will refill it. It is never in the
shop, never on an item pad, and never in the loadout screen. It exists on the
floor of the loot room and nowhere else — so every round the team wants one, they
walk the five generators again. Exactly the flamethrower's bargain, on the other
map.

**Dollar Stackpile** — one interaction, pays the whole team, once. The same
function as Clinton's stockpile. Note the spelling: the config says
`Dollar Stackpile`, with an A, because that is what the model is called. The
matcher folds case and spaces but not letters. `Dollar Stockpile`, with an O,
works too: the config lists it as the other name, so a pile renamed to it
still pays.

### The room itself: VOLT's stock room

Inside, your building is bare walls. So on the copy that is played the game puts in a shop's stock room, as
simple as the rest of the map: smooth blocks in one flat color each, like a place of 2012. Shelves with colored
boxes, stacks of crates, cable drums, a workbench, a counter with a till, the switch cabinet your generators feed,
a white board that says VOLT with the lightning bolt in it, as over your street door, and a Tesla coil near the rifle. Your walls keep their color. **Nothing of yours is
moved, hidden, painted or changed**, and none of it is ever in your saved map.

It is dark and dead while the gate is shut. The moment the fifth generator runs, the cabinet's lamps
come on, then the lamps under the ceiling one after another from the gate to the back, and then the coil
begins to spark. All of it is steady after two seconds. With anybody's REDUCE MOTION on, the lamps come
on without a flicker.

**It goes by what it finds.** At the start of a round the server walks the room from the rifle and
measures it, whatever its shape, size or turn. In a narrow passage that means the VOLT board
and a few shallow shelves; in a hall it is all of it. These are always kept free:

- 4.6 studs round the rifle and the money;
- a way 5 studs wide from the gate to both, and on to every other part of the room;
- nearly 6 studs behind the gate;
- the line from the gate to the rifle, so it is seen from the door as it was before.

It is 160 parts at the most (260 in a whole building like VOLT) and four lamps, and none of them throws a shadow. Big things are solid, with
one plain box each that goes up to the ceiling where the thing is high, so nobody stands on a shelf out
of reach. Everything else cannot be touched, stood on or hit.

The Output says what came of it, once a round:

```
[LootRoom] Zombieville: VOLT's room is 8 studs wide, 41 deep and 12.0 high (280 studs of floor, the gate 8 wide). In it: ...
```

or why nothing was built (`the loot room stays as it is, for ...`): there are no walls round it, or it
has no end, or more than 5200 studs of floor.

**Shut until the generators run.** VOLT has seven doorways on the ground and two upstairs besides the gate.
In a round each of them has a roll-down shutter, CLOSED, NO POWER, and all of them go up with the gate. They
are measured, so you can move, add or remove a doorway. In EVERY MAN FOR THEMSELVES and in Campaign the
building stays open. The money is laid beside the rifle. All of that only in the copy that is played.
**Your own medkits, pills, pipe bombs and ammunition in VOLT and on its roof are behind the shutters too** until
the generators run. Move one outside if the team should have it before that. A generator that stands in the
building keeps all of it open, and the Output says so.

**What you can do.** Build the room larger and more of it comes; put your own things in and it goes
round them. A part that is not solid and cannot be seen (a zone, a trigger) is looked past. To have the
room as you built it, take the line `dress = "Volt"` out of the `ZombievilleGrid` gate in
`src/shared/Config/PuzzleConfig.lua`.

**To look at it at once**, in Studio, in a Zombieville round from wave 1 on, in the server's command bar:

```lua
workspace:SetAttribute("FL_DebugTest", "Calm:on")
workspace:SetAttribute("FL_DebugTest", "LootRoom")
```

In Campaign there is no loot room, so nothing is built and the gate stays shut.

### If the Tesla Rifle greyboxes

The model is looked up as `Tesla Rifle`. If your model is called something else
entirely, rename it or say so and the config row moves to match.

### It charges before it fires

The first shot of a burst lands a third of a second after you pull the trigger,
with a charge cue leading it. The charge then stays up for **two seconds**, so
pacing your shots keeps it hot and only a genuinely cold start pays the spool
again.

**Letting go does not cancel it.** The press is the commitment: tap it and the
shot still lands, aimed wherever you are looking when it does. That is
deliberate — the instinct with a slow gun is to tap it, and a charge that
cancelled on release would fire nothing at all for a player who taps.

This is what stops penetration six being simply the best gun in the game. If it
feels wrong in play, `spinUp` and `spinHold` in `WeaponConfig` are the two
numbers, and setting `spinUp = nil` removes the mechanic entirely.

---

## What it sounds like

The generators had no world audio at all until the ids landed: every switch you
threw was the shop's hover tick, and a generator coming online made no noise
outside the panel — the person who solved it heard a menu confirm and the other
three heard nothing.

| Cue | Where it plays | Carries |
|---|---|---|
| **Start-up** | at the machine, on power | 260 studs — this is how a teammate three streets away learns the objective moved |
| **Running hum** | at the machine, looped | 85 studs — the map audibly comes alive as you go |
| **Gate** | at the gate, at 5/5 | 320 studs — the payoff, and it used to be a menu click |
| Press / fault / solved / open | the panel, on your screen | — |

The hum is **destroyed with the round**, not stopped on a timer: a generator that
switched itself off after thirty seconds would be a machine nobody powered.

Clinton's vault door still plays the menu confirm. The shutter would suit it
better and that is a one-line change — say the word.

---

## The Tesla Rifle has its own voice

The only weapon in the game that does not share the common reload bank — it has
no magazine to drop and no round to fail to chamber, so it would have sounded
like a rifle pretending. Six cues: arc, charge, recharge, idle hum, empty fizzle
and a power-on when you pick it up. See `AudioConfig.WeaponVoice`.

---

## Turning it off

`PuzzleConfig.Enabled = false` turns off both map's objectives. There is no
per-map switch today; removing the `ZombievilleGrid` entry from
`PuzzleConfig.Puzzles` is the per-map answer.
