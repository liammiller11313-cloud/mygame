# Lines for the documents: first match, the fuller book, a helping hand

## docs/ARCHITECTURE.md

1. Table "What a round pays beyond its XP", new row after "First win of the day":

| First match of the day, won or lost, 150 XP and 5 Scrip | `ProgressionConfig.FirstMatch` (`FirstMatchEnabled`), up beside the first win; walking out pays nothing | the same two |

2. Same table, new row after it:

| The first match ever, $750 | `EconomyService.settleOne`, from `EconomyConfig.FirstMatchPay`: a profile that was read and has 0 `lifetime.rounds`, a round that got to its first wave, not in EVERY MAN FOR THEMSELVES. `LeaderboardService` counts the round after that, in the same fire, and nothing waits in between: the order of the two in MODULES is what makes it once. `RoundPayout.first` says it | the money only |

3. Same table, "Personal bests" becomes:

| Personal bests | `ProgressionService`, Classic and Campaign only | `lifetime.fastestEscape`, `bestCampaignWave`, `bestRound`, `longestRound`, `bestRevives`; 0 is no best yet |
| Waves survived | `StatsService:stayOf`, from each player's first body to where they were out for good; Classic and Campaign | `lifetime.wavesSurvived` |
| EVERY MAN FOR THEMSELVES | `ProgressionService`, two counts and nothing else; no board hears of it | `lifetime.rivalRounds`, `rivalWins` |

4. The paragraph under it: "The first win and the friend bonus are named" -> "The first win, the first match and the friend bonus are named".

5. Row of `Shared/Config/RecordConfig.lua`: "21 ladders of 128 marks (four campaigns, the eight lifetime counters, ..." -> "24 ladders of 145 marks (four campaigns, the nine lifetime counters, the weekly orders, two for EVERY MAN FOR THEMSELVES, ..."; "four personal bests" -> "six personal bests". (Another part adds bests as well: count once everything is joined.)

6. Row of `Client/UI/OrdersController.lua`: "the first win of the day and the week's orders do not" -> "the first match and the first win of the day and the week's orders do not".

7. Under `Survivors/InventoryService.lua`:

`Survivors/NewcomerKit.lua` is asked by it for every body it has armed: a medkit and pills in somebody's first round, pills in the next two (`EconomyConfig.Newcomers`), once a round by UserId, Classic and Campaign only, never over something in the slot, nothing on a profile that is not there or could not be read. One that arrives while the round is still being got ready for is made up for. One notice, once `FL_ReadyHold` lets go.

## docs/PLAYTEST_PROGRESSION.md

- "N OF 127 MARKS" -> "N OF 145 MARKS" (and the number of titles as the screen has it).
- The left column: "three orders, **First win of the day**" -> "three orders, **First match of the day**, **First win of the day**".
- New points:
  - [ ] A new account, first round in Classic: a medkit and pills in the slots, and **A MEDKIT AND PILLS TO START WITH** once the wait for READY is over. Second and third round: pills. Fourth: nothing.
  - [ ] That first round, lost: the award card says **FIRST MATCH +150**, and Wally's card in the menu **$750 FOR YOUR FIRST MATCH. SPEND IT, OR SAVE IT.** The second round says neither.
  - [ ] CAREER, SERVICE RECORD: WAVES SURVIVED, FURTHEST CAMPAIGN WAVE, LONGEST SURVIVED (a time), EVERY MAN MATCHES, EVERY MAN WINS.

## For whoever joins the parts

- `blankLifetime`: five new keys, in three separate places, none after `bestRound`. `RecordConfig.Bests`: two new rows, the end is free.
- `ProgressionService.awardRound`: the `kept` block now has a branch for EVERY MAN; another part's `kept.` lines belong into the `elseif mode ~= Versus` branch, after `bestCampaignWave`.
- `tests/rig/scenarios/hardness_pay.luau`: one line, a new player who comes late has the $750 with the win.
- MODULES: EconomyService before LeaderboardService, and nothing that yields in a `roundEnded` handler between them.
- Fresh test profiles now have pills, a medkit and $750: whoever measures how hard a round is with new profiles switches `EconomyConfig.Newcomers.Enabled` off, or gives them rounds.
- `tests/rig/scenarios/saving_rounds.luau`: counters that are new in the record are looked at (0) and then left out of the comparison. Two of its lines fail in the untouched ground as well ("the new fields are not empty", "smith.guns.Keepsakes is new").
- The engine: `scenarios/checks.luau`, line with `local least = ...` needs `+ (card.first or 0)`; without it `solo` and other whole rounds with new profiles call the $750 a fault.
- Seen and not touched: held upright, CAREER's hint line and its THIS WEEK caption have too little room; they had before.
