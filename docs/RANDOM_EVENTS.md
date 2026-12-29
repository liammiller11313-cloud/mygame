# Random events

Something happens at a time nobody can predict, it lasts a minute or two, and
then it is over. **The game decides when and which. The map only provides the
objects an event needs.**

That split is the whole architecture. Adding a map costs nothing in the event
system; adding an event costs a row in `EventConfig` and a module in
`server/Events/Events`. `RandomEventDirector` never changes for either.

## What a map has to do

Nothing, to get most of it. Weather, the storm, the broadcast and the bonus work
on a bare baseplate.

For the rest, one folder:

```
<AnyMap>
└── Events
    ├── Lights            every light a blackout may take
    ├── EmergencyLights   the few that come ON when it does
    └── SupplyDrops       parts marking where a drop can land
```

Names are matched forgivingly — case, spacing, punctuation and a trailing plural
are all folded away, the same contract the medkits, ammo crates, vault props and
barricades use. **A map missing a folder is not broken**: the events that need it
are simply never offered there. That is the point of the split. (Blackout and
Power Failure are the exception: without `Lights` they look for the map's own
lamps, below.)

- `Lights` / `EmergencyLights` — point them at fixtures. **They need actual
  `Light` objects in them** (PointLight, SpotLight, SurfaceLight) — only a Light
  can be switched, so a folder of glowing neon bricks holds nothing a blackout
  can turn off. It warns by name at round start if it finds parts and no lights,
  and until the folder has a Light in it the game's own lamp search (below) is
  used instead. What gets switched is
  the `Light` objects inside them, never the parts, so the lamp posts stay.
  Every light is recorded with the state it was *already* in and put back to
  that, not to "on" — a fixture you deliberately left dark stays dark.
- `SupplyDrops`: optional, **a map without it uses open ground the game finds itself**
  (below). One part per possible drop site. **Name them well**: the part's
  name is read out to the team ("Drop is down near the *Rooftop*"), which is the
  only direction they get. A part left with a name that says nothing (`Part`,
  `Pad 3`, `SupplyDrop`, a bare number: every word one of
  `EventConfig.Drops.GenericWords`) gets a distance instead: *"Drop is down close
  by / a fair way out / across the map."* Put pads on open ground at street level:
  Campaign also uses them for its light towers and the helicopter's landing. A
  drop never lands within a light tower's ring radius + the pile's spread + 4
  studs (about 21 studs) of a light tower or any other Campaign prop's bounding
  box, because a tower can stand on the same pad, nor that near Last Light's
  flare while it burns, which is lit on one of them too; with no pad clear, the
  drop is not offered.

  What a drop looks like: a broken wooden crate in the middle of the pad, 2.6
  studs square and 2.7 high, the five pickups in a ring of 3.2 studs round it, and
  its orange and cream parachute lying up to 10 studs out through a gap between
  two of them, picked at random. A strobe on the lid blinks, which is
  how it is found at night; there is still no waypoint. The game builds it
  (`Assets/SupplyCrateModel`) and nothing has to be supplied. The crate stands on
  the ground under the pad, even when the pad was left a little over it. The
  parachute is only laid where the ground is fairly level and nothing half a stud
  high or more stands in the way (a lamp post, a low wall, a turret), so a pad on
  a small roof or between walls gets the crate without it.
  Survivors, the horde, shots and the TAKE prompt all go straight through both.
  They go with the pile when the drop is over.

## Maps with no `Events/Lights`: the game finds the lamps

None of the maps in the place has an `Events` folder today, so Blackout and Power
Failure use **the game's own lamp search** instead (`EventConfig.Fallback`). An
authored `Events/Lights` with at least one Light in it always wins, exactly as
before, and so does `Events/EmergencyLights`.

**What the search takes:** every PointLight, SpotLight and SurfaceLight in the
live map's parts and attachments that is switched on. **What it never takes:**

- anything inside the radio mast (`Finale Beacon`), in every mode, so its red
  aviation lights neither go dark in Classic nor count as lamps;
- anything tagged as a puzzle prop, pickup, ammo crate, light tower, Campaign
  prop or red light (`DestructionConfig.ProtectedTags`, `FL_LightTower`,
  `FL_CampaignBeacon`, `FL_CampaignRedLight`), or **`FL_KeepLit`** (below);
- anything in an `Events` folder, outside the map, or in `Workspace.FL_Campaign`
  (the light towers and their puzzles);
- a light already off, one in a broken part, or one named `FL_` (the game's own);
- **a fire**: the light's own part holds a Fire, Smoke or ParticleEmitter or is
  named for one, or its nearest Model is fixture-sized (24 studs or less) and
  holds one or is named for one. Named for one means *fire*, *flame*, *torch*,
  *candle*, *campfire*, *bonfire* or *brazier* as a whole word ("Barrel Fire",
  "Wall Torch 2"; not "Firestone", and not "Fire Station", "Fire Exit" or "Fire
  Alarm"). A building-sized model's name never counts, so the lamps of a "Fire
  Dept" go dark like any other. A power cut does not put out a fire.

**`FL_KeepLit`** keeps a fixture lit with no code change: in Studio, give the Light,
its part or any model above it the tag `FL_KeepLit` (Tag Editor, or the Tags row
in the Properties panel). Everything under it stays on through both events.

**`MinLamps` = 8.** Fewer lamps than that after the skips, and the two events are
not offered on that map. From the tester's measurements: Zombieville and
Crossroads have none besides the mast (all 15 of their Light objects are inside
it, so no blackouts there), Clinton about 36, the Backrooms about 400. The list
of candidates is built once per map at the round's prep, a few hundred instances
a frame (`SliceSize`), and the events are not offered until it is built. When it
is, the Output says what a blackout would take, for example
`[RandomEvents] Clinton: no Events/Lights; the game's own search finds 36 lamp(s) a blackout would take, of 51 Light object(s)`.

`studio-scripts/MapAudit.lua` says the same in Edit mode, counted by the same
search: `no Events/Lights: blackouts use the map's own 36 lamps`, or
`no Events/Lights and only 0 lamp(s) besides the radio mast: no blackouts here`
(`no Events folder` on a map with none). It leaves out what a round tags as it
arms (map items, ammo crates, the puzzle's props), as the round does; the round's
own line is the live count.

There are no emergency lights from the search, so a Power Failure on these maps
is total dark carried by the flashlights, and its line says so: *GRID FAILURE —
NO EMERGENCY LIGHTING* instead of *EMERGENCY LIGHTING ONLY*. Its opening flicker
only touches the searched lamps within `FlickerRadius` (160) studs of the team,
nearest first, at most `FlickerMax` (80); the rest simply go dark when it fails.

The other knobs, all in `EventConfig.Fallback`:

| Field | Default | |
|---|---|---|
| `Enabled` | `true` | `false` is exactly the old behaviour: only an authored `Events/Lights`, and the `Events` folder looked up afresh on every draw |
| `Versus` | `false` | Versus keeps only authored `Events/Lights` |
| `SkipMaps` | `{}` | maps that never use the search, e.g. `table.freeze({ "Backrooms" })` |
| `FireWords`, `NotFireAfter`, `FireModelSize` | | the fire test above |

A lamp shot out during a blackout stays dark when the lights come back (no light
inside a shattered lens), and the next round puts it back lit, as it was before
the blackout.

Lights can only switch Light objects. Neon lamp lenses, light beams and glowing
signs keep glowing in a blackout, on an authored map as well.

## Maps with no `Events/SupplyDrops`: the game finds open ground

None of the maps in the place has one, so until alpha72 there was no supply drop anywhere
and no Last Light at the end of Classic. Now the game looks for the places itself
(`server/Events/OpenGround.lua`): the spots Campaign's own finder tests for its light towers,
kept only when they are level, dry, have room round them and open sky over them. Then Roblox's
pathfinder is asked for a way from the team, and only a place it reaches in **500 studs on foot
or less** is used, at most five tries at a time.

- **Last Light** looks 10 seconds before the flare, 80 to 320 studs from the team. The flare may
  be up to 8 seconds late while the answer is coming. No way, no flare, and the round is won as it
  always was; the Output says why, once.
- **A supply drop** lands 60 to 220 studs from the team, on a place a way was found to as one of the
  waves started, never near a light tower. The radio gives a distance: *"Drop is down a fair way
  out."* Name a part of your own for a place to be read out.
- **Not in the Backrooms**, or on any map under one roof.

A few seconds into a round's prep the Output says what was found:
`[OpenGround] Zombieville has no Events/SupplyDrops; the game found 31 open place(s) of 45 itself (28 ms), for Last Light's flare and supply drops`.
A part in `Events/SupplyDrops` always wins: with even one there, nothing is looked for.

## The events

| | Weight | Runs for | Needs from the map | From wave |
|---|---|---|---|---|
| Bonus | 24 | 90 s, or until it is met | — | 3 |
| Emergency broadcast | 18 | 30 s | — | 1 |
| The one that does not turn | 16 | 60 s at most | not in Versus | 3 |
| Heavy rain | 12 | 120 s | a sky (not the Backrooms) | 1 |
| Something is knocking | 30 | 14 s | not in Versus | 3 |
| Dense fog | 10 | 105 s | — | 2 |
| Thunderstorm | 8 | 135 s | a sky (not the Backrooms) | 3 |
| Zombie surge | 18 | 60 s | — | 3 |
| Blackout | 10 | 90 s | `Lights`, or 8 lamps the game finds | 3 |
| Supply drop | 8 | 150 s | `SupplyDrops`, or open ground the game finds | 2 |
| Power failure | 8 | 120 s | `Lights`, or 8 lamps the game finds | 4 |

| The lights go | 18 | about 24 s | 5 lit lamps within 200 studs of the team | 4 |
| Car alarm | 14 | until it is shot | a car, or a window that breaks | 2 |

The last two are **quiet**: no banner, no siren, no line. What happens says it.

Weights are relative, not percentages — the pool changes every draw, so the same
weight is worth more in a round where fewer events qualify. The surge and the knocking weigh more than
they look: they are in the pool only when this wave or the next has a place for them. And a fright (below)
weighs its own weight once more for every event since the last one that was none.

A map that is all under one roof says so with `indoors = true` on its row in
`MapConfig` (the Backrooms does). It then has no rain and no thunder; fog it may have.

## The frights

What comes at the team, as against what is only in the air: every event with an
`intensity` of 0.4 or more. The two new ones say nothing on any screen (`quiet`): what happens
says it. None is drawn while somebody is down, within 20 seconds of a boss (60 of a Witch), or
within 60 of the last one (`EventConfig.Frights`).

**They wait for their moment.** The draw falls anywhere in a wave, and a wave has a shape
(`Director/WaveShape`): quiet, a howl, a wall, clearing up, calm. A fright in the wall is lost and
one in the calm takes away what the team has just earned. So a surge, a knock or the one that does
not turn is kept after the draw, and begins when the wave has room for it (`server/Events/Moment.lua`),
never in the last wave, nor in 10 and 13, which are one long silence already. If none comes in 90
seconds the draw is given back and there is another 15 seconds later. A draw that falls while somebody
is down or a boss has just come is put off by up to a minute when the last event was no fright either. The Output says
`[RandomEventDirector] Knocking: its moment has come`, or `... waited, and its moment did not come`.

**Silence, then the surge.** In the quiet at the top of a wave with 25 seconds left and no boss: the
groaning and the music stop and for 6 seconds nobody comes. One howl, far off. With it the banner,
and no siren over it. 3.5 seconds later the crowd, most of it from the side of the howl. It never
falls into a break any more.

**The one that does not turn.** After a wave's last wall one Infected stands alone in the open, 45 to
110 studs off, its back to you, and does nothing, through the whole break.

- Come within 14 studs (6 crouching), fire a gun within 60, or hurt it and leave it standing, and it
  turns round and screams for a second and a half. Then a crowd comes to that place.
- Kill it in one go, or before the scream is out, and nothing comes: *"Nobody heard it. 10 XP each."*
- Leave it alone, and at the next howl it goes with the others, or after a minute by itself.
- At most twice a round.

**Something is knocking.** Three heavy blows from close by and out of sight, a pause, three more,
faster. At 8 seconds it gives, and a few come out of there: 3 for one player, 4 for two, 5 for three
or four. Whoever plays without sound reads `[SOMETHING IS POUNDING]` with the side. The place is
45 to 80 studs off, nobody has a line to it, and a path from it to the team was found first. At most
once a round.

**The radio can see you.** Half of the broadcasts are not the radio. After the same blip a voice called
`???` says what is true at that moment: *"There are three of you."* ... *"One of you is a long way from the
others."* ... *"Turn around."* Far is 60 studs from the nearest friend. Whoever is still alone 12 seconds
after it said so meets a Hunter, if the wave has room for a special and no wall is on. When
everybody is together it is *"Good. Stay together."* and nothing comes. One player alone hears lines
of his own, and no Hunter. Its words are `EventConfig.Watcher`. No broadcast begins within 8
seconds of another voice, and between its lines it waits for whoever else speaks: Campaign's RADIO
and this one used to talk into each other.

Two frights are not events, and nothing draws them:

- **The crying.** When the next wave's dice hold a Witch, she is put down as the break begins
  (docs/BOSSES.md).
- **The sleepers.** One of a nest breathes, slow, and is heard from about 70 studs. They wake with a
  shriek of their own. In Campaign a nest lies as near to the next tower as it can, never within 25
  studs of what opens it. And the horde's own cry is heard at most once in 4 seconds within 60 studs:
  it was twice a second all round, and meant nothing.

## The lights go, one by one

Far down the street a lamp dies with a clack. Then the next, nearer. After 8 seconds the last one
goes over your heads, and for 5 seconds it is dark and nobody new is sent. Then something comes from
the end where it began (six times in ten: a handful of Infected, or one Hunter for a team of two or
more), or nothing does. The lamps come back a little later, the near ones first.

- Drawn like any event, **about one round in four** on a map with lamps (Clinton, the Backrooms),
  once a round. One that is drawn in a break, at the end of a wave or with a boss up waits up to a
  minute for a better moment.
- **For certain in wave 13**, THE LIGHTS ARE GOING, in Classic and Campaign, 4 seconds into it, and
  dark until that wave's own horde has come in. It runs beside whatever event is on. On a map with no lamps near the team
  (Zombieville, Crossroads) the light in the sky fails for 4 seconds instead. If a blackout has the
  lamps already, nothing more happens to them. A drawn one that is still waiting as wave 13 begins makes room
  for the promised one, so the lamps go once in it and not twice.
- Each lamp goes off once and comes on once, never a flicker. When anybody in the server has REDUCE
  MOTION on (their own choice in SETTINGS), they go in four groups.
- It takes the lamps a blackout would (`FL_KeepLit` keeps one lit), and a neon lens goes dull with
  its lamp. Everything is put back as it was, also when the round ends in the middle.

## The car alarm

A parked car near the team gets a small red light on its dash, and nobody is told. For the rest of the
round, a shot or a swing that hits that car sets it off: its lights blink, its horn goes for 25
seconds, and the nearest Infected in earshot (150 studs) walk to **the car**, not to you. Shoot it once more
to silence it, or use it: they are all standing round one spot. When it stops they come for you. At most two
are armed a round. The turret, a Tank, a Charger and explosions never set one off.

**Nothing has to be placed.** The game finds the map's cars by name: a model with one of these as a whole word,
*car, truck, van, taxi, bus, police, ambulance, jeep, sedan, SUV, pickup* ("Police Car", "Truck2",
"Old_Van"; not "Cardboard", and not "Bus Stop" or "Police Station"), 8 to 34 studs long. When the map
loads the Output lists them: `[AlarmService] Zombieville: 4 car(s) can have an alarm: Police Car, Truck x2, Van`.
**If a car you can see is not in that line, its name is the reason: rename the model.** A map with no car has shop
alarms instead, a red box over a window that breaks (shoot the box to stop it); one with neither has none.

The horn is a real one since alpha 79 (`CarHorn` in `AudioConfig.Event`): one honk, cut to 0.55 s and played every 0.9.

## The bonus

The one event that asks for something and pays for it: a short goal for the whole
team, met by fighting where they already are.

| | 1 player | 2 | 3 | 4 | 8 |
|---|---|---|---|---|---|
| `PUT DOWN n INFECTED` | 11 | 19 | 31 | 41 | 92 |
| `GET n HEADSHOT KILLS` | 4 | 6 | 10 | 14 | 31 |

- One of the two is drawn, and announced: *75 XP BONUS: PUT DOWN 19 INFECTED IN 90
  SECONDS*. The count and the clock then stand on the banner (below).
- **Everybody in the round gets the same 75 XP** if the team gets there
  (`ProgressionConfig.Xp.Bonus`), whoever did the killing, so two friends never
  race each other to the same body. The dead are paid, and so is somebody whose
  connection dropped, who is back and waiting for the breather; somebody who has
  gone to the menu, or has only been watching, is not. It is banked at the round's
  end with the rest of the round's XP, win or lose.
- Missing it costs nothing, and nobody is told they missed it.
- It has no place on the map, on purpose. In a game for two, a goal across the
  map is one of them walking away from the other. It writes no objective line,
  moves no arrow and touches nothing of Campaign's.
- It starts only while a wave is being fought (in a breather it declines, and the
  draw goes to another event), at most once a round, and never in Versus. POWER ON
  and the end of a round stop it unpaid, like any other event.
- Nothing is tallied twice. It reads `kills` and `headshots` off `StatsService`,
  the numbers the results poster prints, and pays by adding one to that service's
  `bonus` for each player. No client is asked anything.

The numbers are `EventConfig.Bonus.Goals`: `full` is what four players are asked
for, and any other number of players gets its share by the scale the horde itself is sized
with (`GameModeConfig.Headcount`'s `population`). They are first guesses. The
Output says how each one went, `[RandomEvents] the bonus is done: 19 INFECTED, and
2 survivor(s) paid` or `the bonus was not met: 12 of 19 INFECTED`, which is what to
correct them with. To ask for something else, add a row: any counter `StatsService`
keeps can be a goal, and `scripts/touch_hud.py` says so if its word is too long for
the banner.

It also comes once in the wave after a break in which the radio had no place for any of its jobs
(`JobService`, docs/CLASSIC.md), unless the round has had it.

## Timing

```
round starts → wait 100-210 s → is anything eligible? → draw by weight → run it
     ↑                                                                     │
     └──────────────── wait 50-130 s ←─────────────────────────────────────┘
```

Nothing is rolled per frame. One time is chosen and written down; the tick is two
number comparisons. That matters beyond cost: a per-frame probability produces a
geometric distribution — events clustering early, occasionally none at all — and
no tuning fixes the shape. Scheduling gives a flat distribution inside a band the
config states plainly.

Nothing starts after **12:50** of a 15-minute round, which is when its last wave
does. The finale is the hardest part of the mode already.

**The final wave is never fought in the dark (Classic).** A Blackout or a Power
Failure may start only if its whole run ends before the last wave starts: the
wave table puts that at 12:50 (770 s), so a Blackout (90 s) can start up to
11:20 and a Power Failure (120 s) up to 10:50. Those are times since prep opened;
the HUD clock counts down from 15:00, so on it the last wave starts at 2:10 left,
a Blackout can start no later than 3:40 left and a Power Failure no later than
4:10 left. Worked out from the wave table and
the event's own duration, not written down anywhere, so changing either moves it.
Last Light's run to the flare, the last wave and the sleeper nests that wake when
the lights come back all stay out of the dark. Versus and Campaign are unchanged
(Campaign's finale already refuses every event).

### What that produces

Ninety-eight whole Classic rounds on the bench, of the 17 minutes a round had until alpha 79y, 24 or 25 on each of the four maps' stand-ins, one to four
players, the real server code with the lamps and cars of alpha72 in it, and nobody fighting: whatever came was
taken away by a clock, and somebody was down about an eighth of the time.

- **3.7 events a round**, of them 1.4 a fright. First one between 1:40 and 3:30.
- **Rounds with no drawn fright: 26 in a hundred** on Zombieville and Crossroads, which have no lamps, 25 on
  Clinton, none on the Backrooms. By the old rules it was 72 and 51. With the crying and wave 13's lights
  counted, 8 in a hundred have none at all.
- Rounds in a hundred that see each: the crying 65, the one that does not turn 55, the bonus 47, the
  broadcast 46 (24 of them the voice that can see you), an armed car 38, fog 35, rain 29, the storm 19, the
  surge 16, a supply drop 13, the knocking 12, its Hunter 6; with lamps the blackout 31, the lamps one by one 25,
  the power failure 17.
- No surge began in a break, and 1 Infected was up at the end of the break after one, as after any other wave.
- Nothing was left behind when a round ended.

The numbers move by ten in a hundred either way from one set of rounds to the next. Losing early means fewer:
the first event comes in wave 2 to 4.

## What it refuses

Eligibility is checked at the moment of the draw and never cached, because every
term in it can have changed since the last one:

- the round is running, with survivors up
- the event's time and wave windows contain now
- a dark event (Blackout, Power Failure) ends before Classic's final wave
- its own cooldown has expired
- a non-repeatable event has not already run this round
- the module says this map supports it
- a fright: nobody is down, no boss has only just come, and the last fright is a minute ago
- **and it is not a second heavy event in a row** — two 0.8-intensity events back
  to back is a difficulty spike no configuration asked for
- in Classic, while the radio has a job for the team or one is due: only the events with `besideJob` in EventConfig, which
  are the rain, the fog, the storm, the caller, the knocking, the lights going one by one and the car alarm. While THE
  POWER has the lamps out, or a job with `dark` is about to begin, no blackout, no power failure and no walking lamps

Empty pool → the draw is skipped and rescheduled. A round where nothing qualifies
is a legitimate round.

**A start can decline.** An event that looks and finds nothing to do (a supply
drop whose pads are all inside a light tower's clearance, a blackout with no lamp,
a bonus drawn in a breather) returns `false` and a reason instead of starting.
Nothing is announced, its cooldown is not spent, the reason is printed in the
Output, and the same draw goes to the next event in the pool.

**The sleeper nests.** A Blackout or a Power Failure ending wakes every nest on the
map (SleeperService). Not when Campaign's POWER ON is what ended it: the nests
sleep on and wake on their own terms (gunfire, a touch, a hurt sleeper, or giving
up), rather than all at once on top of POWER ON's horde.

**One event at a time**, deliberately. Two at once is one confused thing rather
than two legible ones, and the banner can only say one name.

Which means a `conflicts` entry can never be a genuine overlap — so it means
**"may not immediately follow"** instead. Rain ending and a thunderstorm starting
straight after is one storm that appeared to restart; a blackout chased by a
power failure is the lights going out twice with an explanation in between. Both
are what somebody writing `ConflictsWith` wanted to prevent. Costs almost
nothing: by the timing of alpha71 it was 2.49 events per round with the rule, 2.48 without.

## What it reuses rather than rebuilds

| Event | Runs on |
|---|---|
| Rain / fog / storm | `AtmosphereService:setWeather` — a mood, like the boss mood |
| Zombie surge | `DirectorService:hush`, then `triggerPanicEvent` with a lead: the existing horde |
| The one that does not turn | an ordinary Common held as a nest's are (`InfectedService:setDormant`), then `triggerPanicEvent` |
| Something is knocking | `DirectorService:sendFrom`, out of the very place |
| Supply drop | `ItemPlacer:spawnPickup` — the existing pickups, and the map's own medkit model. The crate among them (`Assets/SupplyCrateModel`) is only a look |
| Broadcast, drop callout | `RoundService:announce` — the existing subtitle voice |
| Bonus | `StatsService`'s own `kills` and `headshots` to count, its `bonus` to pay — the round's XP |
| Every announcement but the bonus's and the surge's | the banner, plus `AudioConfig.Event.Siren` |

**No weather event writes to Lighting.** `AtmosphereService` already recomputes
the whole look every tick from the round clock plus whatever moods are active, so
a weather event sets a mood and clears it — there is no old value to save and
none to lose. A module that errors mid-event, a round that ends mid-storm, a
server that hitches: all leave a blend between 0 and 1 that decays on its own.
Every grade still passes through the readability floor, so no event can make the
map unfightable.

## The banner

`🚨 RANDOM EVENT 🚨  HEAVY RAIN` appears directly under the round clock and wave
pips, with the siren, and is gone after four seconds. Its place is a slot of
`UI/TopStack`, under the boss bar, the objective and Campaign's card. On the
narrowest phones it is `HEAVY RAIN` alone, which is what fits between the pad's
buttons, and on any phone it waits while the HUD's own warning is up under a boss
bar.

It is the *announcement*, not a status bar — what is happening afterwards is the
weather, the dark and the noise.

**The bonus's banner is a counter**, `BONUS   12 / 19 INFECTED   0:41`, because there
is nothing else on the screen to read its count or its clock off. It stays up until
the event is over, two seconds longer when it is met, with `DONE` where the clock
was. The number jumps as it moves (not under Reduce Motion), the clock is red for the
last ten seconds, and it stands still through a pause. There is no siren, which says
something is coming for you: it comes up with the sound a new objective makes, and is
met with a pickup's.

On a phone it does not stay. The strip under the clock is short of room there, and
the bonus is the one thing in it nobody has to do, so it comes up for four seconds as
it starts, as each quarter of the count goes by and as it is met, and for the last ten
seconds. It keeps out of the breather's countdown, and never puts the objective line
away (`EventController`'s `counterInTheWay`; `scripts/touch_hud.py` checks both).

The count, the target and the word after them are `FL_EventCount`, `FL_EventTarget` and
`FL_EventGoal` on Workspace, so a player who drops in halfway through reads the same
numbers as everybody else.

## Sounds

| Key | Id | |
|---|---|---|
| `Event.Siren` | `121756878891042` | real |
| `Event.Thunder` | `133005872302726` | real |
| `Event.Radio` | *(stand-in)* | the objective blip — passes for a transmission opening |
| `Event.CarHorn` | `127513531122725` | real |
| `Event.LampOut` | *(stand-in)* | the panel's switch, pitched low |
| `Event.RainLoop` | `5911952995` | real, and silent if Roblox refuses it: a wrong loop running for two minutes is worse than none |

The two stand-ins are one id each away from being real. The client plays the rain loop on the
rain volume, guarded on the id being non-empty.
The rain and the thunder follow AMBIENCE in SETTINGS; the siren and the radio are
SOUND EFFECTS.

The siren is played by the client only, on the banner's remote. It was briefly
played from both ends — server per player *and* client on the remote — which is
two sirens a frame apart. It and the bonus's two sounds, for the start and for the
goal, are played only where the banner is seen: in the main menu the banner is hidden
with the HUD, and the round behind it is somebody else's.

## Testing one

**In Studio, during a Play session**, with a round in progress (wave 1 or later):

1. In the **Test** tab, click **Current: Client** so it reads **Current: Server**
   (the command bar must run on the server; an attribute set on the client never
   reaches it).
2. In the command bar, run:

```lua
workspace:SetAttribute("FL_DebugEvent", "Blackout")
```

Any event id works: `Blackout`, `PowerFailure`, `SupplyDrop`, `HeavyRain`,
`DenseFog`, `Thunderstorm`, `ZombieSurge`, `EmergencyBroadcast`, `BonusObjective`,
`LightsWalk`, `CarAlarm`, `Caller` (the one that does not turn), `Knocking`. `EmergencyBroadcast:sees` is
the voice that can see you, and not one of the radio's. One that waits for its moment does not wait here. You
can also type it into Workspace's Attributes in the Properties panel while viewing the
server.

The event starts once, through the same start a drawn one uses, with its banner,
and the attribute is cleared at once, so setting the same id again runs it again.
It does **not** skip the map check: an event this map cannot host is refused, and
the Output says why, for example
`[RandomEventDirector] FL_DebugEvent "Blackout" not started: no Events/Lights; the game's own search finds 0 lamp(s) a blackout would take, of 15 Light object(s), under MinLamps 8, so no Blackout or Power Failure here`.
It also refuses while another event is running, or with no round in progress.
`BonusObjective` wants a wave being fought: in a breather the Output says
`[RandomEventDirector] BonusObjective declined to start: no wave is being fought`.

It **does** skip every other rule a draw obeys: the schedule, the time and wave
windows, cooldowns, the once-a-round and back-to-back rules, Classic's final-wave
cut-off and Campaign's refusals (a tower being lit, the finale). It shows what an
event does on this map, not whether a round would allow it now, and when a draw
would have refused it the Output adds
`... a draw would not pick it right now (...); the trigger skips those, as asked`.
To check those rules, watch a real round's Output instead
(`[RandomEventDirector] <id> for Ns at Ms into the round`).
Outside Studio nothing listens to `FL_DebugEvent`, and in Studio a value left on
Workspace from Edit mode is cleared when the Play session starts.

From server code, `RandomEventDirector:forceEvent(id)` starts one ignoring every
eligibility rule, the map check included (it returns whether the event started; one that waits
for its moment still waits for it).
`Registry` is not a global in the command bar, so use the attribute there.

## Studio test switches

`FL_DebugTest` is the same kind of switch as `FL_DebugEvent`, for three things a
Classic round takes minutes to reach: an enchantment book (a boss has to die, and
the first boss is wave 5), the Tank's rock (a Tank, survived long enough to
throw), and Last Light (the last 40 seconds of the final wave). Each one shows in
seconds, through the code a round uses. Two more values, **God** and **Calm**,
keep a solo test alive while you look: a tester driving Studio through scripts
cannot aim or shove, an idle survivor is down about 53 seconds into wave 1, and a
special that pins you holds you for good. **Restock** runs the item restock now
and says what each item section did, because the command bar cannot call it (it
gets its own copy of the game's modules, not the running ones). And **EndRound**
ends the round in progress at once, as a win or a wipe, so what comes after a
round can be checked without playing one out. **Poses** stands stand-in
survivors in every code-built pose, and puts a real survivor down, on a ledge or
under a special, so the poses can be reviewed from a client. **Models** stands up
the things this game builds in code, from the pickups to the Tank's rock, so what
each looks like can be judged in the real engine without playing to it. **Special** puts
the next of the ten special infected 24 studs in front of you, the bosses too, so the way
each one moves can be watched (`Special:Hunter` for that one). **LootRoom** opens
Zombieville's loot room as if the last generator had just been powered.
**Intro** plays the film a Campaign round opens with, on every screen in the server,
whatever is going on (a round goes on under it). **Voices** says the lines of that film's
TV in the voices Roblox has, one after another, with the number of each on the screen, to
choose the ones that sound most like people.
`Round/TestSwitches.lua` owns all of it (the lineups themselves are
`Round/PoseLineup.lua` and `Round/ModelLineup.lua`).

**In Studio, during a Play session**:

1. In the **Test** tab, click **Current: Client** so it reads **Current: Server**
   (the command bar must run on the server; an attribute set on the client never
   reaches it).
2. In the command bar, run one of:

```lua
workspace:SetAttribute("FL_DebugTest", "Book")
workspace:SetAttribute("FL_DebugTest", "Book:SAVAGE")
workspace:SetAttribute("FL_DebugTest", "Special")
workspace:SetAttribute("FL_DebugTest", "Special:Hunter")
workspace:SetAttribute("FL_DebugTest", "Tank")
workspace:SetAttribute("FL_DebugTest", "LastLight")
workspace:SetAttribute("FL_DebugTest", "LootRoom")
workspace:SetAttribute("FL_DebugTest", "Dark")
workspace:SetAttribute("FL_DebugTest", "Restock")
workspace:SetAttribute("FL_DebugTest", "God:on")
workspace:SetAttribute("FL_DebugTest", "Calm:on")
workspace:SetAttribute("FL_DebugTest", "Smith")
workspace:SetAttribute("FL_DebugTest", "Smith:off")
workspace:SetAttribute("FL_DebugTest", "Badge:Lifeline")
workspace:SetAttribute("FL_DebugTest", "Badge:before")
workspace:SetAttribute("FL_DebugTest", "Guns:70")
workspace:SetAttribute("FL_DebugTest", "TankHealth:150")
workspace:SetAttribute("FL_DebugTest", "Hard:Devil")
workspace:SetAttribute("FL_DebugTest", "Stage:4")
workspace:SetAttribute("FL_DebugTest", "Job:Signal")
workspace:SetAttribute("FL_DebugTest", "Job:Power")
workspace:SetAttribute("FL_DebugTest", "Job:Nest")
workspace:SetAttribute("FL_DebugTest", "Boards:3")
workspace:SetAttribute("FL_DebugTest", "Gold:here")
workspace:SetAttribute("FL_DebugTest", "Morning")
workspace:SetAttribute("FL_DebugTest", "Season:900")
workspace:SetAttribute("FL_DebugTest", "Season:off")
workspace:SetAttribute("FL_DebugTest", "EndRound")
workspace:SetAttribute("FL_DebugTest", "EndRound:wipe")
workspace:SetAttribute("FL_DebugTest", "Voice:Pinned")
workspace:SetAttribute("FL_DebugTest", "Words:silent")
workspace:SetAttribute("FL_DebugTest", "Poses")
workspace:SetAttribute("FL_DebugTest", "Poses:off")
workspace:SetAttribute("FL_DebugTest", "Models")
workspace:SetAttribute("FL_DebugTest", "Models:puzzle")
workspace:SetAttribute("FL_DebugTest", "Models:off")
workspace:SetAttribute("FL_DebugTest", "Tour")
workspace:SetAttribute("FL_DebugTest", "Tour:paid")
workspace:SetAttribute("FL_DebugTest", "Intro")
workspace:SetAttribute("FL_DebugTest", "Voices")
workspace:SetAttribute("FL_DebugTest", "Voices:Dana")
```

`Badge` shows the card of a badge on every screen in the server (`docs/BADGES.md`), and `Badge:before`
the one for everything done before there were badges. It comes up when nothing else has the eyes, and
nobody earns one by it.

`Smith` opens the whole workbench: every gun of everybody in the server at its last level, with
60,000 Dollars and 5,000 Scrip to buy it empty. `Smith:off` puts back what they had. Nothing of it
is saved, and nothing else that is earned while it is on.

Six belong to a Classic round (docs/CLASSIC.md) and say in the Output why, when they do nothing:

- `Stage:4` goes on to the break before part 4: 2 to 6, forward only, and not while the round waits for READY.
- `Job:Signal`, `Job:Power` and `Job:Nest` start that job now, whatever the wave. Not during another job, a boss or an event,
  not with half of the team down, and not where it finds no place. (`Calm:on` lays no nest.)
- `Boards:3` puts so many boards, three at the most, on everybody's back.
- `Gold` lays the golden gun out where the round would, `Gold:here` in front of you.
- `Morning` lets it get light as after a won round, for a few seconds, and dark again.

`Season:900` gives everybody in the server so many watts for THE LONG NIGHT, up to 99,999, and `Season:off` puts back what they
had. In Studio only, and nothing of it is saved. The page THE STREET is there only while a season is on, which is settled when Play is
pressed (docs/SEASON.md).

`Tour` shows everybody in the server WALLY SHOWS YOU AROUND from its first card, and `Tour:paid` the
card that comes after a first finished round; for somebody in a round, once they are back in the
menu. Neither writes down that it was seen, and neither pays anything.

`Poses` puts up the whole lineup (5 rows of stand-ins, one column per pose) in
front of the first player with a body; `Poses:<column>` (for example
`Poses:HunterPin`) only that column; `Poses:cycle` swaps every column between
its pose and standing every 4 s (again to stop); `Poses:down:<name>`,
`Poses:hang:<name>`, `Poses:pin:<Hunter|Tongue|Charger|Jockey>:<name>` and
`Poses:up:<name>` do it to a real survivor; `Poses:off` clears everything it
made. Poses are drawn on clients only: look from a client window, where the
Output also shows `[SurvivorPose]` lines. The stand-ins never leave their spot,
the ridden one included (its lean shows in place), and the ones on a ledge hold
nothing, as a real survivor hanging there does.

To check the poses by numbers rather than by eye, paste
`studio-scripts/PoseWeldProbe.lua` into the command bar twice, once on **Current:
Server** and once in the client that is watching. Each run ends in one `RESULT`
line, and the pass is four zeros: no gun off its hand, none in a hanging hand, no
grip off the lip, no body in pieces. The lineup stands wherever you do, so part of
it can be in the scenery; a thing of the map's over a wall's edge is named beside
that body and is not a fault. Nobody's own body is posed on their own screen, so
for a real survivor use a two-player test and run it in the other player's window.
There each gun's line also says which way it points: near 0 up or down is level,
the way a rifle is held.

`Models` puts up everything below, in rows in front of the first player with a
body, the small things nearest. See *Models*.

`Book`, `Special`, `Tank` and `LastLight` need a round in progress (wave 1 or later).
`Special` comes through `Calm`, so set `God:on` and `Calm:on` first and look in peace.
`Restock` and `EndRound` need a round running too, but its prep counts. `God`
and `Calm` can be set at any time, the lobby and prep included, and stay set
until you change them or the
Play session ends. So can `Guns` and `TankHealth`, and they stay as well: `Guns:100` and
`TankHealth:100` put them back. Every wave 1 says in the Output which of the four are on. `Poses` and `Models` need only a player with a body.

The attribute is cleared as soon as it is read, so setting the same value again
does it again. Every line it prints starts `[TestSwitches] FL_DebugTest`, the
wave-1 reminder for God and Calm included, and Last Light's own lines from its
clock start `[ExtractionService] FL_DebugTest`, so filter the Output on
`FL_DebugTest`. Another service's own warnings do not carry it: to read the
DirectorService warning that a `Tank` line points to (see *When it says no*),
clear the filter, or filter on `DirectorService` instead. Outside Studio nothing
listens, and in Studio a value left on Workspace from Edit mode is cleared when
the Play session starts.

| Value | What you see |
|---|---|
| `Book` | an enchantment book, turning and bobbing over the floor 8 studs in front of the first live survivor (in join order), through `EnchantService:dropBook`. Each `Book` drops the next of EMBER, FROSTBITE, LEECH and SAVAGE and then starts again, so four presses show all four. A wall nearer than 8 studs stops it 2 studs short. It vanishes after 90 s, as a boss's does. To take it, look at it from within 10 studs and press the interact key (E, X on a gamepad, USE on a phone) while holding a weapon, a gun or a melee weapon: it goes on the weapon in your hands. Holding a medkit, pills, a throwable or a Brickbattle tool, the press does nothing (the prompt says TAKE OUT A WEAPON FIRST under an item, and a Brickbattle tool says it cannot hold one) and the book stays. It does not use up the wave's own boss book |
| `Book:SAVAGE` | that one, by id or display name in any case (`Book:ember`, `Book:Frostbite`). It does not move the `Book` order |
| `Tank` | a Tank through `DirectorService:releaseBoss`, the call a boss wave makes: placed out of every survivor's sight, with the TANK card, the boss bar and the boss music, then it hunts the team and throws rocks as a wave's Tank does. The wave's own `TANK!` subtitle does not come with it, because RoundService says that at the top of the wave, not at the release. If it dies it drops a book the usual way, at most one a wave (`EnchantConfig.Drop.OnePerWave`) |
| `LastLight` | Last Light now, on its own 40-second clock: the red flare over the pad the real pick chooses, the EVAC arrow, `FL_InLight` on every survivor, the horde lured at 15 s and the searchlight at 10 s. At its zero the Output says who would have been EXTRACTED and who would have HELD THE LINE, and everything goes back |
| `Dark` | wave 13's lights now, whatever the wave: the lamps one by one toward you, or the sky's light failing on a map with no lamps near |
| `Restock` | the item restock a breather does, now (`LevelService:restockItems`, without the wave's item roll, as the Airdrop does it). Items appear on the free pads near the team, and the Output has one line per item section: how many pads it has (and how many are claimed for the round, holding stock or free), what it placed, and why it placed no more. See *Restock* below |
| `LootRoom` | Zombieville's loot room open now, in Classic, Versus and Every Man: every generator that is still dead is powered through the puzzle's own code, so the gate goes, the lamps inside come on, the rifle and the money can be taken and the horde comes (`Calm:on` first for pictures in peace). Refused where no generators are armed, and when the room is open already |
| `God` | switches God mode on or off; `God:on` and `God:off` set it outright. While it is on, no survivor takes damage, goes down or dies from anything the game does, and anybody already down stops bleeding out. See *God and Calm* below |
| `Wall` | the wave's next wall now, in Classic or Campaign while a wave is on: the howl from its side, the pulse, and 3.5 s later the drums and the horde, from that side. `Wall:fake` is the false alarm: the howl, then nothing for 14 to 20 s, then the wall. Not with Calm on, which keeps the horde away |
| `Crying` | the Witch, put down now as the break before her wave does it: 90 studs off or more, out of everybody's line, and only her crying says so. The Output says how far off and where. It works with Calm on. (`Special:Witch` puts one 24 studs in front of you, which wakes her in 2.5 s) |
| `Nest` | a sleeper nest now, by the Director's own rules, from wave 4 on. The `[Sleepers]` line says how far off; go and listen for the breathing |
| `Calm` | switches Calm mode on or off; `Calm:on` and `Calm:off` set it outright. Turning it on removes every infected that is up except the bosses, and while it is on nothing but a boss spawns. See *God and Calm* below |
| `Guns:70` | every gun does 70% of its damage to the zombies from now on, shotguns too, to find out while playing how strong they ought to be. Any percent from 10 to 1000, always of what the game has (`Guns:50` after `Guns:70` is half and not a third), and `Guns:100` is the game as it is. Blades, bombs, fire, the turret, the Brickbattle tools and what a gun does to another player are not touched |
| `TankHealth:150` | every Tank that comes from now on has 150% of his health, an Apex too, by the same rules; one that is up keeps his. Fire goes with it: a second of burning is always a fiftieth of him |
| `Hard:Devil` | the next Classic or Campaign round is on DEVIL (`Easy`, `Medium`, `Hard`, `Devil`), whatever is voted, and only that one; the vote is held all the same. `Hard:off` takes it back. A round that runs keeps what it has |
| `Puzzle:Fuel:3` | in a Campaign round, the light tower that is sealed asks for that puzzle at that level, and so does every one that unlocks after it (`docs/CAMPAIGN.md` has the names). Without the number it is as hard as it would have been. `Puzzle:off`: as each round deals them |
| `EndRound` | ends the round now as a win (`EndRound:win` is the same), or `EndRound:wipe` as a team wipe, in any mode, through `RoundService:endRound`, the call a real ending makes. The results poster comes up and everything after it follows as it would after that ending, rewards and all (saved, with Studio API access on). See *Ending a round* below |
| `Voice:Pinned` | one line a survivor says by himself, now and past all of its waits, by the player who joined last, so with two players the first sees the chip. The moments are the keys of `CalloutConfig.Auto`: Pinned, Fading, LastLife, Thanks, Gift, Special, Listen, Coming, Medkit, Hurt, Alone, Dry, Swarm, Reload |
| `Words:silent` | Roblox's text filter does not answer for a line off the message wheel (in a Studio it always lets everything pass, so this is the only way to see it): nobody hears the line, whoever chose it reads NOT SENT. TRY AGAIN IN A MOMENT, and the wheel is ready again at once. `Words:blocked`: the filter takes a word out, and it reads ROBLOX DOES NOT ALLOW THIS LINE. `Words:off` asks Roblox again |

What each one prints when it works:

- `[TestSwitches] FL_DebugTest "Book": dropped a FROSTBITE book 8 studs in front of <name>, at (x, y, z); it vanishes after 90 s, as a boss's does. The next Book is LEECH`
- `[TestSwitches] FL_DebugTest "Tank": released a Tank at (x, y, z), N studs from the nearest survivor; it hunts the team and throws rocks as a wave's Tank does`
- `[TestSwitches] FL_DebugTest "LastLight": Last Light is running: flare at (x, y, z), N studs from the team (in the 80-320 band); ends in 40 s. ...`
- and at that run's zero, `[ExtractionService] FL_DebugTest LastLight: zero. Would be EXTRACTED: <names or nobody>. Would have HELD THE LINE: <names or nobody>. ...`
- `[TestSwitches] FL_DebugTest "Restock": section 1 of 5, "FL_Nodes" stretch 1 of 5 (route 22-175): 4 pads (1 claimed for the round, 0 holding stock, 3 free); restocked: placed 3. No more because that was its whole roll: 3, from 2 to 5 (a hurt team rolls nearer 5)`, one line per section, then
  `[TestSwitches] FL_DebugTest "Restock": offered 2 of 5 sections, the ones near the team (survivors at route 4), and placed 5 items. The pads now hold 5 items, and 3 pads are claimed for the round. ...`
- `[TestSwitches] FL_DebugTest "God:on": God is ON: no survivor takes damage, goes down or dies from anything the game does, ...`
- `[TestSwitches] FL_DebugTest "Calm:on": Calm is ON: removed 23 Commons, 2 Hunters and 1 Spitter (the bosses stay: 1 Tank). Nothing but a boss spawns until Calm:off: ...`
- `[TestSwitches] FL_DebugTest "Guns:70": every gun does 70% of its damage to the zombies from now on`
- `[TestSwitches] FL_DebugTest "TankHealth:150": every Tank from now on has 150% of his health`
- `[TestSwitches] FL_DebugTest "Models:pickups": 8 of 8 stand in front of <name>; yours: PAIN PILLS, MOLOTOV; the rest are ours; Models:off clears them, and so do the end of the round or the map, and ten minutes`
- `[TestSwitches] FL_DebugTest "EndRound": ended the Campaign round as a Victory, through RoundService:endRound; the results poster and the post-round flow follow as after a real ending. Its rewards are real too: the round's money, XP and leaderboard stats are paid, and saved to your profile and the leaderboards when Studio API access is on`

### Models

Every model is built by the code that builds it in a round, and one of yours wins
here where it wins there. The label over each says which it is: `ours`, or `yours`
(from your Assets folders, or from the map you are on).

| Value | What stands there |
|---|---|
| `Models` | all of it, in rows |
| `Models:pickups` | the defibrillator, pain pills, adrenaline, pipe bomb, molotov, waste drum and Wally, and the crate that anything with no model of its own is on the floor |
| `Models:puzzle` | a light tower's puzzle box in its five looks, the fuse in its case and on the floor, the code note and the switch tag |
| `Models:ladder` | a can of fuel, the box's key, and the box as it asks for fuel, for the key, for the signal, for the radio and for the cord |
| `Models:round` | the finale's power switch, Last Light's flare and its pillar, the Tank's rock, and the supply drop with its parachute |
| `Models:books` | the four enchantment books |
| `Models:ammo` | the seven empty cases a gun throws out, and the ten magazines, shells and rounds a hand loads |
| `Models:floors` | the waste pool, the bacteria colony grown to its full size, the acid pool, and four balls (below) |
| `Models:weapons` | the Glock 18 and the Sawn-Off |
| `Models:off` | nothing: all of it goes. So it does when the round or the map ends, when you ask for `Models` again, and after ten minutes |

They are only there to be looked at. Walk and shoot through them: nothing can be
taken, used or heard, and the acid hurts nobody.

Not there: the light tower, its amber search circle and the helicopter, which a
Campaign round shows; Last Light's circle, which `LastLight` shows; and what only
your own screen draws, which shows when it happens in a round (the frost field, the
airstrike's marker, the heal pulse, flying spit, how a puddle bubbles and throbs,
muzzle flashes, bullet holes, the hotbar's pictures).

Stand in the open, facing the longest way, and look straight ahead: each group is
laid out to fit one screenshot from there. A thing whose place is taken by a wall or
a car goes to the nearest free one, and what finds no room is named in the Output, as
is anything that could not be built. All of it at once wants about 90 studs of open
ground.

For a look by day and one at night, do it in the prep: the sun is low then, and
`game.Lighting.ClockTime = 0` in the command bar makes it night until wave 1.

The four balls are a question, not models. Two are true balls, and two are parts
stretched into ovals by a `SpecialMesh`; Roblox's reference does not say whether Neon
and Glass show on those. If the stretched Neon ball does not glow at night like the
one beside it, nothing oval in this game may be Neon, and the same goes for Glass.

### Ending a round

`EndRound` is for checking what happens after a round: the results poster, then
either the map vote and the lobby counting down to the next round (a Classic or
Versus win) or everybody back at the main menu (a wipe, and every Campaign round,
won or lost). Without it, a Classic win takes fifteen minutes to reach, and a
Campaign win needs every tower lit and the finale survived. The command bar
cannot end the round itself, because it gets its own copy of the game's modules,
not the ones running the round.

A Campaign win this way skips the finale and the escape film and goes straight to
the poster, which says `ESCAPED` for everybody in the round.

**Its rewards are real, and they are saved.** Win or wipe, the round pays its
money, XP and leaderboard stats as a real ending would (a win pays the most). With
Studio API access on (Game Settings > Security > Enable Studio Access to API
Services) they are saved, to your profile and to the leaderboards: the profile
saves during a Studio Play session too (the XP at once, the rest at its next
autosave), and the leaderboards are written from Studio as well. So it is a
test-only shortcut: never use it to judge XP or money, and expect your own profile
and leaderboard rows to keep what it pays. With API access off, nothing is saved.

With God on, `EndRound:wipe` still ends the round as a wipe.

### The Tank

Stand **26 to 220 studs** from it, where it can see you, and it throws a rock
about every **9 to 15 seconds** (each Tank a little quicker or slower than that,
and faster once it is enraged at a quarter health); closer than 26 studs it only
swings. Its first rock depends on how it opens: one kind throws as soon as it
sees you, one charges in and holds its first rock about 15 seconds, and one walks
in quietly for a few seconds first. With God on, the rock and the punch land and
do nothing, so you can stand and watch them.

`Tank` is refused while a Tank is alive. That is the switch's own rule, not
releaseBoss's: releaseBoss does not wait for a live Tank (it places a second
beside one, as a wave's pack does, while the Tank ceiling has room; only the
Director's flow schedule, which wave rounds switch off, waits for the last one to
die). One at a time keeps a test readable.

A `Tank` press that finds nowhere out of everyone's sight is not refused, because
releaseBoss queues the Tank rather than dropping it:
`releaseBoss found nowhere out of everyone's sight right now (<the rule that said no>), so the Director queued the Tank: ...`.
Turn round or step behind cover and it walks in. A queued switch Tank waits until
it is placed or the round ends (the Director drops its whole queue when it is
switched off at the scoreboard). A second press while it waits is refused
(below), because a second press would send a second Tank.

A switch Tank still alive when a Tank wave starts means **two Tanks**: the wave
sends its own whatever is already standing. The first of them killed takes that
wave's one book, and the other drops nothing unless it lives into the next wave.

### Last Light

**LastLight leaves no result.** No extraction is recorded, nobody earns
`Xp.Extraction`, and nothing reaches the round's results. It does not move the
round clock either: the countdown on screen still shows the real round time, not
the test's 40 seconds. At the zero the flare, the searchlight and every
`FL_InLight` go away, and the arrow goes back to whatever it pointed at before (a
loot room, say).

It is refused in the **40 seconds before the final wave** (the end of wave 14 and
its breather): the final wave starting ends a run, and a run needs its full 40
seconds. The Output says `the final wave starts in N s, before a test run would end; wait for it`.
The final wave still gets its own Last Light. If a run is still going when the
final wave starts anyway (a hitch, a frame), it ends there first and says
`ended early, the final wave has started, and its own Last Light owns the flare`,
and a wipe ends one the same way (`ended early, the round ended`). Either way, a
run cut short after its 15-second lure lets the horde go at once rather than
leaving it walking to the pad, and the line adds `the horde it lured is let go`.
Infected that the run never lured, or that a pipe bomb has called since, are not
touched.

**Do not open a loot room during a run.** PuzzleService points the arrow at a
room once, when it opens, and never over the EVAC arrow (as in the real finale),
and the run's end puts back the arrow it found when it started. A room opened
during a run is therefore never pointed at. Open rooms before or after a run.

**IN THE LIGHT is not on screen in a test run.** The HUD box (the brackets, the
beam column and the countdown's GET TO THE FLARE caption) appears only in a real
final wave's last 40 seconds: `LastLightController` keys it on the last wave and
the round clock, and a test run touches neither. To see who is in the light
during a test run, read the `FL_InLight` attribute on your Player in the Server
view (Properties, Attributes). It turns true inside the 14-stud circle, and it is
the value the HUD box draws from. From the command bar:

```lua
print(game.Players:GetPlayers()[1]:GetAttribute("FL_InLight"))
```

On a map with no `Events/SupplyDrops` the run is on open ground the game found, by the same search
the final wave makes (above), and the line says how far it is on foot. With no way to any it is
refused, and says that a real final wave from there would have no Last Light either.

When no pad is a fair run from the team (80-320 studs, or within 40 studs of
that band), a real final wave would put up no flare at all. LastLight still runs,
on the nearest pad, and says so:
`... no pad is a fair run (80-320 studs), so a real final wave from here would put up no flare; this test uses the nearest pad instead`.

A run's two radio lines (the flare's and, at 10 s, "Ten seconds! Get in the
light!") are subtitles sent the moment they are said, and a subtitle already on a
client's screen or in its queue cannot be called back. A run cut short just after
its searchlight can leave that line up for its 3 seconds.

### Restock

**Restock places items for real**, exactly where and as many as a breather whose
item roll came up would, and then says what each item section did. The pads are
the `FL_ItemSpawn` ones (docs/MAPS_AND_CRATES.md, *Restock sections*): TagMap's
along the route (18, or 22 since alpha62), cut into stretches of about 160 studs,
or a hand-built map's own areas. On a map with too few near the survivor spawn
there are also up to four the game laid there itself, a section of their own called
`"FL_SpawnPads"`. The wave's item roll and the NO AMMO DROPS modifier are not
asked, as the Airdrop does not ask them.

Each section gets one line, in route order: its name (`"FL_Nodes" stretch 2 of 5
(route 175-329)` for a stretch of TagMap's folder, `"Shop" (an area, around route
412)` for an area of a hand-built map), its pads (how many are claimed for the
round, how many still hold an item, how many are free), and one verdict:

| The line ends | Why it placed no more |
|---|---|
| `restocked: placed 3. No more because that was its whole roll: 3, from 2 to 5 (a hurt team rolls nearer 5)` | **the roll**: each section rolls how many to place, 2 to 5 for a healthy team, the bottom rising toward 5 as the team is hurt, and it placed them all |
| `... No more because it rolled 4 and ran out of free pads first` | **free pads**: it rolled more than it had free pads (a TagMap stretch has 3 or 4, and `FL_SpawnPads` up to 4) |
| `restocked: placed nothing, because no pad in it was free (each holds stock or is claimed)` | **free pads**: every pad still holds an item (nobody took it since the last restock) or is claimed |
| `... No more because 2 of its roll failed to build (...)` | **the build**: an item the map cannot make. ItemPlacer or PlaceholderFactory names it once a server, higher in the Output; usually a medkit on a map with no usable `Medkits` folder model |
| `not restocked: too far from the team. No survivor is in it or the stretch next to it (the nearest is 2 stretches away, 320 studs along the route)` | **distance**, for a stretch: only the stretch each survivor is in and one either side restock |
| `not restocked: too far from the team, 300 studs ahead of the furthest survivor (an area restocks up to 240 ahead, and anywhere behind)` | **distance**, for an area of a hand-built map |
| `not restocked: every pad in it is claimed for the round (Wally's, a light tower's or a puzzle prop's), so it is left out` | **claims**: Wally's pad, and in Campaign the pads under the light towers and their puzzle spots, stay empty all round. Nobody claims an `FL_SpawnPads` pad, but one that a light tower, a prop or a turret is standing on counts as claimed until it is clear |
| `restocked as the nearest section that could take stock, because none near the team could; ...` | nothing near the team could take anything, so the nearest section that could got the roll instead |

A stretch of route with no pad in it is no section, so the stretch numbers can
skip: `section 5 of 5, "FL_Nodes" stretch 6 of 6` means one of the six stretches
had no pad. It still counts as a stretch when the switch says how many stretches
away the team is.

There is **no cooldown and no per-kind cap** in a restock: the roll, free pads,
distance, claims and a build that fails are everything that limits one. A
restock never takes anything away. The last line adds it up:
`offered 2 of 5 sections, the ones near the team (survivors at route 4), and placed
5 items. The pads now hold 5 items, and 3 pads are claimed for the round.` When
only the nearest section was offered because nothing near the team could take
stock, it says `offered 1 of 5 sections, the nearest that could take stock,
because none near the team could` instead.

What to expect on a TagMap map with the team at the spawn: stretches 1 and 2 are
offered, however far along the route stretch 1 begins, and every other stretch is
too far; together they take about 4 to 7 items when their pads are free. Now and
then Wally (and in Campaign light tower 1 and its puzzle spot) claims every pad of
stretch 1; it then says every pad is claimed, and stretch 2 is offered alone. On a
map with `"FL_SpawnPads"` that section is offered too, wherever the team is, and
takes 2 to 4 of its own. With the team further along, three stretches are offered.
docs/MAPS_AND_CRATES.md has the numbers, map by map.

**A restock check, solo:**

1. Turn God and Calm on during prep (*A long solo check*, below).
2. Still in prep, run `Restock`. Stretches 1 and 2 say `restocked`, and the rest
   say `too far from the team`. On Zombieville and Crossroads there is a line above
   them for `"FL_SpawnPads"` that says `restocked` as well, and the items it counts
   are round the spawn: look for them. Now and then stretch 1 says every pad in it is
   claimed instead, when Wally (and in Campaign light tower 1 and its puzzle
   spot) took all of its pads, and stretch 2 alone says `restocked`. The prep
   restock has just filled stretches 1 and 2, so they place little or nothing
   now: their `holding stock` counts are what the prep put out, about 4 to 7
   between them (fewer when their pads are claimed: Wally, and in Campaign
   light tower 1 and its puzzle spot).
3. Take a few items off those pads (each one you take frees its pad; what you
   were already holding drops to the floor, which is not a pad) and run
   `Restock` again: the freed pads in stretches 1 and 2 fill again, as far as
   each stretch's roll goes.
4. Walk about halfway along the route (in Campaign, to light tower 2) and run
   `Restock`: the stretch you are in and the one either side say `restocked`.

### God and Calm

Both are switches that stay set: on until you turn them off, through any number
of rounds, and off again whenever a Play session starts. They live in memory on
the server only and never reach the published game, and the code they change
checks it is in Studio before it acts. Because they outlive the round, every
wave 1 prints a reminder while either is on:
`[TestSwitches] FL_DebugTest reminder: God is ON`, `... Calm is ON` or
`... God and Calm are ON`.

**God** (`God`, `God:on`, `God:off`) blocks, for every survivor:

- all damage the game deals: commons, every special's attack, the Tank's punch
  and rock, the Witch, blasts (pipe bombs, the RPGs, the airstrike, the
  Metallic's pound), fire, acid, and your own explosives;
- being downed, and dying, from any of that;
- bleeding out: a survivor already down when God goes on stays down, where a
  teammate can still revive them, and does not bleed out;
- letting go of a ledge: a survivor already hanging holds on until pulled up;
- hanging at all: a marked ledge that catches you stands you straight back on its
  lip, where a pull-up would put you (a hang ends in a down, and a solo survivor
  hanging loses the round to the wipe check three seconds later).

What still happens under God:

- a special still pins you (a Hunter, Jockey, Charger or Tongue grabs and holds
  you; it just does no damage). Turn Calm on, which removes them, or shoot it;
- a Boomer's bile still blinds you and draws the horde, knockback still throws
  you, and temporary health still drains;
- a body the engine kills is still lost: one that falls out of the world, or
  one hit by the four Brickbattle tools (the Sword, the Rocket Launcher, the
  Slingshot and the Paintball Gun), which hurt through Roblox's Humanoid directly,
  not through the game's damage. Under God you are put straight back in a fresh
  body at a spawn point instead, so a Tank's punch that throws you off the map
  costs you the walk back, not the round. The fresh body has your starting
  loadout, as after a defib: every gun, medkit, pill and throwable you picked
  up in the round is gone with the old body rather than dropped (a map item's
  own spot refills as if you had used it, and Wally, if you had him, is set
  down where you were last seen with him, or back where he started the round
  if there is no floor there, and a tower fuse you were carrying is put down
  where you were last seen, or back at its tower if there is no floor there). You come back on the permanent health you had,
  without your temporary health, or on 1 HP if you were down, and your downs
  start again from none, so you are no longer black and white. A special
  holding you lets go first, and a revive or a heal you were giving or getting
  stops. Only a survivor still in the round (upright, down, hanging or pinned)
  comes back this way: an eliminated player, or one who has left, dies as
  usual;
- a round still ends in a wipe when nobody is upright. A solo survivor who was
  already down when God went on still loses the round three seconds later, so
  turn God on before you need it.

**Calm** (`Calm`, `Calm:on`, `Calm:off`). Turning it on removes every infected
that is up except the bosses (a Tank, a Witch, a Metallic or a Bacteria
Monster): the horde, the specials and the sleepers in their nests. They are taken
away quietly, as a round reset does it (`InfectedService:despawnAll`), not
killed: no kill credit, no XP, no gore, no kill feed, and the counts the Director
paces against go down with them. A special holding somebody lets go of them. The
line says what went: `removed 23 Commons, 2 Hunters and 1 Spitter (the bosses stay: 1 Tank)`.

While Calm is on, nothing but a boss spawns: no horde from the Director's pacing
or a wave's population, no specials, no panic-event waves (an alarm, a car, a
startled Witch's summon, a Zombie Surge, Campaign's own), no sleeper nests, and,
in Versus, no bodies for the infected team either, so leave it off there.

What still happens under Calm:

- boss waves (the Tank waves, the Witch, the finale's boss) and the `Tank`
  switch, so the rock and the book can still be tested;
- a panic event still sounds as it always does, music and all, with nobody coming;
- the round clock, the waves, the breathers, restocks, random events and Campaign's
  towers (which fill with nobody to contest them) all run as usual.

`Calm:off` lets the Director spawn again from its next beat: the horde refills to
the wave's population, and specials and nests come back on their own schedules.

**A long solo check** (a whole Campaign round, a restock across several waves):

1. Start a Play session and set the command bar to **Current: Server**.
2. In the lobby or during prep, run
   `workspace:SetAttribute("FL_DebugTest", "God:on")` and then
   `workspace:SetAttribute("FL_DebugTest", "Calm:on")`.
3. Play the round. Only the wave's bosses come for you, and with God on they
   cannot hurt you. Wave 1 says
   `[TestSwitches] FL_DebugTest reminder: God and Calm are ON`.
   A punch that throws you off the map puts you back at a spawn point with
   only your starting loadout: whatever else you were carrying is gone (see
   *What still happens under God*). Do not read the emptied slots as a
   restock bug: the pads keep what they had, and a map item's own spot
   refills as if you had used what you took from it.
4. When you need one, run `Tank` for a Tank (with God on its punch and rock do
   nothing) or `Book` for a book.
5. `God:off` and `Calm:off` put the round back to normal, and both are off again
   in the next Play session.

### When it says no

Every refusal is `[TestSwitches] FL_DebugTest "<value>" refused: <why>`:

| Why | What it means |
|---|---|
| `no round is in progress with a survivor up; start one and wait for wave 1` | `Book`, `Tank` or `LastLight`. Prep is refused too: wave 1 starting clears every book and resets the Director |
| `not a test switch; the values are Book, Book:<EMBER, FROSTBITE, LEECH, SAVAGE>, Special, Tank, LastLight, Dark, Restock, God (God:on, God:off), Calm (Calm:on, Calm:off), Wall (Wall:fake), Crying, Nest, EndRound (EndRound:win, EndRound:wipe), Poses (Poses:off, Poses:cycle, Poses:<column>, Poses:down:<name>, Poses:hang:<name>, Poses:pin:<Kind>:<name>, Poses:up:<name>), Models (Models:<group>, Models:off), Tour (Tour:paid), Intro, Voices (Voices:Dana), Puzzle (Puzzle:<kind>, Puzzle:<kind>:<level>, Puzzle:off), Words (Words:silent, Words:blocked, Words:off) and Voice:<moment>` | a typo |
| `no wave with a wall is on: it takes Classic or Campaign, and a wave that has begun` | `Wall` in prep, in a breather, or in another mode |
| `no round is running; start one (prep counts) so the map and the team are where a restock would find them` | `Restock` in the lobby or on the scoreboard |
| `this map has no FL_ItemSpawn pads, so there is nothing to restock ...` | `Restock`: the map has no pads (run TagMap on it) and the game found nowhere near the spawn to lay its own; the map's item folders still refill by themselves |
| `LevelService:restockItems threw: <error>` | `Restock`: the restock raised an error; the text after `threw:` says where |
| `no round is running (the prep counts); start one first` | `EndRound` in the lobby or on a results poster |
| `"<word>" is neither win nor wipe; EndRound takes win, wipe, or nothing for a win` | `EndRound:<word>` with something other than win or wipe |
| `not a Poses value; they are ...` | `Poses:<something>` that is not a lineup value |
| `a lineup is still loading; wait for its line in the Output` | `Poses` pressed again before the last lineup finished |
| `no player has a body with a HumanoidRootPart to stand the lineup in front of` (or `the models`) | `Poses` or `Models` in the lobby, before anybody has spawned |
| `no group is called "<name>"; they are Models (all of them), Models:pickups, ...` | `Models:<name>` with a name that is not one |
| `"<word>" is neither on nor off; God takes on, off, or nothing to turn it over` (or `Calm takes ...`) | `God:<word>` or `Calm:<word>` with something other than on or off |
| `no enchantment is called "<name>"; they are EMBER, FROSTBITE, LEECH, SAVAGE` | `Book:<name>` with a name that is not one |
| `no live survivor has a body right now; set it again in a moment` | `Book`: everybody is respawning |
| `EnchantService:dropBook("<id>") placed nothing` | `Book`: EnchantService refused the drop. Today it only does that for an enchantment id it does not know, so `EnchantConfig.All` names one `EnchantConfig.get` cannot find |
| `a Tank is already alive; kill it first` (or `2 Tanks are already alive; kill them first`) | `Tank`: the switch's own one-at-a-time rule; see *The Tank* |
| `a boss of any kind (a Tank or a Witch alike) is already waiting in the Director's spawn queue; ...` | `Tank`: a boss of any kind is queued (a wave's, or your last press's). It arrives when it finds a spot out of everyone's sight or, if its kind is at its ceiling, when one of its kind dies |
| `nobody has a body this instant (a respawn?), ...` | `Tank`: releaseBoss needs a survivor to keep the Tank out of sight from |
| `the Director is switched off (prep, a scoreboard or the lobby), ...` | `Tank`: nothing the Director queues would arrive |
| `releaseBoss found nowhere to stand the Tank, and the Director's spawn queue was full (...), so the request was dropped rather than queued ...` | `Tank`: the queue already holds `MAX_QUEUED_SPAWNS` requests (a panic event, or a horde that has nowhere out of sight to stand either), so nothing will arrive. Set `Tank` again once the horde is getting through |
| `releaseBoss placed nothing and queued nothing: InfectedService could not build the Tank's rig ...` | `Tank`: the rig failed to build; DirectorService's warning above it says so |
| `this is a Versus round, and Last Light never runs in Versus` (or `Campaign`) | `LastLight`: Versus holds both halves to the same waves, and Campaign ends in the helicopter |
| `this is the final wave, whose own Last Light owns the flare (40 s before the end)` | `LastLight`: wait for the real one |
| `the final wave starts in N s, before a test run would end; wait for it` | `LastLight`: the last 40 seconds before the final wave; see *Last Light* |
| `a test run is already on; it ends in N s` | `LastLight`: one at a time |
| `this map has no Events/SupplyDrops pads, so there is nowhere to put the flare ...` | `LastLight`: a real final wave here has no Last Light either |
| `no survivor has a character to measure the run from; set it again in a moment` | `LastLight`: everybody is respawning |
| `GameModeConfig.Extraction.Enabled is off, so Last Light never runs` | `LastLight`: the feature is switched off |
| `ExtractionService:debugRun threw: <error>` | `LastLight`: ExtractionService raised an error; the text after `threw:` says where |
| `... is not registered, ...` | a service failed to load; the boot banner names it |

Two lines are not refusals:

- `[TestSwitches] FL_DebugTest "Tank": releaseBoss placed no Tank this instant, and the Director's queue cannot be read to say why: ...`
  means DirectorService's queue counts were renamed or moved, so the switch cannot
  tell a queued Tank from a dropped one. Watch for a Tank before setting it again,
  and look for a DirectorService warning above the line.
- A yellow warning, `[TestSwitches] FL_DebugTest "<value>" threw: <traceback>`,
  means a service the switch called raised an error. The traceback under it says
  which file and line.

## Adding an event

1. A row in `EventConfig.Definitions` and an id in `EventConfig.Id`.
2. A module in `server/Events/Events` with `claims`, `supported`, `start`,
   `stop`, and optionally `update`.

That is all. The director loads the folder at boot, and warns by name about any
id in the config that no module claims.

Optional, for a module that needs them:

- `besideJob = true` in its row of `EventConfig` when it asks nothing of anybody, so that it may come while the radio has
  a job for the team.
- `start` may return `false, "why"` to **decline** (see *What it refuses*).
- `start` may set `context.announcement` to a line truer than the config's
  `announcement` (Power Failure does, with no emergency set), and
  `context.announceFor` to keep it up for longer than a line usually gets (the
  bonus's is ten words).
- `update(context, now)` runs on the director's half-second tick, and may move
  `context.endsAt` to end the event early (the bonus, once it is met).
- `explain()` returns why `supported()` said no, for the Studio test trigger.
- `held(context, light)` tells DestructionService what a light the event has
  switched was before it (Blackout), so a lamp broken mid-event is put back as it
  was.
