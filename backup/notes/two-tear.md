# tear (CLASSIC packages 10 and 11): lines for the documents

## docs/ARCHITECTURE.md, services

- `Infected/Tearing` (module, asked by `InfectedBrain`): how a Common tears at boards in Classic. Looks for standing wood on the next steps of its path and on the straight line, takes one of the numbered places at it, hauls (`Attributes.Infected.Tear` counts the hauls for the clients), waits in a second row, lets go when it is shoved, staggers, dies or has somebody within reach. An infected with no armed wood within reach asks one number and no ray. Switch: `ClassicConfig.Tear`.
- `Level/WildWood` (module): the map's own loose wood, armed on the spot through `BarricadeService:add` when a Common walks on the spot before it. OFF: `ClassicConfig.Wild`. `MapAudit` prints `wood the horde could tear: N`.
- `BarricadeService`: `claimPlace(part, body, wishes?)`, `freePlace(part?, body)` (a place is a lease of 3 seconds), `smash(part, from)` (a whole set in one blow), `isNear(position)`, `getStandingCount()`. What hangs on a part is hidden and shown with it (`DestructionService:hideLooks`, `showLooks`).

## docs/ARCHITECTURE.md, attributes

- `Infected.Tear` = `FL_Tear` (number): hauls at wood so far. `InfectedPoseController` draws one for each, further off than a claw (PC 120 studs, tablet 90, phone 75).

## For the testers, first in real Roblox

1. CLASSIC. Board a doorway, stand inside where you cannot be seen from it, and wait. They should come to the boards, not to the wall next to you, grab a plank, haul at it and rip it off. One alone takes about 40 seconds for all four.
2. Eight or more outside the same boards: five tear, the rest wait behind. Nobody should stand inside somebody else.
3. Shove one through the gap when two planks are gone: it lets go and starts again.
4. Leave a second door open near the boarded one: they should mostly use the open one.
5. A Tank and a Charger go through a boarded door in one blow.
6. Watch the hands on a square body (R6) and on a jointed one (R15): they should reach the wood and not go through your own chest.
7. MapAudit in Studio: send the line "wood the horde could tear" of every map with the ten lines under it.
