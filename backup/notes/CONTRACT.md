# Alpha 80a: what the builders share

The owner chose a smaller alpha 80a first: **INVENTORY with their own light, EASY to DEVIL, badges, and name cards** (with the player list they are shown in). The battle pass, new weapons, Improve Classic Mode and the retention list come in 80b. Nothing of those belongs in here, not even a word on screen that promises them.

All of this had been built once before and was lost with a machine. What is said here about it comes from the pictures and notes that survived: the owner has SEEN pictures of the INVENTORY page, the name cards, the badges page and the player list and likes them, so stay close to what is described.

## The base

`/tmp/claude-0/s/685061719814/scratchpad/a80/base` = the published alpha 79z plus the common ground (commit 0a46521). READ ONLY. Copy it to your own folder `/tmp/claude-0/s/685061719814/scratchpad/a80/<your name>/tree` and work there (`cp -a`). It has no `models/` (the project's checks that need them can be skipped or pointed at `/home/user/mygame/.claude/worktrees/alpha80/models`).

Already in it, use it and do not change what is there (add to it only where your own job says so):
- `Shared/Config/BadgeConfig.lua`, `HardnessConfig.lua`, `LookConfig.lua`: read all three completely.
- Remotes: `BuyLook(id)`, `WearLook(kind, id)`, `BadgeEarned({ids, before})`, `DifficultyVoteState({...})`, `CastDifficultyVote(id)`. Their comments in `Shared/Net/Remotes.lua` are the contract.
- Attributes: `Player.WornCard`, `Player.WornColor`, `Player.WornBadges`, and `Game.Difficulty` (a HardnessConfig id now).

## Who owns what

| Part | Owner | Files |
|---|---|---|
| saving | builder `saving` | `Economy/ProfileService` (new fields), `Economy/LookService.lua`, `Economy/RoundBook.lua`, `UI/ProfileController` (mirror) |
| hardness | builder `hardness` | the difficulties' rules on the server, `Round/DifficultyVoteService.lua`, the pay, being alone |
| hardpage | builder `hardpage` | `UI/DifficultyPage.lua` and the word for the difficulty on the other screens |
| badges | builder `badges` | `Economy/BadgeService.lua`, `UI/BadgeCard.lua`, `UI/BadgePlate.lua` |
| cards | builder `cards` | `UI/NameCard.lua`, `UI/PlayerListController.lua` |
| inventory | builder `inventory` | `UI/InventoryController.lua`, `UI/Inventory/*`, the menu's row |

Touch files outside your part as little as you can and only in small, separate places: another builder's changes are merged into the same files afterwards (three ways, by lines).

## What the others may call

**ProfileService** (server, by `saving`):
- `getLooks(player) -> { owned: {[id]: true}, worn: {Card: id, Color: id} }` (owned = bought ones and the earned ones that are had now)
- `ownsLook(player, id) -> boolean`, `buyLook(player, id) -> (ok: boolean, reason: string?)` (level first, then Scrip, in one step that cannot yield), `wearLook(player, kind, id) -> boolean`
- `getBadges(player) -> {[id]: true}`, `earnBadge(player, id) -> boolean` (true only when it is new and has been written down), `wearBadges(player, ids: string) -> boolean` (only earned ones)
- `addHistory(player, row)`, `getHistory(player) -> {row}`, newest first, at most 8. A row: `{ mode, map, difficulty, wave, won, kills, revives, when }` (`difficulty` nil in VERSUS and EVERY MAN; `when` = os.time())
- `ProfileSynced` carries `looks = { owned, worn }`, `badges = {[id]: true}`, `history = {row}` as well.
- A profile that could not be read (`degraded`) keeps all of this for the evening and never writes it, as with everything else.

**ProfileController** (client): `getLooks()`, `getBadges()`, `getHistory()`, each never nil; its `changed` signal fires after every sync. PurchaseResult answers BuyLook with `itemId = id`.

**HardnessConfig.current()** is how hard the running round is, on both sides. The server alone writes the attribute. Between rounds it stays what the last round was until the next vote: whoever shows it outside of a round must say so or not show it.

**DifficultyVoteService** (server, by `hardness`): `begin()`, `isActive()`, `cast(player, id)`, `consume() -> id`. **DifficultyPage** (client): `isOpen()`, `open()`, `close()`, registered under that name.

**BadgeService** (server, Registry name `BadgeService`; Roblox's own service is `game:GetService("BadgeService")`): `earn(player, id)`.

**NameCard** (client, by `cards`): `NameCard.new(parent, width) -> card` with `card.root` (a Frame, width by width / 4), `card:show(info)`, `card:resize(width)`, `card:destroy()`; `info = { name: string, level: number, card: string?, color: Color3? }`; `NameCard.of(player) -> info` reads the player's attributes and display name. It must be readable from 90 to 500 points of width.

**BadgePlate** (client, by `badges`): `BadgePlate.new(parent) -> plate` with `plate.frame`, `plate:set(id, earned: boolean)`, `plate:resize(size)`, `plate:destroy()`: a round enamel badge with a metal rim; Roblox's own picture when there is one (`BadgeConfig.picture`), else its letter; dark and flat while it is not earned.

**InventoryController** (client, by `inventory`): `open(page?)`, `close()`, `isOpen()`, `reopen()`, `hasNews()`, `spot(name)`.

If you need something of another part before it exists, write a small stand-in in your TEST, never in the tree.

## How things are done in this project

- docs/ARCHITECTURE.md is the contract. Registry, `init()` then `start()`, Remotes and Attributes, Trove for everything that lives. A new service is put into the boot lists where the others are, and into the docs.
- **The server decides.** Everything a client sends is checked: type, NaN, length, unknown ids, how often. No price, level or count is ever taken from a client.
- Every part has its switch (`Enabled` in its config). Off, the game is as in alpha 79z: no page, no remote answered, no error.
- **Saving:** a profile that failed to load is never saved; an old profile loads with the new fields empty; unknown ids are dropped; every field has a type check.
- **Screens:** `UITheme` for colors and fonts, `Widgets`, `ScaleLayer`, `SafeArea`, `UiMotion` (Reduce Motion), `UiSound`, `GamepadFocus`, `WayBack`, `Covering`. Look at how the shop, the gunsmith and the map vote do it. The look of the game: dark, warm lamplight, old paper, masking tape, stencil and typewriter letters (Special Elite, Oswald, Roboto Condensed). American spelling. No emoji.
- **Fingers:** at least 42 points on phones and tablets, never under Roblox's own two buttons at the top left, never past a notch. A clear sheet over a page eats every press on an iPad: never leave one Visible. Phones show no keyboard for a TextBox with TextEditable = false. Test iPad 9 (1080x810), iPad 10 (1180x820) and iPhone 14 (844x390) hardest, with real touch, then PC and controller.
- No text on screen says "beacon" in Campaign, and none promises or denies rescue. No real brands. No red cross on white or the other way round, no Star of Life. The game is rated for teens.
- Never a luau `continue`/type trick that the other files do not use; at most 185 top-level locals in a file (Luau stops at 200).
- Comments say WHY, in the calm full sentences the other files have. Header comment in every new file.
- Nothing about AI models, sessions or tools in code, comments or docs.
- Formatting: `/root/.cargo/bin/stylua` on YOUR files; `/root/.cargo/bin/selene src` from your tree's root: 0 errors, the 7 old warnings and none of yours. The project's checks: `/tmp/claude-0/s/685061719814/scratchpad/pcheck.sh <tree>` (about a minute; `remotes` and `audit` may name a remote of another part as "never sent": that is fine until the parts are joined; everything else has to be exit 0; `pad_glyph_previz` is exit 1 and always was).

## Testing

The test engine is being built again at the same time, in `/home/user/mygame/.claude/worktrees/alpha80/tests/rig` (README.md there): `server.py <tree> <scenario>` runs the whole server, `screens.py <tree> <scene> <devices>` the whole client with layout, touch and pictures. Look whether it is there when you are ready to test (it should be within the first hour); until then read, write and check what can be checked without. Do not change the engine; if it stands in your way write a note into `/tmp/claude-0/s/685061719814/scratchpad/a80/rig-notes.md` (append) and work round it in your own test.
Put your own scenarios and scenes into your tree under `tests/rig/scenarios/` and `tests/rig/scenes/` with the name of your part in front (`badges_….luau`): they are joined with the rest and stay.

## The machine

4 cores for everybody: at most two processes of yours at a time, with `nice -n 5`. Commands over about 100 seconds go to the background with their output in a file. No git writes. Write only in your own folder.
