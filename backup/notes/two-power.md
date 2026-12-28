# THE POWER (package 6)

## What is there
- `src/server/Events/Jobs/Power.lua`: the job, by the contract in JobService's header (id, dark, prep, supported, start,
  update, stop, rest, clear, held).
- `src/server/Level/StationSpot.lua`: where the generator can stand (`on` a floor of `context.place`, or `search`).
- `src/server/Assets/StationModel.lua`: the machine, 58 parts, code only.
- `src/server/Events/OpenGround.lua`: 7 lines; flares and drops keep 24 studs off a thing tagged `JobStationTag`.
- `src/client/UI/TouchController.lua`: one line; the button says PULL and not OPEN.
- tests: scenarios `power_job`, `power_ends`, `power_others`, `power_off`, scene `power_words`.

## For whoever joins
- Needs JobService, JobPlaces and the changes of "jobs" in RandomEventDirector and Support. Without them (the empty
  JobService) nothing of this runs: no file here does anything by itself but `WorkHolds.offer`.
- `OpenGround.lua` is changed by "jobs" too (`walk`). Both go together without a conflict: theirs is at another place.
- `TouchController.lua`, table DOES: other builders may add verbs right there. All of the lines stay.
- The dark is NOT the plan's "stays dark until the next job": when the time runs out the generator catches by itself and
  the lamps come back at once.

## Lines for the documents
ARCHITECTURE.md, server files:
- `Events/Jobs/Power.lua` - THE POWER: a generator that dies and takes the lamps within 160 studs and the sky with it;
  holding USE pulls the cord (8 s alone, two are 1.6 times and three 2.2 times as fast). The lamps come back on every end.
- `Level/StationSpot.lua` - a level place with room to walk past, free or with its back to a whole wall; nil when none.
- `Assets/StationModel.lua` - the generator with its two floodlights.

RANDOM_EVENTS.md, who has the lamps:
- While THE POWER has the lamps out (`context.dark`), no blackout and no walking lamps are drawn, and it is not begun
  during one. One that is called for by name (`FL_DebugEvent`, `FL_DebugTest` = `Dark`) may overlap: each puts back only
  what it switched off itself, and the generator's wait until the event is over.

Tester: in a Classic round in Studio, Workspace attribute `FL_DebugTest` = `Job:Power`. The Output says at the prep where
the generator stands: `[Power] the generator stands at (x, y, z)`.

## Switches
`ClassicConfig.Jobs.Power.Enabled`, `ClassicConfig.Jobs.Enabled`, `ClassicConfig.Enabled`.
Numbers in `ClassicConfig.Jobs.Power`: Seconds 8, Each 0.6, Fastest 2.2, Light 45, Ammo 25.
