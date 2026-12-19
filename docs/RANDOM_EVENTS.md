# Random events

Something happens at a time nobody can predict, it lasts a minute or two, and
then it is over. **The game decides when and which. The map only provides the
objects an event needs.**

That split is the whole architecture. Adding a map costs nothing in the event
system; adding an event costs a row in `EventConfig` and a module in
`server/Events/Events`. `RandomEventDirector` never changes for either.

## What a map has to do

Nothing, to get most of it. Weather, the storm and the broadcast work on a bare
baseplate.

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
- `SupplyDrops` — one part per possible drop site. **Name them well**: the part's
  name is read out to the team ("Drop is down near the *Rooftop*"), which is the
  only direction they get. A part left with a name that says nothing (`Part`,
  `Pad 3`, `SupplyDrop`, a bare number: every word one of
  `EventConfig.Drops.GenericWords`) gets a distance instead: *"Drop is down close
  by / a fair way out / across the map."* Put pads on open ground at street level:
  Campaign also uses them for its light towers and the helicopter's landing. A
  drop never lands within a light tower's ring radius + the pile's spread + 4
  studs (about 21 studs) of a light tower or any other Campaign prop's bounding
  box, because a tower can stand on the same pad; with no pad clear, the drop is
  not offered.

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

## The eight events

| | Weight | Runs for | Needs from the map | From wave |
|---|---|---|---|---|
| Heavy rain | 20 | 120 s | — | 1 |
| Dense fog | 15 | 105 s | — | 2 |
| Emergency broadcast | 15 | 30 s | — | 1 |
| Thunderstorm | 12 | 135 s | — | 3 |
| Zombie surge | 12 | 60 s | — | 3 |
| Blackout | 10 | 90 s | `Lights`, or 8 lamps the game finds | 3 |
| Supply drop | 8 | 150 s | `SupplyDrops` | 2 |
| Power failure | 8 | 120 s | `Lights`, or 8 lamps the game finds | 4 |

Weights are relative, not percentages — the pool changes every draw, so the same
weight is worth more in a round where fewer events qualify.

## Timing

```
round starts → wait 150-330 s → is anything eligible? → draw by weight → run it
     ↑                                                                     │
     └──────────────── wait 120-360 s ←────────────────────────────────────┘
```

Nothing is rolled per frame. One time is chosen and written down; the tick is two
number comparisons. That matters beyond cost: a per-frame probability produces a
geometric distribution — events clustering early, occasionally none at all — and
no tuning fixes the shape. Scheduling gives a flat distribution inside a band the
config states plainly.

Nothing starts after **15:00** of a 17-minute round. The finale is the hardest
part of the mode already.

**The final wave is never fought in the dark (Classic).** A Blackout or a Power
Failure may start only if its whole run ends before the last wave starts: the
wave table puts that at 14:36 (876 s), so a Blackout (90 s) can start up to
13:05 and a Power Failure (120 s) up to 12:35. Those are times since prep opened;
the HUD clock counts down from 17:00, so on it the last wave starts at 2:24 left,
a Blackout can start no later than 3:55 left and a Power Failure no later than
4:25 left. Worked out from the wave table and
the event's own duration, not written down anywhere, so changing either moves it.
Last Light's run to the flare, the last wave and the sleeper nests that wake when
the lights come back all stay out of the dark. Versus and Campaign are unchanged
(Campaign's finale already refuses every event).

### What that produces

Over 20,000 simulated rounds:

- **2.45 events per round**, first one at a median of 4:00 (never before 2:30,
  never after 5:30).
- **486 distinct event sequences**; the most common single one is 2.77% of
  rounds. There is no fixed order.
- Pick share tracks the weights: rain 22%, fog 17%, broadcast 16%, storm 12%,
  blackout 10%, surge 10%, drop 8%, power failure 6%.

## What it refuses

Eligibility is checked at the moment of the draw and never cached, because every
term in it can have changed since the last one:

- the round is running, with survivors up
- the event's time and wave windows contain now
- a dark event (Blackout, Power Failure) ends before Classic's final wave
- its own cooldown has expired
- a non-repeatable event has not already run this round
- the module says this map supports it
- **and it is not a second heavy event in a row** — two 0.8-intensity events back
  to back is a difficulty spike no configuration asked for

Empty pool → the draw is skipped and rescheduled. A round where nothing qualifies
is a legitimate round.

**A start can decline.** An event that looks and finds nothing to do (a supply
drop whose pads are all inside a light tower's clearance, a blackout with no lamp)
returns `false` and a reason instead of starting. Nothing is announced, its
cooldown is not spent, the reason is printed in the Output, and the same draw goes
to the next event in the pool.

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
nothing: 2.46 events per round with the rule, 2.45 without.

## What it reuses rather than rebuilds

| Event | Runs on |
|---|---|
| Rain / fog / storm | `AtmosphereService:setWeather` — a mood, like the boss mood |
| Zombie surge | `DirectorService:triggerPanicEvent` — the existing horde |
| Supply drop | `ItemPlacer:spawnPickup` — the existing pickups, and the map's own medkit model |
| Broadcast, drop callout | `RoundService:announce` — the existing subtitle voice |
| Every announcement | the banner, plus `AudioConfig.Event.Siren` |

**No weather event writes to Lighting.** `AtmosphereService` already recomputes
the whole look every tick from the round clock plus whatever moods are active, so
a weather event sets a mood and clears it — there is no old value to save and
none to lose. A module that errors mid-event, a round that ends mid-storm, a
server that hitches: all leave a blend between 0 and 1 that decays on its own.
Every grade still passes through the readability floor, so no event can make the
map unfightable.

## The banner

`🚨 RANDOM EVENT 🚨  HEAVY RAIN` appears directly under the round clock and wave
pips, with the siren, and is gone after four seconds. It asks `WaveController`
for the height of that block rather than hard-coding one.

It is the *announcement*, not a status bar — what is happening afterwards is the
weather, the dark and the noise.

## Sounds

| Key | Id | |
|---|---|---|
| `Event.Siren` | `121756878891042` | real |
| `Event.Thunder` | *(stand-in)* | the failure sting, low-pitched — passes for distant thunder |
| `Event.Radio` | *(stand-in)* | the objective blip — passes for a transmission opening |
| `Event.RainLoop` | *(silent)* | **no id yet** — there is no rain sample in this project, and a wrong loop running for two minutes is worse than none |

The three non-siren rows are one id each away from being real, and the rain loop
is already **wired**: the client plays it on the rain volume, guarded on the id
being non-empty. Drop an id into that row and rain has sound with no code change.

The siren is played by the client only, on the banner's remote. It was briefly
played from both ends — server per player *and* client on the remote — which is
two sirens a frame apart.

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
`DenseFog`, `Thunderstorm`, `ZombieSurge`, `EmergencyBroadcast`. You can also type
it into Workspace's Attributes in the Properties panel while viewing the server.

The event starts once, through the same start a drawn one uses, with its banner,
and the attribute is cleared at once, so setting the same id again runs it again.
It does **not** skip the map check: an event this map cannot host is refused, and
the Output says why, for example
`[RandomEventDirector] FL_DebugEvent "Blackout" not started: no Events/Lights; the game's own search finds 0 lamp(s) a blackout would take, of 15 Light object(s), under MinLamps 8, so no Blackout or Power Failure here`.
It also refuses while another event is running, or with no round in progress.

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
eligibility rule, the map check included (it returns whether the event started).
`Registry` is not a global in the command bar, so use the attribute there.

## Adding an event

1. A row in `EventConfig.Definitions` and an id in `EventConfig.Id`.
2. A module in `server/Events/Events` with `claims`, `supported`, `start`,
   `stop`, and optionally `update`.

That is all. The director loads the folder at boot, and warns by name about any
id in the config that no module claims.

Optional, for a module that needs them:

- `start` may return `false, "why"` to **decline** (see *What it refuses*).
- `start` may set `context.announcement` to a line truer than the config's
  `announcement` (Power Failure does, with no emergency set).
- `explain()` returns why `supported()` said no, for the Studio test trigger.
- `held(context, light)` tells DestructionService what a light the event has
  switched was before it (Blackout), so a lamp broken mid-event is put back as it
  was.
