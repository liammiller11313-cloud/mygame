# Boards: lines for the documents and for the join

## docs/ARCHITECTURE.md
- `Shared/Util/Openings`: where boards can be nailed up. One function for both sides: the prompt asks it from the player's own body, the server from its copy of that body. Also the planks' places (ghost and real ones share them), what USE does at a set (`task`), and whether one gets at it (`reaches`).
- `server/Level/BoardService`: the stack at the workbench, the carrying (`Attributes.Player.Boards`, written nowhere else), sets of four planks in `Workspace.FL_Classic.Boards`, and the look whether the horde still has a way. `near(position, range)`, `count()`, `smash(plank, from)`, `test(key, argument)`.
- `server/Assets/BoardModel`: planks, posts, the stack, the two on a back. All out of parts.
- `client/UI/BoardsController`: `offer(root)` for the prompt, the words on sets and stack (each screen writes its own, on its own copy of `Attributes.Work`), the pale planks, the count beside the slots.
- Order at boot is as it was laid: `BoardService` after `Round/GunBench`, `UI/BoardsController` after `UI/PromptController`.

## docs/BARRICADES.md
- `BarricadeService:add(part, health)` and `:remove(part)`: wood that is put up in the middle of a round. It is a barricade like any other from then on. Whoever adds takes away.
- A set is a Model with the tag `FL_Boards` whose planks are its children (`BarricadeService`'s sets go by the same). Four planks of 100. A single hit of `ClassicConfig.Boards.Blow` (40) or more takes all of them.
- Every plank and the floor round a set carry a PathfindingModifier with `PassThrough = true` and `Label = "FL_Boards"`; whoever makes a path gives `Costs = { FL_Boards = ClassicConfig.Boards.Cost }`.
- Explosions reach them: `DestructionService` looks in `Workspace.FL_Classic.Boards` besides the map.
- `FL_NoBoards` (`FL_NoBoardsReach`, `FL_NoBoardsWhy`): an unseen part round which nothing can be nailed up. A mapper may tag a part by hand.

## docs/AUDIO_NEEDED.md
- Hammer on a nail in wood (one blow, dry, 0.2 to 0.3 s, three takes) for `AudioConfig.Boards.Hammer` and `Nail`; one stroke of a hand saw (0.4 s) for `Saw`; planks let go of (0.6 s) for `Down`. What is there now is put together out of sounds the game had.

## For the testers, first of all
1. A board in a door and a horde behind it: do they come through the boards, or do they stand before the wall? If a set in the only door comes down by itself after about four seconds with THAT WAS THE ONLY WAY. KEEP ONE OPEN, a path does not go through planks in real Roblox, and `PassThrough` has to be looked at.
2. A second door 15 studs further, open: they should take that one.
3. Whether doorways of the owner's own maps are offered at all, and which are not.

## For the join
- `BarricadeService.lua`: `add` and `remove` stand at the very end, before `Registry.register`. The tear part's `smash`, `claimPlace` and `standingAt` go by `refreshProbeList` and by the planks' parent having the tag `FL_Boards`, which is so here. Its Charger already calls `BarricadeService:smash`; `BoardService:smash` stays for whoever has only the service.
- `InfectedBrain`'s CreatePath needs `Costs = { FL_Boards = ClassicConfig.Boards.Cost }`: the tear part has it. `WaveShape` has it here.
- `DestructionService.liveRoot`: the filter now has `FL_Classic.Boards` too. Beside the tear part's `hideLooks` and `showLooks`, at another place.
- `PromptController`: one line before `scan`, and the offer's branch in `scan`, for words with nothing to press.
- `ClassicConfig.Boards`, `Attributes` (after `BoardsTag`), `AudioConfig` (after `Barricade`), `LessonConfig` and `LessonController` (before `ping`), `TouchController.DOES`, `scripts/screen_edges.py` (after `FL_Notes`): a few lines each.
- A job that lays out a place must tag it `JobGoalTag` or `JobStationTag`; then boards keep off by themselves (16 and 7 studs).
