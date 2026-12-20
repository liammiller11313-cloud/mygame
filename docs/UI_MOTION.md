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
| `src/client/UI/LastLightController.lua` | LAST LIGHT's IN THE LIGHT box, beam and team row, from the server's `Attributes.Player.InLight`; the lockup is in WaveFx, the chain and fuse in WaveTubes |
| `src/client/UI/LifelineController.lua`, `LifelineBeacon.lua`, `LifelineStamp.lua`, `LifelineSaves.lua` | LIFELINE: off-screen beacons for teammates in trouble and for Wally, and the SAVED stamp |
| `src/client/UI/ResultsReveal.lua` | THE DEBRIEF: the results poster's beats, light, badges and phone layout — stepped by MainMenuController |
| `src/client/UI/LevelStamp.lua` | LEVEL UP's stamp — stepped by AwardController |
| `src/client/UI/MenuIntro.lua`, `MenuFeel.lua` | LIGHTS ON: the title switching on (held while the splash's black lifts and while the map vote's card is up), and the focus, press and pull-chain of PLAY and the nav row (drawn on a face inside each button, so the hit rect never moves) — stepped by MainMenuController |
| `src/client/UI/LastTen.lua`, `VoteWinner.lua` | LAST TEN: the lobby clock's last ten seconds and the lights going out on zero (a silent zero, lights left up, under the map vote's card) — stepped by MainMenuController, which drives the chip (UI/LobbyClock) through it; the map vote's winner beat — stepped by MapVoteController |
| `src/client/UI/SafeArea.lua` | the screen's insets in reference px (the top bar, a notch) and the 5% title-safe margin on a television, with a `changed` signal; what the menu's chip and the overhaul's frame keep clear of |
| `src/client/UI/MapDossier.lua` | each map's and mode's case-file lines (the objective, the finale, the loot, the picture and the backdrop), read from the configs rather than typed twice |
| `src/client/UI/FilmGrain.lua` | the menu's film: specks and the odd scratch over the picture, re-rolled at 12 fps by whoever owns it, written only on change, half the specks on a phone and nothing at all under Reduce Motion |
| `src/client/UI/Widgets.lua` (`panel`) | every modal panel rises in when its ScreenGui is enabled; `opts.door = "shutter"` gives the shop its roller door |
| `src/client/UI/ShopFloor.lua` | SHOP FLOOR: the shop's stat bars, OWNED chip and balance roll, and Career's fills, streak pips and claim landings (`RowBank`, `Pop`) — called by ShopController, CareerController and UI/ServiceRecord |
| `src/client/UI/ServiceRecord.lua` | the SERVICE RECORD view in CAREER's right column: eight ladder bars filled from empty (`ShopFloor.fillIn`, `ShopFx.CareerStagger` apart) whenever it comes on screen — drawn by CareerController |
| `UITheme.Feel` … `UITheme.ShopFx` | every number, one table per feature |
| `AudioConfig.UI`, "THE MOTION PASS: STAND-INS" | the thirteen new cues |
| `docs/AUDIO_NEEDED.md`, "UI motion pass" | the real samples those cues want |

## The signature: everything that switches on strikes

The game is called Fading Light, and its title already has a motion: a
fluorescent tube that will not quite catch. So anything that switches on does
exactly that — **on .04, off .05, on .03, off .06, on** — with a dry
`UI.TubeStrike` tick on each on-edge. The wave pips are a row of tubes and a
cleared wave's spark lights the next one; the boss bar strikes on; the wave-15
lockup is the menu's FADING / LIGHT logo; the title powers up with two flicks;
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

Everything else stays in the house style: stencil stamps, hazard tape, square
frames, three colours, red only for danger, no images. There are no glints on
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
112–215. `Moment.CompactHeight` (620) is a different line, where things are drawn at
their phone sizes: every compact screen shares, and between 620 and 860 the card
shares at its desktop size.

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
| WaveController, through UI/WaveFx (wave start / cleared) | `"Focus"`, Wave, `WaveFx.StartTotal` / hold + `Motion.FastOut`, `cut`; the countdown `occupy`s Focus; a viewer on the infected side of a Versus round (`Attributes.Player.VersusRole` Infected while `Attributes.Game.Mode` is Versus) gets the cleared card with no tally and no verdict (WAVE N, CLEARED and the spark into the tube only); everyone else's tally reads kills, money, then `+N XP` (the wave's `ProgressionConfig.fieldXp` share plus `Xp.WaveReached`, in TextSecondary because it is not banked, counted silently, shown exactly when the kills are), then the verdict |
| MarqueeController (boss card) | `"Top"`, Boss, `Hold` (+ `RareExtra` for a Harbinger, or `PackHold` for a re-card) + 0.4, `waitFor = {"Focus"}`, `maxWait = Marquee.MaxWait`; `extend` when a late ×N lands. Asks for nothing at all when the local player's `Attributes.Player.VersusRole` is Infected while `Attributes.Game.Mode` is Versus (the role outlives a match, so the mode is asked first) |
| OrdersController | no ticket: `goingAt("Focus", Wave)` holds its moment queue while a wave poster, cleared card or the Last Light lockup is up, and the held moment goes up, words and cue together, the frame the card is done; a covering panel still drops the queue |
| BossBarController | no ticket: `busy("Top")`, `pending("Top")` and `goingAt("Focus", LastLight)` — it claims its slot dark, waits at least 0.1 s (so a card requested a few frames after the bar still holds it) and at most `UITheme.BossBreak.IntroMaxWait` (2.5 s) under a card that is up, and strikes on as the card leaves. The Last Light lockup, and a card queued behind a poster or the lockup, hold it dark and start that wait over; `Marquee.MaxWait + IntroMaxWait` (5.5 s) is the ceiling. The two never call each other |
| LastLightController (IN THE LIGHT) | no ticket: it frames the countdown, which already holds Focus (`WaveController:isCountdownShown`), and asks only `isCompact()` for its phone layout |
| WaypointController (the arrow) | no ticket: every frame it draws, it asks `WaveController:getCountdownRect()` and fades the arrow and its caption while either crosses the countdown's ink, or reaches up into the top strip (`TopStack.bottom()`: the round clock and the cards under it) |
| CampaignController (the Campaign card) | no ticket: every frame it is up, it asks `WaveController:getCountdownInk()` (the countdown's printed lines at the size each second's punch kicks them to) and hides the card `CARD.CoverIn` (0.12 s) after the ink first crosses it, showing it again `CARD.CoverOut` (0.3 s) after it last did. A card that has only just come on screen (for its first `CARD.CoverIn`, since the countdown it came on with may be a frame behind it) takes the answer at once, and a stamp, or the readout of a ring the player is lighting (not a lit one), brings it back at once and holds it up. The ink reaches the card on a phone under about 410 pixels tall (546 reference pixels), in a window under about 480 (643, 666 for a tense second), and under about 600 where a boss bar or the spectate card pushes the card down onto it; elsewhere it clears the card. (The prep and the breathers come before POWER ON, when WaveController's block is its label alone and the card sits 66 reference pixels higher.) A plain Frame that hides, not a CanvasGroup that fades, for the sake of crisp text at low graphics quality |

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
                             applySetting("screenShake", v)   →  CameraController:setShakeEnabled(v)
                                                                  UiMotion.setShake(v)
ReducedMotionEnabled      →  while no answer is saved: values.reduceMotion = it,
  changed (pcall'd)          applied, not saved
every effect              →  UiMotion.isReduced() / UiMotion.shakeAllowed()
```

It follows the player's Roblox setting until they touch the row, mid-session
too (GuiService's `ReducedMotionEnabled` changed signal); from then on their
choice is saved (teleport settings, like every other preference) and wins.
RESET DEFAULTS puts it back to following rather than to off: it saves the
string `"roblox"` over the choice, so the next server's init seeds from
GuiService again, and takes Roblox's switch now, applied and not saved. No
feature reads SettingsController for this.

| Under Reduce Motion | becomes |
|---|---|
| strikes | a 0.2 s fade, no ticks |
| punches, slides, springs, sweeps, shakes, jolts, camera trauma | nothing (springs arrive at their target) |
| count-ups | their final value, silently |
| typewriters | the whole line |
| the menu backdrop's stutter, brown-outs and drift | stopped, with the menu's scripted flicks, dips and blink; the photograph rests at its centre, and when the setting is switched off again the drift eases back in over a second rather than jumping (`MenuBackdrop:setSteady`, pushed by UI/MenuIntro) |
| THE SPLASH | the mark fades in at its own size: no slow grow, no swell and no white flare; the chime and the beats keep their timing |
| the menu's film grain | none: no specks and no scratches (`FilmGrain`, checked every step) |
| LIGHTS ON | the intro is one 0.4 s fade of everything at its final place and scale, with the bulb igniting over the same 0.4 s and no intro sounds; focus and press change colour only; the idle surge brightens the bar in place |
| LAST TEN | no punch, tape draw or crawl, card shrink, spring, strike or push; the ticks, the Slam, the tape, the chip's flash, the lights going down (a smooth sag), the losers dimming and the winner brightening (a 0.2 s fade) all stay |
| BLEED BARS | no jolt, punch or shine; the chunk and its flash, the border, the stripe and UP stay |
| CRIT & CONFIRM | no diamond and no pops; the kill tag's line is drawn whole and the tag fades where it stands; a boss stack stays where it opened and keeps counting |
| LAST LIGHT | the lockup's slab, LAST, LIGHT and the word fade in and out, with no strike, flicker, chain or punch; the brackets fade with no snap or drop, a pip fills without popping and ALL IN does not flash; the EVAC arrow fades in on its ring |
| LIFELINE | beacons fade in and out with no pop or breath; a death fades the cross rather than collapsing it; Wally's bulb holds steady; the SAVED stamp fades in |
| SHOP FLOOR | every panel is at rest on its first frame (the page turn still plays); the shop has no door; bars, the balance and Career's fills are written at once; OWNED appears without its slam; the gun does not spin; the "better" and claim flashes still fade; SAVE FOR IT / SAVING, SAVED FOR IT and ROSTER COMPLETE (UI.LevelUp on the 32nd gun) are words and cues only, so they are unchanged; a tier claimed in CAREER keeps its row's wash, UI.Pickup and the footer's words and loses only the ClaimPunch pop on its name and on the banner's callsign |
| THE LEDGER | the orders card's moments (LEVEL n AT ROUND END, a mark, an order's PENDING line) keep their words and their cue and lose only the 0.25 s fill flash, unlike the shop's claim flash; the card still brightens for the moment |
| NAMETAGS | no motion to remove; opacity follows distance in 0.05 steps at 10 Hz |
| THE ESCAPE | each shot holds one still framing on one fixed lens: no lens creep in Spotted, no dust-off zoom, no hand-held sway and no rotor-wash buffet (both also stop with SCREEN SHAKE off, through `shakeAllowed()`), no float on the ride out; the anti-collision lamps hold steady, lit and casting no light; the door sitters sit still in the last shot. The letterbox is whole from the first frame for everyone; the opening's own black, the cabin light's turn to red, a pilot line's fade-out and the door sitters' outer arms folding in as they sit (a pose, not a movement), and hidden for the moment their hop back carries them in past the door's post, all stay |
| AWARD NOTE AND NAMEPLATE | no motion to remove: the award card's caption note swaps in on the detail line's fade (at once under Reduce Motion), the debrief's service tags fade in with their rows, and the menu nameplate never moves |
| THE OBJECTIVE LINE | a new line no longer drops 6 px into place: it is written at its place and fades in over `Feel.ReducedFade` (0.2 s, linear). HudController's setObjective, in every mode |
| THE CAMPAIGN CARD | the target's and a sealed tower's breathing outline, a blocked tower's pulse and the radio mast's breath and pulse hold steady; a threatened pip is steady red; a stamp goes up without its punch; a finale segment fades in over 0.2 s with no tick instead of striking. CampaignController's world effects too: the red lights hold steady, the strobes glow steady amber (steady red for the three seconds after a tower goes out), a tower being lit does not flicker, and the power line is one steady beam with no bands running down it |

**Information is never removed.** Fills, colours, numbers, chunks, fuses and the
cues that carry meaning all stay. A UI jolt additionally needs SCREEN SHAKE on:
it is the same complaint as a camera kick, answered by the same switch.

## The screen contract

Reference px, desktop 900 tall, phone about 520.

| Moment | Where |
|---|---|
| Wave block | 22–106 |
| TopStack: boss bar, objective, event | 112–215 |
| Boss card (Top) | the band at `TopStack.top("Boss")` (112), 72 tall + a 22 line strip (56 + 18 compact), layer 13; below `Moment.ShareHeight` (860) it takes turns with the Focus band. On touch, an arrival darkens only the top edge |
| Focus moments | 0.30: wave posters, cleared card (its slab only where its top, 0.30·h − 50, is above `TopStack.bottom()` as it goes up: under about 883 with boss bar, objective and event all up, and on every phone at a breather, where the objective line alone reaches it), Last Light lockup (slab ≤ 140, about 92 on a 520 phone), countdown, IN THE LIGHT box |
| Notice | bottom-anchored at 0.42, unchanged |
| Crosshair / kill diamond | ±53 at full spread / ±59 |
| THE RUN rail | +64 to +120 right of centre, ±35 vertically, layer 16 — clear of the rings. Down in every state the crosshair hides for (Incapacitated, LedgeHanging, Pinned, Dead, Spectating): going down flushes the run as a takeover card does, "+$" goes back to its popups, and kills from the floor still climb the kill cue's ladder |
| Status card | 760 × 120 centred at 0.58, layer 40 (Overlay), up while Incapacitated, LedgeHanging or Dead: the stencil title 0–38, line 42–66, warning 70–94, revive bar at 100. Its title crosses the rail's rows (fuse and money at 900 tall, the count at 520), so the rail is down whenever the card is up |
| Kill tag | on the body; a tag that would enter [−60, +144] × ±40 around the crosshair sits left of −60 (the rail's mirror), layer 16. Boss damage stack: 34 above the latest hit point, one per body (HitConfirmed's boss); a second boss under the same fire gets an accent number of its own that drifts like any other — the same fire being a hit on the stack's own body inside the last 0.14 s (HitmarkerController's `AGGREGATE_WINDOW`), or a second body that already has its number; once the stack has counted its body's kill, the next hit on another body moves it at once; between two living bodies it stays with the first until a hit lands on the second with neither of those true, or the first's `BossStackWindow` (0.6 s) runs out |
| Rings | damage 130; waypoint 156 (caption 182) — the arrow and its caption fade out together (`Motion.FastOut`, back over `Motion.Normal`) while either reaches up into the top strip (`TopStack.bottom()`, which on a phone the ring's top does: walking straight at a light tower), or crosses the countdown's ink (`WaveController:getCountdownRect()`: as wide as the wider of its two lines and its 104 px tall, both at the 1.2 tick swell), about ±27° either side of straight up at every height up to about 1090 (narrower above, as the countdown climbs out of the ring's reach, and nothing past about 1260: a 4K screen at the 1.35 scale cap is 1600); inside the EVAC circle across the ground but more than `Extraction.RadiusHeight` over or under the pad (measured from the root, as the server does), no arrow, and the caption at the bottom of its ring reads EVAC  ABOVE 13m / EVAC  BELOW 18m; Lifeline beacons 206 on layer 7, off-screen teammates only; a beacon's whole block stays between `TopStack.top("Event") + 32` and h − 116, and its caption goes inside the ring when clamped or out of room |
| IN THE LIGHT | the box round the countdown at 0.30, 300 × 130 (260 × 110 compact), layer 14; the team row inside it under the number, desktop only; the beam from the top edge to the box's top, layer 9 |
| Personal lines | "+$" 0.565 (outside a run only); SAVED BY credit 0.58; SAVED stamp 0.63. The old 0.62 streak label is gone, and with it the streak/prompt collision |
| Orders card | top-left, inside its own 208 × 135 card on the Hud layer; one moment at a time, 3.0 s each (`Ledger.MomentSeconds`), a queue of 3 counting the one on screen (`Ledger.MomentQueue`), one cue per batch on its most important moment (level TubeStrike > mark Stamp > order Pickup) and never two within `Ledger.CueGap` (1.0 s); dropped while a covering screen (`UI/Covering`) or the main menu is up, and cut if one opens; held, queue intact, while a wave poster, cleared card or the Last Light lockup holds Focus (`goingAt("Focus", Wave)`), so its cue never lands on theirs; the words AT ROUND END / PENDING mark everything unbanked |
| CAREER | claims celebrate inside the panel: the claimed tier row's wash (`ShopFx.ClaimFlash`) and name pop, the banner callsign's pop when the claim put it on, and a footer message for 3.2 s (TIER 07 · FIELD MEDIC — NOW WORN, or — CLAIMED · TAP TO WEAR over an earned title; 12 DAY STREAK · $1,200 ◈ 28 BANKED); AwardController shows no TIER or STREAK card while CAREER is open; over a live round the banner's pending segment (AccentDim) and words (TextDim) say PENDING / AT ROUND END |
| Nametags | world space (BillboardGui in PlayerGui, AlwaysOnTop off, LightInfluence 0, 200 × 34 reference px under one UIScale of max(factor, `Nametag.MinText` / Tiny)); calm (Prep/Breather/Over) full tag to 90 studs fading from 70; Active chip + name to 50 fading from 35, held at 35% when the tag's own point is within 64 reference px of centre; hidden while the teammate is Incapacitated/LedgeHanging/Pinned/Dead/Spectating, within 4 studs, or while `HudController:isVisible()` is false; every tag down at once, with no Roblox name in its place, while a cutscene or the end-of-round card has the screen (`NametagController:setCinematic`, OverlayController's cinematic switch), and decided afresh on the next tick when neither does; NAMETAGS FULL/COMPACT/OFF in Settings |
| Award card | one note in the caption row (desktop only), swapped in at `detailAt` on `AwardFx.DetailFade`; at most 30 characters while the LEVEL chip is on the card and 56 without, and never wider than the row (a form too wide steps down to its shorter one); a phone puts NEW TITLE / NEW MARK(S) on the detail line instead; PROMOTED · <GRADE> is shortened, then dropped, before it could push the Scrip off; timing unchanged (gone by `LeaveBy`, 7.7 s); Pass and Login cards are not shown while CAREER is open, which celebrates the claim in place |
| Debrief rows | each row's service tag (`ServiceTag.Height` 18) sits before the name, set once when the rows fill (the level brought into the round, never live on the poster) and faded in with its row; nobody who has left gets one; payout line 2 is `BALANCE $X · ` + GoalBook's purchase line, at most 50 characters on a phone |
| Menu nameplate | top right, right edge at `1 − COLUMN_X`, 460 × 56 at y 44 (`UITheme.Nameplate`); one 26-px row (chip + wallet) below 720 reference px tall, or where LobbyClock's chip would leave the name row under 100 px; otherwise the name row starts half the chip's width plus 8 right of centre (103 px today) and the name truncates there; no motion. The chip's place comes from `LobbyClock.getRect()`: 190 × 46, top centre at y 14, or down at the 5% title-safe line on a television (`UI/SafeArea`) |
| Panels, hotbar, ammo, wallet, boss bar | animate only inside their own rectangles; boss-kill shards stay within 60 px under the bar; a survivor panel's jolt is at most 6 px either side of its slot |

Personal stamps never queue: the newest replaces the current one. The menus run
on the results clock — reveal beats, then badges, then the award card
(`MainMenuController:awardDelay`), then the vote at 8 s.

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
| 7 | **Lifeline** — beacons and SAVED stamps, under the HUD and the poster |
| 9 | **LightBeam** — the Last Light beam, light on the scene rather than a readout |
| 10 / 11 / 12 | Hud / wave poster (Hud + 1) / touch pad (Hud + 2) |
| 13 | **Marquee** — the boss card |
| 14 | **LastLight** — IN THE LIGHT brackets and team row |
| 15 / 16 | Crosshair / Hitmarker (THE RUN rail, the kill diamond and tag, the boss stack) |

## Sounds

Thirteen cues, all stand-ins on samples the bank already has, each on a pitch
band clear of every other cue on that sample: **TubeStrike, PullChain, Stamp,
Slam, CountTick, ClockTick, ClockTickFinal, LevelUp, BossBarCrack, BossArrive,
TeammateDown, Saved, InLight.** `UiSound.play(definition, pitchScale?,
pitchAlpha?)` takes two optional pitch arguments: `pitchAlpha` picks a point in
the band (CountUp climbs it, and so does the Last Light chain), `pitchScale`
multiplies the result (THE RUN's kill ladder). Omit both and it is the call it
always was. A laddered pitch has to stay clear of every other band on its
sample too; nothing checks this automatically.

## Before you add an effect

- Read theme tables through a top-level alias — `local RUN = UITheme.KillRun` —
  so audit check 3b checks every key you read. No literal colours, and no new
  ones: Color, Stripe, the Hitmarker golds and the survivor colours are the set.
- New features go in **new modules**. MainMenuController and HudController are
  near Luau's local limit; the audit warns at 165 and fails at 185.
- A panel built with the shutter door (`Widgets.panel(..., { door = "shutter" })`)
  covers its body at the panel's ZIndex + 5: nothing on that panel may set a
  ZIndex of 6 or more.
- A new ScreenGui sets `ResetOnSpawn = false` and `IgnoreGuiInset = true`, takes
  its DisplayOrder from UITheme, draws inside a ScaleLayer, and is never `Active`
  across the full screen.
- One RenderStepped per controller. Pools are built at init; nothing is created
  per kill, hit or event. Write a property only when its value changes.
- Every effect has a Reduce Motion branch through `UiMotion.isReduced()`, and any
  jolt goes through `UiMotion.Shake` (or checks `shakeAllowed()`).
- Common kills stay flat. Escalate only for what earned it.
- Text never renders below 9 real px: `TextSize.Tiny` at the 0.75 floor.
- Optional controllers are called through a guard, or the file's
  `callController` — and audit check 36 fails a call to a method nobody wrote.
