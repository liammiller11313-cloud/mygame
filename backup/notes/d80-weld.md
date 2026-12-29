# weld: the mends beside each other

**Is there a pair of mends that hurt each other?** One, in BouncerService: the lock on a person that ends after 20 seconds (`company`) beside an act that puts them
out, wipes `byRoblox` or tells the owner something when Roblox answers after that. `kickAll` closed one door of it (the second kick after a ban that went
through), this was the other. Mended. In pause, watch, weapon and first round I found none.

## Findings

| # | What | Who, how badly | Shown | Mended |
|---|---|---|---|---|
| 1 | A BAN or LET BACK IN that Roblox answers after more than 20 s, when the owner has done the next thing already. a) BAN, no answer, LET BACK IN, and the BAN fails late: they are put out of the server again. b) The same, and it goes through late: banned, though let back in. c) BAN, no answer, BAN again (it goes through), and the first fails: `byRoblox` is wiped, this server stays shut to them after they were let back in elsewhere, and the owner reads that Roblox did not take it. d) LET BACK IN, no answer, BAN: the late one opens the door and takes them off the page | somebody banned by mistake; the owner. Only while Roblox answers slower than 20 s | `weld_late`, 10 fails before, 0 after, both ways of signals | `latest`, `overtakenBy` in BouncerService: what was done last stands, a late answer changes nothing and is not told; a late ban on somebody let back in is lifted again |
| 2 | Two Players of one person after a dropped line: what stood against the old one was lost if the new one was noticed for something too and went as MoveWatch heard of it first | the owner reads one line less | `weld_late`, the last part (`forget` first) | `onLeave`: `copies` of the one who is back is made anew |

Left in 1: after d) Roblox may have lifted the newer ban as well. The page says banned, this server is shut, others may not be. LET BACK IN and BAN again puts it right.

## Read whole, and what came of each meeting

- BouncerService: `earlier`, `copies`, `out`, `turned`, `left`: somebody out and in again, two at once, turned away at the door. Right but for the two above.
- `turnedAway` and RoundService's early way out: only somebody who never had a body here. The knocking does not end a pause (`weld_pause`).
- MoveWatch: `letBe` clears `own`, `excuse` sets it after; `beforeSure` (honest) is untouched by `aloft` (cheater); a pause clears all of it and everybody begins as a new body with 3 s.
- Habits: `fine`/`strange` for an empty Tool; the sword has no magazine and `consumeAmmo` says yes. The client's guard and this one agree.
- `waited(seconds)`: applied in the first frame after the pause, before `step`; a round that ends inside a pause clears the modules first. Something that comes in the middle of a pause (the second boss of a wave) waits at most the few seconds between the pause and its coming.
- `InfectedBrain:waited`: every field is there from the start, so it cannot throw and leave the Director standing.
- `lineAsked`: a late answer finds another table there and does nothing.
- LessonController and BadgeCard: a badge waits for SHOOT at the longest until the round is over, and comes in the menu then.
- PauseController `lifted`: gone with the list, or when a pause is given again.
- `ManualActivationOnly`: only shuts out what Roblox does by itself; our FIRE goes through Tool:Activate() and is never held by it. A new Tool comes with it off. Walrus and back, hang, pinned, new body, reload, out of a pause, another gun, next round: `weld_tool` on pc1080, iphone14, pcpad.

## Left alone

- FIRE sets off a Classic Tool while pinned or in a turret's seat (fireOnce does not ask `canAct` for them). So in 80c; whoever has the pack may count on it.
- Somebody alone who pauses every few seconds is never looked at for long by MoveWatch (each pause begins anew). Nobody else is there; Act is off.
- Roblox's real answer times for BanAsync, and what a real Tool does with R2, only real Roblox shows.

## New tests (lines for tests/rig/README.md)

| `weld_late` | Roblox answers a BAN or a LET BACK IN after the owner has done the next thing: what was done last stands |
| `weld_pause` | a pause while somebody who was removed knocks, a friend who ends it and is removed, a round that ends inside it, and the next round |
| scene `weld_tool` | every way a Classic Tool leaves the hand and comes back: the first press fires, and a tap may |

For docs/ARCHITECTURE.md, "Remove and ban": "An act waits twenty seconds for the one before it. What Roblox answers later than that changes nothing any more: what was done last stands (`latest`)."

## Run after the last change (0 fails each)

Both ways of signals: `weld_late`, `weld_pause`, `bouncer_ban`, `bouncer_lifted`, `bouncer_strangers`, `bouncer_round`, `cheater_book`, `company_acts`, `gates_off`. One way: `company_lobby` (deferred), `company_table` (the handful),
`pause_held`, `pause_things`, `watch_acts`. Scenes: `weld_tool` (pc1080, iphone14, pcpad), `tool_shut`, `bouncer_live` (pc1080). selene 0 errors, 7 warnings; remotes, audit, imports.
`bouncer_off` looks at nothing while BouncerConfig.Enabled is true, and I did not run it on a copy with it off. Not run: `all`, `company_table only=whole`, the other check scripts.
