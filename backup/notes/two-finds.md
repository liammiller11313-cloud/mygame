# finds (CLASSIC package 2): lines for the documents

## docs/ARCHITECTURE.md, services

- `Round/FindService` (after StatsService): what is found in a Classic round. Tells everybody once a round who took the loot room's gun (`InventoryService.pickedUp`, ids from `PuzzleConfig`), and in one round out of four lays a gun with the paint `Gold` on one of the map's own item pads in the break after wave 6 (after 9 when no pad would do), 40 to 160 studs from the nearest survivor. `Pickup.Gold` marks it for as long as nobody has had it; the enchantment goes on through `EnchantService:apply` when it is taken. Numbers and switch: `ClassicConfig.Finds`. Classic only.
- `StatsService`: the row has `bestRun` from the first kill on (read it with `or 0`; it is not in `blank()`, whose twenty counters `scripts/campaign_towers.py` holds), the most kills in a row (`ClassicConfig.Runs.Window`, on a clock that a solo pause stops), counted in every mode. At 25 and 50 `VoiceService:note("Run" | "LongRun", player)`, in Classic and with `ClassicConfig.Runs.Enabled` only.
- `ItemPlacer`: `spawnPickup(slot, itemId, position, text?)` takes the line of a build; `canGiveWay(pad, take?)` says whether pills or a throwable of a restock lie on a pad and can be put away.
- `CalloutConfig.pickupName(node)`: what a thing on the floor is called, for the prompt and for a ping.

## docs/ARCHITECTURE.md, attributes

- `Pickup.Gold` = `FL_Gold` (boolean): the golden gun of a Classic round, until somebody has it.

## The tests' page, FL_DebugTest

- `Gold`: lays the golden gun out now, on a pad and with the radio, whatever the lot says. `Gold:here`: 8 studs in front of the first survivor. Classic, round running.
- `Voice:Run`, `Voice:LongRun`: the shout at 25 and at 50.

## For the testers, first in real Roblox

1. Classic, `FL_DebugTest = "Gold:here"`: is the gun gold on the floor, in the hands and on the back? Does the light under it show it from across a street?
2. `Gold`: is the pad one can walk to? Who takes it reads YOU FOUND THE GOLD ..., everybody else the name.
3. 25 kills in a row in a late wave: the survivor says so, once.
