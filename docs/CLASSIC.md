# A Classic round, from the first wave to the last

**Survive to the last wave and loot the loot rooms.** Fifteen waves in fifteen minutes. This page is what a player meets in one, in the order they meet it, and where
each part is switched off. The waves themselves are in `GameModeConfig.Waves`; everything else here is in `src/shared/Config/ClassicConfig.lua`.

## The clock

| Part | Waves | From (into the round) | What is in it |
|---|---|---|---|
| | | 0:00 | 15 seconds to get ready. Before them the round waits for READY, 45 seconds at most |
| **PREPARATION** | 1 to 3 | 0:15 | light and slow. After wave 2 the radio asks for the first thing |
| **ESCALATION** | 4 to 6 | 2:25 | wave 5 is the first **Tank**. After it the second job |
| **PRESSURE** | 7 to 9 | 4:59 | it is dark now. Wave 8 is a **Witch**. After it the third job |
| **SURVIVAL** | 10 to 12 | 7:42 | wave 11 is a **Tank** |
| **FINAL STRETCH** | 13 to 14 | 10:47 | wave 13 is fought in the dark. The music has no soft moment left |
| **FINAL STAND** | 15 | 12:50 | **Last Light**: a boss, and a flare to burn. At 15:00 it is over |

Between two waves are 8 to 12 seconds of quiet. The workbench is open in them, and only then.

**A part has its name on the card of its first wave.** At the end of a part everybody who is not dead gets 30 XP, one line says what comes next, and the map is stocked again for certain. After the other waves it is by chance, 50 to 90 in a hundred. No part makes a wave longer or harder than it was.

## What the radio asks for

After waves 2, 5 and 8, one of three. It is never the same place, a sign leads there, and the count and the clock stand under the round's own.

| Job | What to do | At the end |
|---|---|---|
| **THE SIGNAL** | stand in the amber circle at the antenna, 20 seconds in all (14 alone), and faster with two. Whoever steps out loses nothing. Half way more of them come | supplies land right there |
| **THE POWER** | the generator dies and the lamps round it with it. Hold USE and pull the cord: 8 seconds alone, less with two or three. What is done stays done | the light is back, and everybody next to it has full ammo |
| **THE NEST** | four to eight of them are asleep near you. Get rid of them before they wake | that many fewer |

Done, it is **$60 and 75 XP for everybody**. Not done, nothing is taken from anybody and the next wave comes as always. No job runs into a boss, none is
asked for with half of the team down, and the light comes back however THE POWER ends. Where a map has no place for any of them, the older bonus comes in its
place: put down so many in 90 seconds.

## Boards

In a break a stack of boards leans at the workbench. Hold USE there to take two; three are the most one can carry. Stand in a doorway and hold USE to nail them up, four
planks, one after the other. MEND puts back what was torn off, TAKE DOWN gives the way free again, from either side.

- The horde tears at them with both hands. One of them needs about forty seconds for a set, five about ten. If another way is not much longer, they take that.
- A Tank, a Charger and an explosion go through in one blow.
- Six sets can stand at once, and two more for every player over four.
- **Nobody is ever locked in.** Anybody can take any set down from either side, and one comes loose by itself after four minutes. The horde looks for its
  way through boards as well, so even the only door of a room can be nailed up. Where the game finds that no way is left at all, the set comes down again after a
  moment: **THAT WAS THE ONLY WAY. KEEP ONE OPEN**. The one who nailed it has the boards back.
- None near the start, an objective, the workbench or a job's circle. The prompt says which it is.

## Things to find

- **The loot room.** The notes and signs of the map lead to it, in the order the CLUE sign shows. Everybody alive as it opens is paid, and one gun of its own lies in there. The first one to take
  it is named to everybody.
- **The golden gun.** In one round out of four a gun in gold, with one of the bosses' enchantments on it, lies on the map in the break after wave 6 (or 9), and the radio says that somebody left something gold out there. Whoever
  finds it has it for this round and no longer. It stays in the round: whoever dies with it, closes the game
  or leaves the match leaves it where they were, in gold, with the rounds that were in it, for anybody to take. Where nobody could get at it (a pit), it lies
  again where it was found. The enchantment does not come along. Whoever is still up reads who left it behind, or that it is back.
- **A run.** Every kill within two and a half seconds of the last one goes on with it. At 25 and at 50 you say something about it, and the best one is in SERVICE RECORD.

## The morning

Whoever holds out to 15:00 sees it get light: seven seconds from the dark through gray into a low sun, and it stays while the results are up. Under a roof it is only half as much. After a round
that was lost it stays dark. With two or more there is a line under the results of what the team did together: kills, saves and jobs. A phone has no room for it.

A mission sheet has three stamps for this mode: ALL 15 WAVES, THE LOOT ROOM, and PISTOLS AND BLADES (docs/SEASON.md).

## Every switch, and where it stands

`ClassicConfig.Enabled = false` takes all of it out at once, and Classic is what it was in alpha 79z. One by one:

| Switch | Is | Off |
|---|---|---|
| `Stages.Enabled` | on | no names of parts, no 30 XP, no certain restock |
| `Runs.Enabled` | on | no runs, and none in the record |
| `Finds.Enabled` | on | no golden gun, and nobody is told who took the loot room's |
| `Finds.Stays` | on | the golden gun goes with whoever dies with it or leaves |
| `Music.Enabled` | on | the drums are the same in every part |
| `Morning.Enabled` | on | the place's own light is back at once, as after a lost round |
| `Jobs.Enabled` | on | the radio asks for nothing |
| `Jobs.Signal.Enabled`, `Jobs.Power.Enabled`, `Jobs.Nest.Enabled` | on | that one job is never drawn |
| `Boards.Enabled` | on | no stack at the workbench, nothing to nail up |
| `Tear.Enabled` | on | the horde claws at wood as it did before |
| `Wild.Enabled` | **off** | on: a door or a piece of fence of the map itself can be torn out where a zombie is stuck at it. Look first at what that would be: `studio-scripts/MapAudit.lua` prints `wood the horde could tear`, map by map |

To look at one of them without playing up to it, in Studio: `Stage:4`, `Job:Signal`, `Job:Power`, `Job:Nest`, `Boards:3`, `Gold:here`, `Morning` and `LastLight`
(docs/RANDOM_EVENTS.md, "Studio test switches").
