# watch: the movement watch (alpha 80d)

## Every honest fast move, and how the watch knows it

Line numbers are this tree's. "State" = the round's own state or the network owner says so, no call was needed.

| What moves the body | Where | How it is known |
|---|---|---|
| Walking 18, running 26, limping 12, crouching 9, adrenaline x1.25, the gun's own scale, drag of a colony (falls suddenly) | `Survivors/SurvivorService.lua:1081` `_computeWalkSpeed`, `GameConfig.Survivor` | `Humanoid.WalkSpeed` as the server wrote it, the most of the last 1.5 s |
| Walrus, 22 | `AbilityConfig:466`, read at `SurvivorService:1093` | WalkSpeed |
| Slide, up to 42, and a jump out of it, while WalkSpeed says 9 | `GameConfig.Slide:535`, `Survivors/SlideRules.lua`, client `Input/SlideController.lua` | attribute `IsSliding`, and 1.2 s after it |
| Sword's lunge, `NativeToolService`'s tools | the owner's own Tools | small, inside what is spare |
| Tank's blow | `Infected/Specials/Tank.lua:1003` -> `Support.launch:724` | owner nil + `excuse` |
| Metallic's charge | `Metallic.lua:525` -> `Support.launch` | owner nil + `excuse` |
| Charger runs somebody over | `Charger.lua:395` `knockAside` | owner nil + `excuse` |
| Charger carries (44 a second), slams, drops | `Charger.lua:339`, `:849`, `:997` | owner nil, state Pinned |
| Tongue's pull | `Tongue.lua:370` `seize`, `stepReel` | owner nil, state Pinned |
| Jockey's ride (their own machine moves them, a LinearVelocity pulls) | `Jockey.lua:260` `attachMover` | state Pinned |
| Hunter's pounce | `Hunter.lua` | state Pinned (it does not move them) |
| Pogo and rocket jump of our own code | `Combat/PogoService.lua:82` `seize` | owner nil + `excuse` |
| Pogo and rocket jump of the pack's own Tools: their scripts throw their owner on the owner's machine | `Survivors/NativeToolService.lua:611` | `excuse` for 2.5 s at each use of a Tool with a `pogo` profile |
| Spawn, respawn, closet, defibrillator, late arrival, way back after a dropped line, God | `SurvivorService:1523` `_onCharacterAdded` (all of them come through it), `:1395` held until the map is there | new body: 3 s, and until there is a floor; anchored while held |
| Ledge: held, pulled up, let go; God's step back | `SurvivorService:937`, `:2648` | state LedgeHanging + anchored + `excuse` |
| Doorway of the Backrooms' loot room, and out of it | `Level/PuzzleService.lua:1862` `teleportTo` | owner nil + `excuse` |
| Set down in front of a shut loot room | `Level/ShutRoom.lua:421` `setDown` | owner nil + `excuse` |
| A turret's seat, any seat of a map | `Abilities/Turret.lua:534` | `SeatPart` |
| Escape film and helicopter | `Round/Campaign/Cutscene.lua:512` `hold`, `:993` | anchored, owner nil |
| Falls, off a roof, through a floor the map has not sent yet, into the void | the engine | down is never a way they have gone |
| Trusses, ladders, edges, leaning on a wall | the map | something solid within 2.5 studs beside them is a footing |
| Standing on something that drives, or on a boss | the map | what is under them moves by itself |
| Flung by the engine (two bodies in each other) | Roblox | their own speed says so; believed once in 20 s |
| Specials played by people, ghosts | `Round/VersusService.lua` | state Spectating: not looked at |
| Pause | `Round/PauseService.lua` | attribute `Paused`: nobody is looked at |
| The workbench | `Round/GunBench.lua:236` | turns them, does not move them |
| Shoves, Wally, boards, blasts | `MeleeService`, `WallyService:786`, `DestructionService` | move the horde and things, never a survivor |

There is no grapple in the game (the word is only in a comment). Enchantments move nobody. `Round/Teleport.lua` is between servers.

## What was built

- `src/server/Security/MoveWatch.lua` (service `MoveWatch`): looks at every living survivor of a running round every 0.15 s. `excuse(player, seconds, why)`, `test(...)` for the tester, `placeOf(root)` (the one place it asks where a body is; the tests put a bad line in there).
- `src/server/Security/WatchRules.lua`: all numbers and the two switches, on the server only.
- `src/server/Security/Watchbook.lua`: two functions more, `played(player)` and `takePlayed()` (out of how many). Nothing that was there has changed.
- `src/server/Round/LeaveMatch.lua` (new, small): LEAVE MATCH as something the server can do as well. The six services that listened to the remote listen to `LeaveMatch.left` now (the same remote, in the same order); `LeaveMatch.putOut(player)` calls the same handlers. One word changed in each of `RoundBook`, `StatsService`, `EveryManService`, `RoundService`, `PauseService`, `MatchmakingService`. **`bouncer`, `stairs` and `gates`: if one of you listens to LEAVE MATCH anew, or limits it, do it at `LeaveMatch.left`.**
- `excuse` calls in `Support.launch`, `Charger.knockAside`, `PogoService.seize`, `NativeToolService`, `PuzzleService.teleportTo`, `ShutRoom.setDown`, `SurvivorService` (ledge, twice).
- `FeedbackService` / `FeedbackPage`: LOOKED LIKE CHEATING at the foot of the count: `TOO FAST 3 · FLEW 2, OF 1480 WHO PLAYED`, or `NOBODY, OF 34 WHO PLAYED`. In the day's page of the store as `odd` (kind -> people) and `played`; no name, no UserId. All kinds of the Watchbook are in it, those of `gates` too. Custom event `Noticed` (value: how bad; field 1: the kind), once a person, kind and visit.
- `TestSwitches`: `FL_DebugTest = "Watch"`, `Watch:act`, `Watch:on`, `Watch:off`.

## How it decides, in short

- **Whose body is it?** Before anything else: anchored, server-owned, in a seat, pinned, hanging: not their doing. After it was given back: 0.75 s, and until they have had a floor under them (6 s at the most).
- **Fast** needs two things at once: the whole way of the last 6 s is longer than legs could have made it (x1.2 and 14 studs), and one of the last 2 s was spent faster than x1.3. What a hang from before those 6 s still owed them (5 s at the most) is added; a drift of the server's own making is taken off again when the body leaps back.
- **Far**: 25 studs or more between two looks, and not to be reached on foot from anywhere they were, in the time since, at the most they were allowed meanwhile. If shots or keys of theirs came in while the body stood still, the line was alive, and only the time since then counts. (Four messages at least, no more than 0.7 s apart: a poor line lets one through now and then.)
- **Air**: nothing solid under or beside them, 2.2 s, and not coming down. Hanging or drifting straight on counts only while messages of theirs come in (or after 45 s without any).
- **Wall**: past something of the map that stands still, with no way round it that is short enough (it searches for one), and still behind it 0.6 s later on a line that is alive.
- A frame of the server over 0.4 s, or under about 8 frames a second: everybody starts anew.

## Decided, and why

- **A body that stands or drifts in a straight line proves nothing.** Roblox may think a body on while nothing of it comes in, through walls and into the air. So what happened in such a moment is only held against them once the body has done something new that is no leap back. This costs a cheat nothing but a second, and saves everybody with a bad line.
- **Not the Humanoid's `Sit` and `PlatformStand`.** The first idea was to skip both. Flying scripts set them on themselves, so they are not asked; a real seat has `SeatPart`.
- **Doors do not count as walls** (a part or its model with "door" in its name): whatever a map uses to shut one can shut it right behind somebody.
- **Only parts of the map are walls.** Shutters, boards, crates and turrets come and go while a client still sees the old picture.
- **Being inside a shut loot room is not held against anybody.** In Zombieville somebody honest can be in there as the shutters come down; `ShutRoom` sets them down outside as before.
- **At the end of a week with Act off** the owner looks at LOOKED LIKE CHEATING. If it says nobody on days that were honest, `WatchRules.Act = true` is the only change.
- Out after five notes in one round (`OutAfter`), by account, so a dropped line is no way to be new. Nothing is said to them.

## How soon

Out of a run: twice and three times the speed after about 2.5 s. After standing still for a while without a shot or a key, which could have been a line that hung: three times after about 3 s, twice after 5 to 8. Flying and hovering 2 to 3 s, a jump across the map at the next look, a wall about a second after it.

## What gets away (known, and meant)

- Up to about a fifth over the allowed speed; up to 42 a second for whoever keeps saying that they slide (the wind for it is the server's).
- Standing quite still for some seconds without a shot or a key, and then being where one could have walked to in that time. Also through a wall in the first 1.5 s after such a rest.
- Flying within 2.5 studs of a wall, or low over the ground (8 studs under the middle of the body count as standing).
- A teleport in the first 3 s of a new body, or within 6 s of a throw while there is no floor under them.
- Through a wall close to its end, where a runner could have gone round it.

## Cost

Eight players, all of them fighting (bots, Clinton): 46 looks a second, together about 100 rays and 2 boxes a second. The same round without it casts about 1160 rays and 25 boxes a second. No path is computed. A wall somebody seems to have gone through costs up to 360 rays once. The trail of a player is some 50 small tables.

## Proof

Scenarios (all in `tests/rig/scenarios`): `watch_honest`, `watch_lines`, `watch_cheats`, `watch_acts`, `watch_off`, with `watch_lib` (a bad line between a player and the server). Scene: `watch_page`. Results: see the end of this file.

Last results, all on the final code unless it says otherwise:

- `watch_cheats`: Clinton, Zombieville, Crossroads 88 checks, Backrooms 12, no fail; both signal behaviors.
- `watch_honest`: 55 checks on three maps, no fail. `part=evening`: Classic, Campaign, Versus, EVERY MAN on all four maps (sixteen whole rounds, 6 to 16 minutes each): not one note.
- `watch_lines`: `only=walks` on Clinton and Backrooms, eight seeds; `only=fuzz sets=12` with 24 seeds on all maps (some 1,150 minutes of walking on bad lines); whole rounds on bad lines in all four modes: not one note.
- `watch_acts` 46 checks, `only=lines` two whole rounds with Act on and nobody moved; `watch_off` 26 checks.
- Scene `watch_page` on pc1080, ipad9, ipad10, iphone14, e17, up17; `feedback_page` as before.
- The project's check scripts: only `pad_glyph_previz` fails, as before. `selene` 0 errors, 7 old warnings.

What the dice found on the way, all mended: WalkSpeed that had fallen during a hang was used for the whole of it; a hang that began before the six seconds was not owed; a drift through a wall that ended in a jerk; a leap out of a place already forgotten.

Faults put in on purpose, one at a time: no `excuse` -> `watch_honest` fails; the owner of the body not asked -> `watch_honest` fails; thrown bodies watched at once -> `watch_honest` fails; signs of life not heard -> `watch_cheats` fails; drifting bodies believed -> `watch_lines` fails.

## Lines for docs/ARCHITECTURE.md

Under the server's services:

- `Security/MoveWatch`: whether bodies go where legs could take them. Asks first whose body it is (network owner, anchored, seat, state), so whatever moves a survivor the way this game does it (`SetNetworkOwner(nil)`, then back) is known without a word. Whoever moves one otherwise calls `MoveWatch:excuse(player, seconds, why)`. Numbers and switches: `Security/WatchRules` (server only). It writes into `Security/Watchbook` and, with `Act`, puts back and after `OutAfter` notes puts out through `Round/LeaveMatch`.
- `Round/LeaveMatch`: LEAVE MATCH, by the player's press or by the server. Whoever has to hear of it connects to `LeaveMatch.left`, never to the remote.

## Lines for docs/BACKLOG.md

- After a week of 80d: read LOOKED LIKE CHEATING on some days, and the event `Noticed` on the Creator Hub. Nobody honest in it -> `WatchRules.Act = true`.
- An empty message from the client once a second would tell a line that hangs from somebody who stands still, and close the largest gap of the watch (a jump after a rest). Not built: it needs a client part, and a cheat who knows of it stays silent.

## Lines for tests/rig/README.md (What came with alpha 80d)

| Scenario | Looks at |
|---|---|
| `watch_honest` | nobody honest is noticed (Security/MoveWatch): every thing in this game that moves a body, one after the other; `part=evening mode= map=` for whole rounds by bots |
| `watch_lines` | bad lines and a late server: hangs of one to five seconds, bodies that arrive in jerks, glide or are thought on, long frames, five frames a second; then a round in which everybody has another one (`only=walks`, `only=round`, `mode=`, `map=`; `only=fuzz sets=12` for lines the dice make up) |
| `watch_cheats` | two and three times the speed, flying, hovering, over a crowd, across the map, through walls and into the loot room: each noticed within seconds, by its own name (`map=`) |
| `watch_acts` | with Act on: put back to where they stood, beside whoever stands there now, out of the round after the fifth time, new in the next one; `only=lines` a round of bad lines in which nobody is moved |
| `watch_off` | with Enabled off nothing happens; and what the owner reads of a day, out of the store, with no name in it |
| `watch_lib` | (no test itself) what they have in common |

Scene `watch_page`: the line on WHAT PLAYERS SAY, on every device.

## Real Roblox

1. Studio, Play with 2 players (Test > Clients and Servers), Server view, `FL_DebugTest = "Watch"` after a minute of play: the Output says for each player that they are looked at and "nothing noted". Play a whole round with running, sliding, jumping off roofs, trusses, ledges, a turret, medkits: at the end again `Watch`, and still nothing noted.
2. `Special:Charger`, `Special:Tongue`, `Special:Jockey`, `Special:Hunter`, `Tank`, each until it had somebody; the pack's Slingshot and Rocket Launcher shot at the floor, several times in the air. `Watch`: nothing noted.
3. A bad line: Studio > File > Studio Settings > Network > Incoming Replication Lag 0.5 (then 1), and play a wave. `Watch`: nothing noted. On the published game: a phone, run, switch to flight mode for three seconds and back, five times. Then WHAT PLAYERS SAY: NOBODY.
4. The cheat, in the Client view's command bar of one player: `game.Players.LocalPlayer.Character.HumanoidRootPart.CFrame += Vector3.new(200, 0, 0)`; then `game.Players.LocalPlayer.Character.Humanoid.WalkSpeed = 80` and run for five seconds. `Watch` in the Server view: `Far x1` and `Fast`.
5. `Watch:act`, the same two again: the player is back where they stood, can walk at once, and the server's and the player's own view agree. After five times the menu is up and the other one plays on.
6. As the owner in the published game, SETTINGS > WHAT PLAYERS SAY, a day after publishing: the last lines of the count.

## Not proven

- How a real client's body looks to a real server in a hang (stands, drifts or glides) is not written down by Roblox. All three were tried; the real one may be a mixture.
- Real connections. That is why Act is off.
- Whether `GetNetworkOwner` answers the player right after `SetNetworkOwnershipAuto` on a crowded server. If it does not, that player is simply not looked at until it does.
- While servers of 80c still run on the day 80d goes out they write the day's page without `odd` and `played` and can drop what a new server wrote onto the same shard. That one day's line is too low; the faces are not touched.
