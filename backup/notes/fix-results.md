# The screens after a round — text for the documents

## tests/rig/README.md, the table of scenes

| scene | what it looks at |
|---|---|
| `fix_sides` | the end of a VERSUS half and of the match, for both sides: who put the light out has won that half and does not read WIPED OUT in red; who won the match by points is on the last poster |
| `fix_rivals` | EVERY MAN: 4 PLAYER KILLS on the out card and the poster, never BEAT 4 PLAYERS |
| `fix_dead` | a dead player is told when they are back once at a time: by the death card, then by the watch card |
| `fix_cleared` | the card of a won wave worth $310, $1,480, $12,480 and $99,999: on the glass, off the keys, not under the level's card |
| `fix_narrow` | twelve posters with and without the lobby's clock and with the XP card: every word on the glass, in its box, off the others, off Roblox's buttons. `only=held` for one, `window=640x800` for a window of that size |

Scenario: `fix_again` — PLAY AGAIN asks for the mode just played while another one is next, and what the server says then.

## docs/ARCHITECTURE.md

- Module table, beside `UI/TeamPoster.lua`: `UI/SidePoster.lua` | *(none — helper)* | what the results poster says to somebody who played the infected in VERSUS: `write(payload, labels, wave, waves, clock)` (true if they won the half, false if not, nil if they were no infected), and `match(match)`, the line with who won the match. Called by UI/MainMenuController.
- `RoundEnded.scores[name].infected`: true for whoever played the infected as the half ended, else absent. (The attribute VersusRole has changed sides by the time a client reads it.)
- `Subtitle` with a match's result has `match = { won: boolean?, mine: number, theirs: number }`; `won` absent is a draw. The whole field is absent for whoever had no side.
- `ResultsReveal:setReached(text)` changes the REACHED line of a poster that is up.

## docs/UI_MOTION.md / docs/LOOK.md

- The posters after a round have a third plan beside the large one and the phone's: a tall screen under 860 reference pixels wide (a phone held upright, half a tablet's window, a window of 640x640 and up). `NARROW` in UI/ResultsReveal, `SLENDER` in UI/TeamPoster. The headline is cut down to the width, the money has a line of its own under the facts, DAMAGE TAKEN goes (and HEADSHOTS and the badges under 560), a team's cards stand two abreast, and the card with the XP comes up over the foot instead of under Roblox's buttons.
- The lobby's clock moves right of the middle where Roblox's own buttons reach it (UI/LobbyClock, `chipShift`): only on a phone held upright.
- The cleared card's line: on a phone the XP goes from it once the money has four figures. The level's card counts it anyway.

## What players notice

- VERSUS: play the zombies, take the last survivor, and the screen says YOU GOT THEM. If they last all 15 waves it says THEY HELD OUT. After the second half it says who won the match, with the points.
- EVERY MAN: the end screen says how many players you killed as PLAYER KILLS.
- Dead: when you are back is said once.
- Clearing a wave for over $1,000 on a phone: the line is shorter.
- Holding the phone upright or playing in half a window: the end screens fit.
