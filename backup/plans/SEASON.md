# Alpha 80b: THE LONG NIGHT, its cosmetics, WHAT DO YOU THINK, and playing alone

Written on 28 Dec against the working copy `/home/user/mygame/.claude/worktrees/alpha80` (79z plus 80a's common ground). Line numbers are from there. Where 80a moves things the function's name is what counts: look for the name first. What 80a's builders have made was read in their own folders (`a80/saving`, `a80/hardness`, `a80/inventory`, `a80/cards`, `a80/badges`) and may still change before the join.

---

## 1. For the owner: what it is

**THE LONG NIGHT is the battle pass, and it costs nothing.** It is a dark street with 30 lamps. Every round you play gives WATTS, and watts light the lamps one after the other. Under every lamp is a gift. You press it and it is yours.

**There is a second row of gifts, for Scrip.** Fifteen lamps have one more thing beside them. First the lamp has to be lit, then you pay in Scrip. That is your rule: get there first, then pay. No Robux anywhere.

**Somebody new wins at once.** The first lamp is lit when they arrive. Their first round lights two more, even if they lose it in wave 5.

**How long it takes.** Three evenings a week with three rounds each light the last lamp after about six weeks. Two rounds an evening take about eight and a half weeks. Every evening takes under three. That is why I would let the season run eight weeks and not six (question 1 at the end).

**The gifts:** six new paints for all guns, eight new charms, four name cards, five name colors, five colors for your flashlight, three names to wear, five sprays for walls, and 530 Scrip on the way. Whatever is lit when the season ends is given to the player by itself. Nothing is lost because somebody forgot to press.

**Mission sheets.** Every map gets a sheet with eight stamps: escape without going down, escape alone, bring Wally home, win with nothing but pistols and blades, and so on. A stamp pays watts and a little Scrip, once. All eight can be done alone.

**WHAT DO YOU THINK.** After a new player's first round Wally asks HOW WAS THAT ROUND? with three faces. One press and it is done. Whoever wants to can write a line to you. In the menu there is TELL SPACECASE201 for everybody. Only you can read it, inside the game, on a page nobody else has. No names are kept with it.

**Playing alone.** If you go down alone, Wally gets you up again, once a round, as long as he is still in one piece. So looking after him is worth something now. Jobs that ask you to pick up teammates can be done alone too (today they cannot). Wally also names one open stamp at the start of a round, so every round has a little goal of its own. And somebody brand new gets a big PLAY NOW that goes straight into a round.

**What you have to do:** say the day it starts. Import ONE file, `Paint-3.glb`, for the new paint patterns. Without it everything works, and the six paints wear patterns the guns already have. Nothing in your place changes and none of your models is touched.

### What is not worth doing now, honestly

- **Charms out of Blender.** At the size they hang in the hand, eight charms built from small blocks look right, and they need no import. The bench has eight modeled ones, and beside those the new ones will look plainer there. Model them for Beta if you miss it.
- **Pictures for sprays that you upload.** Five drawn by the game are enough to see whether anybody sprays at all.
- **Paying for feedback.** People then press whatever pays.
- **A daily limit on watts.** It punishes the ones who love the game, and what they win is paint.
- **Another system for "something different every match".** Classic already rolls one of seven conditions for every round, the random events differ, and Campaign deals its puzzles anew. What is missing is a reason to try something else. That is the sheets.

---

## 2. The rules everybody builds on

1. `docs/ARCHITECTURE.md` and `a80/CONTRACT.md` ("How things are done", "Fingers", "Saving") hold here too.
2. **Words on screen:** the pass is THE LONG NIGHT, its money is WATTS, the page is called THE STREET in the menu's row. Never "battle pass": CAREER has THE PASS (the old one), and the shop's PASSES are the game passes. Three things with one name is how players get lost. In code: `Season...`.
3. **The old pass stays exactly as it is.** `ProgressionConfig.PassTrack` (20 steps), `PassCostBase`, `claimNextPassTier`, CAREER's right column: untouched. Never shortened, because `migrate` clamps `passTier` to its length (ProfileService 788).
4. **Every part has a switch:** `SeasonConfig.Enabled`, `SheetConfig.Enabled`, `FeedbackConfig.Enabled`, `WallyConfig.Alone.Enabled`, `SprayConfig.Enabled`, and `TourConfig.PlayNow` for PLAY NOW. Off is alpha 80a: no page, no remote answered, no word on any screen.
5. **The season also needs a day.** `StartsAt = 0` means no season: nothing is shown and nothing is promised. The owner says the day at the release and one number is set.
6. No price, lamp, watt or stamp is ever taken from a client. A client says which lamp it presses, and no more.
7. A degraded profile lights lamps for the evening and saves nothing, as with everything else. It cannot buy (the bench's rule, GunsmithService 298).

---

## 3. The numbers

### Watts

| For | Watts | Why this much |
|---|---|---|
| every wave reached, Classic and Campaign | 2 | a lost round is never nothing. All 15 are 30, about as much as winning |
| a round won | 25, times the difficulty's `win` (EASY 0.8, HARD 1.5, DEVIL 2.25) | the same factor as the money, through `NightPay.of`, so there is one rule |
| VERSUS or EVERY MAN, played to the end | 20, and 15 more for winning | those rounds have no waves of one's own. Only when the round lasted 3 minutes, or two friends farm it |
| the first finished round of the day | 50 | the reason to come tonight. It is the biggest single thing for somebody who has time for one round |
| a daily order | 20 | three a day |
| a weekly order | 40 | three a week |
| a stamp on a mission sheet | 30, and 15 more if it was Wally's dare | 32 stamps are 960 watts, a quarter of the street. So trying things is as good as grinding |

Paid only to somebody who did something: at least 8 kills, or one of revives, frees, lights, healed or bonus above 0. Otherwise a body that stands AFK in a corner for 15 waves would earn 30.

### Lamps

Lamp 1 costs 0, lamp 2 costs 20, lamp 3 costs 40. From lamp 4 on: `75 + 5 * (n - 4)`, so 75 to 205. Lamps 4 to 30 are 3,780 together (the lost version had about 3,800), all of it 3,840.

Total needed for lamp 5: 215. Lamp 10: 690. Lamp 15: 1,290. Lamp 20: 2,015. Lamp 25: 2,865. Lamp 30: 3,840.

### What that means for people

Assumptions, to be corrected once real players are in: average wave 9 to 11, 35 to 50% of rounds won, 1 to 1.8 daily orders an evening, 1 to 2 stamps a week, all on MEDIUM.

| Who | Watts a week | Lamps lit after 1, 2, 4, 6, 8 weeks | All 30 after |
|---|---|---|---|
| one evening, 3 rounds | 213 | 4, 7, 11, 14, 17 | never this season, and that is said below |
| three evenings, 2 rounds | 456 | 7, 11, 18, 24, 29 | 8.4 weeks |
| **three evenings, 3 rounds** | **641** | **9, 14, 23, 30, 30** | **6.0 weeks** |
| both weekend days, 5 rounds | 600 | 9, 14, 22, 28, 30 | 6.4 weeks |
| every evening, 3 rounds | 1,486 | 16, 25, 30, 30, 30 | 2.6 weeks |

With exactly six weeks, the three-evenings player has to miss nothing. With eight they can be sick for a week and still finish. **`Weeks = 8` is what I recommend, and 6 is the least.** The end is the first Monday, 00:00 UTC, at least that many weeks after the start. It is when the weekly orders turn over as well. A start on 30 Dec 2026 ends on 1 March 2027 (6 weeks: 15 Feb).

Somebody with one evening a week reaches lamp 17. That is why the good things are not all at the end: a paint is at lamp 8, a card at 10, the second paint at 15.

### Scrip

What comes in for three evenings a week, by `scripts/economy.py`'s own round: 200 to 250 from levels (400 to 700 in the first two weeks of a new player), about 240 from daily orders, 120 from weekly ones, 35 from logins, about 100 from gun levels. **About 700 a week, 4,200 in six weeks, and 530 from the street.**

What there is to buy already: the old pass 3,080, paint and charms 3,300, name cards 970, name colors 520. That is 7,870. The second row adds **1,500**, half of the old pass. So six weeks buy about half of everything there is. That is meant: it stays a choice. More than 1,500 and the second row is out of reach for the people it is for.

### The gifts

Row one is free. Row two is for Scrip once its lamp is lit.

| Lamp | Row one | Row two |
|---|---|---|
| 1 | ◈ 30 | |
| 2 | name NIGHT OWL | charm CANDLE, ◈ 40 |
| 3 | charm MATCHBOX | |
| 4 | ◈ 40 | color HONEY, ◈ 40 |
| 5 | flashlight CANDLELIGHT | |
| 6 | color MOONLIGHT | flashlight COLD TV, ◈ 60 |
| 7 | ◈ 40 | |
| 8 | **paint RAIN** | spray STAY IN THE LIGHT, ◈ 50 |
| 9 | spray ARROW | |
| 10 | card RAINY WINDOW | charm LITTLE FLASHLIGHT, ◈ 80 |
| 11 | ◈ 50 | |
| 12 | charm CASSETTE | paint LATE EDITION, ◈ 140 |
| 13 | color GREEN LIGHT | |
| 14 | ◈ 50 | spray TALLY MARKS, ◈ 60 |
| 15 | **paint STATIC** | |
| 16 | flashlight MOON | color STORM, ◈ 60 |
| 17 | ◈ 50 | |
| 18 | charm OLD KEY | charm LITTLE TV, ◈ 100 |
| 19 | spray WALLY WAS HERE | |
| 20 | card LAST BUS | spray THIS WAY HOME, ◈ 70 |
| 21 | ◈ 60 | |
| 22 | color SIGN PINK | name LAST ONE AWAKE, ◈ 80 |
| 23 | **paint CRACKED** | |
| 24 | ◈ 60 | flashlight DARKROOM, ◈ 120 |
| 25 | charm STREET LAMP (it glows) | |
| 26 | name KEEPS THE LIGHTS ON | charm SLEEPY WALLY, ◈ 160 |
| 27 | ◈ 70 | |
| 28 | flashlight SUNRISE | card ALL NIGHT DINER, ◈ 180 |
| 29 | ◈ 80 | |
| 30 | **paint STREET LAMPS and card THE LONG NIGHT** | paint CANDLE WAX, ◈ 260 |

Never two Scrip lamps in a row, never more than two lamps between two things one can wear. If sprays are switched off, their two free lamps give ◈ 40 (`instead`) and their three in row two are not there. No paint is made of gold squares. No name uses LAMPLIGHTER, which is a weapon.

**After the season** the things come back at a normal price behind a level, in a later version. Say so on the page: THESE COME BACK ONE DAY, FOR SCRIP. A teen who missed it should not feel cheated. Each thing's config row already has that later `price` and `level`.

---

## 4. The packages

Sizes are against the 1 to 3 hours asked for: S about 1, M about 2, L about 3. They are judgments, not measurements.

### P0. The common ground (S) — first, alone, everybody waits for it

Only configs, remotes, attributes and checks. No behavior.

**New `src/shared/Config/SeasonConfig.lua`:**

```lua
SeasonConfig.Enabled = true
SeasonConfig.Id = "LongNight1"       -- stored; never used again
SeasonConfig.StartsAt = 0            -- os.time() of the start, UTC. 0: no season
SeasonConfig.Weeks = 8               -- at least; it ends on the Monday after
SeasonConfig.Watts = { Wave = 2, Win = 25, Rivals = 20, RivalsWin = 15, RivalsLeast = 180,
                       FirstRound = 50, Order = 20, Week = 40, Stamp = 30, Dare = 15 }
SeasonConfig.Did = { Kills = 8 }
SeasonConfig.Lamps = { { cost = 0, gift = {...}, more = nil }, ... }   -- 30
-- a gift: { kind = "Scrip", amount = 30 } or { kind = "Paint" | "Charm" | "Look", id = "RainPaint" },
-- `also` a second one (lamp 30), `instead` when its part is switched off. `more` has `price` as well.
```

Pure functions, used by both sides and by nobody twice: `endsAt()`, `isOn(now)`, `isOver(now)`, `litBy(watts)`, `into(watts) -> lamp, have, need`, `wattsFor(facts) -> total, lines`. `facts` is a plain table `{ mode, waves, won, winScale, did, first, orders, weekly, stamps, dare, seconds }`, so the arithmetic can be tested without a server.

**`LookConfig.lua`:** `Kinds` becomes `Card, Color, Light, Spray`. New field `season = true` with the later `price` and `level`. New rows: 4 cards, 5 colors, 5 lights, 5 sprays, and 3 rows of kind `Callsign`, which is NOT in `Kinds` (it is worn through the old callsign slot). `Attribute` gets `Light = "FL_WornLight"`, `Spray = "FL_WornSpray"`.

**Do not use `earn` for season things.** 80a's `migrateKeepsakes` throws an owned id away when its row has `earn`.

**`GunsmithConfig.lua` (346, 419):** paints and charms get `season: boolean?` and, for paints, `like: string?` (the old pattern it wears while its own is not imported). Written with their own makers `seasonPaint(...)` and `seasonCharm(...)`, with `level = 1`: the lamp was the level. `price` stays above 0. That is not decoration: `grantOnBench` (ProfileService 2362) and `migrateSmith` (614) both throw away what has no price.

| Paint | id | pattern | like | colors, first and second |
|---|---|---|---|---|
| RAIN | RainPaint | Rain | Tiger | 126 148 166 on 34 42 54 |
| STATIC | StaticPaint | Static | Blotch | 214 218 220 on 38 40 44 |
| CRACKED | CrackedPaint | Cracks | Tiger | 176 92 62 on 40 26 22 |
| LATE EDITION | EditionPaint | Edition | Blotch | 222 212 186 on 52 46 40 |
| CANDLE WAX | WaxPaint | Drips | Blotch | 238 220 176 on 96 48 40 |
| STREET LAMPS | LampsPaint | Pools | Blotch | 250 198 96 on 26 30 44 |

Pattern names must not begin with one another: `coatOf` in `ImportedSmith` (117) compares beginnings.

**`Remotes.lua`:** `TakeGift(lamp: number)`, `BuyGift(lamp: number)` C→S; `GiftTaken({ lamp, more, ok, reason, gift })` S→C; `SendFeedback({ face: number?, text: string?, from: string })` C→S; `FeedbackAnswer({ ok, reason })` S→C; `AskFeedback({ back: number })` C→S and `FeedbackPage({...})` S→C for the owner; `Spray({ position, normal })` C→S. The street itself rides `ProgressionSynced` as `season = { id, watts, taken, bought, endsAt }` and `sheets = { [map] = { [stamp] = true } }`: that is asked for whenever a page opens already, and is sent after every round. No second sync.

**`Attributes.Player`:** `WornLight`, `WornSpray`. `Attributes.Game.Dare` ("Zombieville:Clean" or "").

**`scripts/economy.py`:** a section THE LONG NIGHT that reads SeasonConfig and fails when: lamps 4 to 30 are outside 3,500 to 4,100; the three-evenings player needs less than 5 or more than 6.5 weeks; a first round lost in wave 5 lights fewer than 3 lamps; row two costs more than 55% of the pass. The bench's own check stands at 107% of the pass with 110% allowed, so the season's paints and charms must not be counted there. `seasonPaint(` does not match its regular expression, which is on purpose. Print them in their own line.

**Proof:** `scripts/economy.py --check`, `audit.py`, `remotes.py`, a unit scene that runs `wattsFor` and `litBy` over the table in chapter 3.

### P1. Saving, watts and giving (L) — server — needs P0

**What the player notices:** nothing by itself. Everything else stands on it.

**ProfileService.** Two fields:
`season = { id: string, watts: number, taken: number, bought: number, day: number }` (`taken` and `bought` are 30 bits in one number each, `day` is the day the first-round watts were paid for) and `sheets = { [mapId]: { [stampId]: true } }`.
Both must go into **five** places: `blankProfile` (449), `migrate` (674), `serialise` (922), and 80a's `keepsakesOf` and `migrateKeepsakes`. The last two are the second copy that survives a visit to an old server. In `migrateKeepsakes` add both names to the list of what is NOT put into `later.fields`, or they are stored twice and the old one wins. Every number through `storedNumber`, `watts` clamped to 99,999, unknown maps and stamps kept as the badges do it (`later`).

New methods, none of which yields:
- `getSeason(player)`, `getSheets(player)`
- `addWatts(player, watts) -> (before, after)`: starts a new season when the stored id is another one
- `takeGift(player, lamp) -> (ok, reason, gift)`: lit, not taken, then the bit, then the gift
- `buyGift(player, lamp) -> (ok, reason, gift)`: lit, not bought, enough Scrip, not degraded; price, bit and gift in one step
- `stamp(player, mapId, stampId) -> boolean`: true only when new
- `settleSeason(player)`: when the season is over, or the stored one is an older one, every lit gift of row one that was not taken is given. Called on load and in `ProgressionService.rollOver` (170).

One local `give(profile, gift)` for all of them: Scrip, `profile.smith.owned[id]`, `profile.looks.owned[id]` with `keeps = true`. A thing somebody already has gives ◈ 40 in its place, never nothing.

**Names.** `setWorn` (2220) and the block in `migrate` that keeps a worn callsign: also allowed when the id is a LookConfig row of kind `Callsign` in `looks.owned`. In `migrate` that check stands BEFORE the keepsakes are read. Move it behind them, or every season name is taken off at every join. `ProgressionConfig.getReward` (1008) falls through to those rows after the titles. LookConfig requires nothing, so there is no cycle.

**Refuse them at the other counters.** `GunsmithService.buy` (291) sells anything with a price: refuse `definition.season` with THIS COMES FROM THE STREET. `ProfileService:buyLook` the same with reason `"season"`, and a sentence for it in `LookService.reasonFor`. Without these two a changed client buys lamp 30 on day one.

**`Economy/SeasonService.lua`** (new, in `MODULES` of `init.server.lua` beside ProgressionService): the two remotes (type, NaN, whole number, 1 to 30, 0.3 s between two), a write 5 s after the last purchase as LookService does it, the answer, the Output's one line at the start: `[Season] THE LONG NIGHT: day 3 of 62, ends 2027-03-01 00:00 UTC`.

**ProgressionService.awardRound (531):** after the orders are settled and BEFORE `rollOver` and `flush`: `SeasonService:payRound(player, row, facts)`. It works out the facts, asks SheetService for new stamps, calls `addWatts`, and answers `{ watts, before, after, lines, stamps }`. That goes into `ProgressionAwarded` as `season`. NOTHING IN THERE MAY YIELD before the flush, as the header of `awardRound` says. `snapshotFor` (218) adds `season` and `sheets`.

**Test switch:** `FL_DebugTest = "Season:900"` gives 900 watts, `"Season:off"` puts back. In Studio only, through `TestSwitches`, and with the profile put aside as `lendBench` does it, so that nothing is saved.

**What could go wrong.** *Cheats:* a lamp number is all a client says. *Two presses at once:* no yield between the check and the bit. *Server speed:* one addition a round, no new DataStore key, about 60 bytes a profile and up to 400 for full sheets. *Old servers:* covered by the second copy; restart servers after publishing all the same.
**Proof:** server scenario `season_round`: `classic_short` with a season on: watts equal `wattsFor`, lamps 1 to 3 lit after a lost round in wave 5, a second round the same day pays no 50. Unit `season_saving`: load, take, save, load again; an 80a profile; a 79z visit in between; NaN, strings and negative numbers in every field; a season that ended with three gifts not taken; 200 `TakeGift` in a second give one gift. Run with `StartsAt = 0` as well: the profile saves byte for byte as in 80a.

### P2. THE STREET (L) — client — needs P0, stands in for P1 with `hear("ProgressionSynced", ...)`

**What the player sees.** From the menu's row, THE STREET. A dark street from left to right, houses as black shapes, a wet road at the foot. Thirty street lamps. The lit ones throw a warm cone on the road and the houses behind them have a window or two lit. The dark ones stand there as gray posts. The page opens on the newest lit lamp. If lamps were lit since the last visit, they go on one after the other, 0.35 s each, with the flicker of a tube and `AudioConfig` LampSwitch (at most 8, the rest at once). Over each lamp its gift on a scrap of paper; at every second lamp a second scrap below it with a price tag. A gift that waits hangs on its string and swings a little.

Press a scrap: the card beside the street says what it is, shows it large, and has one button. TAKE IT. Or ◈ 80. Or LAMP 12 FIRST. Or YOURS, and then WEAR IT / TAKE IT TO THE BENCH, which opens INVENTORY or GUNSMITH on it.

Header: THE LONG NIGHT, LAMP 9 OF 30, a bar with 45 OF 100 WATTS, the Scrip, ENDS MARCH 1. Second tab: MISSIONS (P7).

**How it is drawn.** Out of frames, `UITheme` and `Widgets` only. Files:
- `UI/SeasonController.lua` (registered, in CONTROLLERS): open, close, `isOpen`, `spot`, `hasNews`, the tabs, focus, `WayBack`. Its chrome is `Widgets.panel`'s, as CAREER has it.
- `UI/Season/Street.lua`: the lamps. A `ScrollingFrame`, X only, `ElasticBehavior = WhenScrollable`.
- `UI/Season/Lamp.lua`: one post. Post, arm, head, bulb: 4 frames. Cone: one frame with a UIGradient from light to clear and two black wedges turned over its sides, so it is a cone without a picture. House behind it: 2 frames and up to 3 windows. All in all at most 16 pieces.
- `UI/Season/GiftCard.lua`: the card.
- `UI/ThingPicture.lua`: the picture of any thing. Taken out of 80a's `Inventory/Cosmetics.lua`, whose locals `coat` and `hang` already draw a paint as a board and a charm in a small world. INVENTORY then calls it from there too. Add: a flashlight color as a round spot on a dark wall, a spray as its drawing, a name card by `NameCard.new`, six new patterns in `coat`.

**Only what is near is built.** Cells for what is in sight and two on each side, moved along as one scrolls: about 14 lamps, 220 pieces, instead of 480. One charm at a time is a ViewportFrame: the one on the card. One RenderStepped, only while something flickers or swings, gone at rest.

**The three layouts,** by reference size:

| | which | how |
|---|---|---|
| wide | pc1080, pcpad, ipad9, ipad10 | street over the whole width, 330 high, cells 116 wide, 9 to 13 in sight. Under it the card on the left (420), on the right HOW THE LAMPS GO ON: tonight's three best ways, read from what is still open |
| low | iphone14, e17, small | the street on the left, 62%, cells 104, scraps 60 high; the card on the right, 38%. Header 44. No list |
| narrow | up17, half | header in two rows, street 300 high, the card under it |

Everything pressed is 56 reference points or more on a phone (42 real). Nothing under Roblox's two buttons, nothing past the notch: `SafeArea.inner`. The scraps are buttons inside the ScrollingFrame and nothing lies over it: a clear sheet over a page eats every press on an iPad.

**Controller:** the D-pad goes from lamp to lamp, up and down between the two scraps, A presses, the bumpers change the tab (`TabKeys`).

**Its place in the menu.** `NAV_ENTRIES` (MainMenuController 2583) has eight entries and its width is solved from their number. A ninth makes all of them narrower on phones. So **THE STREET takes the place of CODES**, `{ id = "Season", title = "THE STREET", line = "LAMP 9 OF 30" }`, and CODES moves: a button GOT A CODE? in the header of THE STREET, and an action row in SETTINGS beside TAKE THE TOUR (SettingsConfig 692). Without a season (or switched off) the row says CODES as today: the same `if ... then ... else` 80a uses for INVENTORY. The dot for something new goes the way of CAREER's and INVENTORY's (`refreshCareerLine`, 2834). The file is at its limit of locals: everything new goes into the entry's own table or behind `Registry.find`.

Add `SeasonController` to `Covering.Screens`, and to PAUSE only if there is room (it is not needed in a round).

**Reduce Motion:** lamps are simply lit, nothing swings.

**What could go wrong.** *Phone:* TextScaled words in small scraps: at most two lines, `ShopTag.fit`. *Slow answer:* the button says ONE MOMENT for up to 6 s and then lets go. *Lost answer:* the next sync has the truth. *Alone:* nothing here asks for others.
**Proof:** scene `season_street` on all nine devices with 0, 215, 2,015 and 3,840 watts, 0 and 9,999 Scrip: `checkFingers`, `checkGlass`, `spills`, scroll from end to end with a finger, take, buy, refused; and `menu.luau` with the row's new name. Pictures of all nine for the owner. The old `menu` scene looks for `Codes` in the row: it has to go by the switch.

### P3. After a round (M) — client — needs P0; stands in for P1

**What the player sees.** On the card that says what the round was worth (AwardController), one more line: `+127 WATTS · LAMP 9 IS LIT`, and a small lamp that goes on beside it. A new stamp: `STAMP · NEVER DOWN`. Back in the menu the row says `GIFT WAITING` until it was taken.

- `AwardController.lua`: `bonusForms` (525) builds its list out of `payload.bonuses`; the season's words go in as further entries behind them, so the fitting that is there (`fitDetail`, 1228) makes room by the same rules. On a phone the card cannot grow: there LAMP 9 IS LIT has the place of the bonuses for as long as they do (`OPENING_HOLD`). Never over the vote, which opens after 8 seconds: `LeaveBy` stays.
- `ProgressionController`: `getSeason()`, `getSheets()`, and in `summaryLine` / `marker` (777 on) nothing: CAREER's line stays CAREER's. THE STREET has its own.
- INVENTORY (`Inventory/Own.lua`, `shelves` and `look`): things with `season` that are not theirs yet say LAMP 12 instead of a level and a price, and a press leads to THE STREET. New shelves FLASHLIGHT and SPRAYS. New callsigns in the shelf CALLSIGNS.
- The bench: `UI/GunsmithController` and `Gunsmith/View`: a season can that is not theirs says LAMP 12 on its tag and its button opens THE STREET. The PAINT drawer has four pages instead of three. `GunsmithConfig.openedAt` and `nextFor` (717, 729) leave out `season` rows, or every gun says at level 1 that it has opened fourteen things.

**Proof:** scene `season_award` on iphone14, e17, small, ipad10, pc1080 with a level-up, two orders, a stamp and a lamp in one round: nothing over the edge, the card gone before the vote. `season_inventory`, `season_bench`.

### P4. Colors, flashlights and names (S) — needs P0

- **Colors:** `NameCard` and the player list read them from LookConfig already. HONEY 244 196 110, MOONLIGHT 186 206 236, GREEN LIGHT 122 214 122, STORM 150 164 186, SIGN PINK 246 124 178. Check each on every card with `NameCard`'s own `contrast`.
- **Names:** NIGHT OWL, LAST ONE AWAKE, KEEPS THE LIGHTS ON. Nothing to draw. Longest is 19 letters: look at it in RANKS and on the tag over a head.
- **Flashlights:** `Attributes.Player.WornLight`. Own light: `FlashlightController.build` (144) sets `spot.Color` and `soft.Color` once; take the color from the attribute and follow its change. For others: `CarryVisualService.addBeam` (576) sets `light.Color` on the server when a gun is put into a hand; give it the player's color and set `FL_Torch.Color` again when the attribute changes. CANDLELIGHT 255 206 140, COLD TV 190 218 255, MOON 224 232 255, DARKROOM 255 150 130, SUNRISE 255 214 206.
**A color must not cost sight.** The five are pale on purpose. Work out each one's brightness (0.2126 R + 0.7152 G + 0.0722 B of the linear values) and raise `Brightness` by at most 1.25 so that all light a gray wall as well as the plain one. DARKROOM needs the most and is the one to look at in a real place. Not brighter than plain either: then it would be something one has to have.

**Proof:** scene that puts each on and reads the light's color and brightness; server scenario `season_light`: two bots, the second sees the first's color; wearing 200 times a second does not flood (LookService's 0.25 s).

### P5. Four name cards (M) — needs P0 and 80a's `UI/NameCard.lua`

RAINY WINDOW (dark blue glass, drops that have run, a warm window far behind), LAST BUS (a bus ticket: LINE 30, ONE WAY, a punched hole), ALL NIGHT DINER (a red and cream sign with a row of bulbs, OPEN), THE LONG NIGHT (the street itself, small: five lamps, the last one lit). With the kit that is there: `Kit:box`, `disc`, `blend`, `stripes`, `half`, `words`, `details`. No real brands, no bus company, no diner chain. Readable from 90 to 500 points; small ones leave out `details`. At most as many pieces as CardNeon has.
**Proof:** the scene 80a's `cards` made, with the four added: 90, 160, 320 and 500 wide, long names, the darkest and the palest color, in the player list on iphone14 with eight people.

### P6. The six paints (L, most of it waiting) — needs P0

**In the game, at once:** `GunPaint.one` (196) and `GunPaint.has` (179): when `coatOf(gun, paint.pattern)` finds nothing, take `paint.like`. So without the new file RAIN is a gray-blue tiger, and never one flat color. `Gunsmith/Ahead` fetches by the same rule. `ImportedSmith.without` names Paint-3.glb only in a line of its own: a missing file is no fault.

**The painter:** six functions in `models/source/coats/make_coats.py` beside `Blotch`, `Tiger` and `Wally` (from line 142), each answering 1 for the first color and 0 for the second, worked out from the place on the gun and not from the unwrap:
- `Rain`: thin leaning streaks of different lengths, `C.strokes` with fixed direction, a few drops
- `Static`: noise in short level dashes, rows of different heights, three wide bands where it tears
- `Cracks`: distance to the second-nearest minus the nearest of about 220 points on the gun, thin where it is small
- `Edition`: columns with bars as headlines and thin rows as text, no letters one could read
- `Drips`: a wavy border along the top with drops of different lengths running down from it
- `Pools`: soft round pools of light along the gun, about one every 0.45 studs, with a hard small core

`preview.py` draws them. Look at every pattern on five guns (M4A1, Shotgun, M249, M9, DualBerettas) before the other 27 are made.

**One file.** The old patterns at 1024 are 480 to 670 KB each. Six for 32 models would be over 100 MB, three imports. At 512 they are about a quarter, about 30 MB together: `Paint-3.glb`, one import. Pistols are 512 already. If a rifle looks soft in first person at 512, keep Edition and Rain at 1024 and stay under 45 MB. The normal and rough pictures have to go into the file once more, at 512: a SurfaceAppearance is copied whole.

**Careful:** `models/pack_coats.py` always writes `Paint-1.glb` and on, for its fixed list of patterns. Run as it is, it would overwrite the two files the owner has already imported. Give it `first=3` and `patterns=Rain,Static,...`, and prove that Paint-1 and Paint-2 have the same checksums afterwards. `scripts/imports.py` (70 to 77) asks for a coat of every pattern for every gun: that stays true with the file, and while it is not made a season pattern only gets a note.

About a minute a gun and core. With `nice -n 5`, in the background, two at a time.

**For the owner:** `docs/GUNSMITH.md`, one row in the table of files, the same three steps as before. One look: LATE EDITION on the M4A1 has to be dark print on light paper.
**Proof:** `imports.py`; the server's boot scenario with and without the coats: which coat each gun gets, no gun flat; pictures of all six on five guns.

### P7. Mission sheets (L, or two M: server and page) — needs P0; its watts need P1

**What the player sees.** THE STREET's second tab, MISSIONS: four sheets on clipboards, one a map, with its picture and eight stamps. A stamp that is there is inked over the paper, a little askew. One that is not is a dashed ring with what to do under it. All eight: MISSION FILE CLOSED across the sheet, and ◈ 60 once. In the map vote every map's file says `3 OF 8 STAMPS`.

| Stamp | Mode | Asked for as |
|---|---|---|
| `Out` ESCAPED | Campaign | `CampaignService:hasEscaped` |
| `Clean` NEVER DOWN | Campaign | `cleanEscape` (ProgressionService 440) |
| `Alone` ALL BY YOURSELF | Campaign | escaped, and nobody else in it from its start: the rule of 80a's `BadgeService.wasAlone` |
| `Wally` WALLY CAME TOO | Campaign | escaped and `WallyService:madeIt()` |
| `Hard` HARD OR DEVIL | Campaign | escaped on one of the two and alive at the end: `NightPay.of(...).scrip > 0` |
| `Held` ALL 15 WAVES | Classic | won |
| `Room` THE LOOT ROOM | Classic | `GA.VaultSolved` was set while they were alive (as `BadgeService.onVault`) |
| `Quiet` PISTOLS AND BLADES | Classic | wave 8 or further, 40 kills or more, and every gun in `StatsService:weaponKills` is of class Pistol or Melee |

All four maps have a loot room in `PuzzleConfig` (634, 825, 919, 1184). None of the eight needs a friend, and none is about a speed: there are no measured times yet.

- `Shared/Config/SheetConfig.lua`: stamps, words, what they pay (30 watts through SeasonConfig, ◈ 10), the full sheet's ◈ 60.
- `Economy/SheetService.lua`: hears waves and `VaultSolved`, remembers who was in the round, answers `newStamps(player, row, wave, victory)` without yielding. Not for a round played with test switches (`BadgeService.wasTested`), and not for somebody who missed more than half of it.
- **What was done before counts.** On load `lifetime.escZombieville` and the other three give `Out` at once, and it is paid like any other: a player of the first hour starts with up to 120 watts.
- Works without a season: then it pays Scrip only.
- Page: `UI/Season/Sheets.lua`. Wide: four sheets side by side. Low and narrow: one at a time with arrows and a finger's swipe. Pictures and names from `MapDossier`, never typed. The vote: one line in `VoteCaseFile.fill` (569), only if it fits.

**Wally's dare.** At the start of a round the server picks one stamp of this map and mode that at least one player has open, the one most of them miss, and writes `Attributes.Game.Dare`. Wally says it once, in the ready gate, as a subtitle: TONIGHT: ESCAPE WITHOUT GOING DOWN. It pays 15 watts on top for whoever gets it now. It decides nothing else. Somebody who has all eight hears nothing. This is the "every match is something different" for people alone, and it costs one line.

**Proof:** server scenarios `sheets_campaign` (the ladder at speed with one bot: `Out`, `Alone`, and not `Clean` after a down) and `sheets_classic` (a pistol bot to wave 8; the same with one rifle kill gets none). Scene `season_sheets` on nine devices; the vote's scene again.

### P8. HOW WAS THAT ROUND? — the server and the owner's page (M) — needs P0

**What is kept, and what is not.** A face (1 to 3), a line of at most 160 letters, the mode, the map, the difficulty, the wave, won or not, whether it was their first round, phone or not, and `game.PlaceVersion`. **No name, no UserId, no time finer than the day.** So nothing has to be looked up when Roblox asks a developer to delete somebody's data. `GameConfig.Version` says only "0.9 ALPHA" and cannot tell two patches apart; `PlaceVersion` can and needs no care.

**`Economy/FeedbackService.lua`** with `Shared/Config/FeedbackConfig.lua`:
- Checks: face is 1, 2 or 3; text is a string of at most 640 bytes and 160 letters after `utf8.len`; control characters and line breaks out; only after a round of theirs, or from the menu.
- **The filter:** `TextService:FilterStringAsync(text, userId):GetNonChatStringForBroadcastAsync()`, exactly as `GunsmithService.filtered` (424) does it, with its waits. What is stored is what the filter gave back, never what was typed. If more than half of it is `#`, nothing is stored and they are told LET'S KEEP IT FRIENDLY. TRY OTHER WORDS. If the filter does not answer, the face is kept and the text is not.
- **How often:** one text a minute and account on this server, which is Roblox's own rule for text and shared with the gun's name (put `namedAt` into a small shared helper, or a player has two turns a minute). Three a day, counted by a number in their own profile (`told = { day, count }`, in the keepsakes as well). One face a round.
- **Where:** a DataStore of its own, `FL_Feedback_v1`. Notes are collected in the server's memory and written together at most once a minute, and at the server's end. Key `day_<n>_<0 to 7>`, the last figure out of the JobId, so that eight times as many servers can write at once. `UpdateAsync` adds to counts and to a list of the newest 100 notes. Under 35 KB. A server's failure loses a minute of opinions and nothing else. Never in Studio.
- **For the graphs:** the three faces also go to Roblox's own analytics, `AnalyticsService:LogCustomEvent(player, "RoundFace", face, ...)` in a `pcall`, so the owner sees them over weeks in the Creator Dashboard without building anything. It is Roblox's own service and nobody else's. Check the call's exact form in Studio before relying on it.

**The owner's page.** `AskFeedback({ back = 0 })`: the server answers only when `GameConfig.isOwner(player)`, reads the eight keys of that day (0 to 60 days back, one question in 3 s, answers kept a minute) and sends the counts by map and mode and the notes, newest first. `UI/FeedbackPage.lua`, opened from a row WHAT PLAYERS SAY in SETTINGS that only the owner's client draws. The row being hidden protects nothing. The server's check does.
Page: three faces with their numbers on top, by mode under it, then the notes as slips of paper with `CLASSIC · CLINTON · WAVE 7 · PHONE · FIRST ROUND`. Arrows for the day before.

**What could go wrong.** *Speed:* one write a minute and server. *Cheats:* somebody can press faces at random; three a day and one a round keep that small. *Teens:* nobody but the owner reads any of it, and there is no answer back, so it is no chat. *Bad words to the owner:* filtered. *Roblox limits:* the eight keys, and only the newest 100 notes each.
**Proof:** server scenario `feedback`: 40 bots, a filter that fails, one that answers `####`, a text of 10,000 letters, NaN as a face, a player who is not the owner asks for the page (silence), the store down.

### P9. The asking (M) — client — needs P0; stands in for P8

**What the player sees.** Back in the menu after their first finished round, once YOU GOT PAID has gone, Wally again: HOW WAS THAT ROUND? Three round faces he makes himself: happy, so-so, sad, with GOOD, OK, BAD under them. One press. He hops (or droops) and says THANKS. Under it a quiet line: WANT TO SAY WHY? Whoever presses it gets a box of paper and SEND. Whoever does not sees it go by itself after 5 seconds. NOT NOW is always there. Asked again after their 4th and their 12th round, and never again. Nothing is ever asked in a round or over the results.

- `UI/FeedbackController.lua` (in CONTROLLERS, behind TourController). It comes when `MainMenuController:page()` is `"Root"`, no other card is up (`TourController:isOpen`, `BadgeCard`, `Covering.anyOpen()`), and the menu has been free for 0.8 s. The count is `ProgressionController:getLifetime().rounds`. That it was asked is a mark in `taught` (`felt1`, `felt4`, `felt12`), through `SettingsController:addMark` as the tour does it. SHOW TIPS AGAIN must not clear these three.
- The face is `TourFace` with three mouths. Look at how it is built (61) before drawing a second walrus.
- **The box:** `TextEditable = true` always and `ClearTextOnFocus = false`: a phone shows no keyboard otherwise. Take the setup from `CodesController` (293 to 320), which works on phones and consoles. The keyboard covers the lower half of a phone: while the box has the focus the card stands at the top. SEND is above the keyboard. A controller that has no keyboard gets the faces and no box.
- **TELL SPACECASE201,** for everybody, opens the same card without the question: the faces are optional, the box is there at once. Its place: SETTINGS (action row) and PAUSE always. In the menu a small strip of masking tape on the free ground over the row's left end, 56 high on phones; `layoutColumns` (3164) knows what is left there, and where there is less than 64 it is not drawn. Never over PLAY, the party's circles or tonight's sheet.
- A quick press by mistake: the faces take none for the first 0.25 s.

**Proof:** scene `feedback_card` on nine devices, with typing, with the box empty, with 160 wide letters, with a tour card and a badge card waiting before it, with the lobby's clock running out while somebody types (the round takes them and the card goes, the text is sent if it was longer than 3 letters).

### P10. Wally gets you up (M) — server, one line on the client — needs 80a's hardness only

**What the player sees and hears.** Alone, on the floor, everything gray. Then his tune, a small warm light beside them that grows, and the revive bar that a friend's hands would show: WALLY IS GETTING YOU UP. After five seconds they stand, with the health any revive gives, and everything ordinary within 10 studs stumbles back. WALLY: UP YOU GET. After that: THAT WAS ALL I HAD.

**Why it is not unfair the other way.** Today the round is over three seconds after somebody alone goes down (`RoundService._checkWipe` 2300, `TeamWipeGrace` 3), while a team of four has nine falls. Once a round, and only while he is in one piece. If they let him be smashed, the game says so: WALLY IS GONE. NOBODY GETS YOU UP NOW. So the best thing to carry alone is the walrus.

`WallyConfig.Alone = { Enabled = true, Seconds = 5, Times = { Easy = 2, Medium = 1, Hard = 1, Devil = 0 }, Clear = 10 }`. Five seconds is what a friend takes. DEVIL has none: nobody is supposed to see the morning.

- `SurvivorService.incapacitate` (2481): at its end, when the roster has exactly one, it is Classic or Campaign, he has a turn left and `WallyService:isBroken()` (new, one line) is not true: `record.wallyUntil = now + Seconds`.
- `canTeamRecover` (737): also true while a record's `wallyUntil` is running. That one line is what keeps the round alive.
- `_stepRecord` (3852): when the time is there, `self:revive(player, nil)` and the stumble the shove uses. Dead meanwhile (they can still be clawed): nothing happens, `wallyUntil` is cleared, the wipe comes as always. Cleared as well when a friend joins and gets them up, and in `_destroyRecord`.
- `_publishHelp` (838) takes a Player. Give it a second way with a UserId of -7, which no player has, and let `LifelineController` and the bar write WALLY for it. Look at every reader of `PA.HelpedBy` first.
- Hanging from a ledge alone: the same, he pulls. A pin is not his: `tapFree` (2974) has that, and 80a lets it be done every 12 s alone.
- The third fall still kills. A revive by him is no `Revive` in the stats, pays nothing and is no badge.
- Clients: `DeathNotice.othersStand` (43) answers for the DEAD and stays as it is. `LessonController`: one tip the first time, KEEP WALLY SAFE. HE GETS YOU UP ONCE.
- Reset at `onPrep`.

**What could go wrong.** *The end of a round:* he starts in the last second of wave 15: the round is won, and `wallyUntil` must not lead to a second end. *Somebody leaves a team of two while down:* the roster is one now, and he comes only for a fall that happened alone. *Pause:* `os.clock` runs on in a pause; use the clock the revive holds use. *Cheats:* nothing is asked of the client.
**Proof:** server scenario `alone_wally` with one bot: down once, up after 5 s, down again, wipe after 3 s; the same with him smashed; DEVIL; two players; a friend who joins in second 3; pause in second 2. Then ten whole rounds alone on EASY and MEDIUM before and after: how many are won. If MEDIUM alone goes over about one in two, take the stumble away before anything else.

### P11. Orders that can be done alone (S) — both sides — independent

**A fault today:** GET 4 TEAMMATES BACK ON THEIR FEET (`revive4`) and its weekly sister (`weekrevive10`) cannot be done by somebody alone. By the game's own calendar the first is up on 9 of the next 30 days, the second in 3 of every 8 weeks. In those weeks a player alone cannot finish the week at all, and with it no mark for the week and none of the titles that count weeks.

- `ProgressionConfig.Quest` gets `alonePer: number?`: for somebody alone every so many waves count as one. `revive4` and `weekrevive10`: 2. So four are wave 8 in one round, and ten are twenty waves in a week. The target stays: NEVER RAISE A TARGET.
- One function `ProgressionConfig.deltaAlone(quest, wave)` used by `questDelta` (ProgressionService 487) and `liveDelta` (ProgressionController 480), so that the screen and the pay cannot disagree. Alone means nobody else in it from its start, SheetService's answer (or its own small ledger if P7 is dropped).
- The words: a second line in CAREER under it: ALONE: EVERY 2 WAVES COUNT AS ONE. The card in the round has 18 letters: REVIVE 4, OR WAVE 8 while alone.
- What somebody already did today stays.

**Proof:** `economy.py` unchanged; server scenario `alone_orders`: one bot to wave 8 has it and is paid once; two bots get nothing by waves.

### P12. PLAY NOW (S) — client — independent of the season

**What the player sees.** Somebody who has never finished a round opens the game. PLAY says PLAY NOW, and under it STRAIGHT INTO A ROUND. One press and they are on their way: no page of modes. Wally's first card stays, with its buttons turned round: PLAY NOW is the loud one and SHOW ME AROUND FIRST the quiet one. What the tour would have shown is offered after the first round, which is there already (`TourConfig.Paid.whole`).

**Why:** a new player who came through an ad has to read today: the tour's card, up to thirteen steps, the mode page, the map vote and the vote on difficulty. Each is a place to leave.

- `MainMenuController:refreshPlayLine` (1647) writes PLAY's word: while `rounds == 0` and progression has synced and is not degraded, `PLAY NOW`. An invitation or a friend's pick keeps its own words and goes first.
- PLAY's `Activated` (2323 on): while it says so, `requestMode(mode)` instead of `setPage("Modes")`. The mode: the one that is running or being counted down here if it is Classic or Campaign and somebody is in it, else CAMPAIGN if `CampaignConfig.Enabled`, else CLASSIC. The tour already tells people START WITH CAMPAIGN, and it says where to go.
- A small ALL MODES beside or under it, 56 high: nobody is locked in.
- The matchmaker finds the server as for every other pick. Nothing new is asked of it.
- Alone in the very first round: no vote on how hard it is. `DifficultyVoteService` skips `begin` when one player is asked and their `lifetime.rounds` is 0, and takes EASY, which is `HardnessConfig`'s own answer for newcomers. The map vote stays: it settles at the first press.
- `TourConfig.PlayNow = true` is the switch.

**Proof:** scene `play_now` on nine devices: rounds 0, 1, not known yet, degraded, invited, a friend's round running; what is sent. `campaign_lobby.py` for the sheet under PLAY.

### P13. Eight charms (M) — needs P0

In `Shared/Util/PartBlocks.lua` (the charms from 331), 5 to 14 blocks each, on the same cord: MATCHBOX (a sleeve, a tray a little out, two match heads), CANDLE (stub in a tin saucer, a flame that glows), CASSETTE (two reels, a strip of tape as label), LITTLE FLASHLIGHT (lens glows), OLD KEY (with a paper tag: 30), LITTLE TV (gray, two aerials, the screen glows), STREET LAMP (a bent post, its head glows), SLEEPY WALLY (`wally(p, HIDE, MUZZLE)` with a nightcap). No brand, no real cassette's look. `SmithPieces.Glow` is the point a light hangs at, as `GC_Bulb` has it.
Glow only on the owner's own gun and on the bench, or eight players with lamps are eight lights more: do as the bulb does.
Check for each: `Weapon/Guns/Charm` reads its weight from its middle, so nothing far off to one side; the `HUNG` sizes in `GunParts`; first person at the hip and aimed on M4A1, M249, SawnOff, M9: never over the name and never in an arm.
Boot check: `ImportedSet` must not say that the file lacks pieces: the eight are not in `ImportedSmithPieces`, so `fill` builds them. Read `ImportedSmith.settle` once with that in mind.
**Proof:** the server's boot scenario lists 16 charms in `FL_Gunsmith`; pictures from Studio by the owner or the tester, because the test engine draws no 3D.

### P14. Sprays (L) — the last one, may wait for Beta — needs P0 and P4's kinds

**What the player sees.** Hold PING, the wheel comes up, and those who wear a spray have a ninth plate at the foot: SPRAY. Let go on it in front of a wall: the hiss of the can (the owner's spray sound is in already) and the picture grows on the wall from the middle. It stays for the round.

- `CalloutWheel` has room for eight, and says so. The plates are laid out from a list; nine stand 40 degrees apart. If that does not fit `small` and `e17`, the plate is not drawn there and the button is in BACKPACK. `CalloutConfig.Phrases` is NOT touched: the number that is sent is a place in it.
- Client: a ray from the camera, 9 studs, sends position and normal. Server, `Combat/SprayService.lua`: alive and upright, 20 s between two, one per player (the old one goes), at most 8 in a map, position within 11 studs, its own ray hits a part of the live map near that point, the surface is steep (`|normal.Y| < 0.35`), four rays at the corners hit the same plane, so nothing hangs over an edge. Not on anything of `PaintService`'s PROTECTED list (97 on), not on what is `Neon` or glass: give `PaintService` a function `takesMark(part)` and ask it. Not in EVERY MAN, where it gives places away.
- The server makes one thin part without collision, query or shadow, tagged `FL_Spray`, with the id and who made it as attributes. Each client draws it: `Effects/SprayController.lua`, a SurfaceGui 3 by 3 studs, at most 24 frames and letters, `MaxDistance` 90.
- Five drawings out of frames and letters: ARROW, STAY IN THE LIGHT, TALLY MARKS, WALLY WAS HERE (his head from the bench's board), THIS WAY HOME (a house and an arrow). **No free text and no uploads.** A wall can only say what we wrote.
- An arrow can lie to a teammate. That is the joke of an arrow. A friend can switch SPRAYS off in SETTINGS.
- Gone with the map, since it is parented into the live map.

**What could go wrong.** *Clues hidden under a spray:* the PROTECTED list and 6 studs from any `ClueTag` part. *Phones:* 8 SurfaceGuis with 24 pieces are drawn only when near. *Reporting:* fixed drawings, so there is nothing to report.
**Proof:** server scenario `sprays`: a floor, a sky, a wall of 1 stud, a clue, 100 a second, from 40 studs away. Scene for the wheel on nine devices.

### P15. The join (M) — last, one builder

Merge, all of the project's checks, `boot` and `menu` on nine devices with every switch on and then with every switch off, one whole Classic and one Campaign round with four bots and one with one bot, saving from an 80a profile and back. `docs/ARCHITECTURE.md` (a section THE LONG NIGHT, the new services, "ADDING A SEASON": a new `Id`, new rows, never a used id again), `docs/GUNSMITH.md` (the file, the tables), `docs/PLAYTEST_ALPHA_80B.md` for the tester, the update's text for the game's page.

---

## 5. The order, and who may work beside whom

```
P0 ──┬── P1 ──────────────┐
     ├── P2 ── P3         │
     ├── P4, P5, P13      ├── P15
     ├── P6 (the painter runs in the background)
     ├── P7 server │ P7 page (after P2 has its tabs)
     ├── P8 │ P9          │
     └── P14 (last)       │
P10, P11, P12: from the first minute, they need nothing of P0 ┘
```

**Six at once, without the same places:** (a) P0 then P1; (b) P2 then P7's page; (c) P3, P4, P5; (d) P6 and P13; (e) P8, P9; (f) P10, P11, P12, then P7's server.

**Files two of them want,** and whose they are:

| File | Owner | The other |
|---|---|---|
| `ProfileService.lua` | P1 | P8 needs `told`: P1 puts it in from the start |
| `ProgressionService.lua` | P1 | P11 changes `questDelta` only |
| `MainMenuController.lua` | P2 (the row) | P12 `refreshPlayLine` and PLAY's press; P9 one strip in `layoutColumns`. Three separate places |
| `SettingsConfig` / `SettingsController` | P9 | P2 the row for CODES |
| `LookConfig`, `GunsmithConfig`, `Remotes`, `Attributes` | P0 | nobody |
| `Inventory/Own.lua`, `Inventory/Cosmetics.lua` | P3 | P2 takes `coat` and `hang` out: P2 first, in its first half hour |
| `SurvivorService.lua` | P10 | nobody |
| `CalloutWheel`, `PaintService` | P14 | nobody |
| `init.server.lua`, `init.client.lua` | each adds one line | P15 looks at the order |

**Other plans of 80b.** Improve Classic Mode changes rounds and Classic's rewards: whatever it pays, it pays through `awardRound`, so watts need no line there. If it adds a condition or a side goal, the dare is still said once and in the ready gate only. New guns: a gun that comes in 80b has no coat in Paint-3 unless its model is there before P6 runs. Without one it wears the pattern of `like`, or one plain color if it is in none of the paint files.

## 6. If time is short, drop in this order

1. **P14 sprays.** `SprayConfig.Enabled = false`, two lamps give Scrip, three things of row two are not there. Nothing else notices.
2. **P7's vote line and the dare.** The sheets stand by themselves.
3. **P6's file.** The six paints go out in the patterns that are there (`like`) and get their own with a later import. No player loses anything: the id is the same.
4. **P5:** two cards instead of four; lamps 10 and 20 keep theirs.
5. **P8's page.** The faces and notes are kept from the first day and the page comes two days later. Do not drop the keeping.
6. **P7 altogether:** 960 watts are gone with it, so set `FirstRound = 60` and `Order = 25`, and look at `economy.py`.

**Never drop:** P1's second copy and its proof, the refusal at the two other counters, the gift that is given at the end by itself, P10, P11, P12. The last three are small, they need no season, and they help the people the ads bring. If the season is not ready, ship those three with P8 and P9, and leave `StartsAt = 0`.

## 7. What the owner has to do, all of it

| What | When | Without it |
|---|---|---|
| say the day it starts, and 6 or 8 weeks | at the release | no season is shown, all else works |
| import `models/Paint-3.glb`, as Paint-1 and 2 | any time | the paints wear old patterns |
| restart all servers after publishing | at once | somebody on an old server earns no watts there |
| look at DARKROOM and STREET LAMPS in a real round | the first evening | nobody else can see 3D before it is out |

## 8. Questions for the owner

1. **How long, six weeks or eight?** With eight, somebody who plays three evenings a week finishes even with a week off. I have planned eight. The start day is yours.
2. **THE STREET takes the place of CODES in the menu's row, and codes move into THE STREET and SETTINGS.** Nine words in the row get too small on phones. All right?
3. **PLAY NOW before Wally's tour for brand new players,** with the tour offered after their first round. All right? The other way round is one switch.
4. **Sprays now or in Beta?** They are the most work for the fewest eyes.
