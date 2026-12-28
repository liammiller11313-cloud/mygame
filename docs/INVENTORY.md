# INVENTORY

Everything that belongs to a player, in one place. It opens from the main menu, where LOADOUTS was. Behind it is the
main menu's own light, the owner's picture with its scratches and its flicker, and one locker stands in it. Your own
avatar stands under the bulb with your name card at their feet, the pages are taped to the locker as paper labels, and
what is on the page is on the clipboard.

`Config/InventoryConfig.Enabled` is its one switch. Off, the menu's row says LOADOUTS again and opens the three kits,
as before, and nothing else of this is seen. With `LookConfig` or `BadgeConfig` switched off, NAME CARDS or BADGES is
not there, and the rest is.

## The pages

| Page | What is on it | What can be done |
|---|---|---|
| LOADOUT | the three kits | everything the LOADOUTS screen could: it is the same editor |
| WEAPONS | every weapon you have, drawn as you made it at the workbench, with its gun level, its name, its paint and the kits it is in. A game pass's are on top, YOURS FOR GOOD. A gun that needs its file (`Util/NewGuns`) is not here while the file is missing, and is not shown as lost | put it into kit 1, 2 or 3; SHOP |
| COSMETICS | paint, charms, name colors, callsigns, accents: yours first, then what is still to be had and how | wear it, buy a name color, or go to the GUNSMITH or CAREER, where the rest of it is |
| NAME CARDS | YOURS and STILL TO GET, each with your own name on it | the one you press is tried on at your avatar's feet. Wear it, take it off, or buy it: first the level, then the Scrip |
| BADGES | EARNED and STILL TO GET, each with its sentence | pin it to the first, second or third place of your name card |
| RECORDS | your last eight rounds, and ALL TIME, which is CAREER's service record on paper | read |

A weapon that is a game pass (the LAMPLIGHTER and the FOURTH OF JULY) has a wider tile, under GAME PASSES on top of the page.
Its model turns in it, and under the name stands what it does, in the words the shop has (`grants` in `Config/PassConfig`).
There is no level and no paint on it, because it does not go on the workbench.

## What lies on THE STREET

- **FLASHLIGHT** is one more shelf on COSMETICS: the color of your own light. It is there for somebody who has one, and for everybody
  while THE LONG NIGHT runs (docs/SEASON.md).
- What lies on the street says **LAMP 12** where other things say their level and price, and **LAMP 12 IS LIT** once it is. The
  strip under the page leads to THE STREET, at that lamp. From inside a round it says so and leads nowhere.
- Without a season only what somebody has of it is shown, and the numbers on the shelves ("4 OF 18") count without the rest.
- NIGHT OWL, LAST ONE AWAKE and KEEPS THE LIGHTS ON are on the shelf CALLSIGNS.

## Something new

What was yours when you came in is not new. Whatever comes after that is, until you have looked at its page: it has
NEW on it once, its page's label has a flag, and there is an orange square at the word INVENTORY in the menu. The strip
IN YOUR INVENTORY says it over whatever is open in the menu, with a press leading there. In the middle of a round
nothing is said, and the strip comes with the menu.

A game pass counts as new only when it was known not to be yours before. Roblox sometimes takes a minute to say
who has one, and a pack bought last year is not news.

## For the next builder

`UI/InventoryController` is the screen: the layout at every size, the way in and out, the labels. `UI/Inventory/`:

- `Own`: what somebody has, asked of the mirrors that know, and what of it is new. The only file here that asks, and
  the only one that sends: what is put on, what goes into a kit, and what is bought. The first two are drawn at once
  and taken back if the server does not say the same; a purchase is never drawn early.
- `Leaf`, `Grid`, `Tray`: a page of things, its tiles, and the strip with what can be done. A tile that is still
  wanted is painted again and never made again, and the picture of a gun is only drawn while it is on the screen.
- `Weapons`, `Cosmetics`, `Cards`, `Badges`: the four pages of that kind. Each says what there is (`sections`) and what
  the strip says of the picked one (`about`). `Store` is the price and BUY for the two that sell something.
- `Kits`: LoadoutController's own editor, taken out of its panel and hung in the page (`hang`, `hangAt`, `takeDown`).
  `Records`: the rounds, and `ServiceRecord.words` for the ladders.
- `Room`: the light (`UITheme.Backdrop`, as the menu and the shop have it) and the locker, which is out of Frames.
  `Figure`: the avatar, and turning it. `Card`: one's own name card with what is being tried on, drawn by
  `UI/NameCard`. A badge is `UI/BadgePlate` everywhere.
- `Note`: IN YOUR INVENTORY.

**A new kind of cosmetic** is one more shelf in `Own.shelves` and its picture in `Cosmetics`. **A new page** is a row in
`InventoryConfig.Pages`, a file, and its line in `MADE_OF` and `LINES` of the controller; six labels are what a phone
held sideways has room for.

A list in Roblox does not cut off what lies crooked. Nothing on a tile is turned, and a Maker whose tiles have
something crooked on them all the same says what to do with it at the list's edge (`cut`, in `Cards`).

Scenes, in `tests/rig/scenes`: `inventory_fit` (sizes, places and type of everything, on nine devices), `inventory_act`
(what each press does), `inventory_arrive` (what is new and what is not), `inventory_more`, `inventory_off` and
`inventory_pics`. `joined_evening` has a whole evening with it in, from the map vote to the new card in WHO IS HERE.
