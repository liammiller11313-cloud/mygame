# Lines for the documents: the radio's jobs (THE SIGNAL, THE NEST)

## docs/ARCHITECTURE.md

After "### `Events/OpenGround.lua`, a plain module" (one more line in its code block):

```lua
OpenGround.walk(to): number?                             -- how far on foot from the team, nil for no way; yields
```

New, after that section:

### `Events/JobService.lua` -> `"JobService"`
```lua
JobService:isOn(): boolean
JobService:current(): string?                    -- "Signal", "Power" or "Nest"
JobService:tally(): { done: number, asked: number }
JobService:refuses(definition): boolean          -- RandomEventDirector's `eligible`: this event waits for the job
JobService:heldLight(light): boolean?            -- what a lamp was before a job put it out
JobService:add(module)                           -- one more job
JobService:test(key, argument): (string, string) -- TestSwitches' Job:<id>
```
What the radio asks for in Classic: in the break after waves 2, 5 and 8 one of `Events/Jobs/*.lua`, for 90, 100 and
110 s at most and never into the 6 s before the next boss. What a job is made of is at the head of the file. It waits
while a boss stands, while half of those alive are down and while a random event without `besideJob` is on, and is let go
with less than 45 s left. Done: $60 and one bonus goal (75 XP) for everybody taking part; not done: nothing. With no
place for any of them the kill goal (`BonusObjective`) comes with the next wave, unless it has been.
The screens read `GA.JobId`, `JobName`, `JobNoun`, `JobTarget`, `JobCount`, `JobEndsAt` and the thing tagged
`Attributes.JobGoalTag`. Everything it builds is in `Workspace.FL_Jobs`, which is there from prep to the end of the round.
Numbers and the switch: `ClassicConfig.Jobs`.

### `Events/JobPlaces.lua`, a plain module
```lua
JobPlaces.find(near, far, room): (Vector3?, BasePart?)   -- the floor of a place, and the item pad if it is one; yields
```
Open ground first, then the map's free item pads, then the floor under the horde's spawn nodes, each with room to eight
sides and a path. Off the workbench, the boards, the generator, the flare and the shut loot room.

In "### `Director/SleeperService.lua`":
```lua
SleeperService:roomFor(size): number          -- how many of so many there is room for now, 0 for none
SleeperService:layFor(size, near, far): nest?    -- Jobs/Nest; a nest of that size now, or nil
SleeperService:isAsleep(nest): boolean
```

In the table of the UI modules, after `UI/ClueGuide.lua`:

| `UI/JobGuide.lua` | *(none, a helper)* | the same for what the radio asks for: the tagged thing and the job's name, before the next clue; nothing while one stands in the circle; drawn by the sign |

## docs/RANDOM_EVENTS.md

In "## What it refuses": In Classic, while the radio has a job for the team (or one is due), only the events with
`besideJob` in EventConfig are drawn: the rain, the fog, the storm, the caller, the knocking, the lights going one by one
and the car alarm. While THE POWER has the lamps out, or one with `dark` is about to begin, no blackout, no power failure
and no walking lamps.

In "## The bonus": it also comes, once, in the wave after a break in which the radio had no place for any job.

In "## Studio test switches": `Job:Signal`, `Job:Nest`, `Job:Power`: that job now, whatever the wave. Refused with a
reason: another job, a boss, half of them down, an event, no place. (`Calm:on` lays no nest.)

In "## Adding an event": say `besideJob = true` when it asks nothing of anybody.

## For the testers

THE RADIO ASKS FOR SOMETHING (Classic, after waves 2, 5 and 8)
1. THE SIGNAL: follow the SIGNAL sign to an amber circle with an antenna. Stand in it. The count under the clock goes up,
   faster with two of you, and stays when you step out. At the half more of them come. At the end: $60 and supplies.
2. THE NEST: follow the NEST sign. Some of them are asleep there. Get rid of all of them.
3. Let one run out. The radio says so, nothing is taken from you, and the next wave comes as always.
Say: was the circle somewhere you could reach and stand in, on every map? Was it in a wall, on a roof, in the loot room?
Did the wave feel too long or too full because of it?

## For whoever has scripts/economy.py

At most 3 x $60 and 3 x 75 XP a round for each player. The script does not know jobs yet, and counts none.
