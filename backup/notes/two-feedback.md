# feedback (SEASON P8 and P9): what goes into the documents

## docs/ARCHITECTURE.md

**Server, Economy**
- `Economy/FeedbackService.lua` — HOW WAS THAT ROUND? and TELL SPACECASE201: checks what a player sends, has Roblox's filter read every line, counts faces by mode and map, writes a day's page into the DataStore `FL_Feedback_v1` (at most once a minute and server, and when the server ends; never in Studio), and answers `AskFeedback` for owners only. No name, no UserId, no time finer than the day.
- `Economy/PlayerText.lua` — one text a minute for each player, whatever it is for (a gun's name, a line to the owner), and Roblox's text filter with its second and third try. `GunsmithService` and `FeedbackService` use it.

**Client, UI**
- `UI/FeedbackController.lua` — when Wally asks (after the 1st, 4th and 12th finished round, on the menu's front page, after everybody else who has something to say there), TELL SPACECASE201 from SETTINGS, PAUSE and the strip of tape on the menu, what is sent, and what happens to a line when a round takes the player.
- `UI/FeedbackCard.lua` — the paper it stands on: the question, the thanks, the page to write on, and that page as a strip above a phone's keyboard.
- `UI/FeedbackPage.lua` — WHAT PLAYERS SAY, for the owner: a day's faces and notes, day by day. It is only built on an owner's machine.
- `UI/TourFace.lua` has three moods now (`mood("Good" | "Ok" | "Sad")`) and can droop.

**Remotes:** `SendFeedback` C->S, `FeedbackAnswer` S->C, `AskFeedback` C->S, `FeedbackPage` S->C (their fields are in `Shared/Net/Remotes.lua`).

**DataStores:** `FL_Feedback_v1`, key `day_<days since 1970>_<0 to 7>`; under 35 KB a key; nothing in it says who wrote.

**Marks:** `felt1`, `felt4`, `felt12` in the `taught` list say that a question was asked. SHOW TIPS AGAIN keeps them (`SettingsController:clearMarks`).

**Switch:** `FeedbackConfig.Enabled`. Off: nothing is asked, no row in SETTINGS, PAUSE as it was, no tape on the menu, no remote answered, nothing stored.

## Scenes and scenarios (tests/rig/README.md)

| `feedback_server` (scenario) | HOW WAS THAT ROUND? on the server: counts, the filter down and strict, one a minute, three a day, a broken store, an owner's page and a stranger's silence |
| `feedback_card` (scene, `part=1` to `5`) | when he asks and when not, a face, a line with the keyboard up, refusals, the round that takes somebody who writes, badge and tour first |
| `feedback_tell` (scene) | TELL SPACECASE201 from SETTINGS, from the tape on the menu and from PAUSE in a round; with a controller; with the switch off |
| `feedback_page` (scene) | the owner's page: full, empty, late, broken; and that nobody else has it |

## What the owner should know

- SETTINGS, GAMEPLAY, last row: WHAT PLAYERS SAY. Only the account in `GameConfig.Owners` has it.
- The three faces also go to Creator Dashboard, Analytics, Custom events, as `RoundFace` (100 GOOD, 50 OK, 0 BAD), split by face and mode.
- In Studio nothing is kept: the page shows what was said on that server and says so.

## Shared files, for the join

- `scripts/screen_edges.py`: two lines in `SCREENS` (`FL_Feedback`, `FL_FeedbackPage`). Without them that check fails.
- The scenes `menu` ("Loadouts is in the row") and `touch` ("tap(nil)", "Loadouts opens") fail the same way on the ground without this part.
