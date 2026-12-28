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
