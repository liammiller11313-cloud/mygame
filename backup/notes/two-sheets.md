# Lines for the documents (P7, mission sheets)

## docs/ARCHITECTURE.md

### Beside `### Economy/BadgeService.lua → "BadgeService"`

### `Economy/SheetService.lua` → `"SheetService"`
```lua
SheetService:settleRound(player, row, wave, victory): { stamps: { string }, dare: boolean }   -- once a round, from SeasonService.payRound; never waits
SheetService:wasAlone(player): boolean                                                        -- nobody else was ever in this round
```
A stamp is `ProfileService:stamp(player, map, id)`, and only where that says it is new is it paid: `SheetConfig.Scrip` each,
`SheetConfig.Full` more for the eighth of a map. Its watts are SeasonService's part of the same settlement. As a profile loads,
`Out` is stamped once for every map whose Campaign somebody had already escaped from (their record). Nothing is stamped for a
profile that is only lent, nor in a round in which a test switch (God, Calm) was on. The dare is chosen when a round starts, among
what the most players are missing and what can be done that night, stands in `Workspace.FL_Dare` as `Map:Stamp` until the lobby, and
is said once to everybody it is open for, by Wally, after the opening captions and before wave 1.

### Under **The pay** (`Economy/NightPay.lua`)
`NightPay.stayed(player)` is the rule for having missed more than half of a night, which the stamps `Held`, `Wally` and `Hard` ask too.

### In the table of the client's UI modules
| `UI/Season/Sheets.lua`, `SheetBoard.lua`, `SheetStamp.lua` | *(none, a page)* | MISSIONS, the second tab of THE STREET: `Sheets.new(parent, "wide" \| "low" \| "narrow") -> { refresh, focus, news, destroy }`. Four clipboards on a wide screen, two and two on a tablet, one on a phone. A new stamp comes down the first time its sheet is looked at; `Sheets.hasNews()` answers without a page. |
| `UI/VoteCaseFile.lua` | | a card's small line also says `3 OF 8 STAMPS` where both fit whole |

### Workspace attributes
`FL_Dare` (string): tonight's dare, `Map:Stamp`, or "" outside a round.

## For the tester
- MISSIONS: play a Campaign round to the end, open MISSIONS: ESCAPED is stamped onto the sheet of that map before your eyes, once.
- Somebody who had already escaped from a map finds ESCAPED on it at the first join.
- At the start of a round Wally says one dare in a caption. It must not lie over the opening captions or come during wave 1.
- Phone: turn the sheets with the arrows and with a finger. Four sheets on a PC, two on an iPad.
