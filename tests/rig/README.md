# The test engine

What stands in for Roblox when there is no Studio: the game runs in it unmodified, on a clock that is only counted. `core/` is what both sides share.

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
