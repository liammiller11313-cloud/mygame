# Notes for the documents, from `watts` (SEASON.md P1, and the money check of P0)

## docs/ARCHITECTURE.md

### In "Name cards, colors, badges and the last rounds: what is saved"

The comment behind `buyLook` becomes:

    -- "notready" "unknown" "owned" "earned" "season" "level" "scrip"

In **The second copy**, "These three have theirs INSIDE the bench" becomes "These, and THE LONG NIGHT's four, have theirs
INSIDE the bench". The paragraph's last sentence gets a second one:

    A new field with a name of its own goes into `KEPT` in ProfileService as well, or it is taken for a later build's.

### A new section after it: THE LONG NIGHT

### THE LONG NIGHT: watts, lamps and gifts

| module | registry name | what it does |
|---|---|---|
| `Shared/Config/SeasonConfig.lua` | *(none, data)* | the lamps, what lies under them, what a round is worth, when it begins and ends |
| `Economy/ProfileService.lua` | `"ProfileService"` | `season`, `seasons`, `sheets` and `told` in the profile, and who may take what |
| `Economy/SeasonService.lua` | `"SeasonService"` | what a round lights, `TakeGift` and `BuyGift`, the words for no |

```lua
ProfileService:getSeason(player): { id, watts, taken, bought, day }      -- a copy, never nil
ProfileService:getSheets(player): { [mapId]: { [stampId]: true } }       -- a copy, never nil
ProfileService:addWatts(player, watts, day?): (before, after)            -- the same twice when nothing was added
ProfileService:takeGift(player, lamp): (ok, why?, gift?)                 -- "notready" "over" "unknown" "dark" "taken"
ProfileService:buyGift(player, lamp): (ok, why?, gift?)                  -- and "degraded" "owned" "scrip"
ProfileService:stamp(player, map, stampId): boolean                      -- true only when new and written down
ProfileService:settleSeason(player): boolean                             -- true when something was given
ProfileService:toldToday(player): number
ProfileService:addTold(player)
SeasonService:payRound(player, row, facts): { watts, before, after, lines, stamps, dare, scrip }?
SeasonService:grant(player, watts): (before, after)
SeasonService:isOn(): boolean
ProgressionService:sync(player)                                          -- everything of theirs, sent again
```

A gift is `{ kind, id?, amount?, also?, instead? }`: `also` is the second thing under the last lamp, `instead` the id
of what lies there when 40 Scrip were given in its place, because it was theirs already.

**A round** is paid by `ProgressionService.awardRound`, which asks `payRound` once for everybody a round pays, after the
orders are settled and before the write. Nothing in there may yield. `payRound` asks `SheetService:settleRound` for the
stamps in a thread of its own: one that throws or waits costs a stamp and never the round.

**Watts are for whoever did something**: eight kills, or a revive, a tower's light, somebody freed or healed. In EVERY MAN
and VERSUS eight hits on a rival, or a body among the infected. A Versus match is paid once, when it is over, by the time
of both halves and the match's winner; its first half pays only the first round of the day.

**What costs nothing twice.** The bit of a lamp and the thing under it are one step without a yield, so two hundred
presses in a second are one gift. The day of the last first round is written with its watts.

**A day** is `os.time() // 86400`, as for the orders. A day one ahead of this server's counts as today.

**An older server in between** keeps `season`, `seasons`, `sheets` and `told` unread in the second copy.
**A later season on a server of this build** is put aside whole under its id (`seasons`) and never touched.

**The end.** `settleSeason` runs at every load and whenever the day is looked at outside of a round. What is lit and not
taken is given by itself, its bits are set, and the row stays, so no other server can give it again. No screen says so. The client is
still sent the season, with an `endsAt` that is past, so the street can be looked at.

**With `StartsAt` 0** nothing is counted, sent, sold or answered, and a profile is written byte for byte as before.

`tests/rig/worlds/watts_worlds.py` plays this through with the real code of alpha 74, 75, 76, 79z and the first half of
80a on one DataStore. `scripts/economy.py`, THE LONG NIGHT, says how many weeks the street takes and fails when three
evenings a week need less than 5 or more than 6.5.

#### The next season

1. In `SeasonConfig`: a new `Id` (never one that was used), a new `StartsAt`, new `ROWS`.
2. Leave the lamps of the one before in `SeasonConfig.Past = { LongNight1 = <its Lamps> }`, or what somebody lit and has
   not come back for yet is kept but not given.
3. What lay in the old rows stays in LookConfig and GunsmithConfig for ever: people own it.

### In "`Round/TestSwitches.lua`"

After the sentence about `Badge`: "`Season` hands over to `SeasonService:debug`, which puts the profiles aside
(`ProfileService:lendSeason`) as `Smith` does."

## docs/RANDOM_EVENTS.md, Studio test switches

After the two `Smith` lines:

    workspace:SetAttribute("FL_DebugTest", "Season:900")
    workspace:SetAttribute("FL_DebugTest", "Season:off")

And in the text under them: `Season:<watts>` gives everybody in the server so many watts and, when the game has no season,
begins one here and now. Everything taken or bought with them is gone with `Season:off`, and none of it is ever saved.

## README.md

Nothing beyond what the season's own lines say. The Output line at the start, with a season:

    [Season] THE LONG NIGHT: day 3 of 61, ends 2027-03-01 00:00 UTC
