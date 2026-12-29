# Motion

The interface used to arrive in a single frame. Now it moves — and it moves one
way, from one place. This is the guide for whoever adds the next moving thing:
the one gesture everything shares, the two modules everything is built on, the
queue that decides who gets the middle of the screen, the setting that turns it
all down, and the map of where each moment is allowed to draw.

| Where | What |
|---|---|
| `src/client/UI/UiMotion.lua` | the toolkit: the strike, easing, `Punch`, `CountUp`, `Shake`, `Trail`, `Sweep`, small helpers |
| `src/client/UI/Stage.lua` | the queue for the middle of the screen |
| `src/client/UI/WaveFx.lua`, `WaveTubes.lua` | TAPE SLAM, CLEAR STAMP and the fifteen tubes — stepped by WaveController. Also LAST LIGHT's lockup (WaveFx) and its chain and fuse (WaveTubes) |
| `src/client/UI/BossBreak.lua` | the boss bar's chips and shatter — stepped by BossBarController |
| `src/client/UI/KillRun.lua` | THE RUN's rail beside the crosshair — stepped by HitmarkerController |
| `src/client/UI/KillConfirm.lua` | CRIT & CONFIRM: the kill diamond and the struck-through kill tag — stepped by HitmarkerController |
| `src/client/UI/BarFx.lua` | BLEED BARS: the survivor panels' damage chunk, border and stripe flashes, jolts, shine and UP — stepped by HudController |
| `src/client/UI/MarqueeController.lua` | the boss card |
| `src/client/UI/RivalsController.lua` | EVERY MAN FOR THEMSELVES: its card under the clock fades in, the last five seconds before the fight beat, and the dark edges outside the light breathe; REDUCE MOTION leaves the card, the numbers and the dark, all still |
| `src/client/UI/LastLightController.lua` | LAST LIGHT's IN THE LIGHT box, beam and team row, from the server's `Attributes.Player.InLight`; the lockup is in WaveFx, the chain and fuse in WaveTubes |
| `src/client/UI/LifelineController.lua`, `LifelineBeacon.lua`, `LifelineStamp.lua` | LIFELINE: beacons for teammates in trouble, over them or on a ring while they are off the screen, and for Wally; and the SAVED stamp |
| `src/client/UI/CalloutController.lua`, `CalloutWheel.lua` | teammates' pings and messages, and the message wheel |
| `src/client/UI/ResultsReveal.lua` | THE DEBRIEF: the results poster's beats, light, badges and phone layout — stepped by MainMenuController |
| `src/client/UI/TeamPoster.lua` | a team's Campaign: the numbers count up together, the cards rise 0.12 s apart, a title is stamped on each, NOBODY LEFT BEHIND comes down last with UI.Slam — run by ResultsReveal on its own clock |
| `src/client/UI/LevelStamp.lua` | LEVEL UP's stamp — stepped by AwardController |
| `src/client/UI/MenuIntro.lua`, `MenuFeel.lua` | LIGHTS ON: the title switching on (held while the splash's black lifts and while the map vote's card is up), and the focus, press and pull-chain of PLAY and the nav row (drawn on a face inside each button, so the hit rect never moves) — stepped by MainMenuController; 1.67 s on the session's first open, counted from the splash's black lifting, and 0.74 s on a return; the sheet's photograph comes up last in both |
| `src/client/UI/LastTen.lua`, `VoteWinner.lua` | LAST TEN: the lobby clock's last ten seconds and the lights going out on zero (a silent zero, lights left up, under the map vote's card) — stepped by MainMenuController, which drives the chip (UI/LobbyClock) through it; the map vote's winner beat (and the winner's NEXT stamp) — stepped by MapVoteController |
| `src/client/UI/SafeArea.lua` | the screen's insets in reference px (the top bar, a notch) and the 5% title-safe margin on a television, with a `changed` signal; what the menu's chip and the overhaul's frame keep clear of. And the way past a notch: `cover`, `inner`, `bleed` and `edges` take a scrim, a tint or a bar to the edges of the glass (see The edges of the glass) |
| `src/client/UI/MapDossier.lua` | each map's and mode's case-file lines (the objective, the finale, the loot, the picture and the backdrop), read from the configs rather than typed twice |
| `src/client/UI/FilmGrain.lua` | the menu's and the map vote's film: specks and the odd scratch over the picture, re-rolled at 12 fps by their owner (MenuCinema on the menu, under every word; MapVoteController on the vote, under every file), written only on change, half the specks on a touch-only device, a clean frame on every open (`reseed`), and nothing at all under Reduce Motion |
| `src/client/UI/MenuCinema.lua` | THE COLD OPEN: the menu framed as a film's first shot. The letterbox's bars fill the margins the layout already leaves (top 0.13·h − 2, bottom from navTop to the foot), with lips on their inner edges, the gate's corner marks (not on a phone) and the menu's FilmGrain. All of it sits in one layer made between the photograph and the content layer, so none of it is ever over a word or a button. MenuIntro times the bars (closing 0.30–0.80 s on the session's first LIGHTS ON, closed from frame 0 on a return) as numbers in `MenuCinema:handle()`, and raises its `generator` flag once on the cold start. Stepped by MainMenuController, and paused while a map vote or the HOLD ON card is up (grain off, no step): the vote's ground is opaque and rolls its own grain. Its first child, `Outside`, is the container the dust shaken off the ceiling falls in. The layer covers the whole picture, notch and all, so each bar is grown by `SafeArea.edges()` while the gate stands inside the safe area. It also writes the subtitle line under PLAY, a label in the content layer so that it draws over the grain, and builds, steps and gates UI/MenuOutside. |
| `src/client/UI/MenuTonight.lua` | NOW SHOWING: the lobby panel as a one-sheet for tonight's map. The map's card picture pushes in to 1.06 and back over 24 s (written about eight times a second), the corner brackets breathe with the bulb, and the countdown has a halation for its last ten seconds. The picture comes up last in the intro: MenuIntro writes how lit it is into `MenuTonight:handle()`. The claws and the tape never move. While the lobby clock's chip is up, over a full panel, the number, its caption and its tape are put away as one. Stepped by MainMenuController |
| `src/client/UI/ModeCards.lua` | the mode page's four cards. The cut-in: SELECT A MODE types on at 45 characters a second and the cards slide into place over 0.16 s, 0.04 s apart, as the dark lifts off them, from 32 px away (12 on a phone, where the last card stands 17 to 24 from tonight's sheet and would come out from under it); going back is instant. Either way the hover tick is held down for as long as a slide takes, so only the page is heard turning. The focus: brackets snap out over 0.14 s and the motif comes on (the tubes strike one after another, the infected turn up, the towers light and then the mast, the one still standing turns orange), and a photograph comes up to its full light. Drawn on a face inside each button, so the hit rect never moves. Stepped by MainMenuController while the mode page is up |
| `src/client/UI/MenuOutside.lua` | what the safe room hears: one far-off sound at a time, the first 20 to 35 s after the menu opens and then 60 to 100 s apart, the heavy one with two dips of the bulb and a little dust from under the top bar, and the cold start's generator. Not during the intro, off the root page, at 14 s or less on the lobby clock, or under the vote or a panel; one in the air is let go of over 0.2 s when one of those starts (at 10 s on the clock). No loop of its own: built and stepped by MenuCinema |
| `src/client/UI/VoteBoardLayout.lua` | the map vote's fit, as arithmetic: the TOP or SIDE shell and the grid that gives the photos the most room inside the vote's own AbsoluteSize, never above Roblox's top bar, with GrowRoom left for the winner's 1.06; pure, mirrored line for line by `scripts/vote_board.py` |
| `src/client/UI/VoteCaseFile.lua` | one map on the vote as a case file: photo first, the strip, the hand-cut tallies, YOUR PICK, the keycap tab, the deal and the focus snap; pooled, stepped by MapVoteController |
| `src/client/UI/DifficultyCard.lua` | one sheet of HOW HARD IS TONIGHT?: it falls into its place, one claw after another goes through it (`UITheme.Difficulty`, RipTime and RipGap), the faces, YOUR PICK and TONIGHT, the dark over the ones that lost, and the embers in the tears of the last one, written ten times a second; pooled, stepped by DifficultyPage. Under Reduce Motion it fades in torn and nothing breathes |
| `src/client/UI/Widgets.lua` (`panel`) | every modal panel rises in when its ScreenGui is enabled; `opts.door = "shutter"` gives a panel a roller door, and the line of light under the title runs in from the left as it goes up (no screen asks for one since the shop became a room) |
| `src/client/UI/ShopRoom.lua` | THE GUN COUNTER's light. The bulb is struck when the shop opens (`UITheme.Shop.Strike`, UI.PullChain), with everything in the shop in the dark until it catches; then it is the menu's bulb: it breathes, stutters and browns out as that one does (`UI/BulbFlicker`), and the film has the menu's scratches, twelve times a second (`UI/FilmGrain`). The gun under it never goes darker than `UITheme.Shop.GunLeast`. A sale is one jump of light that settles over 0.7 s. One loop, only while the shop is open, and it writes only when the level has moved |
| `src/client/UI/ShopTag.lua` | a sale: the tag falls off its string over 0.34 s (UI.MenuPage), the stamp lands 0.2 s after it began, from `ShopFx.OwnedFrom` of its size (UI.Stamp), with the light and one extra turn of the gun |
| `src/client/UI/ShopShells.lua` | a new gun counts its shells in from the left, a row 0.03 s behind the one above; on opening it waits for the lamp |
| `src/client/UI/WeaponPreview.lua` | the gun on the counter: turns slowly side on and quickly end on, and by hand when it is dragged. The loadout's preview is as it was |
| `src/client/UI/ShopFloor.lua` | SHOP FLOOR: the shop's balance roll, and Career's fills, streak pips and claim landings (`RowBank`, `Pop`) — called by ShopController, CareerController and UI/ServiceRecord |
| `src/client/UI/FuseBoard.lua` | CONNECT THE FUSE: a tile's quarter turn, the current running on from it tile by tile, the sparks where it stops, the surge and the lamp striking on; under Reduce Motion a tile is turned at once, the light is there without running, nothing pulses or flies, and the lamp comes on in a plain fade — stepped by GeneratorController |
| `src/client/UI/EchoBoard.lua` | REPEAT THE SIGNAL: the row of lamps, a sweep over all four when a round is right, a shake when a lamp was wrong; under Reduce Motion the row still runs (it is the puzzle), the four come on together and nothing shakes — stepped by GeneratorController |
| `src/client/UI/DialBoard.lua` | TUNE THE SIGNAL: the knob, the snow and the wave; under Reduce Motion the wave stands still and the snow changes only as the knob is turned — stepped by GeneratorController |
| `src/client/UI/CrankBoard.lua` | START THE GENERATOR: the needle, the wheel, the engine's shake and its smoke; under Reduce Motion the needle goes in ten slow steps with a wider green, the wheel stands and one cloud says it — stepped by GeneratorController |
| `src/client/UI/BoardSigns.lua` | what those three share: a new line's jump, the shake, the hand that shows once what to do — stepped by them |
| `src/client/UI/ServiceRecord.lua` | the SERVICE RECORD view in CAREER's right column: its ladder bars filled from empty (`ShopFloor.fillIn`, `ShopFx.CareerStagger` apart) whenever it comes on screen — drawn by CareerController |
| `UITheme.Feel` … `UITheme.ShopFx` | every number, one table per feature |
| `AudioConfig.UI`, "THE MOTION PASS: STAND-INS" | the thirteen new cues |
| `docs/AUDIO_NEEDED.md`, "UI motion pass" | the real samples those cues want |

## The signature: everything that switches on strikes

The game is called Fading Light, and its title already has a motion: a
fluorescent tube that will not quite catch. So anything that switches on does
exactly that — **on .04, off .05, on .03, off .06, on** — with a dry
`UI.TubeStrike` tick on each on-edge. The wave pips are a row of tubes and a
cleared wave's spark lights the next one; the boss bar strikes on; the wave-15
lockup is the menu's FADING / LIGHT logo; the title powers up with one flick;
the results poster is lit from above and the light dies on a wipe; the winning
map's art lights up.

Which pattern an element gets is a rule, not taste:

| Pattern | For | Why |
|---|---|---|
| `Feel.StrikeFast` `{.04, .05, .03, .06}` | under 200 reference px in **both** directions: a pip, a bar's stroke, a short label | three on-edges in 0.18 s — reads as a tube catching |
| `Feel.StrikeSafe` `{.12, .20, .14, .26}` | anything larger | on-edges at least 0.32 s apart: never more than three flashes a second, which is the photosensitivity line for a large area |

A light that **dies** plays the same pattern backwards with `out = true`: lit,
gutters through the pattern in reverse, dark. Under Reduce Motion a strike is a
plain fade of `Feel.ReducedFade` (0.2 s) and makes no tick.

```lua
local FEEL = UITheme.Feel
local UI = AudioConfig.UI

-- when the strike starts
strike.t, strike.heard = 0, 0

-- every frame, from the loop you already have
strike.t += dt
local lit, done = UiMotion.strikeAt(strike.t, FEEL.StrikeFast)
local want = 1 - lit -- map `lit` onto whatever this light is: 1 - lit, or lerp to 0.88
if fill.BackgroundTransparency ~= want then
	fill.BackgroundTransparency = want
end
strike.heard = UiMotion.strikeTicks(strike.t, FEEL.StrikeFast, UI.TubeStrike, strike.heard)
```

Everything else stays in the house style: stencil stamps, hazard tape on what is
paper, round frames on what is played and pressed (docs/LOOK.md, Shape), three
colours, red only for danger, no images. There are no glints on
titles anywhere; the one shine the game allows is `Sweep`, on a survivor bar.

## The toolkit — `UiMotion`

Pure. It owns no ScreenGui, no RenderStepped and no tween: build what you need
at init and step it from the one frame loop your controller already has. Nothing
allocates after construction, nothing writes while it is not moving, and a moving
thing writes a property only when its value changed.

**Switches** (written only by `SettingsController.applySetting`)

| Export | Does |
|---|---|
| `setReduced(on)` / `isReduced(): boolean` | REDUCE MOTION |
| `setShake(on)` | the SCREEN SHAKE setting, which now reaches the UI as well as the camera |
| `shakeAllowed(): boolean` | screen shake on **and** Reduce Motion off — the test for any UI jolt |

**Curves and time**

| Export | Does |
|---|---|
| `ease.linear / outQuad / inQuad / inOutQuad / outCubic (t)` | 0→1 over 0→1, exact at both ends |
| `ease.outBack(t, s?)` | overshoots once; `s` defaults to 1.70158 (about 10 %) |
| `alpha(elapsed, duration): number` | `clamp(elapsed / duration, 0, 1)`; a duration ≤ 0 is already over (1) |
| `lerp(from, to, t): number` | the one line every beat needs |
| `stagger(index, gap, start = 0): number` | when the index-th item of a cascade starts: `start + (index − 1) · gap` |

**The strike**

| Export | Does |
|---|---|
| `strikeLength(pattern): number` | the pattern's total. Not changed by Reduce Motion — wait for `done` instead |
| `strikeAt(t, pattern, out?): (lit, done)` | `lit` 1/0 (a fraction under Reduce Motion); `out` runs it backwards and ends dark |
| `strikeEdges(pattern): {number}` | start of each on-segment incl. the final one: `{0, .09, .18}` for StrikeFast. Frozen, cached; `{}` under Reduce Motion |
| `strikeTicks(t, pattern, cue, heard): number` | plays `cue` once per edge reached; keep the returned count and pass it back next frame |

**Objects** — `X.new(...)` at build time, `x:step(dt)` every frame

| Export | Does |
|---|---|
| `Punch.new(uiScale, rest = 1)` | a scale pop. Writes `rest` at once and is then the only writer of that UIScale |
| `  :kick(peak, seconds = Feel.PunchTime)` | Scale jumps to `rest · peak`, decays to rest on outQuad; a kick during a kick restarts from the new peak. Nothing under Reduce Motion |
| `  :setRest(rest)` / `:settle()` / `:step(dt) → moving` | move the rest (written at once when idle); jump to rest; advance |
| `CountUp.new(label, format, {tick?, tickRate = Feel.TickRate, ease = outQuad})` | a rolling number. `format` is a `string.format` pattern **or a function** of the whole number — use a function for thousands separators or RichText |
| `  :run(from, to, seconds)` | rolls, writing `from` at once. Under Reduce Motion, or with `seconds ≤ 0`, it is `finish()` |
| `  :retarget(to)` | a new destination mid-roll, keeping the clock; when idle, just shows `to` |
| `  :finish()` / `:step(dt) → running` / `:isRunning()` / `:value()` | final text with no tick (skip, cinematic); advance; state; the unrounded current value, for a bar on the same clock |
| | Text is written only when `floor(value)` changes; each write ticks `tick` at most `tickRate` a second with `pitchAlpha` = progress, so the pitch climbs as the number does |
| `Shake.new()` | a jolt in reference px. Returns an offset; **you** add it to a base position you store. Nothing unless `shakeAllowed()` |
| `  :kick(px, seconds)` | `px · (1 − a) · sin(2π · Feel.ShakeCycles · a)` — starts and ends on the base |
| `  :kickPattern(offsets, seconds)` | straight lines through keyframes such as `BarFx.DownJolt {6, −5, 3, −2, 0}`, starting on the first; a trailing 0 is implied |
| `  :step(dt) → offset` / `:settle()` | 0 whenever idle, and from the frame shake is switched off |
| `Trail.new(delay, chase)` | the damage chunk: where a bar was `delay` seconds ago. Ignores Reduce Motion — it is information |
| `  :push(now, value)` / `:snap(value)` | every change (repeats ignored; a rise snaps up); reset with no history |
| `  :step(dt, now) → value` / `:value()` | holds for `delay`, then chases at `chase`/s (the HUD's own exponential chase); never below the bar |
| `Sweep.new(parent, color, zIndex?)` | the one shine: a hidden full-size Frame with a five-keypoint UIGradient band. Draws over the parent's children unless `zIndex` says otherwise. Only BarFx uses it |
| `  :play(seconds)` / `:step(dt) → playing` / `:stop()` | Offset.X −1 → +1, then hidden. Nothing under Reduce Motion |

**Text and springs**

| Export | Does |
|---|---|
| `typeOn(label, elapsed, rate, length?) → done` | a typewriter on `MaxVisibleGraphemes`: `floor(elapsed · rate)` characters of the rendered text, then −1. The whole line at once under Reduce Motion |
| `spring(initial, speed?, damping?)` | a `Shared/Util/Spring`; set its `.target` |
| `springStep(spring, dt) → position` | advances it; under Reduce Motion it is put on its target with no travel |

## Stage — who gets the middle of the screen

Five moments now want the same few hundred pixels, owned by five controllers that
cannot see each other. Stage decides **when** each may take a band; TopStack
still decides **where** things go. It has no loop: every call settles the queue
against `os.clock()` first, and owners poll it every frame.

**Lanes.** `"Focus"` is the band at 0.30 of the height — the wave posters, the
cleared card, the Last Light lockup, the countdown, the IN THE LIGHT box. `"Top"`
is the TopStack strip the boss card claims. **Below 860 reference px
(`Moment.ShareHeight`, `Stage.sharesTop()`) Top is Focus**: the desktop card runs
112–206 and the countdown's top is at 0.30·h − 52, so below 860 they are the same
pixels and must take turns. On a 540-px tablet (ref 720) the card would hide the
countdown's caption whole; on a 520-px phone the poster spans 106–206 and the strip
100–203. `Moment.CompactHeight` (620) is a different line, where things are drawn at
their phone sizes: every compact screen shares, and between 620 and 860 the card
shares at its desktop size.

Holding the band is not the same as standing at 0.30 of it. A poster or a cleared
card has a slab behind it and stays put; the countdown has nothing behind it, so it
stands under whatever the strip has in it (see *Phones and tablets* below).

**Priorities** (`UITheme.Moment.Priority`): **LastLight 5 > Wave 4 > Boss 3.** The
countdown is not a ticket: it *occupies* Focus, with no priority and no end.

**The rules**

1. A request with `cut` goes at once unless something of equal or higher priority
   is going on its lane. When it goes, every lower-priority ticket on its lane,
   and every ticket whose `waitFor` names its lane, is **cut**.
2. Without `cut`, a request waits while its lane, or any `waitFor` lane, has a
   ticket going, and while its own lane has an occupant. When a lane frees, the
   highest priority waiter goes first, then the oldest. **Top moments always wait
   for Focus** — Stage adds it to `waitFor` if the request did not.
3. A waiter older than `maxWait` (default 0) is **dropped**.
4. A going ticket ends itself at start + seconds + `Moment.Grace` (1 s), so an
   owner that errors cannot wedge a lane.
5. Occupants never block a cutter, or a request that is only waiting *for* their
   lane.

| API | Does |
|---|---|
| `request(lane, priority, seconds, {maxWait = 0, cut = false, waitFor = {}}) → ticket` | asks; may already be `"go"` (or `"drop"`) on return |
| `state(ticket) → "wait" \| "go" \| "cut" \| "drop" \| "done"` | cheap; poll it every frame. Unknown or nil tickets are `"done"` |
| `extend(ticket, seconds)` | adds `seconds` to a waiting or going ticket, moving its automatic end |
| `release(ticket)` | gives the lane back; the next waiter goes on this call. Harmless twice |
| `occupy(lane, key, on)` | a persistent occupant (the countdown) |
| `busy(lane) → boolean` | a ticket going on it, or an occupant |
| `pending(lane) → boolean` | a ticket still *waiting* for it — a moment on its way that `busy` cannot see yet |
| `goingAt(lane, priority) → boolean` | a ticket of `priority` or higher *going* on it — `busy` without the occupants or anything less urgent |
| `isCompact() → boolean` | `ViewportSize.Y / ScaleLayer.getFactor() < 620` (`Moment.CompactHeight`): the phone SIZES; false before the camera has a size |
| `sharesTop() → boolean` | the same reference height `< 860` (`Moment.ShareHeight`): Top resolves to Focus for every ticket, occupant and question; false before the camera has a size |
| `clear()` | every live ticket is cut and every occupant removed — for a cinematic. Re-occupy afterwards if yours is still showing |

What an owner does with each answer: **wait** — draw nothing yet. **go** — play
the moment. **cut** — fade it out within `Motion.FastOut` and release.
**drop** — never show it. **done** while you think you are showing — Stage took
the lane back after Grace; hide.

Who uses it, and how:

| Who | Asks for |
|---|---|
| WaveController, through UI/WaveFx (the Last Light lockup) | `"Focus"`, LastLight, `WaveFx.LockupTotal` (2.5 s), `cut` |
| WaveController, through UI/WaveFx (wave start / cleared) | `"Focus"`, Wave, `WaveFx.StartTotal` / hold + `Motion.FastOut`, `cut`; none under the main menu, where a card would only be heard (`setVisible`); the countdown `occupy`s Focus; a viewer on the infected side of a Versus round (`Attributes.Player.VersusRole` Infected while `Attributes.Game.Mode` is Versus) gets the cleared card with no tally and no verdict (WAVE N, CLEARED and the spark into the tube only); everyone else's tally reads kills, money, then `+N XP` (the wave's `ProgressionConfig.fieldXp` share plus `Xp.WaveReached`, in TextSecondary because it is not banked, counted silently, shown exactly when the kills are), then the verdict |
| MarqueeController (boss card) | `"Top"`, Boss, `Hold` (+ `RareExtra` for a Harbinger, or `PackHold` for a re-card) + 0.4, `waitFor = {"Focus"}`, `maxWait = Marquee.MaxWait`; `extend` when a late ×N lands. Asks for nothing at all when the local player's `Attributes.Player.VersusRole` is Infected while `Attributes.Game.Mode` is Versus (the role outlives a match, so the mode is asked first) |
| OrdersController | no ticket: `goingAt("Focus", Wave)` holds its moment queue while a wave poster, cleared card or the Last Light lockup is up, and the held moment goes up, words and cue together, the frame the card is done; a covering panel still drops the queue |
| BossBarController | no ticket: `busy("Top")`, `pending("Top")` and `goingAt("Focus", LastLight)` — it claims its slot dark, waits at least 0.1 s (so a card requested a few frames after the bar still holds it) and at most `UITheme.BossBreak.IntroMaxWait` (2.5 s) under a card that is up, and strikes on as the card leaves. The Last Light lockup, and a card queued behind a poster or the lockup, hold it dark and start that wait over; `Marquee.MaxWait + IntroMaxWait` (5.5 s) is the ceiling. The two never call each other |
| LastLightController (IN THE LIGHT) | no ticket: it frames the countdown, which already holds Focus (`WaveController:isCountdownShown`), wherever that stands (`WaveController:getCountdownCentre()`, asked every frame it is up, because a boss bar arriving moves it), and asks `isCompact()` for its phone layout |
| WaypointController (the arrow) | no ticket: every frame it draws, it asks `WaveController:getCountdownRect()` and fades the arrow and its caption while either crosses the countdown's ink, or reaches up into the top strip (`TopStack.bottom()`: the round clock and the cards under it). In a Campaign round `UI/Signpost` has its place: the sign over the next thing to do moves out of the way of the strip, the countdown, a wave's card (`WaveController:getCardBand()`), the crosshair and the pad instead of fading, and beside the crosshair when there is no room over the thing |
| CampaignController (the Campaign card) | no ticket, and nothing to ask: the countdown stands under the strip, so it is never on the card, and the route stays up through the whole of a breather, which is when a team reads it. It is drawn over a wave's card (Hud + 2), its stamps wait up to `CampaignConfig.Hud.StampWait` for one to be gone, and while a boss's card crosses the strip it goes down under it (`MarqueeController:getFoot()`) and back. A plain Frame, not a CanvasGroup, for the sake of crisp text at low graphics quality |

A desktop boss card does not wait for the countdown: rule 5 — the countdown
is an occupant of Focus, and the card only waits *for* Focus. Below `ShareHeight`,
where Top is Focus, it does. A card that is up gives way at once (no slide) to a
countdown that appears, and a card let go on the very frame the countdown takes the
band (one queued behind the cleared card into a breather) is released quietly rather
than put up: no sting, edges or kick.

The bar's cap counts time under a card that is UP. While the Last Light lockup
holds the screen, or a card is still queued behind a poster or the lockup, the
bar's wait starts over — those moments end, and the card goes up the moment
they do — so a card that waits out the 2.5 s lockup and then plays its own
1.6–2.4 s still hands the strip to a dark bar, and the bar's strike never
ticks over LIGHT's. A card queued behind the countdown does not restart it:
below `ShareHeight` the countdown is the same band, it has no end, and the card is
dropped at `Marquee.MaxWait` anyway, so the bar keeps its old 2.5 s cap there.
Whatever the queue does, `Marquee.MaxWait + IntroMaxWait` after the bar found
its boss it is lit.

## Reduce Motion

`SettingsConfig` defines `reduceMotion` (GRAPHICS, right after SCREEN SHAKE,
default off), so the settings panel draws the row with no panel code.

```
SettingsController:init      values.reduceMotion = saved boolean, or else
                             GuiService.ReducedMotionEnabled (pcall'd, not saved)
SettingsController:start  →  applySetting("reduceMotion", v)  →  UiMotion.setReduced(v)
                             applySetting("screenShake", v)   →  UiMotion.setShake(v)
                             either of the two                →  CameraController:setShakeEnabled(
                                                                  screenShake and not reduceMotion)
ReducedMotionEnabled      →  while no answer is saved: values.reduceMotion = it,
  changed (pcall'd)          applied, not saved
every effect              →  UiMotion.isReduced() / UiMotion.shakeAllowed()
```

It follows the player's Roblox setting until they touch the row, mid-session
too (GuiService's `ReducedMotionEnabled` changed signal); from then on their
choice is saved (teleport settings, and SettingsStore for the next visit, like
every other preference) and wins.
RESET DEFAULTS puts it back to following rather than to off: it saves the
string `"roblox"` over the choice, so the next server's init seeds from
GuiService again, and takes Roblox's switch now, applied and not saved. While it
follows, SettingsStore has no answer for the row at all. No feature reads
SettingsController for this.

| Under Reduce Motion | becomes |
|---|---|
| strikes | a 0.2 s fade, no ticks |
| punches, slides, springs, sweeps, shakes, jolts, camera trauma | nothing (springs arrive at their target) |
| the view opening a little wider as you run | nothing: it stays at FIELD OF VIEW |
| count-ups | their final value, silently |
| typewriters | the whole line |
| the menu backdrop's stutter, brown-outs and drift | stopped, with the menu's scripted flicks, dips and blink; the photograph rests at its centre, and when the setting is switched off again the drift eases back in over a second rather than jumping (`MenuBackdrop:setSteady`, pushed by UI/MenuIntro) |
| THE SPLASH | the mark fades in at its own size: no slow grow, no swell and no white flare; the chime and the beats keep their timing |
| the menu's film grain | none: no specks and no scratches (`FilmGrain`, checked every step) |
| THE COLD OPEN | the letterbox and its gate are closed and inked from the first frame, cold start included: the bars, lips and gate are all there, and nothing closes in. The nav row's hairlines and CAREER's phone dot fade up with the row like everything else. A subtitle is there whole and changes through a 0.2 s fade, its outline with it. |
| NOW SHOWING AND THE MODE CARDS | the photograph does not push; the cards and SELECT A MODE are there at once, with no slide and no type-on; the focus brackets stand in the corners with no snap, and a motif is lit or it is not. Every colour stays, the countdown's halation included |
| OUTSIDE | no dust and no dips of the bulb; the sounds stay, with their captions whole |
| THE MAP VOTE | the screen fades in over 0.2 s with everything at rest: no deal rise, no title strike, no focus snap (the brackets appear and the photo lifts at once), no mark strike, no stamp or numeral punch, no spark flicker, and no drift of the art behind the files; a shortened vote's fuse jumps. The share bars still chase, the art still cross-fades, the close still fades (0.22 s), and every cue and number stays. VoteWinner keeps its calm path |
| LIGHTS ON | the intro is one 0.4 s fade of everything at its final place and scale, with the bulb igniting over the same 0.4 s and no intro sounds; focus and press change colour only; the idle surge brightens the bar in place; the letterbox is closed from frame 0 |
| LAST TEN | no punch, tape draw or crawl, card shrink, spring, strike or push; the ticks, the Slam, the tape, the chip's flash, the lights going down (a smooth sag), the losers dimming and the winner brightening (a 0.2 s fade) all stay |
| BLEED BARS | no jolt, punch or shine; the chunk and its flash, the border, the stripe and UP stay |
| BLOOD ON THE VISOR | it appears where it lands: no push, no jolt, nothing runs down, a medkit fades it in place, and the red edge holds still instead of beating |
| CRIT & CONFIRM | no diamond and no pops; the kill tag's line is drawn whole and the tag fades where it stands; a boss stack stays where it opened and keeps counting |
| LAST LIGHT | the lockup's slab, LAST, LIGHT and the word fade in and out, with no strike, flicker, chain or punch; the brackets fade with no snap or drop, a pip fills without popping and ALL IN does not flash; the EVAC arrow fades in on its ring |
| PINGS AND MESSAGES | a mark fades in rather than popping, and goes between the thing and the ring in one step; the wheel fades in and out, and the lit plate changes fill, words and edge without growing. A mark still follows what it is on |
| LIFELINE | beacons fade in and out with no pop or breath, and go from the ring to a body in one step rather than sliding; a death fades the cross rather than collapsing it; Wally's bulb holds steady; the SAVED stamp fades in |
| SHOP FLOOR | every panel is at rest on its first frame (the page turn still plays); the shop's lamp comes up in a plain fade and then burns steady, and its film is clean; its shells, the balance and Career's fills are written at once; on a sale the tag is gone and the stamp is there, the light swells once and softly, and the gun makes no extra turn (it still turns slowly); the claim flashes still fade; SAVE FOR IT / SAVING FOR IT, SAVED FOR IT and ROSTER COMPLETE (UI.LevelUp on the 32nd gun) are words and cues only, so they are unchanged; a tier claimed in CAREER keeps its row's wash, UI.Pickup and the footer's words and loses only the ClaimPunch pop on its name and on the banner's callsign |
| THE LEDGER | the orders card's moments (LEVEL n AT ROUND END, a mark, an order's PENDING line) keep their words and their cue and lose only the 0.25 s fill flash, unlike the shop's claim flash; the card still brightens for the moment |
| NAMETAGS | no motion to remove; opacity follows distance in 0.05 steps at 10 Hz |
| A ZOMBIE THAT IS HIT | it does not flinch: chest and head stay as they are, and one that is under way when the setting goes on ends there. The blood, the sound and the hit mark still say that it landed (`InfectedPoseController`) |
| BLOOD AND MEAT | drops appear where they land, a pool and what runs down a wall at their full size, meat does not spin, and a body that leaves fades where it lies instead of sinking. The spray, the marks and the sound stay (`GoreController`) |
| INFECTED CAPTIONS | no motion to remove: a caption fades in and out as every subtitle does, and LEFT turning to BEHIND is a change of words |
| A ZOMBIE THAT CLAWS OR IS SHOVED | the arms still go up and strike, a Common's and a special's, because they say that an attack is coming; the chest does not go in after them. A shove throws nothing back but ends the claw, and the body still slides and stumbles. Chests do not lag behind the feet (`InfectedMotion`) |
| THE ESCAPE | each shot holds one still framing on one fixed lens: no lens creep in Spotted, no dust-off zoom, no hand-held sway and no rotor-wash buffet (both also stop with SCREEN SHAKE off, through `shakeAllowed()`), no float on the ride out; the anti-collision lamps hold steady, lit and casting no light; the door sitters sit still in the last shot. The letterbox is whole from the first frame for everyone; the opening's own black, the cabin light's turn to red, a pilot line's fade-out and the door sitters' outer arms folding in as they sit (a pose, not a movement), and hidden for the moment their hop back carries them in past the door's post, all stay |
| AWARD NOTE AND NAMEPLATE | no motion to remove: the award card's caption note swaps in on the detail line's fade (at once under Reduce Motion), the debrief's service tags fade in with their rows, and the menu nameplate never moves |
| THE OBJECTIVE LINE | a new line no longer drops 6 px into place: it is written at its place and fades in over `Feel.ReducedFade` (0.2 s, linear). HudController's setObjective, in every mode |
| THE CAMPAIGN CARD | the target's breathing outline, a blocked tower's pulse and the radio mast's breath and pulse hold steady; a threatened pip is steady red; a stamp goes up without its punch; RADIO's reminder swells neither the card nor the sign; the card goes under a boss's at once; a finale segment fades in over 0.2 s with no tick instead of striking. CampaignController's world effects too: the red lights hold steady, the strobes glow steady amber (steady red for the three seconds after a tower goes out), a tower being lit does not flicker, and the power line is one steady beam with no bands running down it |
| THE PAD'S GLOW | the button a player is being shown (`TouchController:point`) is filled with the accent and stays so, rather than breathing |
| USING A MEDKIT | the hands do all of it, because it says how far it is; they stop giving with every step. HEAL and USE have no motion of their own, and the ring that fills is information |
| THE BONUS | its count does not jump as it moves: the number changes where it stands. The counter still fades in and out, and its clock still turns red |

**Information is never removed.** Fills, colours, numbers, chunks, fuses and the
cues that carry meaning all stay. A UI jolt additionally needs SCREEN SHAKE on:
it is the same complaint as a camera kick, answered by the same switch.

## The screen contract

Reference px, desktop 900 tall, phone about 520. What a phone or a tablet does
differently is in *Phones and tablets*, under the table; `UI/TouchLayout` has the
numbers, and `scripts/touch_hud.py` lays a round's screen out on seven phones, four
tablets and three desktops and fails if two pieces of it meet.

| Moment | Where |
|---|---|
| Wave block | 22–106; 10–94 on a phone |
| TopStack: boss bar, spectate card, objective, Campaign's card, EVERY MAN FOR THEMSELVES' card, event, notice (phones only) | 112–215; from 100 on a phone, to 203 of 520 at most while you play and 240 while you watch, which is a boss bar over a late joiner's card and its button |
| Bonus counter | the event's banner, 300 × 31, its count in the middle, for as long as the BONUS event lasts; on a phone for 4 s at a time (as it starts, at each quarter, as it is met) and the last 10 s, as narrow as its words where the pad's buttons stand close, and never in a breather or where it would put the objective line away |
| Boss card (Top) | the band at `TopStack.top("Boss")` (112), 72 tall + a 22 line strip (56 + 18 compact), layer 13; below `Moment.ShareHeight` (860) it takes turns with the Focus band. On touch, an arrival darkens only the top edge |
| Focus moments | 0.30: wave posters, cleared card (its slab only where its top, 0.30·h − 50, is above `TopStack.bottom()` as it goes up: under about 883 with boss bar, objective and event all up; at a phone's breather the objective line has stepped aside, so only with a boss bar or a banner up), Last Light lockup (slab ≤ 140, about 116 on a 520 phone), countdown, IN THE LIGHT box |
| Countdown | 104 tall round 0.30 wherever that is clear, which is every desktop with an ordinary strip; never above `TopStack.bottom()` + 6 nor onto the crosshair at full spread or the notice's line, and smaller where the two leave it less than that. See below |
| Notice | bottom-anchored at 0.42 (`TouchLayout.NoticeY`); on a phone the last line of the strip, 22 px type, only while it is up; smaller where it has to be, and words too long for one line even at 14 take two of those in the same 28 px. A crate you opened says RESUPPLIED on the objective line, or here while a phone's break has that line away. News that comes while another line is up waits until that one has been read (1.3 s; at most three wait, none longer than 5 s: `NOTICE_WAIT` in HudController); a warning waits for nothing, and news it cut short comes back after it |
| Crosshair / kill diamond | ±53 at full spread, ±57 at the largest SIZE a player can choose (inside the 4 `TouchLayout` keeps clear of it) / ±59 |
| THE RUN rail | +64 to +120 right of centre, ±35 vertically, layer 16 — clear of the rings. Down in every state the crosshair hides for (Incapacitated, LedgeHanging, Pinned, Dead, Spectating): going down flushes the run as a takeover card does, "+$" goes back to its popups, and kills from the floor still climb the kill cue's ladder |
| Status card | as wide as its words, its top at 0.58·h − 60 (462 at 900) and never over the middle; on touch and on a phone in the interact prompt's place, which is empty then, so its words are off the pad and the countdown a dead player sees is clear of it (`TouchLayout.statusRoom`); layer 40 (Overlay), up while Incapacitated or LedgeHanging, and Dead for the first 3 s and again while somebody is bringing you back: the stencil title 0–38, line 42–66 (WAITING FOR HELP, or who is helping and the seconds they still need), warning 70–94, revive bar at 100, 8 tall; on a phone, which has 60 px there, 0–22, 22–38, 38–54 and 56, 4 tall. On a desktop its title crosses the rail's fuse and money, so the rail is down whenever the card is up |
| Kill tag | on the body; a tag that would enter [−60, +144] × ±40 around the crosshair sits left of −60 (the rail's mirror), layer 16. Boss damage stack: 34 above the latest hit point, one per body (HitConfirmed's boss); a second boss under the same fire gets an accent number of its own that drifts like any other — the same fire being a hit on the stack's own body inside the last 0.14 s (HitmarkerController's `AGGREGATE_WINDOW`), or a second body that already has its number; once the stack has counted its body's kill, the next hit on another body moves it at once; between two living bodies it stays with the first until a hit lands on the second with neither of those true, or the first's `BossStackWindow` (0.6 s) runs out |
| Rings | damage 130; waypoint 156 (caption 182) — the arrow and its caption fade out together (`Motion.FastOut`, back over `Motion.Normal`) while either reaches up into the top strip (`TopStack.bottom()`, which on a phone the ring's top does: walking straight at a light tower), or crosses the countdown's ink (`WaveController:getCountdownRect()`: as wide as the wider of its two lines and as tall as it is laid out, 104 px with room to spare, both at the 1.2 tick swell or as much of one as its place allows), about ±27° either side of straight up at every height up to about 1090 (narrower above, as the countdown climbs out of the ring's reach, and nothing past about 1260: a 4K screen at the 1.35 scale cap is 1600); inside the EVAC circle across the ground but more than `Extraction.RadiusHeight` over or under the pad (measured from the root, as the server does), no arrow, and the caption at the bottom of its ring reads EVAC  ABOVE 13m / EVAC  BELOW 18m; Lifeline beacons 206 on layer 7, for teammates off the screen; one on it has theirs over their body instead, the square's middle 34 above their head, at 35% within 64 of the crosshair (the nametags' own line), and sliding between the two in 0.15 s; either way a beacon's whole block stays between `TopStack.top("Event") + 32` and h − 116, and its caption goes inside the ring, or under the square, when clamped or out of room |
| IN THE LIGHT | the box round the countdown wherever that stands, 300 × 130 (260 × 110 compact) or what the strip, the crosshair and a phone's pad leave it (`TouchLayout.lightBox`), layer 14; the team row inside it under the number, in a full-size box only, and where there is no row the caption has the count (IN THE LIGHT 3/4); the beam from the top edge to the box's top, layer 9 |
| Pings and messages | over the thing, or over the speaker's nametag; off the screen on LIFELINE's own ring, held between the strip and the captions. The beacons, the waypoint's arrow with its caption and the countdown are given their places first, then messages, then marks, newest first: a step aside, then without its words, then not at all. A slide that would cross one of the first three is a jump. Never on the strip. At 35% within 64 px of the crosshair once it has been up a second, like a nametag |
| Message wheel | eight plates round the middle, 168 across and 110 up; on touch as far left as keeps it 12 clear of the pad. Over everything but the menus while PING is held; the prompt steps aside for it, but the words of a hold that is running stay, and the wheel moves up to stand 12 over them; a phone has no room for both, and there they go too. While the next line is not ready (ten seconds between two) the plates stand at 40%, none lights, and the middle counts: NEXT LINE IN 7 SECONDS. At the end of the count they come up where they are |
| Interact prompt | 460 × 46 centred at 0.63, a second line 14 px tall under the first when something would be dropped; under a thumb 56 tall, as wide as its words, 12 clear of the pad and the left column border to border, and on a phone from 0.5 + 59 px down. A medkit on yourself reads HEALING YOURSELF and is not a button: nothing is held |
| Ability placement | two lines over the crosshair at 0.42; on touch and on every phone a 320 × 56 bar in the prompt's place, which steps aside for it, with the X at its left end on touch. Not for a hold: a revive keeps the prompt, and the bar is right under it on a tablet (`TouchLayout.underPrompt`) and waits on a phone |
| Tips | one card (`UI/LessonController`), as wide as its words and 66 to 108 tall, its top 78 under the prompt's (617 at 900), in the middle or as far from it as keeps it off the pad: over the captions, and where PICK A LOADOUT stood. On a phone on the left, under the orders card and the clue card, and no further across than that picker. 46 lower on a tablet while YOU ARE DOWN has the prompt's place. In and out in 0.2 s, 22 px of travel and a fade, the fade alone under Reduce Motion; done, its key turns bright with a tick for 0.9 s. Away, with what is left of its time to come, while a panel, the menu, a film, the wheel, a placement, a wave's card or anything else on the Focus or the Top lane is up. Layer 11, which it shares with the wave poster: they are never up together |
| TONIGHT'S JOB | in the place of REQUISITIONS at the ready gate, once: up to 800 wide, under the big number (from 328 at 900), beside the pad on a tablet; on a phone over the middle, with the seconds in its foot. No scrim, as that page has none there |
| HOW TO PLAY | a panel up to 1040 wide, one layer over SETTINGS, which stays up under it |
| Personal lines | "+$" 0.565 (outside a run only), or on a phone left of the crosshair, its right edge 64 from the middle and 40 to 26 under it; from the floor 104 lower on a tall screen without touch, up to just under the status card and not through it; SAVED BY credit 0.58; SAVED stamp 0.63. The old 0.62 streak label is gone, and with it the streak/prompt collision |
| Orders card | top-left, inside its own 208 × 135 card on the Hud layer, its header alone (42 tall) on a phone, where the rows come back for a moment if there is room over the health bars and the moment is said across the header (ORDER DONE · +350 XP ◈ 50 PENDING) if there is not; one moment at a time, 3.0 s each (`Ledger.MomentSeconds`), a queue of 3 counting the one on screen (`Ledger.MomentQueue`), one cue per batch on its most important moment (level TubeStrike > mark Stamp > order Pickup) and never two within `Ledger.CueGap` (1.0 s); dropped while a covering screen (`UI/Covering`) or the main menu is up, and cut if one opens; held, queue intact, while a wave poster, cleared card or the Last Light lockup holds Focus (`goingAt("Focus", Wave)`), so its cue never lands on theirs; the words AT ROUND END / PENDING mark everything unbanked |
| CAREER | claims celebrate inside the panel: the claimed tier row's wash (`ShopFx.ClaimFlash`) and name pop, the banner callsign's pop when the claim put it on, and a footer message for 3.2 s (TIER 07 · FIELD MEDIC — NOW WORN, or — CLAIMED · PICK TO WEAR over an earned title; 12 DAY STREAK · $1,200 ◈ 28 BANKED); AwardController shows no TIER or STREAK card while CAREER is open; over a live round the banner's pending segment (AccentDim) and words (TextDim) say PENDING / AT ROUND END |
| Clue counter | under the orders card, the same width, 68 tall: the count and two lines. On a phone too small for that the lines go first, and a refusal takes the count's line as well while it is up |
| Ability cards | over the health bars at the foot of the left column (216 up on a desktop), 138 × 56 each; not drawn on touch, where the pad's own button is the readout |
| Kill feed | top right beside the pause button, 380 wide, 7 rows (4 on touch); beside a boss bar, or on a phone, as wide as the middle of the screen leaves it, and as deep as the pad's top row does |
| Nametags | world space (BillboardGui in PlayerGui, AlwaysOnTop off, LightInfluence 0, 200 × 34 reference px under one UIScale of max(factor, `Nametag.MinText` / Tiny)); calm (Prep/Breather/Over) full tag to 90 studs fading from 70; Active chip + name to 50 fading from 35, held at 35% when the tag's own point is within 64 reference px of centre; in every phase out over 3 ticks, and back, while it would be drawn behind the wave block or anything under it (`TopStack.coversBillboard`; a turret's bar does the same over 4 of its own ticks, a fifth of a second); hidden while the teammate is Incapacitated/LedgeHanging/Pinned/Dead/Spectating, within 4 studs, or while `HudController:isVisible()` is false; every tag down at once, with no Roblox name in its place, while a cutscene or the end-of-round card has the screen (`NametagController:setCinematic`, OverlayController's cinematic switch), and decided afresh on the next tick when neither does; NAMETAGS FULL/COMPACT/OFF in Settings |
| Award card | at the top in the middle, 340 wide, its foot at 120 with its border, 8 above the letters of the outcome, which run under it on a tablet and, for HELD THE LINE, on a computer; a card with two rows under the headline is 18 taller, and grows up; on a phone it docks right at `AwardFx.DockY`; one note in the caption row (desktop only), swapped in at `detailAt` on `AwardFx.DetailFade`; at most 30 characters while the LEVEL chip is on the card and 56 without, and never wider than the row (a form too wide steps down to its shorter one); a phone puts NEW TITLE / NEW MARK(S) on the detail line instead; PROMOTED · <GRADE> is shortened, then dropped, before it could push the Scrip off; timing unchanged (gone by `LeaveBy`, 7.7 s); Pass and Login cards are not shown while CAREER is open, which celebrates the claim in place |
| Debrief rows | each row's service tag (`ServiceTag.Height` 18) sits before the name, set once when the rows fill (the level brought into the round, never live on the poster) and faded in with its row; nobody who has left gets one; payout line 2 is `BALANCE $X · ` + GoalBook's purchase line, at most 50 characters on a phone |
| Menu nameplate | top right, right edge at `1 − COLUMN_X`, 460 × 56 at y 44 (`UITheme.Nameplate`); one 26-px row (chip + wallet) below 800 reference px tall (where the letterbox's top bar is under 102), centred in that bar, or where LobbyClock's chip would leave the name row under 100 px; otherwise the name row starts half the chip's width plus 8 right of centre (103 px today) and the name truncates there; no motion. The chip's place comes from `LobbyClock.getRect()`: 190 × 46, top centre at y 14, or down at the 5% title-safe line on a television (`UI/SafeArea`) |
| Menu letterbox | top bar from 0 to 0.13·h − 2 (115 at 900, 60.4 at 480); bottom bar from navTop (h − 120) to the foot, both under the content layer; lips 36 deep on the bars' inner edges (0.45 → clear); the gate's L-marks 18 × 2, 28 inside the picture's corners, desktop and tablet only; the kicker centred in the top bar on the title's column, clear of Roblox's left buttons (`SafeArea`), hidden on a phone; PLAY 0.34 W × 128 (0.44 W × 64 on a phone), its word hung by its middle 50 down (30) at TextSize 100 (80); its strapline, not on a phone, stops 20 short of PLAY's right edge and steps down from 17 to 12 to fit the name of whoever has invited the player, or picked a mode before them, then ends in an ellipsis rather than leaving PLAY. On a phone the word itself says so (PLAY · INVITE, PLAY · ANA IS IN) and steps down from 80 for a long name, never under 22. |
| Menu layers | FL_MainMenu goes to the true edges of the glass (`SafeArea.inner`): the photograph, the letterbox, the grain and the grounds of the results poster and HOLD ON reach them. Every word and button hangs from a frame over the device-safe area, and every number here is measured in that |
| NOW SHOWING sheet | right edge at `1 − COLUMN_X`; 0.28 W wide, 300 to 440 and never over 0.31 W (0.30 W on a phone); from 24 under the top bar (8 on a phone) to 6 above navTop, never taller than 1.6 × its width and centred in the band when it would be: 440 × 635 at 1600 × 900, 300 × 320 on an iPhone 14. From the top: header, picture (2.2:1), name, optional rows, pips; from the foot: caption, number, and on a tall sheet three lines kept for the server's message. STARRING, the loot room, the finale and the blurb claim what is left, in that order. STARRING never loses its count of the others: one name too long for the line gives up its end, not the `+7` after it. The words are asked for in the lobby's mode (`MapDossier.map(id, mode)`), so Crossroads has no loot room line on a Campaign lobby, where that room stays shut. On a short sheet (every phone) a message takes the caption's line, or the room left of the digits when it is longer, and LAST TEN's tape then hangs over the digits |
| Mode page | the cards share 0.50 W from `COLUMN_X`, 20 apart (0.012 W on a phone), at most 320 × 380, from 12 under the heading row to 10 above navTop. The heading row (BACK, SELECT A MODE, PARTY, JOIN CODE, SERVERS) is 40 tall at the top of PLAY's band; on a phone it is 56 and stands where the title did, and the title goes. On a touch screen its buttons are pressed 56 tall whatever is drawn. PARTY is lit for as long as an invitation waits behind it. A name in a card's corner (ANA IS IN) is cut short where the card has no room for it, about 17 letters on an iPhone 14 |
| Menu subtitle | one centred line, its middle 36 above navTop, between `COLUMN_X` and 24 short of the sheet. Rules and orders take turns, typed on at 45 characters a second and held 8 s; the first comes 1.9 s after the lights. Root page only, gone at 10 s or less on the lobby clock, under the vote, on a phone, and where PLAY leaves it under 52. A caption whose sound was cut off by the vote, HOLD ON or a turn of the page does not come back; the next line does |
| Nav row | seven cells 56 tall between hairlines, each word centred in its cell with its underline 2 under it. On a phone the sub-line is gone and the word stands in the middle of the cell, the hairlines are 44 tall, and CAREER's dot stands 3 off the word's top right corner |
| Lobby clock's chip | ONE COUNTDOWN: never up with the sheet's number or the vote's seconds. It steps aside for those, and while it is up they are put away (UI/MenuTonight, `MapVoteController`), because a panel does not hide what is behind it. `LobbyClock.follow(posterUp, voteUp)`, called by MainMenuController whenever its own visibility changes and ten times a second, masks it on the root page, the mode page, under the vote and under HOLD ON (where there is no countdown at all: the clock is this server's, and the player is leaving it); it comes back over any full panel and with the results poster, whose outcome stops 8 short of it on a phone. It steps aside for the award card too, which rests in the same place on anything but a phone (`AwardController:isAtTop`): a Classic win starts the clock at once, and the chip used to stand across the XP and the LEVEL for as long as the card was up. It goes on counting while masked, so LAST TEN is right when it returns |
| The posters on a tall screen | a phone held upright, half a tablet's window, a window of 640 × 640 and up: under 860 reference px wide they have a third plan (`NARROW` in UI/ResultsReveal, `SLENDER` in UI/TeamPoster). The headline is cut down to the width, the money has a line of its own under the facts, DAMAGE TAKEN goes (and HEADSHOTS and the badges under 560), a team's cards stand two abreast, and the card with the XP comes up over the foot instead of under Roblox's buttons. The lobby's clock moves right of the middle there (`chipShift`). When the phone is turned under a poster its money lines and its word are written again for the other plan |
| A cleared wave's line on a phone | the XP goes from it once the money has four figures. The level's card counts it anyway |
| IN YOUR INVENTORY | 4 seconds, not 6, on every device |
| FL_MapVote | measures its own AbsoluteSize over the factor (`SafeArea.usable`). That is the device-safe area, so a notch is already left out. Nothing goes above max(66, Roblox's top bar + 6), HIDE included: it shares the TOP footer, or the foot of the side column, with MAIN MENU, and they split a phone's column evenly. The board is not yet inside a console's 5% title-safe margin on the left, right and bottom (an open item). It is laid out again on a resize, a SafeArea change or an input-scheme change (UI/VoteBoardLayout): four maps at 1080p are SIDE 2x2, three are TOP 1x3. The seconds beside the fuse are the lobby's while LobbyClock runs and ends within three seconds of the vote, and through the result's hold (ONE COUNTDOWN); where the round waits for the second vote as well they are the vote's own; the vote ticks its own last five only after a round. The winner's 1.06 grows into the GrowRoom left round the block. B and Backspace hide the vote only when no panel is over it and Roblox's own menu is shut (`UI/WayBack`: a press is for the screen on top and no other). A controller lands on the player's pick, else on the first file, and never while a panel is over the vote: it lands as the panel goes |
| FL_Difficulty | the same measure, `DifficultyPage`'s `plan`: four sheets in a row from 760 reference px of width up, two by two under that (a phone held upright, half an iPad). A sheet is at most 320 wide and twice as tall as wide. On a phone held sideways the title stands in the row of Roblox's own bar, between its buttons and HIDE, and the fuse starts under them; everywhere else the header starts where the map vote's does. HIDE is at the end of the title's row, or over it where the row is too narrow. Comes up AFTER_MAP seconds after the map's answer, over it, and sends that page away once its own ground is solid |
| Panels, hotbar, ammo, wallet, boss bar | animate only inside their own rectangles; boss-kill shards stay within 60 px under the bar; a survivor panel's jolt is at most 6 px either side of its slot |

### Phones and tablets

A phone draws at the 0.75 floor and has 480 to 590 reference px of height; a
tablet has the 900 a desktop has, and a thumb on it. So there are two questions,
and `UI/TouchLayout` answers both: `short` (under `Moment.CompactHeight`, whatever
is driving) makes pieces smaller, and `touch` (InputController's scheme) keeps
them off Roblox's thumbstick and the pad. A phone with a controller clipped to it
is short and not touch. Both are asked again on every resize and every change of
input, so a pad paired to a tablet in the middle of a round moves everything at
once, and back.

| Piece | Phone (844 × 390: 1000 × 520 of ours) | Tablet (1080 × 810: 1200 × 900) |
|---|---|---|
| Left column, from the top | orders header 83–125, clue card 131–199, four health bars 246–388, the resting thumbstick from 396 | orders card 92–227, clue card 233–301, four health bars 507–685, the thumbstick from 693 |
| Health bars | yours 40 tall at the foot of the stack, teammates' 28 | all 40 |
| Pad | from 168 up: two rows of four, 320 × 160, and the abilities' row over them, clear of the pause button | from 194 up, the same, with PING at the inside end of the abilities' row |
| Kill feed | 3 rows with an ability button up, 4 without, 294 wide | 4 rows, 380 wide |
| Objective line | steps aside while the countdown or a card has the middle of the screen, and while a taller strip has no room for it; back the moment there is | always there |
| Balance | inside the ammo panel, bottom left, under the magazine's number, 14 px | over the ammo panel |
| PICK A LOADOUT (the first 14 s) | on the left, 83 down to the health bars at most, 22–441: over the orders header and the clue card, and drawn solid there | under the prompt, 611–772, between the left column and the pad |
| Smallest type read in a fight | `TextSize.Small` (14, ten and a half points) | the same |

The health bars win: the cards above them give way, and they never do.

**The countdown** is placed by `TouchLayout.countdown(height, TopStack.bottom(),
armed)` every time the strip moves. At 0.30 while that clears the strip; pushed
down by a tall one; and with less room than its type needs, laid out to the room:
the gap between its lines goes, then the number shrinks (to 40 at the least), then
the caption goes, and then the number is not drawn at all. What the strip has
pushed out the wave block's own line says instead: NEXT WAVE IN 10, or in the
finale, whose clock is the same one, GET IN THE LIGHT 3/4. A tick's punch is as
large as the room allows. Watching a teammate there is no crosshair, and it may
come down to the middle of the screen, where the card of somebody dead starts.

**The strip on a phone** has to end above the crosshair at full spread, and a line
that hangs as low as the pad's upper row has to be narrow enough to pass it
(`TouchLayout.stripFloor`, asked through `TopStack.fits`). A boss bar and
Campaign's card always stay. The objective line gives way first; an event's banner
drops to its name where the whole of it would reach the pad, and waits while a
notice is up under a boss bar; the bonus's counter gives way to the objective line
and to the countdown as well, being the one thing up here nobody has to do. A piece
wide enough to reach Roblox's own buttons starts under them, which only Campaign's
short block hangs anything high enough to need.

**An ability is said once.** On touch AbilityController draws no cards; the pad's
button has the picture, the seconds left over a picture gone dark, and a lit ring
while its placement is open, all from `AbilityController:getReadout(slot)`, so the
button and the card a controller brings back count the same clock.

**PICK A LOADOUT** (`TouchLayout.loadout`) comes up over a round that is getting
ready, and is never on the pad, the prompt, the crosshair or the seconds to the
start: nobody can use or read what it is on. A computer and a tablet have room for
it under the prompt's place and over two lines of subtitles. A phone has none
there, so it goes up on the left, from under the strip down to the health bars and
across to the crosshair, and moves with both. The cards come first: with less room
the line under them goes, then the heading. Under a thumb a card and EDIT are never
less than 44 points either way. It does not come up at all for somebody whose three
loadouts are the same, as everybody's are to begin with. REQUISITIONS, which opens
after it, is over the middle of the screen, so the seconds are in its foot beside
READY. It has no scrim then, and its plate does not fade toward the foot as a panel's
does over one: on a phone that is where the hotbar is.

To change any of it: the numbers are in `UI/TouchLayout`, and
`python3 -I scripts/touch_hud.py` says what then meets what. It copies that module and
`UI/TopStack` whole, and what each controller does with them, and pins all of it, so a
change there has to be made in both.
`python3.12 -I scripts/touch_hud.py --sheet hud.png` draws the phones and tablets.

**One writer each.** The sheet: every place, size and Visible in it is
MenuTonight's; its words and their colours are MainMenuController's; the number's
punch and the tape are LastTen's, and MenuTonight only says where the tape hangs.
A mode card: the button and the tag's words are MainMenuController's, everything
on the face is ModeCards'. The photograph's only writer is still MenuBackdrop:
MenuOutside asks it for a dip (`blink`). The rest of the menu and the vote, by
name, is in the last section, *Who writes what on the menu and the vote*.

Personal stamps never queue: the newest replaces the current one. The menus run
on the results clock — reveal beats, then badges, then the award card
(`MainMenuController:awardDelay`), then the vote at 8 s. After a team's Campaign there is
no vote, and the award card comes up at the foot of the screen instead of the top.

The debrief (UI/ResultsReveal) jumps to its last frame on a click, a tap, Enter,
Space, A or B, but not in a poster's first `SKIP_GRACE` (0.35 s): a press that
early is one the fight left over, not an answer to a poster nobody has seen yet.
A skip puts PLAY AGAIN and RETURN up at once and leaves them dead (TextButton
`Active` false) for `SKIP_HOLD` (0.25 s), so a masher's next press cannot land
on one; a pad's focus is handed to PLAY AGAIN only after that hold and once the
A or B that skipped is let go.

Layers added to `UITheme.DisplayOrder`:

| Order | Layer |
|---|---|
| 6 | **Callouts** — teammates' marks and messages, under the beacons they keep off |
| 7 | **Lifeline** — beacons and SAVED stamps, under the HUD and the poster |
| 9 | **LightBeam** — the Last Light beam, light on the scene rather than a readout |
| 10 / 11 / 12 | Hud / wave poster and tips (Hud + 1) / touch pad (Hud + 2) |
| 13 | **Marquee** — the boss card |
| 14 | **LastLight** — IN THE LIGHT brackets and team row |
| 15 / 16 | Crosshair / Hitmarker (THE RUN rail, the kill diamond and tag, the boss stack) |
| 45 | **Wheel** — the message wheel, over the card that says YOU ARE DOWN |

## The edges of the glass

A phone with a notch draws the world to the edges of its glass and keeps every
ScreenGui inside the device's safe area, on an iPhone 14 held sideways 47 points
in from each end. Words and buttons belong in there; a tint, a scrim, a fade or
a letterbox bar that stops there leaves the world bright in a strip down each
side. Which call to make follows from what is on the screen. **Something fills
the picture behind words or buttons** (a panel's scrim, a poster's band, the
film's bars): `SafeArea.cover(piece)` on that one piece, with `sides` for a band
that only runs left to right. Reach for this one first: the screen itself stays
where it was, so a layout measured from it, and a mark placed from
`WorldToViewportPoint`, are still right. `Widgets.scrim` and `Widgets.panel`
have made the call already. The piece has to be on its screen and at its `Size`
by then; asked sooner, `cover` leaves it alone and says so in the output, on
every screen, because on one with no notch nothing else would show it. **Nothing
on it is read or pressed** (the dread, the vignette, blood, a fade):
`SafeArea.bleed(gui)`, after `IgnoreGuiInset`, and the whole screen goes. **A
picture with a whole menu on it**: `SafeArea.inner(gui)` takes the screen to the
glass and hands back the safe frame the menu lives in; nothing that follows the
world may hang from it. A screen that sizes its own bars adds
`SafeArea.edges()`. Words on nothing (the HUD, the crosshair, the touch pad)
make none of these calls.

With no notch every margin is 0, and nothing moves by a pixel. Worked through,
left to right, in real px:

| Screen | Its margins | A scrim | What is read (`inner`) |
|---|---|---|---|
| iPhone 14 held sideways, 844 × 390, factor 0.75 | 47 at each end | −1 to 845; it was 47 to 797 | 47 to 797 |
| A phone with its camera at one end, 915 × 412, factor 0.75 | 36 on the left | −1.5 to 915 | 36 to 915 |
| The same phone turned over: the viewport is 879 × 412 both ways, so `changed` listens for the turn | 36 on the right | 0 to 916.5 | 0 to 879 |
| iPad (9th generation), 1080 × 810, factor 0.9 | none | 0 to 1080, as it was | 0 to 1080 |
| A window on a desktop, 1100 × 620, factor 0.75 | none | 0 to 1100, as it was | 0 to 1100 |
| A television, 1920 × 1080, factor 1.2 | none | 0 to 1920, as it was | 0 to 1920 |

A television's 5% title-safe margin is another thing: `read()` gives it, for
words, and it holds no scrim back.

`scripts/screen_edges.py` lists every ScreenGui as decoration, a backdrop or
words, and fails on one that is not listed, on anything as big as its screen
that stops at the notch, on a word or a button that goes past it, and on a
`cover` that comes too early, leaves out a side or is undone later. It reads the
code and does not run it: `--table` prints the list, and after it the sizes the
script could not follow to a screen.

## Sounds

Thirteen cues: **TubeStrike, PullChain, Stamp, Slam, CountTick, ClockTick,
ClockTickFinal, LevelUp, BossBarCrack, BossArrive, TeammateDown, Saved,
InLight.** All but BossBarCrack and InLight have recordings of their own. Those
two, and what stands behind the others where Roblox refuses a recording, borrow
samples the bank already has, each on a pitch band clear of every other cue on
that sample. `UiSound.play(definition, pitchScale?,
pitchAlpha?)` takes two optional pitch arguments: `pitchAlpha` picks a point in
the band (CountUp climbs it, and so does the Last Light chain), `pitchScale`
multiplies the result (THE RUN's kill ladder). Omit both and it is the call it
always was. A laddered pitch has to stay clear of every other band on its
sample too; nothing checks this automatically.

## Before you add an effect

- Read theme tables through a top-level alias — `local RUN = UITheme.KillRun` —
  so audit check 3b checks every key you read. No literal colours, and no new
  ones: Color, Stripe, the Hitmarker golds and the survivor colours (both sets)
  are the set. A survivor's colour is asked of `UI/Identity` or HudController,
  never of `UITheme`: only they know whose it is and which set the player picked.
- New features go in **new modules**. MainMenuController and HudController are
  near Luau's local limit; the audit warns at 165 and fails at 185.
- A panel built with the shutter door (`Widgets.panel(..., { door = "shutter" })`)
  covers its body at the panel's ZIndex + 5: nothing on that panel may set a
  ZIndex of 6 or more.
- A new ScreenGui sets `ResetOnSpawn = false` and `IgnoreGuiInset = true`, takes
  its DisplayOrder from UITheme, draws inside a ScaleLayer, and is never `Active`
  across the full screen. It has a line in `scripts/screen_edges.py`, and
  whatever on it fills the picture goes to the edges of the glass (above).
- One RenderStepped per controller. Pools are built at init; nothing is created
  per kill, hit or event. Write a property only when its value changes.
- Every effect has a Reduce Motion branch through `UiMotion.isReduced()`, and any
  jolt goes through `UiMotion.Shake` (or checks `shakeAllowed()`).
- Common kills stay flat. Escalate only for what earned it.
- Text never renders below 9 real px: `TextSize.Tiny` at the 0.75 floor.
- Optional controllers are called through a guard, or the file's
  `callController` — and audit check 36 fails a call to a method nobody wrote.

## Who writes what on the menu and the vote

Two writers of one property fight, and the picture flickers between their answers.
So each property here has one, and anything else asks it.

### The menu (`FL_MainMenu`)

| Property | Its one writer | Who else asks, and how |
|---|---|---|
| the screen's `Enabled`; the menu's, the poster's and HOLD ON's `Visible` | `MainMenuController.refreshVisibility` | none |
| the blur behind the menu, `Size` and `Enabled` | `MainMenuController.update` | none |
| the photograph's `ImageColor3` and `Position`, the dim over it, the vignettes | MenuBackdrop | MenuIntro, LastTen, MenuFeel and MenuOutside call its methods (`hold`, `strike`, `ignite`, `powerDown`, `blink`, `setSteady`) |
| the letterbox's bars and lips, the gate's marks | MenuCinema (`layout`, `step`) | MenuIntro sets only `handle.intro.bars` and `.gate` |
| the film grain, on the menu and on the vote | the FilmGrain instance | its owner calls `step` and `setActive` |
| the subtitle under PLAY, all of it | MenuCinema | `layoutColumns` passes its room through `placeSubtitle` |
| the kicker's fade and type-on, FADING's fade and slam, the title rule's length | MenuIntro | none |
| the kicker's place and `Visible`; FADING's, LIGHT's and the rule's place and size | `layoutColumns` | none |
| FADING, LIGHT and the rule `Visible` (gone on a phone's mode page) | `setPage` and `layoutColumns`, with the same test | none |
| LIGHT's fade, the glow round it, the rule's fade | `updateFlicker` | none |
| PLAY's place and size, its strapline's place, size and `Visible` | `layoutColumns` | none |
| PLAY's colours and fades, the scale of its face, its bar, rule, brackets and surge | MenuFeel | the strapline's colour through `playFeel:setLineColor` |
| PLAY's word and the strapline's words; the `TextSize` of both | `refreshPlayLine`; `state.fitPlayLine` | `layoutColumns` sets the word's for the screen, then has both fitted |
| a nav cell's rise, its label's colours and fades, its underline's size and fade | MenuFeel | none |
| the nav row's places and sizes | `layoutColumns`, `buildNav` | none |
| the nav rule's and hairlines' fade; the fade of CAREER's dot | MenuIntro | none |
| the CAREER line's words; its dot's `Visible` | `refreshCareerLine` | `layoutColumns` calls it last |
| every place, size, font and `Visible` on tonight's sheet | MenuTonight | none |
| the sheet's big number and its colour | `refreshLobby`, `updateCountdown` | none |
| that number's punch; the tape's size, `Visible` and crawl | LastTen | MenuTonight writes where the tape hangs |
| the sheet's other words | `refreshLobby`, `refreshMapLine`, `setMessage` | MenuTonight reads the message |
| the sheet's picture, header, name, blurb, STARRING, pips, claws | MenuTonight | MenuIntro sets only `handle.intro.art` |
| a mode card's button: place, size, `NextSelection*` | `layoutColumns` | `setPage` writes `Visible` and the nav row's way up |
| everything on a mode card's face | ModeCards | `refreshEntries` hands it the tag's words and colour (`say`), and calls `setCurrent` |
| the heading row's places, sizes and words; its `Visible` | `layoutColumns`; `setPage` | none |
| the heading buttons' edges and label colours | `buildModes` | `refreshPlayLine` lights PARTY through `state.heading.invited` |
| where a controller lands on the menu and the results | `MainMenuController.refreshVisibility`, never under a full panel, the vote or HOLD ON | every panel calls `reassertSuppression` as it closes, which asks again |
| SELECT A MODE's type-on | ModeCards | none |
| everything in the nameplate | MenuNameplate | `layoutColumns` calls `layout` |
| the lobby clock's chip, all of it | LobbyClock | LastTen drives `update`; MainMenuController calls `set` and `follow` |
| the numbers, cards and stamp of a team's Campaign | TeamPoster | ResultsReveal hands it who and what (`fill`) and the time (`apply`) |
| everything else on the results poster but its words | ResultsReveal | MainMenuController writes the words, then calls `play` |

### The vote (`FL_MapVote`)

| Property | Its one writer | Who else asks, and how |
|---|---|---|
| the screen's `Enabled` | `MapVoteController.setVisible` | none |
| the ground, both backdrops, the vignette and scrims, the close cover | MapVoteController | none |
| the kicker, turnout, hint, dossier, fuse, seconds, DECIDED | MapVoteController | none |
| the title's words | MapVoteController | VoteWinner writes `NEXT: <MAP>` as it lands |
| the title's slam; the winner's tape | VoteWinner | MapVoteController calls `placeTape` after laying out again |
| a file's place and size | `VoteCaseFile.place` | MapVoteController calls it |
| a file's own scale | VoteWinner | none |
| what is on a file: the deal, cover, edge, name, brackets, tally, numeral, share bar, key, PLAYED LAST | VoteCaseFile | none |
| the photo's `ImageColor3` | VoteCaseFile until `resolve`, VoteWinner after it | MapVoteController calls `VoteCaseFile.resolve` on every file before the winner's |
| the photo's `Position` and push | VoteWinner | `VoteCaseFile.fill` puts both back before a vote, never during one |
| the YOUR PICK stamp | VoteCaseFile until `resolve`, then VoteWinner (`YOU PICKED IT`) | none |
| the NEXT stamp's `Visible` and scale | VoteWinner | VoteCaseFile builds it hidden and hides it in `reset` |
| `NextSelection*` on the files and the footer | `MapVoteController.relayout` | none |
| where a controller lands on the vote | `MapVoteController`'s `landPad`, never under a full panel | none |

### How hard is tonight (`FL_Difficulty`)

| Property | Its one writer | Who else asks, and how |
|---|---|---|
| the screen's `Enabled` | `DifficultyPage`'s `setVisible` | none |
| the ground, the lamplight, the kicker, title, tape, fuse, seconds, the line under the sheets, HIDE, the close cover | DifficultyPage | none |
| a sheet's place and size | `DifficultyCard.place` | DifficultyPage calls it |
| everything on a sheet, its face's scale and place included | DifficultyCard | DifficultyPage says who voted, what is picked, what has the focus and who won |
| `NextSelection*` on the sheets and HIDE | `DifficultyPage`'s `linkSelection` | none |
| where a controller lands | `DifficultyPage`'s `landPad`: this player's pick, else MEDIUM; never under a full panel | none |
