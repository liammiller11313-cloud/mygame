# Lines for the shared documents, from "alone"

## docs/ARCHITECTURE.md

Under the server's Round services:

- `Round/AloneBook`: the last wave of a round that began with nobody else in it, written to `FL_AloneWave`. Two orders count by it (`ProgressionConfig.deltaAlone`). Registry name `AloneBook`, booted right after `Survivors/SurvivorService`.
- `Round/WallyHands`: what is seen and heard while Wally gets somebody up who is alone: his likeness beside them and a light that grows. No state of the round. Used by `WallyService`.
- `Round/WallyService`, new in it: `mayHelp`, `beginHelp`, `stepHelp`, `endHelp`, `gotUp`. `SurvivorService` calls them from `record.wally` and owns the clock.
- `Round/DifficultyVoteService`: nobody is asked about the very first round of somebody alone, it is EASY (`TourConfig.PlayNow`).

Under the client's screens:

- `UI/PlayNow`: PLAY for somebody who has never finished a round, and ALL MODES beside it. Made, placed and stepped by `MainMenuController`.

Under the player attributes:

- `FL_AloneWave` (number): see AloneBook. Stays after the round until the next one begins.
- `FL_HelpedBy` can be `WallyConfig.Alone.HelperId` (-7000), which is Wally and no player (`HelpClock.isWally`).

Under the switches:

- `WallyConfig.Alone.Enabled`, `TourConfig.PlayNow`, and `alonePer` in a row of `ProgressionConfig.QuestPool` / `WeekPool`.

## README.md

- Alone, Wally the Night-Light gets you up when you go down: twice on EASY, once on MEDIUM and HARD, never on DEVIL. Keep him whole. (`docs/SOLO.md`)
- The two orders for reviving teammates can be done alone: every two waves count as one.
- New players press PLAY NOW once and are in a round.

## Playtest, alpha 80a

1. Alone, MEDIUM, Classic, with Wally in your hand or down on the floor near you: go down. WALLY IS GETTING YOU UP and five seconds, then you stand and the zombies round you stumble. Go down again: it is over about three seconds later.
2. The same on EASY: twice.
3. The same after a zombie has smashed Wally: it is over, and he said so before.
4. With a friend: he does not help. The friend does.
5. Hang off a ledge alone: WALLY IS PULLING YOU UP.
6. On a day with GET 4 TEAMMATES BACK ON THEIR FEET: alone to wave 8. The card says REVIVE 4 OR WAVE 8 and then DONE, and it is paid at the end.
7. An account that has never finished a round (API access on): PLAY NOW, one press, the map, and the round is EASY. After it Wally offers to show you around.
8. PLAY NOW on a phone held sideways and on an iPad: PLAY NOW and ALL MODES are both easy to hit.
