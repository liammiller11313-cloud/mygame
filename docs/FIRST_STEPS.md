# The first steps of somebody new

Since alpha 80d. Three things: where new players stop is counted, SKIP is large in the film of a first round, and somebody new and alone waits for less.

## 1. Where they stop

Roblox draws it. **Creator Hub > the game > Analytics > Funnel > Onboarding.** Each bar is how many of the people who came in got that far.

| | On the page | When it counts |
|---|---|---|
| 1 | Came in | their profile was read and has no finished round in it |
| 2 | Sees the menu | the loading screen is gone |
| 3 | Pressed PLAY | a mode, PLAY NOW, QUICK MATCH, or START in a party |
| 4 | In the round | they have a body. The film can still be over it |
| 5 | First wave | |
| 6 | First kill | |
| 7 | First round over | won or lost, and they were still in it |
| 8 | Pressed PLAY again | |
| 9 | Second round over | also on another day |

How to read it: look for the longest step down. From 3 to 4 is the vote for the map and the countdown. **From 4 to 5 is the film, READY and the prep.** From 5 to 6 is the first wave.

- Only players who have never finished a round are on it. Old players are not, and nobody whose profile could not be read.
- Roblox takes a step that was left out for done as soon as a later one comes. Somebody a friend takes along counts as having pressed PLAY, and whoever lost their first round without a kill as having had one.
- Nothing is counted in Studio. It stands in the Output there instead, and `FL_DebugTest = "Stairs"` says where everybody is. `"Stairs:new"` counts everybody as new, to see the steps come.
- It takes Roblox about a day, sometimes more, to draw it. Look the day after the version is out, and choose dates after that day.

**And where rounds end, for everybody:** Analytics > Custom events > `RoundEnd`. Its value is the wave a player's round got to, and it can be split by mode, map and difficulty. Whoever leaves in the middle has theirs then.

The game keeps none of this. **To switch it off:** `StairsConfig.Enabled = false`. Leave the names of the steps as they are: a changed name starts a new line on that page.

## 2. The film in a first round

**It is set to `"BigSkip"`.** That is one word, `IntroConfig.FirstRound` in `src/shared/Config/IntroConfig.lua`, and it can be one of three:

| | What somebody in their first round gets |
|---|---|
| `"Film"` | the film, as everybody has it |
| `"BigSkip"` (now) | the film, and SKIP is large and lit, at the top on the right, from the first second to the last |
| `"Later"` | no film. They have it with the next Campaign after a round they have finished |

Whoever has a finished round behind them sees no difference with any of the three. With `"Later"` in a team where somebody else has the film still to see, the new one sees it with them: the round waits for that one either way.

To look at the large SKIP in Studio: `FL_DebugTest = "Intro:BigSkip"`.

## 3. What a first round waits for

Only for somebody who is new **and** alone, in Classic and Campaign. As soon as a second one is there, everything is as it always was. The vote asks whether anybody else is on the server, in the menu too: a friend who joins while it runs brings the 20 seconds back.

| | Everybody | New and alone |
|---|---|---|
| the vote for the map | 20 s | 10 s |
| READY waits | 45 s | 25 s |
| from there to wave 1 | 15 s | 8 s |
| quiet before the first howl | 8 to 12 s | 2 s |

Picking a map ends the vote a moment later, and READY ends the wait at once, as ever. The numbers are in `GameModeConfig.FirstRound`, and `Enabled = false` takes all four back.

### Measured

The real client with the real server behind it, on the test engine, from the press on PLAY NOW to a zombie within 40 studs. A phone and a computer come out the same to half a second. What a real machine needs to load the map and the avatar comes on top.

| | before | now | with the film skipped after 3 s | without the film |
|---|---|---|---|---|
| presses PLAY NOW and nothing else | 165 s | 118 s | | |
| picks a map after 3 s and presses READY after 6 s | 118 s | 100 s | 39 s | 35 s |

63 seconds of it are the film, the longest single thing. The next is READY, 25 seconds for somebody who does not press it.
