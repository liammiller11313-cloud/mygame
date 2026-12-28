# Lines for the documents (LEAVE? and less waiting; a zombie player's own line)

## docs/PAUSE_AND_LEAVING.md, under "## Leaving a match means it now", as a new part at its end

### It asks first

LEAVE MATCH turns its own row into two: STAY on the left, under the finger that pressed it and with the controller's
light on it, and LEAVE on the right. Over them, in the place of the two rows there, stands what it costs:

| Where | What it says |
|---|---|
| Others stand | THE OTHERS GO ON. YOU GET NO XP AND NO BONUS FOR THIS ROUND, AND CANNOT COME BACK IN. |
| Alone, or nobody else on their feet | THE ROUND ENDS. NO XP AND NO BONUS FOR IT. |
| Out of lives in Classic or Campaign, and either side of VERSUS | as with others, without the part about coming back |
| The last two of EVERY MAN FOR THEMSELVES | THE ONE WHO STAYS WINS. (and the same after it) |

and always THE MONEY FROM YOUR KILLS IS YOURS. B, BACKSPACE, a press beside the list, or six seconds without an answer:
the list again, with the round where it was. LEAVE takes no press that began within 0.35 s of the question, so a double
tap on the old entry never leaves.

It is not asked where leaving costs nothing: with no round on, before the first wave with nothing spent, without a body
in the round yet, and in EVERY MAN FOR THEMSELVES in the calm before the fight or once out, when the share is paid at once.
Somebody out of lives in Classic or Campaign IS asked: the round pays them if they are still there at its end, and
nothing if they have gone (`leave_pay` in the rig measures both). `UITheme.Pause` has the switches: `AskBeforeLeaving`,
`AskWhenOut`, and its times. The server decides as it always did.

## docs/ARCHITECTURE.md, the table row of `UI/PauseController.lua`, added to its last cell

; LEAVE MATCH asks in the list itself what it costs (`leaving`, `UITheme.Pause`)

## docs/ARCHITECTURE.md, the table of client files, a row after `UI/InfectedController.lua`

| `UI/PlayedInfected.lua` | `"PlayedInfected"` | a zombie player's own line in VERSUS: kind, health with its number, the key and what JUMP does. `getVerb()` and `padHas(action)` for TouchController; sets `TeamPanel.under` and `HudController:setUnarmed`. Reads the body VersusTeamChanged names, or the one in `Workspace.Infected` marked `FL_Controller` |

## docs/ARCHITECTURE.md, the row of `UI/TeamPanel.lua`

`TeamPanel.under` is how much stands under the panels (a zombie player's own line), as `TeamPanel.over` is for what stands on them.

## docs/ARCHITECTURE.md, beside "The lobby's clock ends." (line 1356)

- **It ends sooner when nothing is open.** The map and the difficulty voted for, and everybody on the server has picked
  (a vote counts as a pick, except into a mode against other players): 8 s are left (`LobbyCountdownDecided`), alone on
  the server 5 (`LobbyCountdownAlone`). It only ever takes time off. Not in the first round of a party's own server,
  whose people arrive one by one, not while a party here is on its way out (`LobbyService:isSending`) or somebody
  searches, and not with one map in the roster, where there is no vote (`nothingOpen` in MatchmakingService).

## README.md, "## Tuning the game"

`GameModeConfig.Matchmaking.LobbyCountdownDecided` and `LobbyCountdownAlone`: seconds to the next round once everything is
voted for. At 20 they do nothing. `GameModeConfig.Versus.OwnLine`: a zombie player's own health on the glass.

## scripts

`screen_edges.py` lists FL_PlayedInfected; `touch_hud.py` has the new lines and pin of HudController and TouchController, and the words JUMP can say for a zombie player.
