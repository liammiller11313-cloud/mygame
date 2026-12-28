# THE LONG NIGHT

A season: a dark street with thirty lamps. Every round lights a bit more of it, and under every lamp lies a gift. It costs no Robux and
nothing in it makes anybody stronger. On screen it is **THE LONG NIGHT**, its page is **THE STREET**, and what lights the lamps is
**WATTS**. THE PASS in CAREER is the older thing and goes on beside it.

**It is on.** `StartsAt` in `src/shared/Config/SeasonConfig.lua` is 1798416000: Monday, December 28, 2026, 00:00 universal time, which was the evening
of the 27th in America. It ends eight weeks later, in the same hour: **on the evening of Sunday, February 21, 2027 in America** (6 PM Central),
Monday the 22nd, 00:00 universal time. The page names the last day as the player's own calendar has it. With 0 there is no street: no watts, no page, nothing promised or sold.

**The mission sheets go on when it is over** (`SheetConfig.Enabled`): Wally's dare is said, a map's card in the vote says 3 OF 8 STAMPS, and a new
stamp pays its Scrip. Only the page with the sheets is part of THE STREET and cannot be opened without a season. If that is not wanted, switch
the sheets off until the next one. ESCAPED is stamped later all the same, for every map somebody has escaped from by then.

## What a player does

- Play. In the first round the first lamps go on, however it went. The card after a round says how many watts it was and which lamp is next.
- Open **THE STREET** in the menu. It has the place of CODES while the season runs; codes are then typed in there, at **GOT A CODE?**, and in
  SETTINGS.
- Press a lit lamp and **TAKE IT**. Beside some lamps lies a second thing, which is paid for in Scrip once the lamp is lit.
- **MISSIONS**, the second tab, has a sheet for every map with eight stamps on it. Each stamp is to be had once and pays watts and ◈ 10, and a
  full sheet ◈ 60 more. At the start of a round Wally dares you to get one that is still missing.

| What lights the street | Watts |
|---|---|
| the first finished round of a day | 50 |
| every wave reached, in Classic and Campaign | 2 |
| a won round | 25, times what the difficulty pays for a win |
| VERSUS or EVERY MAN FOR THEMSELVES to its end, three minutes at least | 20, and 15 more for winning |
| an order of the day, an order of the week | 20, 40 |
| a stamp, and Wally's dare on top of it | 30, 15 |

A round pays only somebody who did something in it: eight kills, or a revive, a tower's light, healing. The whole street is 3,840 watts:
about six weeks at three evenings a week with three rounds each, or a bit more than eight with two rounds.

## Starting it

One number, and it is the only one: `SeasonConfig.StartsAt`, the first second of the season in universal time.

1. **Before it**, import `models/Paint-3.glb` (docs/GUNSMITH.md). Without it the six paints of the season wear older patterns. Nothing breaks, and it can be
   done later just as well.
2. In Studio's command bar: `print(DateTime.fromUniversalTime(2027, 1, 4).UnixTimestamp)` with the day you want. It prints a number.
3. Put that number into `StartsAt`, and publish. A server that is running already goes on without the season until it is restarted: Creator Dashboard > the
   game > Configurations > Server management > Restart Servers.
4. The server's Output says it as it starts: `[Season] THE LONG NIGHT ...` with the day and when it ends.

It lasts eight weeks at least (`Weeks`) and ends on the first Monday after them, at 00:00 universal time. A start on Monday, January 4, 2027 ends on
Monday, March 1. The start may also lie in the past; the street is then open at once.

**To look at it**, in Studio: press Play while a season is on (or put yesterday's number in), and give yourself watts from the **server's** command bar with
`workspace:SetAttribute("FL_DebugTest", "Season:900")`. `Season:off` puts back what you had. Nothing of it is saved, and nothing is saved while it is on. With
`StartsAt` still 0 the watts come but the page is not there: it is only built when a day is set.

## When it has to stop

- **It ends early, and everybody keeps what they lit:** make `Weeks` smaller, so that the end is already past, and publish. Whatever is lit and was not
  taken is given to each player by itself, the next time they come in. **This is the right way.**
- **Something is broken and it has to go away now:** `SeasonConfig.Enabled = false`, publish, restart the servers. No page, no word, no watts. What people have
  taken is theirs. What they had lit is kept and is there again when the switch is back on.
- Only the mission sheets: `SheetConfig.Enabled = false`.
- **Do not touch `Id` in the middle of a season**: a new one is a new street, and everybody begins at the first lamp. And leave `StartsAt` alone once it has
  begun: the end moves with it, and a day that is still to come shuts the street until then.

## The next one

1. A new `Id`, which was never used before, a new `StartsAt`, and new `ROWS`: thirty of them, with what lies under each.
2. Leave the lamps of the one before in `SeasonConfig.Past = { LongNight1 = <its Lamps> }`. Without it, what somebody lit and has not come back
   for is kept but not given.
3. What lay in the old rows stays in `LookConfig` and `GunsmithConfig` for ever: people own it.
4. A new paint needs a pattern (a function in `models/source/coats/make_coats.py`, its name in a tuple of its own beside `NIGHT`), a `like`, which is
   the older pattern it wears while its own is not imported, and a Paint file with the next free number:
   `pack_coats.py <folder> first=4 patterns=...`. It never writes over a Paint file that has other patterns in it. No pattern's name may begin
   with another's.
5. `python3 -I scripts/economy.py --check` counts the weeks. It fails when three evenings a week with three rounds need less than 5 or more than 6.5.

The modules and the rules they keep are in docs/ARCHITECTURE.md, "THE LONG NIGHT: watts, lamps and gifts".
