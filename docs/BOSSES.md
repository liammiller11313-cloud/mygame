# Bosses

Four creatures set `isBoss`. Two of them are fights and one of them is a hazard,
and that split matters more than the flag does — the Witch is meant to be tiptoed
past, so she is the only one with no health bar and the only one whose arrival
does not push the AI Director to its peak state. The set lives in
`InfectedConfig.PeakBosses`; anything that needs to tell a fight from a hazard
reads it rather than naming kinds again.

| | Health | Fire does | Bar | Counter |
|---|---|---|---|---|
| **Witch** | 1000 | 45/s | no | avoid her, or kill her in one go |
| **Tank** | 4000 | 80/s, for 8 s | yes | keep moving, fire in turns, burn it, bait a whiff |
| **Metallic** | 6000 | **25/s** | yes | don't be in the lane, then fill the window |
| **Bacteria Monster** | 3000 | 60/s, for 8 s | yes | burn it again and again, and stop standing still |

**Arms up means an attack is coming**, from these four and from every other
special. Both arms go up and forward for the whole of a wind-up and come down as
the blow lands or the charge starts; a Hunter and a Jockey keep them up through
the leap. It is the same sign a Common gives before it claws, so a player learns
it once. `Support.telegraph` in each special's module asks for it, and
`InfectedBrain:telegraph` times the arms itself, so none can be left in the air.
Each screen swings them up and strikes them down (`InfectedMotion`); the server
only says when.
It changes nothing about when an attack lands or how hard. A body with an attack
clip of its own plays that for its ordinary claw instead.

**A boss answers heavy fire.** One hit of 100 or more, a shotgun up close, rocks its
chest and head on every screen and does nothing else. And at **75, 50 and 25%** of its
health the Tank, the Metallic and the Bacteria Monster each **stagger once**: 0.6 s with
a cry of their own, and then they go on at the speed they had. Never out of one of
their own moves: it waits for the end of a swing, a throw or a charge, three seconds at
most, and after that it is left out. A hit that takes the bar past two of the marks is
one stagger. It takes no extra damage meanwhile, so all of it together is 1.8 s of a
fight, a breath and not a window. At the last mark the Tank and the Metallic have the
roar of their enrage for it. The Witch does not: she is up for seconds, not minutes. The
numbers and the switch are `HitFeelConfig.Stumble`.

---

## The Witch

**First she only cries.** When the next wave's dice hold her (wave 8 mostly, sometimes 11, and since alpha 79y
4, 6, 7, 9, 10, 12, 13 and 14 as well), she is put down as
the wave before it ends: 90 studs or more from everybody, with no line to anybody, whichever way they
look. The break then has no build-up music, she has no theme, and nothing on any screen names her:
not the callout, which used to shout *"WITCH!"*, and not the caption, which reads `[A WOMAN CRYING]`. The
dice are thrown once for break and wave, so it is no second roll, and the wave sends no second one.

**She wakes for:**

| | |
|---|---|
| somebody in clear sight within 35 studs, 18 crouching | her sobs come every 2 s instead of 5.5, and after 2.5 s of it she wakes. Back off in time and she goes on crying |
| a gun fired within 60 studs of her | at once. A blade is quiet |
| a wound, or somebody close enough to touch her | at once |

So a team can walk round her with its guns down. Until alpha 72 anybody in a clear line within 220
studs woke her, which was everybody: nine in nine woke a third of a second after they came, with one sob
heard. If there is no place with no line to anybody, any place that far off that nobody is looking at will do
after 25 seconds (`DirectorService`'s `WITCH_HIDES`). In Versus and EVERY MAN FOR THEMSELVES she comes with her wave.

**Awake** she screams, calls everything within 260 studs and a panic on top, again every 20 seconds,
and goes for whoever woke her at 30 studs a second. She has her music then, and only then. With nobody
within 220 studs for 25 seconds she sits down again. To hear her in Studio: `FL_DebugTest` = `Crying`.

---

## The Bacteria Monster

**Backrooms only.** The first creature in the roster that belongs to one map —
see `MapConfig.finaleBoss`, which replaces wave 15's boss on that map and
switches off its 50/50 substitution pool, because a boss exclusive to a map is
not exclusive if a coin flip can swap it for a Metallic. In that map's Campaign
it is the second of the finale's three waves, at the exit door (docs/CAMPAIGN.md).
**No other map ever sends him, and the Backrooms never end on anybody else** (the owner,
24 December). The rare finale, one round in six, is the map's own last boss at the
Harbinger tier: him in the Backrooms, a Tank everywhere else
(`GameModeConfig.RareFinale`).

### The answer it takes away

The other three each remove one habit and leave the rest — keep moving, don't
make noise, read the arena. Underneath, a team beats all three the same way, and
none of them touch it: **pick a room, cover the one door, put every gun on the
same target.**

This one takes the room.

### How

It is **slow**. No charge, no leap, walks below survivor pace. You can leave
whenever you like. You just can't *stay*.

It seeds **colonies** — growth on the floor that damages, slows you to 55%, and
keeps spreading after it lands. A colony is a wet heap of whatever the creature is
made of on a dark stain (black as tar for your own model, pale green for the box
figure), with glowing veins and blisters that throb. It swells as
the stain widens, and thin feelers run a stud or two ahead of it. The rim of the
stain is exactly where it starts to hurt; the feelers are harmless. Two sources:

1. **Where it walks**, on a slow drip every 26 studs. On its own that's a Spitter
   with a longer fuse.
2. **Where it's shot.** Every 300 damage it takes, a colony takes root a few
   studs short of whoever it's chasing — which is whoever has been shooting
   hardest.

That second one is the fight. Four guns on one target from one doorway is the
fastest possible way to make that doorway uninhabitable. The better a team is at
the fight they already know, the sooner they have to leave the place they were
winning it from.

### The counter is fire

**While it burns it stops seeding entirely.** Damage taken while alight isn't banked
either, so burning it is a way to *stop* the blooms, never a way to defer them. It
burns for as long as it stands in the flames and eight seconds more, and each second
is a fiftieth of it (`burnDamagePerSecond` 60 of 3000). Until alpha 79x it was 200 and
never went out: one bottle was the whole fight, in fifteen seconds.

That's deliberate symmetry. The Metallic exists partly to take the opening
molotov away from a team that throws one at every boss; this hands it straight
back as the whole answer.

### It is not a damage race

3000 health — under a Tank's, half a Metallic's. The fight is a timer on the
team's **position**, not on its ammunition. At Metallic health the colonies would
eat the whole floor before it died, which isn't pressure, it's a wipe with a
longer preamble.

When it dies the floor clears and everyone gets their legs back. A finale that
left the map poisoned would make winning feel like losing more slowly.

### Your own model of him

He is the one in **Assets → Infected → Bacteria Monster**: a single mesh of black wire with bones in it
(`BackroomsFoundFootageMonster`). Leave him as he is, scripts, boxes and all. The game works on a copy.

A mesh like that has no arm to shoot at and no leg to move. So the server gives the copy a skeleton of parts
nobody sees, made after his own bones (`Assets/BoneRig`): from here on he is hit, moved, shoved and falls like
every other infected, and on every screen his bones go where those parts are (`Effects/BoneController`). The
claws and the rings at his head feel about by themselves. He is as tall as before, twelve studs.

No two of his limbs are alike, so he has moves of his own (`Config/InfectedPoses/BacteriaMonsterWire`). He leans on
his long left arm like a crutch and walks foot, claw, claw, foot, up over the long leg and down onto the short one. His
strike comes down with the whole body, and then he bends to you and looks. The green box figure that stands in
without the model keeps the old moves. He is one piece: whatever the gore is set to, no limb comes off him, and a
blast that takes his joints does not take him apart.

What you add to the model in Studio (a light, a hat, eyes) does not come along: the copy is made of the mesh and
its bones. And the bones have to keep their names. If one is gone he stands still and slides, and the Output says
which one is missing.

The Output says how he was taken: `BacteriaMonster 12.0x...  (supplied)`, and in Studio, a second after he comes,
`[SpecialPoses] BacteriaMonster: server and pose agree`.

### Adding another map-exclusive boss

One line: `finaleBoss = Enums.Infected.<Kind>` on that map's `MapConfig` entry.
`rollBosses` takes it from there — last wave only, pool off, tier dropped.

---

## The Metallic

The thing above a Tank, and deliberately not a bigger one. Every mechanic is
aimed at one of the three answers a team already has for a Tank:

- **Move as a unit** → the **pound**. A shockwave around its own feet. Standing
  shoulder to shoulder next to it is the mistake. The floor cracks for 0.7 s
  first (`MetallicPoundWind`), which cannot be taken for the drills that start a
  charge: one means get away from its feet, the other means step out of its lane.
- **Fire in turns** → the **charge**. It is *slower* than a Tank and can be
  walked away from — and then it crosses the gap in one committed line. Backing
  down a corridor is the mistake. Sidestepping is the answer.
- **Burn it** → **nothing**. `burnDamagePerSecond` is 25 against the Tank's 80.
  A team that opens with the molotov that always worked has spent it.

### The window

The charge always ends in an **overheat**: a couple of seconds rooted, silent,
taking **double damage**, announced out loud and shown on the boss bar, which
pulses and reads `EXPOSED`. Almost all of the damage this thing takes should be
taken in those seconds. A boss with no window is just a boss with more health.

Two ways to get one, and the second is the interesting one:

1. Survive the charge and wait for it to run out.
2. **Bait it into a wall.** The charge stops on world geometry, so a pillar
   behind you converts a dodge into a full window several seconds early. Reading
   the arena beats this thing faster than reading the boss.

The window is not free forever. Below a quarter health the window is **40% shorter**
and it decides what to do next sooner — the same quarter the Tank enrages on and the
same quarter the boss bar goes hot, so it is one tell learned once.

### It is not a sequence

What it does next is a weighted roll re-taken every few seconds and biased by
where the team is standing: close in it usually pounds, far out it charges, and
in the middle band it just keeps walking. Nothing is on a fixed cycle, so there
is no pattern to count.

---

## The Tank

Unchanged in the ways that matter — four thousand health, immune to a shove,
faster than a survivor who stops to shoot, swing and rock. What changed is that
no two of them are the same any more.

**He walks after whoever is nearest, and throws at whoever is furthest away** of those he can see
from 26 studs on. While he chases one, the others are not left to shoot in peace.

### The opening

Rolled when it stands up, spent within about ten seconds, and it decides what the
first thing you see it do is:

- **Charge** — straight in, roaring, no rock at all through the arrival.
- **Artillery** — opens at range with a rock, before anyone has necessarily
  found it.
- **Stalk** — walks in at survivor pace and **says nothing**. No roar, no
  announcement, only its footsteps, until either its clock runs out or it hits
  somebody — and then it roars. The audio cue a team relies on to locate a Tank
  is simply absent until it is already in the room. This is the frightening one.

### Tempo

Every body gets its own multiplier on every cooldown it waits out. Its real job
is the pack: two Tanks released three seconds apart on identical timing swing in
unison, which reads as one enormous attack instead of two, and a dodge that beats
one beats both.

### The swing

Rooted for 0.4 s with both arms up and a grunt (`TankSwing`, heard to 240 studs),
then the blow, across a 70° arc. A stalking Tank grunts too: it is the first sound
some players will ever hear from one, and it is the one that lets them step aside.

### Enrage

Below a quarter health it roars, moves 10% faster and acts noticeably oftener.
Deliberately modest — the last quarter of a Tank should be the hardest quarter,
not a different creature — and deliberately aligned with the boss bar going hot,
so the readout a team is already watching is the warning.

### The window

The Metallic's own notes make the case: *a boss with no window is a boss you
shoot continuously, which is the same as a boss with more health.* The Tank had
none. The opening, the tempo and the enrage all change what it does and when —
none of them is something a team can **punish**.

Now a swing that lands on nobody overextends it. It stays rooted where it stands,
takes **double damage for 1.5 seconds**, and the boss bar prints `EXPOSED` in the
same place the Metallic's overheat does. `TankStagger` is its own cue, pitched
above the Tank's other sounds and carrying 420 studs rather than 700 — it is for
the people close enough to act on it, not for the room.

Deliberately not a copy of the overheat:

| | Metallic overheat | Tank window |
|---|---|---|
| How you get it | granted at the end of every charge | **earned** by leaving a 70° arc during a 0.4s wind-up |
| Length | 2.5s | 1.5s |
| Cooldown | none — it is part of the loop | **8s**, so kiting is not a strategy |
| Announced | on screen, out loud | boss bar only |

The cooldown is the load-bearing part. A Tank swings on a 1.4-second cooldown and
a team walking backwards in a circle makes it miss every one of them; without a
cooldown that leaves it permanently at double damage and turns the hardest fight
in the round into the easiest. Eight seconds is roughly one window per rock. And
the enrage takes 40% of the window with it, for the same reason it takes 40% of
the Metallic's: the last quarter of the bar must not be where the fight gets
easier.

The behaviour the Tank was always built to demand — spread out, keep moving,
don't stand in front of it — is now the behaviour that kills it faster.

### What the rock looks like

A chunk of the road: a broken slab of asphalt with a scrap of yellow line on it,
the concrete it was laid on, in slabs of its own with the rebar torn out of them,
and the earth that came up with it in clods, with a few stones, a root and the
end of a pipe in it. It is built from 48 blocks, wedges, balls and rods sunk into
one another at odd angles, so the outline is a crooked lump whichever way it
tumbles, and it reads about as big as a 5.5-stud cube (averaged over every angle
it is seen from, its silhouette is 0.92 of the cube's). The Tank holds it over
its head, with its face left to be seen and the road tipped toward whoever it is
aiming at, turning with it, and it sheds a few puffs of dust a second. Once
thrown it trails a plume of dust and a faint streak, which marks its
arc in the dark, and where it lands it bursts into a cloud of dust that hangs,
with the plume, until it settles. The burst rock is set upright on whatever it
hit, so the cloud starts on the floor or against the wall, never half inside it.

Only the core counts: a 4.33-stud cube, unseen in the middle. It is still the
part named `FL_TankRock` that the throw moves, raycasts and detonates. Everything
welded to it is massless, never collides and never stops a ray, so the throw, the
blast and cover work exactly as they did. The layout is `Assets/TankRockModel`,
drawn round a core of that size, so changing `ROCK_CORE` in `Specials/Tank.lua`
scales the whole chunk.

---

## Where a boss is allowed to arrive

A Tank arrived on top of the Backrooms, and everything meant to prevent that did
its job and none of it applied.

`MaxHeightFromSurvivor` is the rule written to keep bodies off roofs and it is
**25 studs** — chosen against a city map, where a roof is far enough up that 25
excludes it. An interior ceiling is about twelve studs over your head, so the
roof of the building the team is standing *inside* sits well within the band. The
ground test did not object either: a roof is a flat surface with an upward
normal, which is the entire definition of a floor.

Height cannot fix it, because a mezzanine and a roof are at the same height. So
`SpawnPlacement` has two rules that can:

| Rule | Asks | Costs |
|---|---|---|
| **Overhead cover** | is the team under something, is this candidate under it, and is the candidate *above* them | one ray, only on maps where the team is covered |
| **belongsToMap** | is this floor part of the loaded map, or Terrain | nothing — the raycast that found the floor already knew |

Both halves of the cover rule are load-bearing. Cover alone would reject the
street outside a shop the team walked into, which is where the most ordinary
zombie in the game comes from. Height alone was the rule that already failed.
Together: *a roof is uncovered **and** above you; a street is uncovered and
beside you.*

Neither joins the relaxation ladder — widening a radius does not make a roof
reachable, it finds more roof. A search that rejects everything says so in the
log: `N above the team and out under open sky — a roof`, or `N standing on
something that is not the map`.

---

## How many people turned up

Every boss health figure on this page is the one of `InfectedConfig`, before the
team is counted. It is the only number in the table that used to be a constant,
and that was the single most over-tuned thing in the game.

A median primary does roughly 90 damage a second, reloads and all. Four survivors
put the 7,200 their Apex Tank has down in twenty seconds of that — the
ninety-second fight it was designed to be, once dodging is added back. One survivor
would need **eighty seconds of perfect uptime**, realistically well past two
minutes, while it chases them, and the finale wave is 130 seconds long. Solo, the
Apex was not hard; it was arithmetically impossible.

`GameModeConfig.Headcount` now carries a `bossHealth` column alongside the
population, spawn-rate and specials scales, applied by `InfectedService:spawn`
after the tier and elite multipliers:

| Players | ×health | ×health, Tank | Tank | Apex Tank | Metallic | a 2nd Tank, where a pack can come |
|---|---|---|---|---|---|---|
| 1 | 0.09 | **0.12** | 480 | 1,080 | 540 | never |
| 2 | 0.26 | **0.28** | 1,120 | 3,096 | 1,548 | never |
| 3 | 0.46 | **0.62** | 2,480 | 5,472 | 2,736 | never |
| 4 | 0.60 | **0.74** | 2,960 | 7,200 | 3,600 | 35% |
| 5 | 0.75 | **0.92** | 3,680 | 9,000 | 4,500 | 45% |
| 6 | 0.90 | **1.10** | 4,400 | 10,800 | 5,400 | 55% |
| 7 | 1.02 | **1.25** | 5,000 | 12,240 | 6,120 | 65% |
| 8 | 1.14 | **1.42** | 5,680 | 13,680 | 6,840 | 75% |

That is what a **usual** team meets. In Classic and Campaign it is multiplied by how hard this team
hits, from 0.65 to 2.25: see *He is made to match* below.

The first of the two went down with the guns (alpha 79x and 79y), so that a usual team has everybody but
the Tank down in about the time it always did. In the table of `GameModeConfig` the old numbers
are still written, and `BOSS_SHARE` beside it is what is left of them.

### He is made to match

One health for everybody was the wrong one for nearly everybody. In alpha 79x bots who shoot like good
players (two shots in three hit, a third of those the head) had the Tank down in 25 seconds as three and in
nine alone; with a fire bottle in 16. Bots who shoot like most people needed twice to three times as long
and lost one fight in six. What was right for the first was a massacre for the others.

So when one of them gets up, the server asks how hard this team hits (`Round/TeamForm`): how many of
their shots have hit this round, times what the gun in their hands does in a second with the reload counted
in, against a usual player's 45 in 100 with the free UMP-45. The team's is the middle of theirs. It is read
once, when he comes, and holds for the whole fight. The numbers are `GameModeConfig.Form`; `Enabled =
false` gives everybody the table above. Not in VERSUS and not in EVERY MAN FOR THEMSELVES.

**The Tank has a number of his own** (`tankHealth`, the second column), so that how long he stands
can be set without touching anybody else: the owner wants about a minute of him for a team of three.
`GameModeConfig.bossScale` says who gets which. The other one still counts for an Apex and a
Harbinger, in VERSUS and in EVERY MAN FOR THEMSELVES. The second and the third of a pack have 40% of
the first one's (`PackTank`).

**What a hit is worth on him** (`GameConfig.BossRegionMultipliers`, for him, the Metallic and the
Bacteria Monster): head 1.25, chest 1, arm and leg 0.8, and a swing half of what it does to anything
else. On everything else a head is two and a half times the chest for a bullet and four times for a
blade, and there is no missing a head that size: whoever could aim had him down in a few seconds.

**Fire goes out.** Each second is a fiftieth of him, whatever the size of the team, and he burns for
as long as he stands in it and `burnSeconds` (8) more. A bottle he runs through takes about a fifth of
him, one he is held in for all of its 22 seconds six tenths. Up to alpha 79x he burned until he fell, 27 seconds after any
bottle, and more health did not help him.

**No crowd is begun on top of him**, nor of a Metallic or the Bacteria Monster, for 40 seconds at most
(`DirectorConfig.WaveShape.BossFirst`), whether he belongs to this wave or is left over from the one
before. A wave that waits so long has fewer zombies in it, up to about half when he stays to its end.
Campaign's finale is the exception: there everything comes at once.

A boss fight
alone is worse than its bar suggests for reasons the bar does not show: nobody
else is drawing its attention, nobody is picking you up, and every second is a
second you are the only target in the room.

Read off the **server roster**, not off who is still standing — the same rule
`RoundService` uses for the rest of the difficulty. A boss that got weaker as the
team died would pay a team for losing people, and this is the fight where that
would be most obvious.

Damage is untouched. A Tank hit is 24 whoever you are; the Apex's 32 is
deliberately four hits rather than five, because instant death is not difficulty.
Commons and ordinary specials are untouched too — their answer is how many
arrive, and a Common with less health would mean re-learning your weapon because
somebody left.

---

## What the round actually sends

`GameModeConfig.Waves` still puts a boss on **5, 8, 11 and 15**. That rhythm is
fixed. What is no longer fixed is *which* boss, or how many.

### Substitution

From wave 8 on, a wave may send something other than what it declares. A team
that has played four rounds knows a Tank is coming on 11; it should not also
know it is a Tank.

| Wave | Declares | May instead send |
|---|---|---|
| 5 | Tank | — nothing. This wave teaches the Tank. |
| 8 | Witch | Tank, 30% |
| 11 | Tank | Metallic or Witch, 40% |
| 15 | Apex Tank | Metallic, 50% |

On top of that a **Witch** may be out there in waves 4 (15%), 6 (25%), 7, 9 and 10 (30%), 12, 13 and 14 (35%):
`witchChance`. She is put down in the break before, as in wave 8. Not in VERSUS, and not in Campaign's overtime.

A **substitute never inherits the wave's elite tier**. Wave 15's Apex triples
health, which on a Tank is the finale and on a Metallic is eighteen thousand
health and a fight nobody finishes. So the last wave is either an Apex Tank or a
plain Metallic, and those are meant to be about equally hard by completely
different routes. The ELITE WAVE modifier follows the same rule.

> An Apex is not currently any *bigger* than a plain Tank, only tougher. Its
> tier asks for ×1.12 scale, and that is applied by writing the Humanoid's scale
> values — which the asset pipeline deletes from every template on purpose, so
> spawning cannot scale a rig twice. Health and damage land; size does not.
> Listed here because it is invisible from the config and surprising.

The callout always tells the truth. Whatever the wave *announced*, the shouted
line names what actually walked in. The one it never names is the Witch.

### The pack

A Tank can arrive with company, and **only** a Tank — two Witches is two ambushes
that never interact, and two Metallics is two charge lanes through one corridor.
Two Tanks is the one doubling that stays a fight.

Scaled by how many survivors are **on their feet** when the wave lands, not by
lobby size: four in the match with two of them down is a team of two for as long
as that lasts.

| Survivors upright | Second Tank | Third |
|---|---|---|
| 1–2 | never | never |
| 3 | 25% | never |
| 4 | 35% | 20% of those |

Only on waves that opt in (`bossPack`), which today is 8 and 11. Not wave 5 — you
cannot learn the fight from two of them — and not on an Apex, which is already
that wave's escalation. Pack members arrive three seconds apart so they come
through a doorway rather than as a wall.

---

## Models

Drop rigs into `ServerStorage/Assets/Infected/<Kind>/`. The folder may be named
whatever you called it: a definition can set `modelFolder`, which is tried before
the kind id — the Metallic ships as **`Assets/Infected/Metallic Boss/`** holding a
rig called `Metallic`, and that works as-is. Several rigs in one folder are
treated as variants and picked between.

Anything missing is grey-boxed, including the Metallic, so a wave that asks for
one always gets something. The server prints which kinds are still empty at boot.

### Size

Most kinds are sized by `scale`, a plain multiplier — right for anything standard,
since every Common and special is a normal humanoid rig.

**The Metallic is sized by `targetHeight` instead: 17 studs, whatever it arrives
as.** The pipeline measures the rig and works out the multiplier itself. Build it
at any size you like — the game will make it 17 studs tall and keep its
proportions. That is deliberate: a boss has to read as bigger than the last boss
*and* still fit through the doors the last one fits through, and neither of those
is a fact about the units it was modelled in.

Seventeen is measured against **a Tank**, which boots at about 13.6 studs — so
the Metallic is a quarter taller, unmistakable across a street, and every map is
already laid out to pass a Tank with room.

> This number was 14 for a while, against a Tank of 10.6. That 10.6 was the
> *grey-box* Tank — the fallback rig built out of parts when nothing is supplied,
> which the shipped game has never used. A real Tank is an artist's rig and
> measures 13.6, so the Metallic was arriving at x1.03 of one: the same size,
> which is the one thing this creature must not be.

The boot line prints every boss's finished size (`bosses (tall x wide)`) and
warns by name if one stands more than **1.35 x a Tank**. A ratio rather than a
number of studs, for exactly the reason above: nothing in the pipeline can know
an artist's units in advance, and the Tank can never fail its own check.

The rig is stripped on import: its own `Script`, `Animate` and `Sound` objects
are removed so nothing fights the game's audio or animation. Animation **ids**
are lifted out first, so a rig that carries its own clips keeps them.

## Movement

Two things a seventeen-stud body needs that a normal one does not.

**It cannot get stuck.** Two escalating answers, both on a three-second progress
check. First it stops trusting pathfinding and walks the straight line. If that
also makes no progress, it winds up and charges — and the charge moves the body
directly rather than through the navmesh, so a pathing failure physically cannot
block it. It has no jump at all (a machine on drills does not hop), which is why
the second answer has to exist.

**The charge follows the floor.** It is a horizontal move, so without correction
it would bury itself going up a ramp and fly going down one. Each frame it puts
itself back on whatever is underneath. Finding *no* floor ends the charge — so it
stops at the lip of a roof rather than launching off it, and a team cannot beat
it by standing near an edge.

## Audio

All seven `Metallic*` cues are existing samples re-pitched — see
`docs/AUDIO_NEEDED.md` for what they should be. **Wind**, **pound wind** and
**vent** are the three worth replacing first: they are the only warning before a
charge, the only one before the pound and the only signal that the window is
open, and the fight is unreadable without them.

The Bacteria Monster screeches every 9 to 15 s, with the owner's own recording, and can
be heard walking in between (`BacteriaStep`, wet, every 0.6 s while it moves, to 260
studs), so a team knows which side of a wall it is on. Two more of the owner's sounds are
his: one when his claws put somebody on the floor or finish them there (`BacteriaKill`,
to everybody near), and one for a single player who turns round and has him in front of
them (`BacteriaScare`, on that screen alone, with a start of the view: `Effects/BossScare`
says when, and when not).

What a special or a boss is heard to do can also be read: INFECTED CAPTIONS in
the settings writes `[TANK ROARS]  LEFT` on the subtitle line. The words are on
the sound's own row (`captions` in `AudioConfig`), so a new voice keeps them
and a new row has none until it is given some.
