# Alpha 80a, second half: what the builders share

The owner went to sleep and wants alpha 80a, WITH ALL THE MAJOR FEATURES, by the morning. The first half (INVENTORY, EASY to DEVIL, badges, name cards with the player list, saving) is built and merged into the base you start from. The second half is what the three plans describe, and it goes into the same release:

- `/tmp/claude-0/s/685061719814/scratchpad/b80/SEASON.md`: THE LONG NIGHT (the battle pass), new cosmetics, mission sheets, feedback, help for people who play alone
- `/tmp/claude-0/s/685061719814/scratchpad/b80/CLASSIC.md`: Improve Classic Mode
- `/tmp/claude-0/s/685061719814/scratchpad/b80/RETENTION.md`: small improvements and polish

Your package in its plan is your order. Read it completely, and the chapters before the packages (rules, numbers). Where a plan says "80b", read "this release". Where this page and a plan differ, this page counts. The line numbers in the plans are from before the merge: go by the names.

**Strangers who come through ads play this tomorrow.** Whole and simple beats clever and half done. If time runs out, cut the last extras of your package and say so; never leave something that can break a round, a save or a screen.

## The base

`/tmp/claude-0/s/685061719814/scratchpad/a80/ground2` (for Classic: `ground3`, your prompt says which) is READ ONLY. Copy it to `/tmp/claude-0/s/685061719814/scratchpad/a80/two/<your name>/tree` (`mkdir -p` first, then `cp -a <base> <…>/tree`) and work there and nowhere else. It has no `models/`; `/home/user/mygame/models` is there to look at.

Read `/tmp/claude-0/s/685061719814/scratchpad/a80/CONTRACT.md` as well: its chapters "What the others may call", "How things are done in this project", "Testing" and "The machine" hold for you too.

## Already there: use it, do not change it

- `Shared/Config/SeasonConfig.lua` (30 lamps, gifts, watts, `endsAt isOn isOver litBy into has with wattsFor`), `SheetConfig.lua` (the eight stamps), `FeedbackConfig.lua`, `ClassicConfig.lua` (every part of Improve Classic with its switch and numbers, `isOn(part)`, `stageOf(wave)`). `SeasonConfig.StartsAt` is 0: no season. Tests set it themselves.
- `LookConfig`: kinds Card, Color, Light; the season's 4 cards, 5 colors, 5 flashlights and 3 names (`kind = "Callsign"`), all with `season = true`. `GunsmithConfig`: 6 paints with `season` and `like`, 8 charms with `season`.
- Remotes `TakeGift`, `BuyGift`, `GiftTaken`, `SendFeedback`, `FeedbackAnswer`, `AskFeedback`, `FeedbackPage`: their comment in `Shared/Net/Remotes.lua` says what each carries.
- Attributes: `Player.WornLight`, `Player.Boards`, `Infected.Tear`, `Game.Dare`, `Game.Stage`, `Game.JobId JobName JobNoun JobCount JobTarget JobEndsAt`, `Attributes.Work`, the tags `BoardStackTag BoardsTag JobStationTag JobGoalTag`.
- `ProgressionController:getSeason()` and `:getSheets()` read what the server sends as `season` and `sheets` in `ProgressionSynced`.

There are no sprays in this release and no word about them. No new weapons are announced anywhere.

## Who owns what in the second half

| Name | Does | Its files |
|---|---|---|
| `watts` | SEASON P1 | `ProfileService`, `ProgressionService` (season, sheets), `Economy/SeasonService.lua`, the refusals in `GunsmithService` and `LookService`, `scripts/economy.py` |
| `street` | SEASON P2 | `UI/SeasonController.lua`, `UI/Season/Street.lua`, `Lamp.lua`, `GiftCard.lua`, `UI/ThingPicture.lua`, the menu's row, the row for codes in SETTINGS |
| `award` | SEASON P3, P4 | `AwardController`, INVENTORY's and the bench's words for season things, `FlashlightController`, `CarryVisualService` |
| `little` | SEASON P5, P13 | the four cards in `UI/NameCard.lua`, the eight charms in `Shared/Util/PartBlocks.lua` |
| `paints` | SEASON P6 | `GunPaint`, `Gunsmith/Ahead`, `ImportedSmith`, `models/source/coats`, `models/pack_coats.py`, `Paint-3.glb` |
| `sheets` | SEASON P7 | `Economy/SheetService.lua`, `UI/Season/Sheets.lua`, the line in the map vote, the dare |
| `feedback` | SEASON P8, P9 | `Economy/FeedbackService.lua`, `UI/FeedbackController.lua`, `UI/FeedbackPage.lua` |
| `alone` | SEASON P10, P11, P12 | `SurvivorService` (Wally), the two orders, PLAY NOW |
| `first` | RETENTION A, B | the first match, the fuller book, the beginners' kit |
| `buttons` | RETENTION E | `Widgets`, `UiSound` and the silent buttons |
| `walls` | RETENTION F, G | `Util/ReachClear.lua`, `PromptController`, `SurvivorService`, the words for refusals, nobody inside anybody |
| `killer` | RETENTION D, C | what killed you, tips while you wait, YOUR BEST |
| `leave` | RETENTION H, I | LEAVE?, less waiting, the zombie player's line |
| `stages` | CLASSIC 1, 3, 4 | the six parts, records, music, the morning |
| `finds` | CLASSIC 2 | runs, the prize's news, the gold gun |
| `jobs` | CLASSIC 5, 7 | `JobService`, `JobGuide`, THE SIGNAL, THE NEST |
| `power` | CLASSIC 6 | `Jobs/Power.lua`, `StationModel` |
| `boards` | CLASSIC 8, 9 | `BoardService`, `Openings`, `BoardModel`, `BoardsController` |
| `tear` | CLASSIC 10, 11 | `InfectedBrain`, `InfectedMotion`, `BarricadeService.breakDown`, `WildWood` |

**All of them work at the same time, each in a tree of their own, and are merged three ways by lines afterwards.** So: stay in your own files; in a file somebody else owns, make the smallest separate change that does the job, never reformat or reorder it, never rename what is there. Put new functions where you can keep them together. Do not edit `docs/ARCHITECTURE.md`, `README.md` or the build stamp: write what belongs in there into `NOTES.md` in your folder (beside `tree`), a few exact lines under the heading they belong to. A document of your own (`docs/SEASON.md`, `docs/SOLO.md` …) is fine where your package has a subject of its own.

A top-level local more in `MainMenuController`, `HudController`, `SurvivorService`, `PromptController`, `InfectedBrain` or `WaveController` only if it cannot be avoided: they are close to Luau's limit (`scripts/audit.py` counts).

## What the builders of the second half call of each other

If something is not there while you build, put a stand-in into your TEST, never into the tree; in the tree reach the other part with `Registry.find(...)` and be right when it is nil.

**ProfileService** (by `watts`), none of them yields:
- `getSeason(player) -> { id, watts, taken, bought, day }`, `getSheets(player) -> { [map]: { [stamp]: true } }` (both never nil, copies)
- `addWatts(player, watts) -> (before, after)`, `takeGift(player, lamp) -> (ok, reason?, gift?)`, `buyGift(player, lamp) -> (ok, reason?, gift?)`
- `stamp(player, map, stampId) -> boolean`, true only when it is new and written down
- `settleSeason(player)`
- `toldToday(player) -> number` and `addTold(player)`: how many texts they sent the owner today (field `told = { day, count }`)

**SeasonService** (server, Registry `SeasonService`, by `watts`): `payRound(player, row, facts) -> { watts, before, after, lines, stamps, dare }?`, `grant(player, watts)` for watts outside of a round, `isOn() -> boolean`.

**SheetService** (server, Registry `SheetService`, by `sheets`): `settleRound(player, row, wave, victory) -> { stamps: { string }, dare: boolean }`: writes the new stamps down, pays their Scrip, does not yield; asked by `SeasonService.payRound` once a round and by nobody else. `wasAlone(player) -> boolean`: nobody else was in this round from its start.

**Season/Sheets** (client, by `sheets`): `Sheets.new(parent: Frame, layout: "wide" | "low" | "narrow") -> { refresh: () -> (), focus: () -> GuiObject?, news: () -> boolean, destroy: () -> () }`: the content of THE STREET's second tab. `street` shows it when the module is there and has no second tab when it is not or when `SheetConfig.Enabled` is false.

**ThingPicture** (client, by `street`): `ThingPicture.new(parent: GuiObject) -> { frame: Frame, set: (kind: string, id: string) -> (), destroy: () -> () }`, kinds "Paint", "Charm", "Look", "Scrip"; fills its parent.

**SeasonController** (client, Registry `SeasonController`, by `street`): `open(lamp: number?)`, `openSheets()`, `close()`, `isOpen()`, `hasNews()`, `line() -> string`, `lampOf(kind, id) -> number?` (which lamp a thing lies under).

**FeedbackController** (client, by `feedback`): `open()` for TELL SPACECASE201, `isOpen()`.

**WorkHolds** (server, `Round/WorkHolds.lua`, in `ground3`): its header is the contract.

**JobService** (server, Registry `JobService`, by `jobs`): `isOn() -> boolean`, `current() -> string?`, `tally() -> { done: number, asked: number }`, `add(jobModule)`. A job module has the shape of an event module: `{ id: string, supported: (context) -> boolean, prep: ((context) -> ())?, start: (context) -> (), update: (context, dt) -> "going" | "done" | "lost", stop: (context) -> () }`. The three modules `Events/Jobs/Signal.lua`, `Power.lua`, `Nest.lua` are asked for by name with a `FindFirstChild`, so that one that is not there is simply not drawn.

**BoardService** (server, Registry `BoardService`, by `boards`): `near(position, range) -> boolean` (is there a set of boards), `count() -> number`.

**BarricadeService** (server): `boards` adds `add(part, health)` and `remove(part)`; `tear` changes `breakDown` and adds `claimPlace(part, body) -> boolean` and `freePlace(part, body)`. Two different ends of the file.

## Numbers that must hold

- MEDIUM must not get easier for a team than it is now, HARD and DEVIL neither. Boards, jobs and Wally's help may raise the share of won rounds by ten points at most.
- What a new feature pays stays inside the checks of `scripts/economy.py`.
- Nothing may yield in `ProgressionService.awardRound` before its flush.
- One new DataStore only: `FL_Feedback_v1`.

## Testing

The test engine is in `/home/user/mygame/.claude/worktrees/alpha80/tests/rig` (README.md there): `python3 -I tests/rig/server.py <tree> <scenario>` runs the game's whole server, `python3 -I tests/rig/screens.py <tree> <scene> <devices>` the whole client with layout, touch and pictures (`draw=1`). Run them from that worktree's root. Do not change the engine. What stands in your way goes into `/tmp/claude-0/s/685061719814/scratchpad/a80/rig-notes.md` (append one line).

Scenarios and scenes of your own go into your tree under `tests/rig/scenarios/` and `tests/rig/scenes/`, named `<your name>_….luau`. They stay in the project.

At the end: `stylua` on your files, `selene src` from your tree's root (0 errors, the 7 old warnings), `/tmp/claude-0/s/685061719814/scratchpad/pcheck.sh <tree>` once (about a minute; allowed to complain: `pad_glyph_previz`, `imports` about the missing models folder, and `remotes`/`audit` about a remote whose other half is somebody else's), `server.py <tree> boot`, `screens.py <tree> boot iphone14`.

## The machine

Four cores for nearly twenty builders. **At most ONE heavy process of yours at a time**, always with `nice -n 5`; one device and one scenario while you build, the full set once at the end. Anything over about 90 seconds goes to the background with its output in a file. No git writes at all. Write only into your own folder. Never kill a process you did not start.

## What to hand back

Be done within about ninety minutes. Your last message is read by whoever joins everything: what is there now, which files, what is cut, every switch, what the joiner has to look at when merging, what only real Roblox can tell, and the exact names of your scenarios and scenes with their last result.
