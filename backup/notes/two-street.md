# street: notes for whoever joins the parts

## docs/ARCHITECTURE.md

In the client's list of screens, beside InventoryController:

- `UI/SeasonController` — THE STREET, the page of THE LONG NIGHT (SeasonConfig). Full screen like INVENTORY. Sends `TakeGift` and
  `BuyGift` with a lamp's number and nothing else, hears `GiftTaken`, and draws what ProgressionController has. API: `open(lamp?)`,
  `openSheets()`, `close()`, `isOpen()`, `isOn()`, `hasNews()`, `line()`, `lampOf(kind, id)`, `spot(name)`, `changed`. Builds nothing
  while SeasonConfig.StartsAt is 0.
- `UI/Season/Street`, `Lamp` — the night, the road, the rain and the thirty lamps; a lamp is made when it comes near and hidden when far.
- `UI/Season/GiftCard`, `Meter`, `Ways` — the gift that is picked, how far one is, what lights the most.
- `UI/ThingPicture` — the picture of anything one can be given (paint, charm, look, Scrip): `new(parent, { flat }?)`, `set(kind, id)`,
  `resize(w, h)`, `destroy()`, `words(kind, id, amount)`. INVENTORY's COSMETICS page draws its paints and charms with it as well.

The menu's row: THE STREET has the place of CODES while a season is on (`SeasonConfig.isOn` at the moment the menu is built). Codes are
then typed in from GOT A CODE? on the page and from GOT A CODE? in SETTINGS (`enterCode`, hidden while there is no season).

Load order in `init.client.lua`: `UI/SeasonController` stands before `UI/CodesController`, because the codes' panel opens over it on the
same DisplayOrder and lies in front only when it was made later.

## The table of scenes (tests/rig/README.md)

| `street_look` | THE STREET as one finds it. `boot=0 watts= scrip= taken= bought= at= more=1 menu=1` |
| `street_play` | everything one can do there, with the device's own hands. `boot=0` |
| `street_off` | the row, SETTINGS and the codes, with a season and (`season=0`) without. `boot=0` |
| `street_missions` | the second tab; needs `UI/Season/Sheets`, `sheets=0` for the switch. `boot=0` |
| `street_things` | every gift of the season, small and large, on one sheet |

(`street_base` is what they begin with.)

## Where the parts touch

- `UI/MainMenuController`: `NAV_ENTRIES` (the Codes entry became an `if` with two), and two lines in `buildNav` (the pip of "Season", its line).
- `UI/Covering`: `SeasonController` and `CodesController` are in `Covering.Screens`. Codes were not: SETTINGS leads to them now, also in a round.
- `UI/SettingsController`: `COVERING_PANELS`, and the start of the action row's `Activated`. `Config/SettingsConfig`: the row `enterCode`
  after `takeTour`, and one condition in `shownFor`.
- `init.client.lua`: one entry before `UI/CodesController`.
- `UI/Inventory/Cosmetics`: its `coat` and `hang` are ThingPicture's now. Whoever has changed the paints' or charms' drawing there takes
  that change to `UI/ThingPicture` (`ThingPicture.coat`, `ThingPicture.hang`). New paints without a pattern there show their two colors.
- MISSIONS appears by itself as soon as `UI/Season/Sheets.lua` is there and `SheetConfig.Enabled` is on. Tried with the sheets' own page:
  street_missions, pc1080, iphone14, pcpad and up17.
- `scripts/screen_edges.py`: one line for `FL_Season` in `SCREENS`.
- `scripts/remotes.py` still names `FeedbackPage` as dead: that is the feedback part's.
- It also names `TakeGift`, `BuyGift` and `GiftTaken` until the watts part (Economy/SeasonService) is in the same tree.
