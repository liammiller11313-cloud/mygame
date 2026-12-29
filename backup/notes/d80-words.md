# words (alpha 80d): the message wheel by Roblox's rules

## Built

- `src/shared/Config/CalloutConfig.lua`: the eight lines and what a ping is said with, without end marks. New words:
  `ByTheRules = true` (the switch), `LineEvery` (10; 0 with the switch off), `FilterAgain = { 0.5 }`, `NotSent`, `NotAllowed`.
  Roblox's rules stand at the top for whoever rewords a line.
- `src/server/Survivors/SurvivorService.lua`: `mayCall` has the ten seconds (`record.lineAt`) and refuses while a line is being
  asked about; new `lineRefused(record, player, index)` asks the filter, once for each line and player and visit; the
  `SendCallout` handler says it, or answers its sender alone.
- `src/server/Economy/PlayerText.lua`: `filtered(player, text, waits?)`, an optional third argument. Nothing else changes for the others.
- `src/client/UI/CalloutController.lua`: `lineLeft` (was `messagesLeft`), `state.lineAt`, `onOwnLine`.
- `src/client/UI/CalloutWheel.lua`: `open(scheme, from, left)` and `step(dt, touch, under, left)` take seconds; dimmed plates and
  NEXT LINE IN 8 SECONDS until it is ready, then live with the button still held.
- `src/shared/Net/Remotes.lua`: only the comment of `Callout`: `{player, phrase, refused = true}` to the sender. No new remote.
- `src/server/Round/TestSwitches.lua`: `Words:silent`, `Words:blocked`, `Words:off`, and `wordsAnswer()`.
- `docs/QUICK_WORDS.md` (new); `docs/CONTROLS.md`, `docs/RANDOM_EVENTS.md`, `docs/UI_MOTION.md` go along.
- Tests: scenarios `words_rules`, `words_wheel`, `words_off`; scenes `words_wheel`, `words_live`; their rows in `tests/rig/README.md`.

## Decided, and why

- Ten seconds count from when the line was SAID. The player's screen waits 10.15 s from the press, or 10 s from its own line
  coming back, whichever is later: a line sent as the wheel gets ready is never thrown away without a word, also on a slow connection.
- The wheel opens while it waits, and goes live in place. A greyed button or a wheel that does not open would look broken, and a
  line kept for seconds would be about a moment that is over.
- The filter is asked when a line is first said, not for all eight on joining: eight calls a player for lines most never say. It
  costs the first use of each line one short trip.
- A line that is not said costs no ten seconds, only the 1.6 s it shares with the pings. The reason is one line where the game
  always says why a press came to nothing (Notice, with its small sound), because captions can be switched off.
- What passes is the number of the line and not the filter's text: if the two differ in anything, nothing is said.
- The old limit of 5 in 15 s stays in the code. It is only reached with the switch off.
- With `ByTheRules = false` words, clocks and server are 80c's. One thing stays: at the limit of 5 in 15 the wheel counts
  instead of saying TOO MANY MESSAGES, WAIT A MOMENT.

## Other places where a player's ready-made words reach others

| Place | What it is | Done |
|---|---|---|
| Pings | the game names what was pinged, the player chooses no words | marks gone, clock as it was (the order says so) |
| `CalloutConfig.Auto`, "I'm down!", "I'm here!", "Got the fuse.", "The code's 4172." | the game speaks because something happened | stays |
| A requisition: "SUPPLY DROP, on me." | follows a purchase that costs Dollars | stays |
| Party invitation, ready, a mode picked | what the game says about a press in the menu | stays; how often is `gates`' subject |
| A gun's name, TELL SPACECASE201 | typed text, filtered already, one a minute | stays |

## For docs/ARCHITECTURE.md

In the row of `UI/CalloutController.lua`, behind what it says about the wheel:

    Ten seconds between two messages (`CalloutConfig.LineEvery`, Roblox's rule), during which the wheel opens dimmed and counts; pings keep their 1.6.

Under `Survivors/SurvivorService.lua`:

    `SendCallout`: a line off the wheel goes through `PlayerText.filtered` once for each line, player and visit (`lineRefused`). Not said when the filter does not answer or changes it: then `Callout {player, phrase, refused = true}` and a `Notice` go to its sender alone.

## For docs/BACKLOG.md

    - Roblox makes "platform-integrated chat" binding in May 2027. The message wheel does not use TextChannel:SendAsync, only remotes and captions of its own, so nothing breaks; but Roblox's page names Quick Words as the way for ready-made words. Look at it again then.
    - Owner: enter docs/QUICK_WORDS.md in Creator Hub.

## To try in real Roblox

Two players on a published server (the filter lets everything through in a Studio):

1. Hold PING, choose HELP, let go. The other sees HELP over your head and in the captions, without "!".
2. Hold PING again at once: dimmed plates, NEXT LINE IN 9 SECONDS. Point at a line and let go: nothing is said. Tap PING
   meanwhile: the mark comes as quickly as ever.
3. Hold PING at about 2 SECONDS, point at a line, keep holding: it lights by itself when the count is through; letting go says it.
   On a phone, with a mouse and with a controller.
4. Each of the eight lines once. None may say ROBLOX DOES NOT ALLOW THIS LINE. If one does, write down which.

In a Studio, command bar on the server: `workspace:SetAttribute("FL_DebugTest", "Words:silent")`, then choose a line: NOT SENT. TRY AGAIN
IN A MOMENT, nobody hears it, the wheel is ready again after two seconds. `Words:blocked`: ROBLOX DOES NOT ALLOW THIS LINE. `Words:off`.

## Not proven

- What Roblox's real filter answers for the eight lines, and how long it takes. If it changed a harmless one, that line would be dead
  for that player on that server; `ByTheRules = false` brings it back at once, but breaks the rule.
- Whether Roblox passes every Quick Word of the list. Only its page says.
- Roblox says "ten seconds per send" of ready-made words. We read a ping as a mark on the map and not as one, as the order does.
- The test engine keeps saying the mouse's last movement in every frame (`GetMouseDelta`), Roblox only in the frame it was made. The
  scenes put it back to nothing by hand; the engine is as it was.
