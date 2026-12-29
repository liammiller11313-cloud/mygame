# saves: profiles, stores and the switch for Beta day

Base: d80b1 (`first/tree`). Changed: `src/server/Economy/ProfileService.lua` (two places), `src/server/Economy/BadgeService.lua` (one). New: `tests/rig/worlds/saves_evenings.py/.luau`,
`tests/rig/worlds/saves_pages.py/.luau`, `tests/rig/scenarios/saves_requests.luau`.

## The ten I thought most likely, before anything was run

1. A new player's mark is lost on an older server and they come back "old". -> holds (a75 to 80c carry the second copy; c74 has the spare).
2. The write that decides is answered with an error although it was written, and is decided again. -> decided once, but the player was never told. **Mended.**
3. A transform that is asked twice, the first time with something old. -> holds.
4. Somebody who got the badge on the last Alpha, whose server died before the save. -> badge on Roblox, empty profile, "Empty" on Beta. **Mended.**
5. A server of the last Alpha that still runs gives something to somebody Beta knows as new. -> the badge no, the card ALPHA yes. **Mended.**
6. A profile with something in it that `hasPlayed` does not see. -> every deed of my maker is seen.
7. Money or Scrip twice after going back and forth (gun levels pay Scrip at a load). -> holds.
8. The day's page loses faces when 80c and 80d write it. -> faces and lines hold; the two new numbers are too low for that shard on that day (known, in watch's notes).
9. The list of bans with two owners, a store that is down, nonsense in it, more than 200. -> holds.
10. Far more requests than 80c. -> 565 against 556 calls in 18 minutes with eight players.

## Findings

| What | Who, how badly | Shown | Mended |
|---|---|---|---|
| Whoever comes for the first time in the last days of Alpha has ALPHA SURVIVOR on Roblox after 4 seconds, and in their save only after up to 30. If the server dies in between, their save is an empty one, and on Beta day it is marked `Empty` for good: badge on Roblox, neither badge nor card in the game | few, but for good | `saves_evenings`, third moment; four people in twenty made-up evenings | `BadgeService.onLoaded`: the save is written before Roblox is asked for the badge. One write more for each account's first visit |
| Somebody Beta has marked as new, who gets onto a server of the last Alpha that still runs (or after going back a version), has the card ALPHA there and can wear it. On Beta it is gone again | anybody new on that day, small | second moment; seed 3 | `ProfileService.hasLook`: with a mark ALPHA goes by the badge, also while the switch is off. Without a mark nothing is different |
| An old player who comes back after Beta day gets the badge in the first write. If Roblox's answer to that write is lost and it is tried again, they have it and are never told | few, small | first moment | `acquire` remembers over its tries that it has given it |

## What was tried

| What | How | What came of it |
|---|---|---|
| made-up evenings on servers of c74, a75, b76, z79, 80a, 80b, 80c, 80d and Beta, up to five at once: come, go, two servers at once, a visit of a second, back at once, 24 kinds of deeds, servers that die or close, a store that is down up to three minutes, slow, loses answers, asks twice | `saves_evenings.py seeds=…`; five laws after every step, beside a book of its own that knows nothing of the game's code | 302 evenings with Beta day in them (about 2,100 people, over a million checks) and 45 without, both kinds of signals: no law broken after the mends |
| the same without Beta (80c to 80d and back) | `day=no` | nothing lost, nothing twice, no mark |
| each evening played twice, once with 80c in the place of 80d | `same=yes` | the store is the same to the letter |
| faults put in on purpose: the mark not in the second copy; `hasPlayed` blind for money; `played` not added up | copies | each seen by the new tests |
| the day's page, three servers on one shard, 80c and 80d mixed, nonsense there before | `saves_pages.py` | every face and line once; `played` and `odd` exact with 80d alone, never too high with 80c in between |
| the list of bans, two servers with an owner each, bans and LET BACK IN, 260 bans, nonsense | the same | what was said last stands, nobody twice, at most 200 |
| requests of an evening | `saves_requests`, on 80c and on 80d | below |

Requests, eight players, one Classic round of 15 waves, 18 minutes: 80c 556 calls, 80d 565: one for the day's page, eight for the badge of eight new accounts. Busiest minute: UpdateAsync 60 (51), of 140 allowed.

## Left alone

- **`Empty`.** Whoever left before their save was read, or whose server and store went down together, has nothing in the save. Roblox may still say that they have the badge (`UserHasBadgeAsync`).
  Nobody who has it there is new, so a server of Beta could give it back for `Empty`. That is the line the beta notes propose for the BACKLOG; I second it. Needs a question to Roblox and an owner's yes.
- **Gave, and gone before the page was there.** An old player whose first visit to Beta lasts a second has badge and card, and is not told on the next. They stand in INVENTORY.
- **80a to 80c give the badge to everybody**, also to somebody Beta has marked as new. Known, `docs/BETA_DAY.md` says it: restart all servers.
- **A write of the day's page whose answer is lost is written twice** (faces, `played`). Was so in 80c. Numbers for the owner only.
- **FeedbackService as the server closes, without any store**: its loop would turn without waiting for 15 seconds. Only when `GetDataStore` itself fails in the published game, and then there is nothing to save. Was so in 80c.
- In Studio with API access a tester who has never been in the game gets a save without a mark on a trial of `Out = true`, and is then "old" for the real Beta. Testers only.

## For tests/rig/README.md

In "Several servers at once" (worlds):

    | `saves_evenings.py` | made-up evenings round the day Beta goes out, on servers of every build, with a store that fails, by seed (`seeds=1-20`, `day=no`, `same=yes`, `trace=1`): who has ALPHA SURVIVOR, nothing lost, nothing twice |
    | `saves_pages.py` | the page of the day of what players say, written by 80c and this build at once, and the list of bans by two owners |

Scenarios:

    | `saves_requests` | how often eight players and a round of Classic ask the stores, by store and kind of key (runs on an older tree as well) |

## For ARCHITECTURE

After what the beta notes say about `BadgeService`: "ALPHA SURVIVOR is written before Roblox is asked for theirs, so no server that dies can leave somebody with the one and not the other."
And in the line on `LookConfig.isEarned`: "Once there is a mark, `ProfileService` goes by the badge for ALPHA, whatever the switch says."

## Last results (29 December, on the final code)

- `saves_evenings`: seeds 301-360 and 501-580 immediate, 401-440 and 601-680 deferred, `same=yes` 101-120, `day=no` 41-55 and 201-210: 0 wrong. On the tree as it was joined the three moments at its beginning fail (4 wrong), and seed 3.
- `saves_pages` seeds 1-20 both ways: 0 wrong. `beta_worlds` 1946/0, `saving_worlds` 797/0 (with z79 to c74; with a80 to c80 three of its lines say "has dropped them", which is meant for older builds only),
  `att_money_worlds` 162/0, `newguns_worlds` 305/0, `special_worlds` 158/0, all both ways.
- Scenarios both ways: beta_day, saving, saving_rounds, badges_rounds, badges_roblox, feedback_server, bouncer_ban, att_money_exits, att_money_ledger, rejoin, leaving, boot, classic_short; first_down with datastore=down: 0 fails.
- All check scripts but `pad_glyph_previz`. selene 0 errors, 7 warnings. The whole `all` was not run.
