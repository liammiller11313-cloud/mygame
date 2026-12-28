# Alpha 80b: the retention and polish list, 18 points

Read in the code at commit 0a46521 (79z plus the common ground of 80a) and in the six 80a builders' trees as they were on 28 Dec, about 05:00 UTC. Nothing was run. Line numbers are those of `/home/user/mygame/.claude/worktrees/alpha80/src`; the joined 80a moves some, so look for the function's name first.

---

## 1. For the owner

You asked for 18 things. Most of the big ones are in the game already, some since long ago, two more come with 80a today. What 80b has to do is small and exact.

**Works already:** the daily reward, lifetime statistics, personal records, messages for milestones, tips that come when they are needed, settings that are remembered, tips on the loading screen. Match history comes with 80a.

**New in 80b, in the order a player would notice it:**

- **Your first match pays.** The very first one you finish pays $750 on top, win or lose: with the money you start with and Wally's tour, that buys a real gun right after it. And the first match of every day pays a little XP and Scrip, also when you lose. Today only the first *win* of a day pays, and new players rarely win.
- **A helping hand for beginners.** In their first three rounds they start with pain pills, in the very first with a medkit too.
- **"A CHARGER GOT YOU."** The death screen says what killed you, and while you wait you read how to beat it.
- **YOUR BEST on the results screen**, and NEW BEST when you beat it.
- **LEAVE MATCH asks first**, and says what you would lose.
- **Every button makes a sound and goes down when you press it.** Today the four big mode cards make no sound when pressed, and about half of the buttons do not move.
- **No more TAKE and REVIVE through walls.**
- **When something does not work, the game says why**, with a short sound: an empty ammo crate says when it is full again, a stopped revive says that it stopped.
- **Nobody comes back inside another player.**
- **Shorter waiting:** after a won round up to 12 seconds less until the next one, up to 15 when you are alone. As soon as the votes are in, it starts.
- **Zombie players in VERSUS see their own health.** Today they see nothing about themselves, and nothing tells them that JUMP is their attack.

Nothing here needs a change in your place, costs Robux, or touches your models.

---

## 2. The 18 points in the code

### 1. Daily login reward: THERE
Seven days, $250 to $2,000 and 10 to 50 Scrip, plus a random extra (`ProgressionConfig.LoginStreak` 605, `DailyDrop` 653; paid in `ProgressionService.onClaimLogin` 855). Met in CAREER, CLAIM TODAY (`CareerController` 1412). It is announced on the menu's row (DAILY READY, `ProgressionController:summaryLine` 452), in the moving line under PLAY (`MenuCinema` 344), at the end of the tour and in a loading tip. Mouse, finger and controller. **Nothing to do.** A window that jumps at everybody who joins was considered and is not worth it: strangers coming from an ad want to play, not to close something.

### 2. First-match reward: WEAK
There is FIRST WIN of the day, 500 XP (`ProgressionConfig.FirstWin` 469). It needs a win. A first match that is lost pays what every lost round pays: $200 and $28 a wave (`EconomyConfig` 225, 234). → **Package A**

### 3. New player bonus: WEAK
There: $2,000 to start with (`EconomyConfig.StartingDollars` 108), $500 for the tour (`TourPay` 113), one-time lessons, and with 80a EASY by itself for a team of beginners. Missing: help *inside* the round. Everybody spawns with a gun, a pistol and a knife and nothing to heal with (`InventoryService:giveStartingLoadout` 666). → **Package B**

### 4. Lifetime statistics: THERE, two gaps
Kills, rounds, wins, revives, headshots, specials, bosses, best wave, weekly orders, kills by kind of weapon (`LeaderboardConfig.blankLifetime` 185; shown by `RecordConfig.Ladders` in CAREER's SERVICE RECORD, and in 80a in INVENTORY, RECORDS).
- "Waves survived" is not counted.
- EVERY MAN FOR THEMSELVES leaves no mark at all: `LeaderboardService.onRoundEnded` 373 returns at once in it. Right for the world's lists, wrong for your own record.
→ **Package A**

### 5. Personal records: THERE, weak where it counts
Fastest escape, furthest wave, best round, most revives (`RecordConfig.Bests` 507). A beaten one is said on the award card. But the furthest wave is Classic's only (`LeaderboardService` 436), there is no longest time, and the results poster never says what your best is (`MainMenuController.showResults`, 1335 to 1435). → **Packages A and C**

### 6. Achievement notifications: THERE
In the round, on the orders card (`OrdersController`), at its end on the award card with NEW TITLE, NEW MARK, NEW RECORD, PROMOTED (`AwardController`), and in 80a the badge card. **Nothing to build.** One thing to look at once 80a is joined: a first boss is a mark, and a title can have the same name as a badge (FIRST LIGHT, LIFELINE, BIG GAME). The same words must not be said twice within the same few seconds.

### 7. Match history: THERE with 80a
The last eight rounds: map, mode, difficulty, wave, kills, revives, won or lost, how long ago (`Economy/RoundBook.lua`, INVENTORY, RECORDS). **Nothing to do.**

### 8. New player tips: THERE, one gap
Lessons at the moment they are needed, each once and never again (`LessonController`, `LessonConfig`), 26 tips on the loading screen (`TipConfig`), rules under PLAY (`MenuCinema.RULES` 127). Missing is "occasionally": after the first visit there is no tip in a round any more, although a dead player waits up to a whole wave with nothing to read. → **Package D**

### 9. Remembered settings: THERE
All settings, keys and what was taught, on any device and from server to server (`SettingsStore`, `SettingsController`); the loadout in use is in the profile. Works on touch, mouse and controller. **Nothing to do.**

### 10. Sounds on buttons: WEAK
Nearly all have one. Followed press by press, these make none:

| Button | Where | Now |
|---|---|---|
| **The four mode cards** | `MainMenuController` 2446, `requestMode` 1855 | silent, only the quiet tick as the mouse comes over them |
| Settings, − and + | `SettingsController` 1376, `stepValue` 1098 | silent on purpose while held, and so for a single press too |
| Settings, a key row (PRESS A KEY) | 1414, `beginCapture` 1159 | silent |
| Codes, REDEEM with nothing or too much typed | `CodesController.submit` 187 to 199 | a red line, no sound |
| FIND ANOTHER SERVER | `SpectateController` 637 | silent |
| Gunsmith, TURN OVER on a phone | `Gunsmith/Clipboard` 144 | silent |
| Gunsmith: a place on the gun, an item in the drawer | `GunsmithController` `press.place` 1086, `press.item` 1145 | partly by the scene, not by them: listen |
| The tour, a press in the dark | `TourSpot` 213, 247 | the lit thing answers, without sound |

Heard and in order: PLAY, the menu's row, BACK, QUICK MATCH, PARTY, JOIN CODE, SERVERS, the results' two, map vote and its two, shop, loadouts, career, abilities, requisitions, READY, ranks, party, pause, the puzzle boards, HOW TO PLAY, the zombie picker, and in 80a the difficulty vote, the inventory and the player list. The touch pad's buttons sound by what they do, which is right.

### 11. Buttons that visibly respond: WEAK
`Widgets.press` (453) is the good answer, and 17 places have it through `outlineHover` (1240): pause list, SETTINGS − and +, CAREER's three, the shop's CLOSE and GUNSMITH, the loadout's slots and GUNSMITH, party, notes. PLAY and the menu's row have their own (`MenuFeel`), the puzzle boards too (`BoardPieces` 241), the gunsmith's big button, the touch pad, and 80a's inventory.

**These do not move when pressed** (some only change color under a mouse, which a finger never sees):
- Menu: mode cards, BACK, QUICK MATCH, PARTY, JOIN CODE, SERVERS (2359), the party's faces, its pill and JOIN (`MenuParty` 326, 342, 587), PLAY AGAIN and RETURN TO LOBBY (3057, 3077)
- Map vote: MAIN MENU, HIDE (1678); the cards are stamped, which is an answer. 80a: the vote's HIDE (`DifficultyPage` 1078), the player list's buttons (`PlayerListController` 453)
- Shop: the tabs, every gun on the wall (`ShopRack` 209), **BUY** (`ShopController` 1174)
- Loadouts: the three cards, SET ACTIVE, every row of the list, BACK, EDIT and the three picks at the start of a round
- PLAY panel: the three ways in (848), the modes (899), the servers (596), party places, READY, INVITE
- Settings: tabs, toggles, key rows, RESET DEFAULTS
- Career: pass tiers, titles. Abilities: both slots, BUY and EQUIP. Requisitions: BUY, READY. Ranks: tabs. Codes: REDEEM. How to play: its big button. Every panel's CLOSE. The pause button in the corner
- EVERY MAN: FIND A NEW MATCH. Zombie picker: the rows. Ability placement: X. Gunsmith: tape labels, the gun's name, drawer and wall. Tour: both buttons

→ **Package E**

### 12. Interactions through walls: WEAK
The game has its own prompt, no Roblox ProximityPrompt is ever used. There are three ways to something in `PromptController.scan` (1146):

| Way | Wall? |
|---|---|
| What the crosshair is on | Yes: one ray, and it stops at a wall |
| Nobody under the crosshair, a friend within 14 studs: REVIVE, HEAL | **No** (loop from about 1215) |
| Anything within 10 studs: weapons, medkits, crates, books, Wally, papers, generators, keypads (from 1318) | **No** |
| SHOVE a friend free, and the workbench | Yes (`pinnedFriend` 1107, `BenchRoom.isOpenTo`) |

So a medkit in the next room offers itself through the wall, and the press takes it. On the server:

| Kind | Range | Wall? |
|---|---|---|
| Pickups, revive, pull up, defibrillator, heal, give, crate, fuel, power on (`SurvivorService:_beginInteract` 3362) | 10 or 14 | **No** |
| Wally (`WallyService:claim` 692), a boss's book (`EnchantService:claimBook` 516) | their own | **No** |
| Generators, papers, vault cash, fuse boxes, the Crossroads fires, doors that move you (`PuzzleService.atMachine` 1627) | 28 | **No**, and none is needed: no advantage in it |
| Tower puzzles (`TowerPuzzles` 1707) | 28, fuse less | **No**, the same |
| A crate taken by walking up (`AmmoCrateService.within` 358), the workbench (`GunBench:use` 444) | short | Yes |

→ **Package F**

### 13. Feedback when it fails: WEAK
Said well today: somebody else is helping, crate taken, nothing for your guns, already at full health, wrong generator, box, paper or code, NEEDS A FUSE, workbench closed, abilities. All without a sound: a notice has none (`HudController` 3106), but for a boss's end.

Silent today:
- the book of a boss with no weapon in hand: the small line says so before, the press does nothing
- a used ammo crate: a gray shape with no word, for up to 165 seconds
- a defibrillator used by itself (`InventoryService:useItem` 907)
- a pickup the server finds too far: the prompt measures to the spot looked at, the server to the middle of the thing (3429)
- a pickup that fails because the old thing cannot be put down (1223), and the same for Wally (711)
- a hold that is broken off, by distance or by a hit: the bar is just gone (`_cancelInteraction` 3556)
- a hotbar place with nothing in it

→ **Package F** (same files as 12, same builder)

### 14. Death and victory screens: good, slow around them
Seconds, from the constants:

| Screen | Now | With 80b |
|---|---|---|
| Death card | 3, then you watch a friend (`DEATH_LOOK`) | the same, with who did it |
| Back in EVERY MAN | 6 | 6 |
| Results: the first buttons | 2.2 (2.4 after a win), any press shows everything at once | the same |
| Lost: until the menu | 8 | 8 |
| Lost, PLAY AGAIN: until the next round's preparation | 30 (8 + 2 + countdown 20, both votes under it) | about 24 alone, if one votes at once (10, two presses with their 3 and 2 seconds, then 5); a team saves what its votes leave over |
| Won: until the next preparation | 50 (30 for results and votes + countdown 20) | **38** when both votes are in by second 30, 35 alone; never longer than now |
| Campaign over: until the menu | 20, buttons at once | the same |

More informative: nothing says what killed you, though the server sends it to everybody (`KillFeed`, `SurvivorService` 2788). → **Packages C, D, H**

### 15. Spawning inside each other: nearly THERE
Everybody has their own pad, or a place on a ring round it (`LevelService.padCFrame` 1506); EVERY MAN keeps people apart (8 studs, `spotFor` 440); a light tower has eight places (`Towers.ringPoint` 1240). And since alpha 79 players do not collide, so nobody is thrown or stuck. Left over: **nobody looks who is standing there already.** Whoever comes back in a break, by a defibrillator (at the body, where the helper kneels), out of a closet, or joins late can stand in somebody. All of them go through one line, `SurvivorService` 1588. → **Package G**

### 16. Confirmation before leaving: MISSING
LEAVE MATCH is one press (`PauseController.activate` 597 to 609), as the last entry of a list one hurries through. It costs the round's XP, bonus and orders, and one cannot come back into it (`RoundService` 3102). → **Package H**

### 17. Tips on loading screens: THERE, one gap
4.5 to 12 seconds with a tip every 4 (`SplashFoot`, `TipConfig`). The other screen one waits at, HOLD ON, MOVING YOU TO ANOTHER SERVER (`MainMenuController` 2880), has none. → **Package D**

### 18. The same HUD in every mode: good for people, WEAK for zombie players
One `HudController` for all modes, so nothing can drift apart:

| Part | Campaign | Classic | EVERY MAN | Versus, survivor | Versus, zombie |
|---|---|---|---|---|---|
| Own health, bottom left | yes | yes | yes, with lives | yes | **no** |
| Friends' health over it | yes | yes | who is still in | yes | sees the survivors' |
| Gun, hotbar, money, kills | yes | yes | yes | yes | nothing to show |
| Top middle | wave; clock in the finale | clock, WAVE 4 / 15, pips | clock, how many are in | as Classic | as Classic |
| What to do | Campaign card | goal and loot room | the light | goal | **nothing says JUMP is the attack** |
| Orders, boss bar, events, notices, prompt, pause | same places | same | same | same | same |

The differences between the first four columns belong to their modes and are right. The last column is the hole: once the picker has closed (`InfectedController` 384) there is not one line about oneself. The body's health is there to be read, `FL_Health` on the model with `FL_Controller` = your id (`VersusService` 1106). → **Package I**

---

## 3. The packages

Common to all: the 80a contract's way of doing things. Every part has a switch and is as in 80a with it off. Before the first line each builder reads the joined 80a. A new top-level local in `HudController` (168 of 185) only if it cannot be avoided. `scripts/audit.py`, `scripts/touch_hud.py`, `scripts/campaign_postround.py` and `scripts/economy.py` are pinned to exact lines of some files; if one complains, its pin follows the code and nothing else. Scenes and scenarios are named `keep_...`.

### A. First match, and a fuller book (medium)
**Seen:** after the first finished match ever: `$750` more in the money line, and the tour's card YOU GOT PAID counts it. Once a day on the award card: FIRST MATCH +150. In CAREER, TODAY has one more line, FIRST MATCH OF THE DAY. In the record: WAVES SURVIVED, LONGEST SURVIVED, FURTHEST CAMPAIGN WAVE, EVERY MAN MATCHES, EVERY MAN WINS.

**First match of the day.** A second order beside `FirstWin` (469): `FirstMatch = { id = "firstmatch", text = "First match of the day", stat = "played", target = 1, xp = 150, scrip = 5 }`.
- `questsForDay` (813): after the three and before `FirstWin`, which stays last. `getQuest` (834) must know it, or the loader drops it (`ProfileService` 831).
- `questDelta` (487): `played` is 1 when the round reached wave 1. Leaving pays nothing, as today. In EVERY MAN there are no waves: 1 for whoever took part.
- `awardRound` (636 to 642): taken out of `finished` and put into `bonuses`, as `firstwin` is. A row `firstmatch = { label = "FIRST MATCH", short = "1ST MATCH" }` in `ProgressionConfig.Bonuses` (159). The card then says it by itself.
- 150 XP is about a third of what a lost round of five waves gives. 5 Scrip is a fifth of a level's 25: seen, and no reason to log in and leave.

**The first one ever.** `EconomyConfig.FirstMatchPay = 750`, in `EconomyService.settleOne` (194), added to `total` before `pay`: when the profile is ready and not degraded, `getLifetime(player).rounds == 0`, and it is not EVERY MAN. No new saved field: `LeaderboardService` counts the round in the same `roundEnded`, after `EconomyService` (its place in `init.server.lua`, 263 before 291, and handlers run in that order; prove it in the scenario). Why 750: 2,000 + 500 for the tour + about 500 from a lost round is 3,000, and the cheapest first gun is 3,400. Old players have rounds and get nothing.

**The book.** New keys in `LeaderboardConfig.blankLifetime` (185), all 0 for old profiles: `wavesSurvived`, `longestRound` (seconds), `bestCampaignWave`, `rivalRounds`, `rivalWins`. Written in one place, `kept` in `awardRound` (650 to 669), which runs once a round for everybody, EVERY MAN's early leavers too, and never for a degraded profile:
- `wavesSurvived`: waves finished since the first one they had a body in (`StatsService:since` 390); the one the team died in does not count. Campaign: the true count, `RoundService:getCampaignWave` 2967. Not in Versus.
- `longestRound`: from their first body to the end of the round, or to the death that put them out for good. Two stamps in `StatsService` (`noteBody` 464 and `SurvivorService.died` with `isEliminated`). Classic and Campaign. All of Classic is 15:00, so after a first win only Campaign can beat it: right.
- `bestCampaignWave` as `bestWave`. `rivalRounds`, `rivalWins` by `EveryManService:wonLastRound`.
- `RecordConfig.Bests` (507): `longestRound` (LONGEST SURVIVED, "%s SURVIVED", written as a time in `bestText`) and `bestCampaignWave` (FURTHEST CAMPAIGN WAVE, "WAVE %s"). `isBest` follows by itself.
- `RecordConfig.Ladders`: `wavesSurvived` after `victories`, unit WAVES, rungs 10, 50, 100, 250, 500, 1000, 2500, and into `Significance` before `rounds`. For `rivalRounds` and `rivalWins` a ladder each with 1, 5, 10, 25, 50. CAREER and INVENTORY draw both lists out of the same table, so no screen has to change. `GoalBook.UNRATED` (100) gets the three.
- Not into the world's lists: they stay as they are.
- `bestRound` and `bestRevives` are written in EVERY MAN too, although the docs say Classic and Campaign only (654 only leaves out Versus). Put that right here.

**Files:** `ProgressionConfig`, `EconomyConfig`, `LeaderboardConfig`, `RecordConfig`, `ProgressionService`, `EconomyService`, `StatsService`, `GoalBook`, docs. No remote, no attribute. **Switches:** `ProgressionConfig.FirstMatchEnabled`, `FirstMatchPay = 0`. The book has none: counting changes nothing.
**Needs:** 80a's `saving`. **Test:** `keep_first.luau` (server): a new profile loses its first round: 750 once, 150 XP once, the second round neither; the next day the 150 again and never the 750; leaving in wave 3 pays none; a degraded profile gets nothing; EVERY MAN counts and no list hears of it; an 80a profile loads with zeros. `saving_rounds` stays green. A scene opens CAREER on iPhone 14 and iPad 9: five lines of TODAY, and THIS WEEK is reached by scrolling.
**Could go wrong:** the order of the two services (hence the scenario). Phone: only the longer list. Server: nothing measurable. Cheats: nothing comes from a client; joining and dying once a day is worth 150 XP. Alone: the same.

### B. A helping hand (small)
**Seen:** round 1: MEDKIT and PAIN PILLS in the hotbar. Rounds 2 and 3: PAIN PILLS. One notice as the preparation begins, in the good color: "A MEDKIT AND PILLS TO START WITH", then "PILLS TO START WITH". The lessons for both (`heal`, `pills`) come by themselves when they are needed.
**How:** a new plain module `src/server/Survivors/NewcomerKit.lua`, called in `InventoryService` 344 to 347, after `giveStartingLoadout`. It gives when: Classic or Campaign, the profile is ready and not degraded, `lifetime.rounds` is under the table's length, nothing given to this UserId yet in this round, the slot is empty. Its list of who had it is emptied when a round ends, so dying and coming back gives nothing.
**Config:** `EconomyConfig.Newcomers = { Enabled = true, Kits = { { "Medkit", "PainPills" }, { "PainPills" }, { "PainPills" } } }`. Three rounds, because by then the pads and crates are known. Not in Versus and EVERY MAN, where it would be against somebody.
**Test:** `keep_kit.luau`: rounds 0, 1, 2, 3; a death in between; a profile that arrives after the body; EVERY MAN; Enabled off. **Wrong:** a profile that comes late: listen to `ProfileService.loaded` as `LoadoutService` does (203), only during the preparation. Cheats: a second account could carry a medkit to a friend, which is one medkit.

### C. YOUR BEST on the poster (small)
**Seen:** Classic: `REACHED   WAVE 9 OF 15 · ...` and under it `YOUR BEST   WAVE 11`, dim; or `NEW BEST   WAVE 9`, bright, with the poster's stamp sound once. Campaign alone: the campaign wave. A team's Campaign poster is full and stays as it is; the award card says it there. Versus and EVERY MAN: no line. The first round ever: no line, there is no best yet.
**How:** in `MainMenuController.showResults`, after 1435. The old best is `ProgressionController:getLifetime()` read as `RoundEnded` arrives: the new numbers come later, with the sync (`AwardController` holds on to the mirror at the same moment, 312). `ResultsReveal` places the line after `time`; on a phone (`COMPACT`, 1512) only NEW BEST is shown, on the line REACHED and TIME share.
**Needs:** A for Campaign, works without it for Classic. **Test:** `keep_best.luau` on all devices: beaten, not beaten, first round, late profile, skip by a press; `spills` finds nothing. **Wrong:** this poster is measured to the pixel on phones; look at the pictures at 844 x 390 and 640 x 360. Switch: `UITheme.Reveal.Best`.

### D. What killed you, and a tip while you wait (medium)
**Seen:** instead of YOU ARE DEAD: **A CHARGER GOT YOU**, A ZOMBIE GOT YOU, YOUR OWN BLAST GOT YOU, in EVERY MAN the player's name. OUT FOR THE ROUND, YOU ARE OUT and all lines under it stay. A teammate's shot is not named: YOU ARE DEAD, so that nobody is blamed. After the 3 seconds, while you watch: one tip in the lessons' card, first the one about what killed you, then another every 9 seconds. On HOLD ON: one tip under the line.
**How:**
- `OverlayController` hears `KillFeed` (`victim` = own name) and keeps `killer` for a second, since the attribute can come before or after it. Title at 750. The name is `InfectedConfig.get(kind).displayName`, with A or AN by a list of the kinds. Unknown or empty: YOU ARE DEAD.
- `TipConfig`: each special's tip gets `about = "Charger"` and so on; `TipConfig.about(kind)`; three new tips for the kinds that have none (Hunter, Jockey, a boss of the Backrooms), each checked against the code like the others (`from`).
- `LessonController` has the card, its places on every screen and what puts it away. It gets a second source that speaks only while nothing is taught, `SpectateController:hasTarget()` is true and the player is dead: `TipConfig.read(tip, scheme, key)`. Not one that names the hands of a living player first. Obeys the setting TIPS.
- HOLD ON: a label in `teleportRoot` (2880 to 2908), the tip chosen as it opens.
**No new remote.** **Config:** `TipConfig.Waiting = { Enabled = true, After = 3, Every = 9 }`: 9, because the longest tip has 60 letters and one looks at the fight meanwhile.
**Test:** `keep_death.luau`: every kind as the killer, remote before and after the attribute, longest name on iPhone 14 and `small`, revived while the tip stands, vote and pause over it. **Wrong:** on a phone the card must not cover the watch card or FIRE and AIM, which turn to the next friend; if there is no room, no tip. Alone: nobody to watch, the round ends in 3 seconds, so no tip comes. Good.

### E. Every button sounds and goes down (medium)
**Seen and heard:** a press darkens any button for as long as it is held, by mouse, finger or A. A button that has no sound of its own makes the menu's quiet tick. The mode cards get a real one.
**How, once for all of them:** 93 places build buttons, and nearly all by `Widgets.button` (139). So:
- `Widgets.button` gives each a default answer to `goDown` (426) when nothing better was set by `Widgets.press`: a dark sheet `Down` over it, made at its first press, as round as it is, `COLOR.Background` at 0.62, not Active, on top. The button's own size never changes (MenuFeel's rule: a press that shrinks a button makes one miss it).
- `Widgets.quiet(button)` for those that must not have it: the invisible ones over other things (party faces, `TourSpot`'s dark, gunsmith drawer and wall, vote cards' `Hit`), PLAY and the menu's row (`MenuFeel` moves them), the puzzle boards.
- The sound: `UiSound` remembers when it last played anything (`UiSound.since()`). `Widgets.button` listens to `Activated` and asks a moment later (`task.defer`): nothing in the last 0.05 s, so `MenuHover` plays. A button that says no in words and plays `MenuBack` keeps that.
- By hand: `MenuConfirm` in `requestMode` (1855) after its three refusals; a single press on − and + gives `MenuHover`, held steps stay silent (`stepValue` gets to know which); `beginCapture` `MenuHover`; `CodesController.submit` `MenuBack` for both refusals; `Clipboard` `MenuPage`; FIND ANOTHER SERVER `MenuConfirm`; the zombie picker (`InfectedController` 277) goes over to `Widgets.button`.
**Switch:** `UITheme.Panel.PressEverywhere`. **Files:** `Widgets`, `UiSound`, the six above, `MenuFeel`, 80a's new screens only if they need `quiet`.
**Test:** `keep_buttons.luau`, on all nine devices: opens every page of the menu, shop, loadouts, inventory, gunsmith, settings, career, ranks, codes, abilities, play, both votes, pause, results, tour; holds every button that can be pressed: something drawn on it has changed; lets go: a sound was asked for, and it looks as before. It prints whatever is left over, and that list has to be empty. This scene stays and catches every new button.
**Wrong:** a button whose content is moved by a layout would move the sheet along: none was found, the scene shows it. On iPad a clear sheet over a page eats presses: `Down` is Active = false, inside the button, and gone after it. In a fight a shot's sound can hide a missing tick: only in rounds, nobody will notice. Server: nothing.

### F. Not through walls, and a word when it fails (large; one builder, both halves touch the same functions)
**First half, walls. Seen:** the medkit in the next room no longer offers itself. A friend behind a wall offers no REVIVE; one behind a car or on the stairs does.
- New `src/shared/Util/ReachClear.lua`: `isOpen(from, eyes, target, also?) -> boolean`. Up to four rays that only what is solid stops (`RespectCanCollide`): from the chest and from the eyes, to the nearest point of the thing's box a little over its top, and to its middle. For a person to chest and head. The thing itself, everybody's bodies, the horde and its remains are left out, as `BenchRoom.isOpenTo` does (which can use it from then on). One open ray is enough.
- `PromptController.scan`: only in the two sweeps. What the crosshair is on needs no question: the ray that found it met no wall. So a thing deep in a shelf can always be taken by looking at it. The four nearest candidates are asked in turn, at ten scans a second: 16 rays at most, about what one zombie costs.
- Never asked for PULL UP: whoever hangs from a ledge is behind the ledge. Nor for the tower puzzles, papers and keypads under the crosshair.
- `SurvivorService:_beginInteract` asks the same for pickups, crates and people, Wally and the book likewise. It says no twice (THERE IS A WALL IN BETWEEN) and lets the third press within 4 seconds through, with one line in the Output that names the thing. Why so soft: the maps are the owner's and cannot be tried here. A medkit nobody can ever take is far worse than one taken through a wall, and a cheat gains next to nothing: he has to stand within ten studs already.
**Second half, words.** One new sound, `UI.Refused`: `MenuBack`'s recording at 0.30, pitch 0.80 to 0.84 (`MenuBack` is 1.0; the bands must not touch). `Notice` gets `no: boolean?`; `HudController` 3106 plays it then, and `showNotice` 2792 for the client's own refusals, at most twice a second.

| When | Words |
|---|---|
| Book, no weapon in hand | no request is sent; the prompt's small line jolts, sound |
| Used crate | a line with nothing to press, as at the workbench: `EMPTY · BACK IN 94`, from `Attributes.Crate.RespawnAt`; with NO AMMO DROPS only `EMPTY` |
| Defibrillator used by itself | STAND OVER A FALLEN FRIEND AND HOLD USE |
| Pickup too far for the server | STEP UP TO IT (`ReplyStepUp`, the towers' words) |
| Old thing cannot be put down | NO ROOM TO PUT DOWN WHAT YOU HOLD |
| A hold broken by distance / by a hit | the prompt's bar red for a second: TOO FAR AWAY / STOPPED BY A HIT. `InteractPromptChanged` gets `why`; not when one let go oneself |
| Empty place in the hotbar | its tile jolts, sound. No words |

**Switches:** `GameConfig.Interaction.WallsClient`, `WallsServer`, `SayWhy`. **Test:** scene `keep_reach.luau`: medkit behind a wall, on a table, in an open box, under a low ceiling; a friend behind a wall, a car, on stairs, on a ledge; all with the crosshair on it and beside it, by finger and controller. Scenario `keep_refused.luau`: every row of the table, the third press, a cheat's flood of requests gets no flood of answers.
**Wrong:** things in shelves of one big mesh: the crosshair still gets them. Alone: a teammate is never needed for any of it.

### G. Nobody inside anybody (small)
**Seen:** whoever comes back stands beside the others.
**How:** in `SurvivorService`, just before `character:PivotTo(spawnAt)` (1588), one function `besideOthers(frame, player)`. Everybody else's root, and every place given out in the last 3 seconds, closer than 3.5 studs on the level and 5 in height: then eight places on a ring of 4 studs, the first with floor under it (at most 3 studs higher or lower), room for a body and no wall on the way there. None: the old place, as today. Facing kept. A film's bodies (`forCutscene`) are left out, and EVERY MAN, which does it better itself.
`LevelService:getSurvivorSpawnCFrame` is not touched: Wally, the towers, the workbench and the first pads are measured from it.
**Test:** `keep_apart.luau`: eight players start on a map with two pads; a defibrillator beside the body; two back in the same break onto a pad where somebody stands; a late joiner; a pad at a cliff. Smallest distance over 3 studs, all on floor. **Switch:** `GameConfig.Survivor.SpawnApart = 3.5`, 0 is off. Phone and cheats: nothing. Alone: never runs.

### H. LEAVE? and less waiting (small)
**LEAVE. Seen:** LEAVE MATCH turns its own row into two: STAY at the left, with the light and the controller on it, LEAVE at the right. Over them:
- in a team: "THE OTHERS GO ON. YOU GET NO XP AND NO BONUS FOR THIS ROUND, AND CANNOT COME BACK IN."
- alone: "THE ROUND ENDS. NO XP AND NO BONUS FOR IT."
- and always: "THE MONEY FROM YOUR KILLS IS YOURS."

B, Backspace or 6 seconds: back to the list. LEAVE takes no press in its first 0.35 s, because it comes up under the finger that asked. **Not asked** in the lobby, in the preparation before anything is spent, for whoever is out for the round, and in Versus, on both sides, the line stops before "AND CANNOT COME BACK IN": there one can (`letIn` 2743).
**How:** `PauseController` only: `ENTRIES` (128) has halves already (CAREER and RANKS share a row), `activate("Menu")` 597. What is true is asked of `RoundState`, `WavePhase`, `Eliminated`, `Mode`; the server decides as before. Check that the bonus is still tied to it when A is in: `EconomyService` 209, `ProgressionService` 760.
**Waiting. How:** `MatchmakingService.stepLobby` (2244), before the countdown's end is asked: when the map is decided (`MapVoteService:hasDecided()` and not `isActive()`), the difficulty vote is not in the way (80a's `isHeld`), and everybody here has picked: `countdownEndsAt = min(countdownEndsAt, now + 8)`, and with one player on the server `now + 5`. `MM.LobbyCountdownDecided = 8` (the full server's number, long enough for LAST TEN's end), `MM.LobbyCountdownAlone = 5`. Asked on every tick, so it can only get shorter. The map vote after a lost round needs the countdown to be open at all, so nothing is cut before it is decided. With one map in the roster nothing is decided by vote: then as today. A party on its way (`PartyLaunch`) and QUICK MATCH's search keep their time.
**Test:** `keep_leave.luau` (all devices, all five cases, double tap, controller lands on STAY), `keep_wait.luau`: seconds from the end of a round to the next, alone, two, full, lost and won, with and without votes, somebody joining at second 6; `hardness_vote` stays green. **Wrong:** the menu's LAST TEN and the clock over the shop read `endsAt`: they have to follow a time that gets shorter, as they do on a full server. **Switches:** `UITheme.Pause.AskBeforeLeaving`, the two numbers at 20.

### I. The zombie player's own line (medium)
**Seen:** in Versus, as a zombie with a body: bottom left, where a survivor has his own health: CHARGER, a health bar with the number, under it `[SPACE] CHARGE`. In the picker one more line: JUMP IS YOUR ATTACK. On a phone the pad shows JUMP and nothing that needs a gun.
**How:** new `UI/PlayedInfected.lua`, registered `"PlayedInfected"`, into the boot list and docs. The body comes with `VersusTeamChanged` (`model`), or is the one in `Workspace.Infected` with `FL_Controller` = own UserId for whoever joins late. `IA.Health` and `IA.MaxHealth` are written already. Bar by `RoundBar`, size and place by `TeamPanel` and `TouchLayout.panelFoot`, the key by `Glyph`. Verbs: Hunter POUNCE, Jockey RIDE, Charger CHARGE, Tank HIT, others ATTACK. `TouchController`: a function like `keptWhileWatching` (1188) that keeps JUMP for `VersusRole` = Infected.
**First step: a picture** of what a zombie player sees now, on PC and iPhone, for no scene shows it yet. If the hotbar or the ammo stands there empty, hide it in the same go.
The attack's readiness is not shown: the server does not publish it, and what it hangs on is spread over four files. Not worth it in 80b.
**Test:** `keep_infected.luau`: ghost, body, hit, dead, half time, late joiner, leave. **Switch:** `GameModeConfig.Versus.OwnLine`. Cheats: only what replicates already. Alone: does not exist.

---

## 4. Order, and what can go on at the same time

| Builder | Does | Touches |
|---|---|---|
| 1 | A, then B | Economy configs and services, `StatsService`, `InventoryService` 344 |
| 2 | E | `Widgets`, `UiSound`, six small places |
| 3 | F, then G | `PromptController`, `SurvivorService`, `EnchantService`, `WallyService`, `HudController` 2792 and 3106 |
| 4 | D, then C | `OverlayController`, `TipConfig`, `LessonController`, `MainMenuController` 1435 and 2880, `ResultsReveal` |
| 5 | H, then I | `PauseController`, `MatchmakingService`, `TouchController`, new file |

All five can start together once 80a is joined and tagged. Where two meet:
- `MainMenuController`: 2 in `requestMode` (1855), 4 at 1435 and 2880. Far apart, merge by lines.
- `InventoryService`: 1 at 344, 3 in `useItem` and `pickup`. The same.
- `InfectedController`: 2 changes its button, 5 adds a line. 5 after 2, or 2 leaves it to 5.
- C reads A's `bestCampaignWave` by its name and shows nothing while it is 0.

Others in 80b: Improve Classic Mode and the season pass both want `ProgressionConfig`, `RoundService` and the award card. A goes in before them, being small. New guns touch nothing of this.

Joined, then: the project's checks, all scenarios and scenes of 80a, the nine `keep_...`, and a whole Classic, Campaign, Versus and EVERY MAN round each. What only real Roblox can tell, for the tester: does REVIVE come on every map's stairs; does any thing in a shelf no longer offer itself; do the buttons feel right on the iPad 10 and the iPhone 17e.

## 5. If time is short, leave out in this order

1. F's server half (`WallsServer`): the player's own screen does nearly all of it.
2. I beyond the health bar and the JUMP line.
3. HOLD ON's tip (D).
4. The hotbar jolt and the red bar's words (F).
5. A's EVERY MAN counts and LONGEST SURVIVED.
6. G: since alpha 79 it is only a matter of looks.

Never leave out: H's LEAVE, E, the first match's $750 and B. They are small and every new player meets them.

**Not worth doing at all:** a daily reward that pops up over the menu; a confirmation for closing Roblox (it cannot be done); a tick on every button of the touch pad in a fight; wall checks for puzzles on the server; more achievements, now that there are marks, titles and 19 badges.

## 6. Found on the way

- A Versus match counts as two rounds in the lifetime record, in marks and in the world's lists: `roundEnded` fires at half time too (`RoundService` 1960) and `LeaderboardService` counts each. RoundBook (80a) knows this and writes one. Correcting it lowers nobody's number but slows them from then on, so the owner should say.
- `bestRound` in EVERY MAN, see A.
- Pause's LEAVE MATCH says "You drop out. The round goes on without you.", which is not true for somebody alone. H replaces it.
- `RULES` under PLAY says NOBODY SURVIVES ALONE. 80a makes it possible and has a badge for it, ALL ALONE. Better: FRIENDS CAN PICK YOU UP. ALONE, NOBODY CAN. One line, `MenuCinema` 132.

---

## 7. The 18 points, for the owner

| | You asked for | |
|---|---|---|
| 1 | Daily login reward | Was there already: CAREER, seven days, a random extra every day |
| 2 | First-match reward | New in 80b: $750 for your very first match, and XP and Scrip for the first of every day, win or lose |
| 3 | New player bonus | $2,000 and Wally's tour were there already. New in 80b: pills for the first three rounds, a medkit in the first |
| 4 | Lifetime statistics | Was there already: kills, matches, wins, revives. New in 80b: waves survived, and EVERY MAN counts |
| 5 | Personal records | Was there already in CAREER. New in 80b: longest time, best Campaign wave, and your best on the results screen |
| 6 | Achievement notifications | Was there already. Badges come with 80a |
| 7 | Match history | New in 80a: your last eight rounds, in INVENTORY |
| 8 | New player tips | Was there already. New in 80b: a tip while you wait to come back |
| 9 | Remembers your settings | Was there already, on every device |
| 10 | Sounds on buttons | Most were there already. New in 80b: all of them, the mode cards first |
| 11 | Buttons respond when pressed | About half were there already. New in 80b: all of them |
| 12 | Nothing through walls | New in 80b |
| 13 | Says why something fails | Partly there already. New in 80b: the rest, and a sound |
| 14 | Faster, clearer death and victory screens | The results were quick already. New in 80b: what killed you, your best, and up to 15 seconds less waiting |
| 15 | No spawning inside others | At the start of a round it was there already. New in 80b: when you come back too |
| 16 | Asks before you leave a match | New in 80b |
| 17 | Tips on loading screens | Was there already. New in 80b: also when you move to another server |
| 18 | Same HUD in every mode | Was there already for survivors. New in 80b: zombie players in VERSUS see their health |
