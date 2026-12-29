# honest: nobody honest in the book

## What was tried

| What | How | What came of it |
|---|---|---|
| Everything in `src/server` and `src/client` that moves, turns, lifts, seats or replaces a survivor's body, held against the list in `watch/NOTES.md` | the words of the order, read one by one | the list is complete for our own code. `ScaleTo`, `MoveTo` and `HipHeight` never touch a survivor; shoves, the walrus's bonk, Wally and blasts push the infected only; survivors are not solid to each other, so nobody stands on a friend's head or is pushed by one; MapService takes every script out of a map, so there are no trampolines, lifts or doors with a will of their own |
| What a map can bring without a script | `honest_moves only=belt` | conveyors along, against and off the end: nothing |
| The edge of the ground itself (Terrain), tall and tiny bodies | `only=cliff`, `only=sizes` | **found, mended** |
| The server moves somebody while their line is dead | `only=taken` | **found, mended** |
| A phone put away in the middle of a jump | `only=phone` | **found, mended** |
| A map that is not there when the server lets go of the body (24 s) | `only=late` | **found, mended** |
| 6, 8, 10 and 12 seconds of a dead line; running, on adrenaline, straight on; there at once or gliding for up to 2.5 s | `only=long` | nothing |
| Thirty Commons who push somebody on their feet, and down | `only=crowd` | nothing |
| The player's own machine worked out by itself, on lines of the dice, thrown about by the server meanwhile, between 260 walls | `honest_dice` | **found, mended**: a second face of finding 4 (dead already before the server took them). After it nothing on the seeds in the results |
| Slow gun and quick gun by turns | `honest_hands only=swap`, 72 pairs | **found, mended** |
| The Classic Tools, by a quick finger | `honest_hands only=sling` | **found, mended**: the worst of all |
| Ten seconds of a held trigger in one moment | `honest_hands only=hang` | **found, mended** |
| Whole rounds in which everybody has a bad line (`watch_lines only=round`), other seeds than the builder's | seed 25, Classic on Zombieville | **found, mended**: HITS THAT CANNOT BE, on the tree as it was joined. `watch` tried its lines before `gates` was there |
| Running in a curve and shooting while the line hangs again and again | `honest_hands only=late` | the same, on purpose |
| What the real client sends (scene `honest_count`, pc1080) | trigger down, guns by turns, the wheel spun, eight keys at once | never more than 186 messages in ten seconds; `Flood` begins at 1200 |
| A blade and a shove as fast as they go | `honest_hands only=blade` | nothing |
| Whether Act off really only counts, and the cost | `honest_cost`, and the code: `notice` is the only way to `putBack` and `LeaveMatch.putOut`, and it returns before both without Act | 40 s of flying and jumping: 18 notes, moved 0 times, never taken from its owner. Eight players walking and shooting, 38 to 60 Commons: about 727 ms of the processor for a second of play with the watch on, 688 without, on a busy machine; what the dice of the fight do is as much as that |

## The findings, worst first

1. **BRICKBATTLER'S PACK put its owner into the book.** `Habits.hurry(.., "tool", ..)` charged each click of a Classic Tool with the pace on OUR
   card (Slingshot: 75 a minute). How soon a Tool fires again is its own script's affair, and nothing of ours holds it to the card. Nine clicks a
   second: SHOT TOO FAST 15 times in a minute; four clicks on a Tool that takes two a second are enough for two. It would have
   been there beside everybody who paid for the pack, in the first magazine. Now the pace is not asked at all; what is noted is a Tool that goes
   on firing for five different seconds with an empty magazine and is never loaded.
2. **Changing guns.** All guns shared one clock, so whoever shoots the slow one, takes out the quick one while it is worked and goes back (every
   shooter teaches it) was charged both waits. Flintlock with any sidearm: SHOT TOO FAST after 10 to 12 s; the pump and the M24 with a quick
   sidearm after 25 to 50 s. Each gun has its own clock now and drawing them has one, so two guns without drawing are noticed as before.
3. **Ten seconds of a dead line with the trigger down** (M60E4, FlintLock, NostalgicPump): over the 8 seconds that were allowed. `Shots.Ahead` is 12.
4. **Shots that come after the place they led to.** (`gates` and `watch` together.) When a line that hung is back, the newest place of the body can be
   there before the shots fired on the way. They came "from where the body never was": HITS THAT CANNOT BE after five such hangs in half a minute,
   for somebody who runs and shoots on a really bad line. Habits remembers 12 s of where the body has been now, and where it leapt, whatever it
   could have run past counts as been there. Firing round a corner while one stands or walks is noticed as before.
5. **A dead line while the server moves somebody** (a Tongue's pull, a Tank's blow, a doorway): the client comes back with where IT was, 3 to 7
   seconds later: JUMPED ACROSS THE MAP. What was remembered for 3 s is now remembered for as long as the body has not stirred, and with
   it since when the line had been dead before.
6. **A phone put away in the middle of a jump** hangs in the air on the server: FLEW after 45 s, and one more every two seconds, until Roblox
   lets go of the player. Now after ten minutes. Whoever sends nothing gets nothing out of hovering.
7. **On the edge of a cliff of Terrain, or with very long legs**: the ray under the middle meets nothing, and Roblox does not say whether the list
   of parts in a box has the ground in it. FLEW ×3 in six seconds for somebody who shoots down from an edge. Four more rays before anybody is said
   to fly, and only then.
8. **A map that comes after the 24 s the server waits**: walls that are not there yet on that machine. THROUGH A WALL. They are excused for 30 s.

## Left alone

- The line for a pass (`A PASS ROBLOX DID NOT CONFIRM`): what other makers write is that Roblox keeps a "no" for some seconds or for the whole
  visit; they do not agree, and no page of Roblox's says it. If the second is true, everybody who buys a pass in the game and stays 12 minutes
  stands there. The words are fair and nothing happens to them, but the number OF PEOPLE on the owner's page would be wrong. To try: see below.
- After one false note of FLEW the count goes on every two seconds for as long as it lasts, so "FLEW ×18" can be one event. The owner should read
  the number as "for how long". A mend would change what `watch_cheats` measures.
- What the 30 s for a late map give a cheat: they stand still for 24 s first, for each body. Not worth more.

## Which honest thing can still put somebody into the book

A connection that does something none of us has seen: a body that Roblox thinks on in a way that is neither straight nor still, while messages
still come in. It would be a single FAST, FAR or WALL, for one person with a bad line in some evenings. And, if Roblox remembers its "no", the line
for a pass, which would then be sure and not rare. Everything a hand can do on a good line is now clear.

## Lines for tests/rig/README.md (alpha 80d)

| Scenario | Looks at |
|---|---|
| `honest_moves` | conveyors, a body moved while its line is dead, a phone put away in a jump, the edge of the ground, a map that is late, dead lines of 6 to 12 s, a crowd, tall and tiny bodies: nobody is noticed (`only=`) |
| `honest_dice` | an honest machine worked out by itself on lines of the dice, thrown about by the server meanwhile (`sets=` `seed=`) |
| `honest_hands` | quick honest hands: guns by turns, the Classic Tools, ten seconds of a trigger in one go, a blade and a shove (`only=swap/sling/hang/late/blade`, `all=true` for every pair) |
| `honest_cost` | what the watch costs with eight players and sixty Commons, and that it moves nobody with Act off |

Scene `honest_count` (pc1080, boot=0): what the real client sends in a fight, counted on the real server.

## Lines for docs/ARCHITECTURE.md

To `Security/Habits`: each gun has a clock of its own and drawing them has one. A Classic Tool's pace is its own and is not asked; `Habits.fine` takes
back what `strange` has counted when the same thing was in order again. It keeps 12 s of where each shooter's body has been (`GateRules.Stray.Past`).

## Real Roblox

1. A pass: buy one in the published game with an account that has not got it, stay 13 minutes, and look at that name in WHO IS HERE as the owner. It
   must have no line. If it says A PASS ROBLOX DID NOT CONFIRM, set `GateRules.Pass.Ask = {}`: then it is never asked.
2. BRICKBATTLER'S PACK, Classic Slingshot, two minutes of clicking as fast as a finger can, reloading when it is empty: no line beside the name.
3. FlintLock and a pistol by turns, one shot each, for a minute: no line.
4. A phone: run and shoot, flight mode for five seconds and back, five times; then jump and put the game into the background for a minute: no line.
5. On the edge of a cliff or a roof, shooting down for ten seconds: no line.

## One test of the builder mended

`gates_flood` failed on the joined tree and not on `gates`' own: the last message takes Eve to another server, `watch` clears her page as she goes, and
the scenario looked afterwards. It looks before now. The game is right.
