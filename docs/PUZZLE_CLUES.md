# The Vault Puzzle — what to put in the map

An optional side objective for **Clinton**. Four documents scattered around the
KFC, one keypad, one locked room. The code is different every round and is never
written down anywhere — it is spread across the four documents, and the fourth
one is what tells you how to arrange the other three.

Nothing about the KFC changes. No walls, no counters, no signage, no rebuild.
This is four props and a model you already have.

---

## Where the clues go

```
Clinton
├── KFC Code Door          ← already there, untouched
│   ├── Door
│   └── (the keypad face, B0-B9, Clear, Enter)
└── Puzzle                 ← make this folder
    ├── Clipboard          clue 1
    ├── House Number       clue 2
    ├── ID Card            clue 3
    └── Note               clue 4
```

Make a **Folder** called `Puzzle` directly under `Clinton` and drag the four
models into it. The folder is optional — the whole map is searched as a fallback
— but it keeps them together and makes the search cheaper.

`KFC Code Door` **stays exactly where it is.** It does not move into the folder.

Naming is forgiving: case, spaces, punctuation and a trailing plural are all
folded away, so `IDCard`, `id card` and `ID Cards` are the same object. You do
not tag anything; the game tags them itself when a round starts.

### When two things have the same name

This applies on every map with a side objective, not just Clinton. When more
than one thing in the map answers to a prop's name, the game takes the real
prop by these rules, in this order:

1. **Never a part of another of the objective's props.** The props are the
   clues, generators, fuse boxes and beacons, and only a Model or a Part can
   be one. A part named `Fuse Box 2` inside the model `Fuse Box 1` is part of
   box 1, so it is never taken for box 2. A whole *model* inside another prop
   (say a `Note` model grouped into the `Clipboard`) is still taken, but only
   if nothing else has the name. A Folder (or a GUI, or a value) is never a
   prop and is never taken for one, whatever it is called: clues kept in a
   folder named `Notes` are found as normal, even when that folder sits right
   in the `Puzzle` folder. The
   keypad, the loot room and the loot are not props in this sense either:
   things inside them, such as the vault door, the real `Fuse Box 2` in the
   Backrooms loot room, or the loot weapon, are found as normal.
2. **The `Puzzle` folder's own children first.**
3. **A Model before a lone Part**, and a Part before anything else, such as a
   Folder (which the game cannot use).
4. **Then the first one the search reaches**, which is how the game always
   chose. Two copies of the same kind (two Models, say) are still decided that
   way, so a spare copy somewhere else in the map never takes over from the
   one earlier rounds used. That order is not always the Explorer's, so if
   MapAudit lists a `second copy`, rename or remove the one you do not want
   rather than count on it.

The first rule is there because of the Backrooms. All four fuse boxes are
copies of one mesh, and that mesh is called `Fuse Box 2` inside every box. The
game used to take the mesh inside `Fuse Box 1` as box 2. Box 1 then showed a
2, and the real Fuse Box 2 showed no number at all. A lone Part is still
wrapped in a Model of its own, as before, but never a part out of another
prop's model.

`studio-scripts/MapAudit.lua` prints the thing the game takes. When other things
share the name, it also prints a `passed over` line listing them, with the
reason for each one. A `second copy` in that list is worth a look: make sure the
game took the right one. If only parts of other props carry a name, MapAudit
reports the prop as not found and says why. If that part really is the prop,
move it out of the other prop, or group it into a Model of its own with the
prop's name; renaming it does not help. Otherwise add the real prop.

---

## The four clues, in order

They must be collected **in this order**. Interacting with one out of turn is
refused and the counter tells the player which one they are missing.

| # | Object | What it is | The digit sits in |
|---|---|---|---|
| 1 | `Clipboard` | Security report on a clipboard | `SQUAD ASSIGNMENT: 6` |
| 2 | `House Number` | Room sign on a wall | `ROOM 2` |
| 3 | `ID Card` | Officer's badge | `ID: 9` |
| 4 | `Note` | Handwritten post-it | `squad, room, id, then 4.` |

The code is those four digits **in that order**. All four change every round.

### The wording changes too, not just the numbers

Each of the four documents has **three phrasings**, one picked per round from the
same roll that picks the digits. The clipboard is always a security report — so
the prompt and the "found" line stay true — but it is a formal report one round,
a shift handover the next, and a night patrol sheet the one after.

That matters more than it sounds. With one fixed wording, a player who has read
the clipboard once knows to look at `SQUAD ASSIGNMENT` without reading the page,
and the investigation quietly becomes a lookup.

### The digits are hidden until collected

Every document is legible from the first second of the round, but the one field
that matters reads `████` until that clue is picked up. That is what
makes the order mean anything — with all four digits readable from across the
room, the counter and the sequence would be decoration.

### Where the text goes

| Prop | Has a TextLabel already? | What happens |
|---|---|---|
| `Note` | yes — `Post Note > SurfaceGui > TextLabel` | **your label is used**: the page goes in `.Text` and is shrunk to fit |
| `House Number` | yes — `SurfaceGui > SIGN` | **your label is used**: the page goes in `.Text` and is shrunk to fit |
| `Clipboard` | no | a SurfaceGui is made on the **Top** face |
| `ID Card` | no | a SurfaceGui is made on the **Front** face |

A label you built always wins — it is positioned against geometry the code has
never seen, and covering it would throw away the only work that knew where the
text should sit.

**The text shrinks to fit your label.** A label is usually sized for the few
words typed into it, and a round writes a whole page, often ten lines or more.
Without help the rest ran off the bottom: the note showed its first few lines,
and the Backrooms' television cut off the line that holds the box number. So
the game turns on `TextWrapped` and `TextScaled` on your label and adds one
`UITextSizeConstraint` called `FL_ClueFit`. The text gets **no bigger than your
label's own `TextSize`**, so a short page keeps the size you chose. It gets no
smaller than a quarter of that size, and that floor is never above 6. A label
that showed two lines holds about eight at the floor, so the lines with the
digits in always fit. On a very small label the last line or two of a long
page (usually the signature) can still be cut off.

**The page keeps a margin.** Shrunk to fit, the longest line ran right to the
label's edge, and on paper drawn tilted inside its label that is off the sheet
(the Backrooms' `Clue 2`: "AFTER THE FIRST ONE YOU"). So the game also adds a
`UIPadding` called `FL_CluePad`, 5% of the label on every side, and the text
fits inside that. If your label already has a `UIPadding`, yours is used and no
margin is added.

The constraint is added once and reused every round. The margin is added with
each round's first print and taken off again when the round ends and the page
is emptied. Neither is ever doubled. If your label already has `TextScaled` on,
only wrapping and the margin are added. If it has a `UITextSizeConstraint` of
your own, the game uses yours instead of adding `FL_ClueFit`, and turns
`TextScaled` on so that it applies. The labels the game makes itself
(`FL_Clue`, on the Clipboard and the ID Card) keep the fixed text size in
`PuzzleConfig.lua` and a margin of their own. The close-up reader always shows
the whole page, at any size.

For the two that need one made: set the model's `PrimaryPart` to the flat part
you want the text printed on. If the face comes out wrong, change `face = "Top"`
to `"Front"` (or `Back`, `Left`, `Right`, `Bottom`) for that clue in
`src/shared/Config/PuzzleConfig.lua`.

Give `Note` and `House Number` a `PrimaryPart` as well: the part their SurfaceGui
is on. Your label still gets the text without one, but the Output then warns
`"Note" has no PrimaryPart, so its document was drawn on "Part"`.
`studio-scripts/MapAudit.lua` names every clue that will get that warning, and
the part to pick.

**Do not put `FL_Slot` on a clue prop.** That is the instant-pickup path — any
survivor within 10 studs would pocket the document and destroy it.

---

## The counter

A card appears at the top of the screen for the whole team on Clinton:

```
CLUES  0/4
SEARCH THE BUILDING
```

It moves for everybody when anybody finds one, and whoever found it is named in
the subtitle line. At 4/4 it reads:

```
CLUES  4/4
HEAD TO THE FRIED CHICKEN DOOR
```

Out of order, it says which clue you actually need:

```
COLLECT THE SECOND CLUE FIRST — ROOM SIGN
```

It sits faded and brightens for a second and a half whenever it changes, and it
disappears the moment the vault opens — what happens after that is a horde, and
a clue counter is the least useful thing on the screen during one.

---

## The guide to the loot room

In a **Classic** round the game leads the team there, step by step and in number order, on
every map that has a loot room. It is Campaign's guide on another job: the same sign over the
thing, the same arrow beside the crosshair when it is behind you, the same soft outline from
60 studs.

| Map | What it leads to |
|---|---|
| Clinton | `CLUE 1` to `CLUE 4`, then the keypad |
| Zombieville | `GENERATOR 1` to `GENERATOR 5`, then the loot room |
| Backrooms | `CLUE 1` to `CLUE 4`, then the four fuse boxes in the order they say, then the door |
| Crossroads | a beacon that is out, then the loot room |

The card at the left says it in words, with an arrow that turns to it and how far it is:

```
LOOT ROOM  1/4
^ FIND CLUE 2      45m
ROOM SIGN
```

- **One step at a time.** The mark moves on for the whole team the moment anybody does the
  step. Somebody who joins late sees the step the team is at.
- **It gives nothing away early.** The code is on the card once all four clues are found
  (`TYPE 5832 AT THE DOOR`, and under it `HEAD TO THE FRIED CHICKEN DOOR`; a card with room for one line says the second until they are there), and on the keypad itself when it opens. The order of the fuse
  boxes is there once their four clues are read (`THE ORDER IS 3, 1, 4, 2`). By then the
  papers have said it to everybody.
- **In the Backrooms** a clue somebody has read already is passed over, and so is one that is
  not in the map: the other three say the fourth box as well. While there are papers to read
  the card counts them (`PAPERS READ 3/4`), and from then on the boxes.
- **On Crossroads** all four fires have to burn at once, so the team is spread out: each player
  is given beacons of their own by number, and the line under the sentence counts down the one
  that goes out next. Whoever is on the way to one stays on the way to it for as long as it is
  out, and a friend who is knocked down keeps theirs, so nobody is turned round in the middle
  of a run. With all of their own burning a player helps with the others, from the highest
  number down; alone it goes round the ring. When friends leave, the fires lit from then on
  burn as long as a team of that size needs.
- **It ends** for each player when they have been in the open room, or at its door where that
  is a door. Running past the back of it is not enough: they have not found the way in. From
  the moment the Last Light flare is up it stands down, and the arrow is the flare's.
- **Players can turn it off:** SETTINGS, GAMEPLAY, LOOT ROOM GUIDE. Then the card and the arrow to
  the open room are what they were before.

Not in Versus, in EVERY MAN FOR THEMSELVES or in Campaign. The words are
`PuzzleConfig.Guide`; what comes next is decided by `nextStep` in `PuzzleService`, and
`UI/ClueGuide` turns it into what the screen shows.

---

## What is in the room

Two more models, both **inert until the door opens** — no pickup attribute is
written and no tag is applied until then, so a player who clips through a wall
finds scenery.

```
Clinton
└── Puzzle
    ├── Clipboard          clue 1
    ├── House Number       clue 2
    ├── ID Card            clue 3
    ├── Note               clue 4
    ├── Flamethrower       loot — lying on the floor
    └── Dollar Stockpile   loot — interact once, pays the team (or Dollar Stackpile)
```

Same rule as the clues: put them in the `Puzzle` folder, or leave them where
they are in the loot room and the whole map is searched as a fallback. Names are
matched forgivingly. Don't tag anything.

### Flamethrower

Walk up to it and press interact. It goes into your **Primary** slot through the
ordinary floor-pickup path, so whatever you were carrying drops at your feet —
exactly like picking up any other weapon.

> **Not an ability slot.** The two ability slots hold permanent unlocks you buy
> and choose before a match — Shield, Turret, Field Medic, Cryo Blast, Airstrike.
> Putting a found weapon there would fight that system. Your description
> ("equip it, it's in your hand, you use it as a flamethrower") is a weapon, and
> Primary is where weapons live.

| | |
|---|---|
| Damage | 2 × 8 pellets at 600rpm — **160 dps point blank, 24 at range** |
| Range | 42 studs, useless past 40 |
| Fuel | 100, **no reserve** — ammo crates will not refill it |
| The point | **it sets things on fire** |

It is the worst direct-damage weapon in the game on purpose. The shotgun does
250 and the M249 does 373. What it does that they cannot is `ignites` — every
pellet that lands lights the target through the same `InfectedService:ignite`
the molotov uses, and a burning Common takes 25–45 a second until it dies
whatever you do next. Set a crowd alight and back away.

It cannot light a boss, for the same reason Incendiary Rounds cannot: an Apex
kept permanently alight is 150 free damage a second.

Never sold, never on an item pad, `floorOnly = true`. It exists in one place.

**It comes back.** Picking a weapon up destroys the world model, and a Clinton
round followed by another Clinton round does not reload the map — so the second
vault would have been empty. The first one seen is cloned aside and put back if
a later round cannot find it.

#### The held model — you do NOT need two copies

```
ServerStorage/                    (ReplicatedStorage works too)
└── Assets/
    └── Weapons/
        └── Flamethrower          ← one model, that is all
```

A first-person model **falls back to the world model automatically**. Put one
copy in `Assets/Weapons/Flamethrower` and it is used for the gun in your hands,
the gun on your back, and the gun other players see.

Only add `Assets/Viewmodels/Flamethrower` if you deliberately want a *different*
first-person model — lower-poly, or posed for a hand. The fallback goes one way
only: a Viewmodels entry is never used as the world model, because a prop built
for the first-person camera is the wrong thing for everyone else to look at.

The model in the loot room is separate from both. That one is the pickup lying
on the floor; these are what you hold once you have it.

#### Sounds — both wired

| Key | Id | Role |
|---|---|---|
| `FlamethrowerBurst` | `129504465599355` | Per shot, ten times a second. Quiet (0.38) and low priority, so it is a texture rather than a wall. |
| `FlamethrowerLoop` | `108835547890095` | A sustained bed that starts when the trigger goes down and stops when it comes up. |

Either alone would be wrong: ten bursts a second with no bed is a nailgun, and
a loop with no bursts has no attack. The loop is first-person only — teammates
hear the per-shot bursts through the ordinary world audio, because a looping
emitter per shooter is a stream nobody asked for.

It is stopped on every path that ends firing, not just the trigger release: a
dry tank, a weapon swap, going down, a menu opening. A loop is the one sound
that keeps playing if nobody tells it to stop, and a flamethrower still roaring
after you switched to a pistol is a bug that survives a whole playtest because
everyone assumes somebody else noticed it.

The burning it causes already has sound — that is the existing fire system the
molotov uses, and it needs nothing new.

### Dollar Stockpile

Either spelling works: `Dollar Stockpile`, or `Dollar Stackpile` with an "a" as
the other maps spell it. Interact once. **Everyone on the team gets 350 Dollars
each** — not split, so the team is not poorer for having four people in it. Then
it is spent: the tag comes off before a single dollar is paid, so two players
reaching it on the same frame cannot claim it twice.

---

## What happens when the code goes in

1. `ACCESS GRANTED`, the lock sound plays on the keypad.
2. The `Door` part fades out and stops colliding.
3. The whole team is paid in Dollars, and the map's item spawns restock.
4. **The horde comes.** `DirectorService:triggerPanicEvent` fires at the door —
   the same crescendo a panic trigger runs: three waves of 22 over 45 seconds,
   spawning around the vault rather than around the team.

A supply room you have to hold is a decision. A supply room you walk into is a
vending machine.

## Your existing KFC Code Door

**Its script and all twelve of its ClickDetectors are destroyed when the map
loads.** `MapService.sanitise` strips every `LuaSourceContainer`,
`ProximityPrompt` and `ClickDetector` out of every map, because the game has its
own interact system and a second one on the same geometry is a button nothing is
listening to.

So a revised version of that free-model script cannot work here — it would be
deleted before it ran. Nothing needs replacing, though:

- The **buttons stay as scenery**. B0–B9, Clear and Enter keep their decals.
- Walking up to the assembly and pressing the interact key opens a keypad panel
  drawn by the game, which works on mouse, gamepad and touch alike.
- The **`Door` part** fades out and stops colliding when the code is accepted.
  Fading rather than sliding, because a door built into a wall has nowhere to
  slide to.

The code is checked on the server. The client's keypad has never seen the
answer.

---

## The Backrooms fuse boxes' numbers

The Backrooms has no vault, but its fuse boxes use the same text rules. Each of
`Fuse Box 1` to `Fuse Box 4` gets its number printed on the box's `PrimaryPart`,
on the faces set by `face` in the Backrooms `fuses` table in
`src/shared/Config/PuzzleConfig.lua`. That is **`Left` and `Right`**, the
supplied mesh's two broad panels. Whichever of them faces the room shows the
number, so a box hung the other way round needs no rotating, and the copy
pressed against the wall is never seen (a SurfaceGui only draws on its own
side). `Front` is a 1.8-stud edge against the wall, where the number used to go
and nobody could see it.

- Set each box's `PrimaryPart` to its mesh. That includes the real `Fuse Box 2`
  in `Backrooms Lootroom`, which was never checked before, because the game used
  to take box 1's mesh for it. MapAudit flags it if its PrimaryPart is missing.
- `face` takes one face (`face = "Left"`) or a list of them
  (`face = { "Left", "Right" }`), and the number is printed once on each. A box
  only needs turning in the map if it hangs edge-on, with neither broad panel
  facing the room.

## Turning it off

`PuzzleConfig.Enabled = false`, or simply do not put the props in the map — a
map with no keypad logs one line and plays the round it always would.

---

## What the player experiences

They find a keypad on a locked door. They have no code.

Somewhere in the building there is a clipboard: **SQUAD ASSIGNMENT: 5**, signed
by M. HARPER. There is a sign on a door: **ROOM 83**. There is a security badge
on the floor belonging to **MARCUS HARPER**, whose **ID** is **2** — the same
person who signed the report.

Three numbers, six ways to arrange them. Then they find the procedure taped to a
wall:

```
Enter the credentials in this order:

  1. SQUAD
  2. ROOM
  3. OFFICER
```

**5832.** Next round it is a different squad, a different room, a different
officer and possibly a different order.

---

## Adding another puzzle later

`PuzzleConfig.Puzzles` takes one row per map, and `template` names a module in
`src/server/Level/Puzzles/`. A template answers three questions — what values to
roll, what those values spell, and what each prop should read — and nothing else.
The keypad, the anti-exploit, the door and the reward do not know what a squad
number is, so a symbol sequence or a breaker-switch puzzle is a new file and one
config row.
