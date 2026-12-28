# award: after a round (P3), and colors, flashlights and names (P4)

## docs/ARCHITECTURE.md

In the table of the client's modules, behind the row of `UI/PlayerListController.lua` (and to its text: "the callsign or title somebody wears stands between their badges and what they are doing, where a row has the room"):

| `UI/AwardLamp.lua` | (a plain module) | what a round did for THE LONG NIGHT, on the card of `AwardController`: `AwardLamp.new(card)` with `read(payload)`, `stampForms()`, `placeTag(wide, tall)` (a scrap of paper beside a wide card) or `placeLine(right, y, limit)` (a line on it), `begin(still)`, `step(dt)`, `finish()`, `draw(ink)`, `clear()` |
| `UI/SeasonWord.lua` | (a plain module) | the words for what lies on the street, for INVENTORY and the workbench: `placeOf(kind, id)`, `shown(definition, have)`, `short(place)` (LAMP 12), `how(place)`, `canOpen()`, `open(place)`. Asks `SeasonController` and says nothing without a season |

In the table of the shared modules:

| `Shared/Util/TorchColor.lua` | *(none)* | the color of a flashlight by `Attributes.Player.WornLight`, and how much stronger it shines so that a wall is as bright as under the plain one: `TorchColor.of(id) -> (Color3, times)`. For `FlashlightController` and `CarryVisualService` |

In the chapter on the flashlight, behind "The world beam":

- **Its color** is what somebody wears (`FL_WornLight`, written by LookService). A color takes light away, so its lamp is turned up by as much (`TorchColor`): nobody sees better or worse for it. A change colors the lamp that is there and does not build the gun again.

In the list of the player's attributes, if it has the worn looks: `FL_WornLight`, the id of the flashlight's color.

## docs/INVENTORY.md

- FLASHLIGHT is a shelf on COSMETICS. It is there for somebody who has one, and for everybody while there is a season.
- What lies on the street says LAMP 12 where other things say their level and price, and LAMP 12 IS LIT once it is. The strip under the page leads to THE STREET at that lamp. From inside a round it says so and leads nowhere.
- Without a season only what somebody has of it is shown. The numbers on the shelves ("4 OF 18") count without the rest as well.
- NIGHT OWL, LAST ONE AWAKE and KEEPS THE LIGHTS ON are on the shelf CALLSIGNS and go through the old callsign slot (`SetWornReward`).

## docs/GUNSMITH.md

- PAINT has four pages and CHARMS one more while there is a season. The cans of the street say LAMP n and the big button is THE STREET. In a round it only says the lamp.
- `GunsmithConfig.openedAt` and `nextFor` leave the rows with `season` out: nothing of the street is ever "opened at level 20".

## README.md

Nothing of its own. The season's line in the table covers it.

## For the tester

1. Finish a round while the season runs. When the XP has counted up, a small lamp comes on: on a computer on a scrap of paper to the right of the card, on a phone in a line under the LEVEL chip. It says +n WATTS, and which lamps were lit or how many watts are missing.
2. INVENTORY, COSMETICS: under FLASHLIGHT are five. Press one: the strip says under which lamp it lies, THE STREET opens there.
3. Put on a flashlight you have and look at a gray wall: it is as bright as before, only the color is another. Ask a friend whether your light has the color on their screen too, and whether it changes at once.
4. Wear NIGHT OWL: it stands over your head for the others, in RANKS and in WHO IS HERE.
5. Turn the season off (`SeasonConfig.Enabled = false`): no word about lamps, watts or THE STREET anywhere, and what you had is still yours.

## For whoever joins the parts

- `Shared/Config/ProgressionConfig.lua`: the same edit as in watts, word for word. Take either.
- `Server/Economy/LookService.lua`: watts has a line of refusal more, this has `Light` in `WORN` more. Both are needed: without `Light` no flashlight is ever put on.
- `UI/Inventory/Cosmetics.lua`: street takes `coat` and `hang` out of it, this puts `pool`, the lamps' words and the names' type in. A three-way merge has no conflict.
- Joined with watts, street, sheets and paints (`award/join.py`, into a folder of its own) the scenes award_inventory, award_bench, award_card, award_names and the scenario award_light passed.
- `tests/rig/scenes/cards_names.luau` still expects thirteen cards; there are seventeen now.
- `scripts/audit.py` says "SeasonController is never registered" for this part alone. It is street's.
- In a window that is higher than wide the card after a round lies under Roblox's own buttons and the bench's page buttons over its PAINT label. Both were so before.
