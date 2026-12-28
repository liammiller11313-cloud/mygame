# near: what belongs in the documents

**Too near to leap** (Config/InfectedConfig `Near`, server/Infected/Specials/Support `makeRoom`, `keepRoom`).
A Charger (10 studs), a Hunter (16), a Jockey (8) and a Tongue (22) need that much distance for what they are feared for.
Nearer than that they only clawed for as long as somebody stood still. Now one that is ready claws for `Claws` seconds
more (0.6; 2 for somebody alone), goes back facing them until it has its distance and `Past` studs more, and then
attacks with the same warning as ever. After `Most` seconds (2), or with no room behind it, it goes for them from where it
is. Never into a wall, never off an edge, never on a body a player drives (Versus). Switch: `InfectedConfig.Near.Enabled`.

30 seconds, somebody alone on EASY who stands still, the special put down 3, 6 or 9 studs away (`fix_near_room`):

| | before | after | first attack | damage before | after |
|---|---|---|---|---|---|
| Charger | 0 charges, 22 claws | 2 charges, both held, 14 claws | 4.3 s | 132 | about 100 |
| Hunter | 0 pounces, 43 to 47 claws | 3 pounces, all held, 16 claws | 4.6 s | 184 | about 160 |
| Jockey | 0 leaps, 38 claws | 4 leaps, all held, 13 claws | 3.9 s | 76 | about 54 |
| Tongue | 0 grabs, 31 claws | 2 grabs, both held, 20 claws | 8.6 s | 62 | about 48 |

**A walk backwards** (Util/InfectedPose, a gait's `back = true`; act and gait `back` in the four pose files). The feet go the
way the body goes, whichever way it looks. On bodies of fifteen parts a standing foot slides 0 to 1 stud a second at 10
to 13 studs of speed; with the ordinary walk it was more than 20. A leg of one part has no knee and slides as it does forward.

**The golden gun stays in the round** (ClassicConfig `Finds.Stays`, docs/CLASSIC.md "The golden gun"). Whoever dies with it,
closes the game or leaves the match leaves it where they were, in gold, gleaming, with the rounds that were in it.
Where there is no floor under them it is back where it was found. The enchantment does not come along: a death and a
swap have always spent it. It has no time limit, as before: it lies there until the round is over.

**The pause of somebody alone** ends on the server when they leave the match, and whoever has left cannot ask for one.

**Kills while the results are up** pay nothing: the card is out, and XP and the history never counted them either.

**A spawn with nowhere to go** (Director/SpawnPlacement `overFloor`, DirectorService `TRY_FOR`). Whatever was sent from a lamp
in the Backrooms' ceiling (Events/LightsWalk) was looked for at the lamp's height, inside the ceiling, and all of it was
lost. The ring round such a place is now drawn over the floor under it. And a special, or one of a panic or an event,
which are asked for once, is tried for six seconds before it is given up.

**The Spitter** goes on with whoever she has been staring at when her acid is ready.

**Found and not mended: a Metallic whose place is no number.** One round in 11 (four players, MEDIUM, Zombieville, seed 5) went on
for ever after a team wipe in wave 11. A Metallic was falling at 260 studs a second with NaN for its place. Its walk was then
played at speed NaN, and the test engine's timer for that never came due and held up everything that waits. Neither
Metallic.lua nor InfectedBrain.lua is changed here; where the NaN comes from is not known. In real Roblox the body
would be lost, whether more would happen is not known. To see it again, from fix/near/snap2 (any change to a file makes it another round):
`python3 -I tests/rig/bench.py . mode=Classic players=4 difficulty=Medium rounds=1 seed=5 at_once=1`.
fix/near/gdb_run.sh with hold.gdb and peek6.luau stops it at its end and shows the bodies.

**Rounds of bots, Classic on MEDIUM, before and after**

| | rounds | won | wave | minutes | downs each | deaths each |
|---|---|---|---|---|---|---|
| alone, before | 18 | 2 | 12.2 | 11.0 | 1.8 | 0 |
| alone, after | 18 | 2 | 12.2 | 10.8 | 1.8 | 0 |
| four, before | 12 | 0 | 11.3 | 9.8 | 1.6 | 0.7 |
| four, after | 11 | 1 | 10.9 | 9.3 | 1.3 | 0.6 |

## Added by whoever tried to break it

**The step back gives the body back at the speed its brain believes in** (Specials/Support `giveBack`: `brain.speed`, no longer
the speed it had before). Before, a special whose step back cut a claw short, or in which CRYO BLAST came or wore off, went on
at the wrong speed (a Hunter at 11 where 27.6 was meant, or at 27.6 through the ice) until its brain wanted another speed.

**A Tongue asks again whether the line is free** before it goes back and before it aims at somebody near. Somebody who had
stepped in between in the last quarter of a second cost it the grab and its 11 seconds.

**The golden gun stays only while the round runs** (`FindService:stays`). Whoever won with it in their hands and went to the
menu left it gleaming on the map's floor until the next round began.

**Rounds of bots that had not been tried**, with everything of this part but the last two points above, before and after:

| | rounds | won | wave | minutes | downs each |
|---|---|---|---|---|---|
| Classic, HARD, alone, before | 8 | 0 | 8, 8, 9, 9, 11, 11, 11, 11 | 8.0 | 2.0 |
| after | 8 | 0 | 8, 8, 8, 11, 11, 13, 14, 15 | 9.2 | 2.0 |
| Campaign, MEDIUM, three, before | 5 | 2 | all towers, finale | 5.1 | 0.7 |
| after | 5 | 1 | all towers, finale | 5.2 | 0.9 |

**Left as it is.** In VERSUS a player who presses for a leap too near to somebody gets nothing, as before: the step back is
never done with a body somebody drives. Nobody is told that the golden gun lies there again; it only gleams.

**The engine's own books** (tests/rig/scenarios/checks.luau `books`) counted a kill after the end as paid beside the card. They
do not any more: `classic_full` failed with seed 1 by $2 since kills after the end pay nothing.
