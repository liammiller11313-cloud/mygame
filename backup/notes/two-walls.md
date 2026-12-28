# walls: lines for the documents

## docs/ARCHITECTURE.md

### Under `### Survivors/SurvivorService.lua`, after the paragraph **GIVE.**

**Not through a wall.** What is only near, and not under the crosshair, is offered when nothing solid is between
(`Shared/Util/ReachClear`, asked by `UI/PromptController`), and the server asks the same of whatever is taken, of a
crate, of a boss's book, of Wally and of everything done to a friend (`_walledOff`). It leans towards yes: the ray goes
from the thing to the survivor, so what a thing lies in is no wall; what nobody can see is none; a railing, a car or a
curb is reached over, and stairs are no wall. Somebody who hangs from a ledge is never asked about, and neither is a
puzzle, a workbench or a hold of a round's own (`Round/WorkHolds`). It also gives in: whoever looks straight at a thing
for `WallStare` seconds is offered it, and after `WallRefusals` times THERE IS A WALL IN BETWEEN on one thing, each inside
`WallPatience` seconds of the last, the next press goes through and the Output names the thing and the wall once.
`GameConfig.Interaction.WallsClient` and `WallsServer` switch the two halves off by themselves.

**No press without an answer.** `Survivors/Refusal.lua`, a helper, says why a press did nothing: a `Notice` with
`no = true`, at most twice a second to one player. `UI/Refusal.lua` is its other half: the sound (`AudioConfig.UI.Refused`)
and the jolt of the small line or of an empty place in the hotbar, a red edge only under REDUCE MOTION. A hold that
something else broke off sends `why` (`Far` or `Hit`) with `InteractPromptChanged`, and the prompt says it for a second
with its bar in red. One that was let go of says nothing. All of it is behind `GameConfig.Interaction.SayWhy`.

**Beside each other.** `Survivors/SpawnApart.lua`, a helper, moves a new body to the nearest free place round the one it
was given when somebody stands there or was put there in the last three seconds: `GameConfig.Survivor.SpawnApart` studs
is what counts as taken, 0 switches it off. The place has to have a floor on the same level, room for a body and no wall
on the way; with none like that the old place is used. Not in the film of the escape, and not in EVERY MAN FOR THEMSELVES.

### In the table of client modules, after `UI/PromptController.lua`

| `UI/Refusal.lua` | *(none, a helper)* | what a press that did nothing sounds and looks like: one sound, at most twice a second, and a short jolt of the piece it was about (a red edge only under REDUCE MOTION) |

### In the row of `UI/PromptController.lua`, after "what taking something would drop;"

not what is only near and behind a wall (`Util/ReachClear`); a used crate's EMPTY · BACK IN 94; what broke a hold off;

## README.md

### Under `## Tuning the game`, "A few worth knowing about"

- **`GameConfig.Interaction.WallsClient`, `WallsServer`, `SayWhy`** are switches: whether things behind a wall are offered,
  whether the server turns them down (twice, the third press goes through), and whether a press that did nothing says why.
  **`GameConfig.Survivor.SpawnApart`** (0 is off) keeps people from being put down inside each other.

## For whoever tries it in real Roblox

1. On every map: a friend down on the stairs, behind a railing, behind a car and on the far side of a counter. REVIVE has to
   come up at once, beside the crosshair too. This is the one that matters most.
2. On every map: walk past the shelves, lockers and tables that hold things. Whatever no longer offers itself unless the
   crosshair is on it: its name and the map.
3. The Output after a round: every line that starts "[SurvivorService]" and says "was asked for 3 times through". Each names
   a thing and the wall before it.
4. The first medkit behind a thin wall of a room next door: it must not offer itself.
5. Come back in a break while a friend stands on the pad, and by a defibrillator: side by side, on the floor, with the
   camera not in a wall.
