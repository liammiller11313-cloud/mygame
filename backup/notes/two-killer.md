# Notes for the documents: what got you, a tip while you wait, YOUR BEST

## docs/ARCHITECTURE.md, table "Client modules", under `UI/OverlayController.lua`

| `UI/KilledBy.lua` | *(a helper)* | what got you: A CHARGER GOT YOU, A ZOMBIE GOT YOU, YOUR OWN BLAST GOT YOU, and by name in EVERY MAN. It listens to the kill feed, whose word may come before the state or after it. A teammate is never named, and what nobody knows stays YOU ARE DEAD. `UITheme.Death.NameKiller` |

## docs/ARCHITECTURE.md, table "New client modules", under `UI/SplashLight.lua, ...`

| `UI/TipLine.lua` | *(a helper)* | one of the loading screen's tips as a line with its key words in it, for the loading screen, for somebody who waits (LessonController) and for HOLD ON |

## docs/ARCHITECTURE.md, table "New client modules", over `UI/TeamPoster.lua`

| `UI/BestLine.lua` | *(a helper)* | YOUR BEST or NEW BEST for the results poster: Classic's `bestWave`, Campaign's `bestCampaignWave`, against the wave this round reached. Read when RoundEnded comes, which is before the new record does. Nothing for a first round, a record that was not read, Versus, EVERY MAN and somebody who only watched. `UITheme.Reveal.Best` |

## docs/ARCHITECTURE.md, "Tips and the first page", at its end

Somebody who is dead has nothing to learn by doing and time to read. The same card then
says one of the loading screen's tips (`TipConfig`), the one about what got them first
(`about` on the tip) and another every nine seconds. None is written down as taught, a tap
puts them away until the next death, and TIPS off is off for these too. A tip for one mode
only says so (`mode`). On a phone it stands between the level bar and the health bars, to the
left of the card that says whom you watch; where it has no room (`isClear`), as on a phone held upright, there is none.
Not in EVERY MAN, not for the infected, not while the death card is up and not with nobody
left to watch. `TipConfig.Waiting`: `Enabled`, `After`, `Every`, and `HoldOn` for the tip
under MOVING YOU TO ANOTHER SERVER.

A new special infected needs a tip with `about = "<its kind>"`; the scene `killer_death` says
when one is missing.

## docs/LOOK.md, "The HUD's cards and bars", at its end

YOUR BEST stands under REACHED on the results poster, dim, and NEW BEST in orange and a size
larger, with one stamp. A phone has no line to spare: YOUR BEST is left out there, and NEW BEST
takes the place of the wave's name in REACHED (WAVE 9 OF 15 · NEW BEST), which keeps the line
as long as it was.

## README.md, what is new

- When something gets you, the screen says what it was: A CHARGER GOT YOU.
- While you wait to come back you read a tip, the first one about what got you.
- The results say YOUR BEST, or NEW BEST when you got further than ever.

## For the tester

- Die to a Charger, a common zombie, your own Molotov. The red line names each of them.
- Bleed out on the floor: the line is YOU ARE DEAD, because nothing struck the last blow.
- iPhone: while you watch a friend, the tip is left of the card with the friend's name. NEXT and AIM
  still turn to the next friend. Tap the tip: it is gone until your next death.
- Finish a Classic round further than your best wave: NEW BEST with a stamp. Then a shorter one:
  YOUR BEST with the old wave on iPad and PC, and no such line on a phone.

## Scenes and the scenario

`killer_death`, `killer_campaign`, `killer_best` run as they are. `killer_hold` needs `boot=0`. `killer_off` runs on a
copy of the tree with the four switches set to false. `killer_word` is for the server.

## Known, and older than this

In half an iPad's width, and on a phone held upright, the death card has hardly a gap between the health bars and
the thumb, and its words lie over the kill counts. YOU ARE DEAD did so too.
