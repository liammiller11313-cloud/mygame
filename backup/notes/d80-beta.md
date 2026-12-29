# beta: the last call in the menu, and the switch for Beta day

## What was built

**The strip** (`src/client/UI/LastCall.lua`, new). Made by `MainMenuController.build`, laid out from `layoutColumns`, stepped with the
menu's own frame. Nil (never made) with `BetaConfig.LastCall = false` or `BetaConfig.Out = true`.
- In the letterbox's top bar between the credit A CO-OP SURVIVAL SHOOTER and the nameplate, as in the sketch.
- Computer: badge, first line, second line and the stamp YOU HAVE IT, all on the strip. Everywhere else badge and first line; a press
  unfolds the large paper of the sketch under it. Any other press folds it, B, BACKSPACE and 12 seconds as well.
- In a window too narrow for both, the credit makes room (only while the strip is there). On a phone held upright it lies under Roblox's
  buttons.
- Gone while: the modes' page, the tour (or one that is due), an invitation, a badge's card, a round's pay, IN YOUR INVENTORY, HOW WAS
  THAT ROUND?, a search, the splash, the vote, HOLD ON; and for anybody who has finished no round, or of whom that is not known.
- Words: no day, more than `CountFrom` away or past the hour: BETA IS COMING. Then BETA IN n DAYS, on the last day LAST DAY OF
  ALPHA (the order's LAST DAY, with two words that say of what). By the server's clock (`GetServerTimeNow`), not the device's.

**The switch** `BetaConfig.Out`. The one word changes:
- `GameConfig.Version` ("BETA", the word is `BetaConfig.Version`).
- `BadgeService.onLoaded` asks `ProfileService:isBeforeBeta(player)` instead of its own `BEFORE_BETA`, which is gone.
- `LookConfig.isEarned(look, lifetime, badges?)`: ALPHA goes by the badge ALPHA SURVIVOR.
- `ProfileService`: the mark `beta`, see its header THE DAY BETA GOES OUT (`decides`, `hasPlayed`, `readMark`, `migrate`'s fourth argument,
  `isBeforeBeta`, `hasSurvivedAlpha`).
- INVENTORY shows neither badge nor card to whoever cannot get them any more (`Own.badgeList`, `Own.cards`): they would stand under STILL TO GET
  for ever, and nobody could reach "19 of 19".

**The test switch** `FL_DebugTest = "Beta:<days>"`, `"Beta:0"`, `"Beta:off"` (Studio): the strip on any day. Leaves `FL_DebugBeta` on Workspace.

**Papers**: `docs/BETA_DAY.md` (new), one line in `docs/BADGES.md`.

**Smaller**: `FreeSpot` does not count the strip (it goes by itself), `MenuNameplate:left(wide)`, `UITheme.LastCall.Stamp`.

## Decided, and why

- **The mark and the badge are one write**, the one that takes the lock. Given later in memory, a crash in the first half minute would leave an old
  player with the mark and without the badge for good.
- **The mark is a word, not true**: `New`, `Empty`, `Had`, `Gave`. If something was judged wrong a later build can still tell who is who.
- **It is in the profile twice** (top level and in `Keepsakes` at the bench), because a server older than 80a drops a field it does not know: a new
  player who has been to one and played would come back as an old one.
- **"Has played" is read widely**: rounds, kills, XP, Scrip, money that is not exactly 2000, anything bought, a claimed day, codes, the tour, the bench.
  The first builds counted no rounds.
- **A profile with nothing in it** (came in once before 80a, did nothing) gets the mark `Empty` and no badge, as the order says. That is the one group one
  can argue about; the word of its own keeps the door open.
- **Whoever Beta has seen as new does not get the badge on an 80d server** that still runs. (80a to 80c do give it: they know nothing of Beta.)
- **Studio decides about nobody.** It has the real store when API access is on, so trying the switch there would have marked the tester's friends for good.
- **BETA_DAY.md has two publishes**: the version of Beta the day before with the switch off, and on the day only the one word. The plan's "publish the day
  before" with the switch on would end the badge a day early.
- **The badge has to stay enabled on Roblox after Beta day**, for those who come back late.
- On the computer the strip shows everything and is no button; the sketch's small one has only the first line. There is room for all of it, and nobody has to
  find out that it can be pressed.

## Tests

- `python3 -I tests/rig/worlds/beta_worlds.py z79=… b76=… a75=… c74=… a80=… b80=… c80=…` (about two minutes): profiles written by all seven old builds on a copy of
  the tree with the switch on; ten single deeds on each of the four without badges; new players; back on older builds; store down, away for a moment, answers lost after
  the write; the server gone right after it; two servers at once; a bench only in the spare; the switch off against 80c to the letter; sixty people in any order.
- Scenario `beta_day` (whole server, two evenings of Beta, a round, Roblox's badges, a cheat).
- Scenes `beta_menu` (all nine devices, also `studio=1`), `beta_off` (boot=0, also `beta=1`).

Rows for `tests/rig/README.md`:

    | `beta_day` | the whole server on the days round the one Beta goes out (BetaConfig.Out): who has ALPHA SURVIVOR and the card ALPHA, who is told, who gets Roblox's, and that nobody new does |
    | `beta_menu` | the strip at the top of the menu about Beta (UI/LastCall): its words on every day, that it lies on nothing, a press unfolds it, what it gives way to, who does not see it |
    | `beta_off` | the menu and INVENTORY without it: BetaConfig.LastCall off, or Beta out with `beta=1` (boot=0) |

## Lines for docs/ARCHITECTURE.md

In the chapter on badges, instead of "That one is `BEFORE_BETA` at the top of the file: false on the day Beta goes out.":

    That one ends with `BetaConfig.Out`. From then on `ProfileService` decides, the first time a server of Beta reads a profile, whether its player was here before
    (THE DAY BETA GOES OUT in its header), writes that down as `beta` in the same write as the badge, and `BadgeService` only tells them.

In both tables of client modules, beside `UI/MenuNameplate.lua`:

    | `Client/UI/LastCall.lua` | the strip of paper in the menu's top bar that says Beta is coming, with ALPHA SURVIVOR on it (Config/BetaConfig). Made, laid out and stepped by MainMenuController; not in CONTROLLERS |

Among the configs:

    | `Config/BetaConfig.lua` | the day Beta goes out: `Out` (the switch), `Version`, `At` and `CountFrom` (what the menu counts to), `LastCall` |

Among the test switches:

    | `Beta:<days>`, `Beta:0`, `Beta:off` | the strip in the menu as it is that many days before |

## Lines for docs/BACKLOG.md

The chapter "The day Beta goes out" becomes:

    All in the code hangs on `BetaConfig.Out` since alpha 80d, and the day in order is `docs/BETA_DAY.md`.

    - [ ] `BetaConfig.At` once the day is certain, two weeks before at the latest.
    - [ ] `BetaConfig.Out = true` on the day itself, and restart all servers.
    - [ ] Perhaps: whoever came in once before 80a and did nothing has `beta = "Empty"` and no badge. A later build could still give it to them.
    - [ ] Perhaps: somebody whose save was lost but who has ALPHA SURVIVOR on Roblox could be given it back in the game (`UserHasBadgeAsync`, for `New` and `Empty` only).

## To try in real Roblox

1. Studio, Play, command bar on the server side: `workspace:SetAttribute("FL_DebugTest", "Beta:5")`. The strip at the top of the menu says BETA IN 5 DAYS, with the real
   picture of the badge. `Beta:1`: LAST DAY OF ALPHA. `Beta:0`: BETA IS COMING. `Beta:off`: as it really is.
2. iPhone and iPad, published: the strip is between Roblox's buttons and the money, on neither. Press it: the paper unfolds, ALPHA SURVIVOR is only for …, YOU HAVE IT.
   Press PLAY while it is open: the modes come, the paper is gone.
3. A friend invites you while you are in the menu: the invitation comes, the strip is gone, and is back when the invitation is.
4. A brand-new account: no strip until the first round is over. Then it is there.
5. Studio with `BetaConfig.Out = true` (put it back afterwards): the corner says BETA, no strip, you still have ALPHA SURVIVOR and the card ALPHA.
6. Only on Beta day: `docs/BETA_DAY.md`, "Beta day".

## Not proven

- The stand-in for Roblox measures the typewriter's and Oswald's letters like a browser does. If a real iPad 9 draws them wider, the strip has 16 px to spare on either side.
- Nobody but Roblox can show that its own badge goes to somebody who comes back months later. The call is the one that works today.

## Last results (29 December)

- `beta_worlds`: 1946 right, 0 wrong, with immediate and with deferred events. `saving_worlds` 797/0, `att_money_worlds` 162/0, `newguns_worlds` 305/0, `special_worlds` 242/0, all twice.
- `watts_worlds` with `a80=rel80a`: 2600 right, 1 wrong, "a80 knows nothing of it". That checks the build that was given as a80, and rel80a has a season already; it wants the older a80
  of its own head. Not from here.
- `beta_day`, `saving`, `saving_rounds`, `badges_rounds`, `badges_roblox`: 0 fails both ways. `beta_menu` on nine devices, `beta_off` with and without `beta=1`, `menu`, `touch`,
  `badges_menu`, `feedback_tell`, `alone_play_now`, `first_career`, `boot`, `fix_cards_aside`, `fix_thumbs_cards`: 0 fails.
- All check scripts but `pad_glyph_previz`. selene 0 errors, 7 warnings.
- `tests/badges_rules.luau` fails 23 of its checks on the ground as well (its stand-in for the round has no `getElapsed`); the output is the same with and without this change. Not mended.
