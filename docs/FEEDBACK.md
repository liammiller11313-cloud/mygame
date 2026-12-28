# What players say

How somebody who plays the game tells its owner something, and where the owner reads it.

## How they write

- **HOW WAS THAT ROUND?** Wally asks it in the menu after somebody's first, fourth and twelfth finished round, and never again. Three
  faces: GOOD, OK, BAD. One press is an answer. After it there is room for a line, **WANT TO SAY WHY?**, for whoever wants to.
- **TELL SPACECASE201** is there at any time: in SETTINGS, in PAUSE, and on a strip of tape in the menu. 160 letters at most.
- The page says that the name is not on it, and it is not.

Nobody is asked in a round or over the results, and whoever presses nothing is left alone. If a round starts while somebody writes, what they had
is sent.

One text a minute and three a day. Every line goes through Roblox's own filter, and what is kept is what the filter gave back. If most of it was filtered
away, nothing is kept and they are asked for other words. If the filter does not answer, the face is kept and the line is not.

It is no chat: nobody gets an answer, and no player ever sees what another one wrote.

## How the owner reads it

**SETTINGS, GAMEPLAY, the last row: WHAT PLAYERS SAY.** Only the accounts in `GameConfig.Owners` have that row, and the server answers nobody else.

- One day at a time, today first, up to 60 days back. How many GOOD, OK and BAD, the same for first rounds and for phones, and where they played.
- Under it the notes, each with the mode, the map, how hard it was, the wave, whether the round was won, and whether it was a first round or a phone.
- A day takes a few seconds to come. Press the day again if no answer came.
- What was said in the last minute may not be in yet.

The faces also go to the **Creator Dashboard, Analytics, Custom events**, as `RoundFace`: 100 is GOOD, 50 OK, 0 BAD. That is the place to see
whether a new version is liked better than the last.

**In Studio nothing is kept.** The page then shows what was said on that server, and says so.

## What is kept, and what never is

| Kept | Never kept |
|---|---|
| the face | the name |
| the line, as the filter gave it back | the account's number (UserId) |
| mode, map, difficulty, wave, won or lost | the time of day: only the day |
| whether it was a first round, and whether on a phone | what was typed before the filter |
| which published version of the game it was | |

So there is nothing of anybody's in there that would have to be found and deleted if somebody asks for it. It lies in the DataStore
`FL_Feedback_v1`, a page for each day in eight parts, 100 notes in each part at most; the oldest go first, and are still counted. The one thing a player's own
profile remembers is how many texts they sent today and that they were asked.

## Switches

`src/shared/Config/FeedbackConfig.lua`: `Enabled` (off: nothing is asked, no row, no tape, nothing stored), `AskAfter`, `Letters`, `TextsADay`,
`DaysBack`. The modules are in docs/ARCHITECTURE.md, "What players say".
