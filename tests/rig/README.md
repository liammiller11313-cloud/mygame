# The test engine

What stands in for Roblox when there is no Studio: the game runs in it unmodified, on a clock that is only counted. `core/` is what both sides share.

## Server

The game's real server (`src/server/init.server.lua` and every module it loads, unmodified) on a stand-in for Roblox: services, a world of boxes, bodies that walk, stores, and clients that send what the real client sends. A whole Classic round of fifteen waves takes well under a minute.

    python3 -I tests/rig/server.py <tree> <scenario | file.luau | all> [name=value ...] [-q | -v]

    python3 -I tests/rig/server.py . boot                                   does everything load
    python3 -I tests/rig/server.py . classic_short map=Clinton seed=7       three waves with bots
    python3 -I tests/rig/server.py . all signals=deferred                   every scenario, three at a time, a line each
    python3 -I tests/rig/server.py /some/other/copy /tmp/mine.luau -v       your scenario, with all that is printed

`<tree>` is any copy of the project; nothing is read from the engine's own tree but the engine. Exit code 0 only without fails and errors. The last line is `SUMMARY scenario=.. seed=.. checks=.. fails=.. errors=.. warns=.. virtual=..s cpu=..s`.

**It needs** `luaurun` in `/usr/local/bin` (`luaurun/README.md`), Python 3, and `setarch` (without it the same seed does not play the same round twice). `core/api.json` is there already; `core/make_api.py` makes it anew when Roblox has new classes.

### Options

| Option | What it does |
|---|---|
| `seed=1` | everything that is rolled. The same seed is the same round, to the last shot |
| `hz=20` | frames a second |
| `signals=immediate` or `deferred` | `Workspace.SignalBehavior` |
| `datastore=down`, `memorystore=down` | every call fails |
| `teleport=refuse` or `late` | `TeleportAsync` throws, or says yes and fails 12 seconds later |
| `studio=true` | `IsStudio()`, `JobId` is `""`, `PlaceId` 0 |
| `assets=true` | a model for every weapon and every infected in `ServerStorage.Assets` (without it the game builds its grey boxes) |
| `maps=bare`, `none` or `Clinton,Backrooms` | maps with a ground and nothing else, no maps, or only these |
| `ping=0.05` | seconds a remote takes, one way |
| `caught=true` | also lists every error the game swallowed in a `pcall` of its own and said nothing about |
| `profile=true` | where the processor time went, by function |
| `seconds=..`, `cpu=..` | the end of the server's time, and of the processor's, for a run that hangs |
| anything else | for the scenario: `S.opt("name", default)` |

### What it says

`FAIL` is an `expect` or a `till` that did not hold. `ERROR xN` is something that threw, once, with its count and its trace in the game's own files; `(caught by the game)` before it means that the game caught it and warned, which counts as an error all the same (a warning with a line of the game's code in it, or the bootstrap's `FAILED`). `ENGINE has no X:Y` means the game called something of Roblox nobody has written here: add it with `A.define` in `server/engine.luau`, `cloud.luau` or `world.luau`.

### Scenarios that are here

| Scenario | Looks at |
|---|---|
| `engine` | the test engine itself: 67 things Roblox is known to do. Run it after any change in `core/` or `server/` |
| `boot` | every module loads, registers and starts; the four maps are found |
| `lobby` | two players join, pick Classic, vote, are in the round; both leave |
| `classic_short` | three waves: kills, pay, hits, the counter. `waves=`, `players=`, `map=`, `difficulty=` |
| `classic_full` | all fifteen waves to the end, with a team that is kept alive |
| `campaign_short` | the first light tower's puzzle on foot, whichever it is, and the tower is lit |
| `lootrooms` | the objective of each map, done step by step as the guide says it; the room opens |
| `modes` | every mode on every map, and two on bare maps |
| `specials` | every special and every boss put down near a survivor: each does harm, and those that hold somebody hold |
| `saving` | join, earn, buy, leave, a new server, the same again; another server's lock; `datastore=down` writes nothing |
| `leaving` | one leaves and comes back into the round; everybody leaves in a wave; the next ones get a round |

### How to write a scenario

    return {
        seconds = 300,                  -- of the server's time; more is a fail
        run = function(S)
            local clients = S.round({ map = "Clinton", mode = "Classic", players = 2 })
            local ana = clients[1]
            ana.fight()
            S.ready(clients)
            S.till(function() return ana.get("Player", "RoundKills") >= 5 end, 120, "five kills")
            S.expect(ana.count.HitConfirmed > 5, "only %d hits", ana.count.HitConfirmed)
        end,
    }

| `S.` | |
|---|---|
| `expect(ok, format, ...)` | a check |
| `till(fn, seconds, what)` | waits until `fn()` is true and gives its value; a fail if it never is |
| `wait(seconds)`, `now()`, `log(format, ...)`, `opt(name, default)` | |
| `lib("Config/PassConfig")`, `module("Director/SpawnVolume")`, `service("PassService")` | a module under `src/shared`, under `src/server`, and `Registry.get`: the very ones the server uses |
| `attr(name, value?)` | an attribute of Workspace; `world()` is Workspace |
| `join(name, options)`, `leave(client)` | `options`: `userId`, `joinData` (TeleportData), `friends`, `load` (seconds), `quiet` (never says it has loaded), `keepFilm` (does not skip the Campaign's film). The same name is the same player again |
| `round({ map, mode, players, difficulty, clients })` | the real way: join, load, pick the mode, vote, the countdown |
| `ready(clients)` | READY until the gate opens |
| `restart()` | everybody leaves, the server closes, a new one starts on the same stores |
| `allow(pattern)` | an error with this in it is meant to be there |
| `puzzles` | `solveTower(client, index, seconds)`, `openLootRoom(client, seconds)` (call `watchDeals()` before the round), `answer(deal)` |
| `E` | what lies outside the server, with its switches: `passes`, `give(userId, passId)`, `buys`, `prompts`, `badges`, `awarded`, `badgesDown`, `dataDown` (true, or a function of store, key and call), `dataDelay`, `dataCalls`, `peek(store, key)`, `poke(store, key, value)`, `memory`, `memoryDown`, `teleport`, `teleports`, `marketDown`, `filter`, `filterDown`, `usersDown`, `avatarsDown`, `messages`, `publish(topic, value)`. All of them are in `server/cloud.luau` |
| `G` | the engine: `G.W` the world, `G.F` the physics, `G.game`, `G.services`, `G.clients`, `G.core` |

| A client | |
|---|---|
| `player`, `body()`, `root()`, `humanoid()`, `state()`, `gone` | |
| `last[remote]`, `count[remote]`, `at[remote]` | its last arguments as an array, how often it came, and when |
| `on(remote, fn)`, `fire(remote, ...)`, `invoke(remote, ...)`, `answer(remote, fn)` | |
| `get("Player", "Health")`, `attr("FL_Health")` | an attribute by the game's own word for it, or by its name |
| `walkTo(place or instance, seconds, within)` | on foot, round things; says whether it got there. `head(place)` sets off and comes back at once, `stand()` stops, `place(at)` puts the body there |
| `weapon()`, `ammo()`, `shoot(target)`, `reload()`, `switch(slot)`, `shove(target)` | one pull of the trigger, as `WeaponController` sends it: rate, seed, `seen` |
| `use("Medkit")`, `use("Throwable", at)`, `press(prompt, act)`, `release()` | USE as `PromptController` sends it |
| `fight(options)`, `rest()` | plays by itself: shoots, shoves, reloads, heals, helps up, fetches medkits and rounds. `sway`, `aim`, `reach`, `home`, `fetch` |

### The maps

The owner's maps exist only in the owner's place. `server/maps.luau` builds a stand-in for each: a ground, houses with doorways, a street, the `FL_` nodes that `TagMap.lua` leaves, items, crates, and the objective with its loot room, under the names the game looks for. Zombieville and Clinton have a radio mast, Crossroads has none, the Backrooms is a maze under one ceiling. They say whether the game's code works, not whether the real map is right: `studio-scripts/MapAudit.lua` does that.

### What it does not do like Roblox

- **Physics is a stand-in.** A character is an upright post that slides along walls and steps over what is lower than its hips; a loose part is a ball the size of its lower half that bounces a little and lies still. Nothing turns over and nothing pushes anything: infected stop at a survivor, but a survivor walks through infected. Corpses come apart where hinges would hold them. `Touched` never fires (nothing in the server listens to it).
- **Shapes** are turned boxes, balls and wedges; a cylinder, a mesh and a union are their box. There is no terrain and no water. Thick casts (`Blockcast`, `Spherecast`) have square corners.
- **Paths** are searched on squares of three studs; costs, links and jumps are not there.
- **Clients see everything at once.** What a player's machine would still be loading is there, and a change of a property or an attribute has no delay; only remotes take `ping`. Who owns a part's physics is kept and does nothing.
- **The game's client is not running.** A client here sends what the real one sends in the cases above, and nothing else: no film, no menu, no aim of a person. The real one is the part *Screens*.
- **Sounds and animations** have a length (2 seconds, 1 second) and no content; a joint is moved only by what the game writes itself, not by a clip.
- `Random` gives the same numbers for the same seed, on both sides, but not Roblox's own.
- **Limits** of Roblox are mostly not counted: request budgets of the stores, the rate of remotes, memory, how many instances.
- Handlers of a signal run in the order they were connected.

## Screens

The game's real client (`src/client/init.client.lua` and all its controllers, unmodified) on one of nine devices. Its screens are laid out as Roblox lays them out, can be pressed with a finger, a mouse or a controller, and can be drawn as pictures. Nothing of this gets into the game: `default.project.json` maps only `src/`.

    python3 -I tests/rig/screens.py <tree> <scene name | file.luau> <device[,device...] | all> [key=value ...] [draw=1] [out=<folder>]

    python3 -I tests/rig/screens.py . boot all                              does the client start, on every device
    python3 -I tests/rig/screens.py . touch iphone14,ipad10 draw=1 out=/tmp/p   thumbs, with pictures
    python3 -I tests/rig/screens.py /some/other/copy my_scene.luau pc1080 who=new v=1

`<tree>` is any copy of the project. Exit code 0 only when nothing failed and no error came. The last line of each device is `SUMMARY scene=.. device=.. checks=.. fails=.. errors=.. cpu=..s`. A run takes 2 to 10 seconds a device, two at a time.

**It needs** `luaurun` (`luaurun/README.md`), Python 3, and for `draw=1` node with playwright. The fonts are in `client/fonts` with their licenses; `client/fonts/measure.py` makes `metrics.json` out of them.

### What it says

| Line | Means |
|---|---|
| `FAIL ..` | an `expect` of the scene did not hold, or a press went to something else |
| `ERROR ..` | something threw: a handler, a thread, a controller at boot, the scene. Once each, with the trace in the game's own files |
| `KNOWN n faults ..` | faults of the game that the scene lists as known. `v=1` says them, `strict=1` fails them |
| `WARN ..` | what the game itself warned about (does not fail) |
| `ENGINE has no X:Y` | the game called something of Roblox that nobody has written here yet: write it in `client/services.luau` or `client/world.luau` |

### Devices

`pc1080` (1920 x 1080, mouse and keys), `pcpad` (the same with a controller), `ipad9` (1080 x 810), `ipad10` (1180 x 820), `iphone14` (844 x 390, 47 left and right, 21 below), `e17` (844 x 390, 59 and 59, 21), `up17` (390 x 844, 47 above, 34 below), `half` (590 x 820), `small` (640 x 360). Roblox's own bar is 58 high on all, with its two buttons at the left. They are in `client/devices.luau`.

### Scenes that are here

| Scene | Looks at |
|---|---|
| `engine` | the test engine itself, on screens whose right answers were worked out by hand. Run it after any change in `client/` or `core/` |
| `boot` | every controller loads, starts, and nothing complains up to the main menu |
| `menu` | each word of the menu's row opens its page and the page's way out closes it |
| `vote` | the map vote: the cards, a press, what the server hears, the winner |
| `hud` | four moments of a round: nothing off the glass, behind the notch or under Roblox's buttons, thumbs reach their buttons |
| `touch` | every button of the menu, the modes and all pages: 42 points, on top, not over another |

### How to write a scene

A scene is a Luau file. The client is up when its first line runs (`boot=0` leaves that to the scene: `boot()`). It has all the globals of a script, and these:

| Name | What it is |
|---|---|
| `menu(changes)` | past the loading screen, standing in the main menu, with a profile (`profile` is its table: `level`, `dollars`, `owned`, `loadouts`, `rounds`; none played means Wally's tour comes) |
| `round{...}`, `guns()`, `votes()`, `who{...}` | a round with a team; plain models for the weapons; the map vote; the profile sent again. `client/kit.luau` has them all |
| `run(seconds)`, `step(frames)` | time passes (30 frames a second, `hz=60` for more) |
| `hear(remote, ...)` | a remote arrives from the server. Attributes are set by the scene: `me:SetAttribute(PA.Health, 40)` |
| `sent`, `P.onSend = function(name, ...)` | what the client sent; a place to answer it as the server would |
| `tap(button)`, `hold(button, seconds)`, `click(button)` | a press in the middle of it by the device's own rules: a finger, the mouse, or on `pcpad` the selection and A. It fails when something else gets the press. A list round it is scrolled first |
| `drag(button or {x, y}, dx, dy, seconds)`, `wheel(list, steps)` | |
| `key(keyCode)`, `pad(keyCode)`, `type_(words)`, `walk(button)` | keys; a controller's; typing in the box that has the focus; how many presses of the D-pad lead to a button, or nil |
| `setDevice(device, true)` | another glass: a phone that is turned. `DEVICE` is the one there is |
| `absolute(object)` | x, y, w, h in points from the corner of the glass, and its scale |
| `buttons(gui)`, `words(gui)`, `spills(gui)` | what can be pressed, what is written, words that run over their box |
| `checkFingers(gui, tag)`, `checkGlass(gui, tag)` | the checks of `touch` and `hud`, for any screen |
| `expect(ok, format, ...)`, `KNOWN`, `ERRORS` | a check; `table.insert(KNOWN, { pattern, least })` for a fault that is known |
| `SHOT(name)` | writes down all that is drawn; `draw=1` makes a PNG of it |
| `Registry`, `moduleAt("shared/Config/UITheme")`, `playerGui`, `me`, `PA`, `P.part`, `newInstance`, `V`, `readfile`, `loadchunk`, `CFG.here`, `CFG.extra` | the rest. `CFG.extra` holds the key=value pairs |

A short one:

```lua
menu()
tap(Registry.find("MainMenuController"):spot("Codes")[1])
run(2)
local page = playerGui.FL_Codes_Panel
tap(page:FindFirstChild("Input", true))
type_("WALLY")
tap(page:FindFirstChild("Redeem", true))
expect(sent[#sent].name == "RedeemCode", "the code is sent (%s)", sent[#sent].name)
SHOT("codes")
```

### Switches

`signals=immediate` (deferred otherwise), `hz=60`, `studio=1`, `reduced=1` (Reduce Motion), `console=1`, `assets=fail`, `avatar=fail`, `shop=fail`, `topbar=safe` (below), `limit=<virtual seconds>`, `limit_s=<real ones>`, `all=1` (says every check), `v=1` (what the game prints and warns), `pictures='{"rbxassetid://1":"/a.png"}'`.

### Pictures

`client/render.js` draws a dump with Chromium. The owner's uploaded pictures are not in the repository; `client/pictures/pictures.json` maps ids to stand-ins (`draw.py` makes them: the menu's bulb with its glass where the game looks for it, four plain maps). An id that is not there is a thin box with its number, a ViewportFrame a box with its name.

### What the engine does NOT do like Roblox

- **No 3D and no physics.** The world is a plain backdrop. Nobody walks or falls; rays meet the boxes of parts. Particles, lights, beams and what is in a ViewportFrame are not drawn. Whatever depends on a body moving needs the server engine.
- **The server is a stand-in.** It answers only `RequestInitialState`. Everything else a scene has to say with `hear`.
- **Assumed, because Roblox does not write it down** (each in one place, to be changed when a real device says otherwise):
  - a finger is given to what lies on top of a screen even when it is clear and not `Active` (`client/input.luau`; it is how the iPad behaved in alpha 74: `docs/LOOK.md`, "A sheet nobody sees");
  - `TopbarInset` counts from the corner of the glass. The game reads it both ways; `topbar=safe` counts from inside the notch;
  - `UITextSizeConstraint`, `UISizeConstraint` and `CanvasPosition` are real points under a UIScale (`SCALE_LIMITS` in `client/layout.luau`);
  - `TextScaled` takes the largest whole size at which the words stand in the box, and breaks a word only when that gives a larger one; `TextTruncate` cuts between letters;
  - where the D-pad goes when the game does not say: to the nearest piece that way.
- **AbsoluteSize and AbsolutePosition move once a frame**, after RenderStepped. A piece that was never laid out says 0, 0, a ScreenGui 800 x 600. Screens that are off are not measured.
- **Fonts:** Oswald, Roboto Condensed, Special Elite and Roboto are the real ones; every other family is measured and drawn as Roboto (a run says so). Arrows and the like have a width of about an em. Widths agree with the browser to 0.1%; Roblox may round a letter's advance.
- **Not there:** UITableLayout, UIPageLayout and flex (a run says when one is met), Path2D, `SafeAreaCompatibility`'s stretching (the game switches it off), 9-slices, AutoButtonColor's darkening, elastic scrolling and its glide, two fingers at once, Roblox's own stick and jump button on a phone, billboards over heads (laid out, not drawn).
- Rotation turns a piece and all in it when it is drawn and pressed; `AbsolutePosition` stays the unturned one. `ClipsDescendants` does nothing for turned pieces, as in Roblox.
- Every picture and sound loads within a moment, a sound is 2 seconds long.

### How it is put together

`screens.py` starts `client/main.luau` in `luaurun` once per device: the scene's names, the hands, the report. `client/engine.luau` makes the player's machine out of `core/` and: `layout.luau` (where things stand, pure), `text.luau` (lines and widths, pure), `ui.luau` (when screens are laid out and what they say of themselves), `input.luau` (who gets a press), `services.luau`, `players.luau`, `world.luau`, `server.luau`. `dump.luau` writes down what is drawn, `render.js` draws it.
