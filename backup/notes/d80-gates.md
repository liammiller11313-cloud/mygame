# gates: everything a changed client can send (alpha 80d)

## What was built

| File | What |
|---|---|
| `src/server/Security/GateRules.lua` (new) | every number and every switch of this part. On the server only |
| `src/server/Security/Habits.lua` (new, a plain module) | tells a bad moment from a habit: `hurry` (guns, blades, shoves, Tools ahead of the clock), `shotFrom` + `look` (a shot from where the body never was), `reach` (USE from far away, again and again), `played` (a special in VERSUS that outruns its legs), `strange`, `mayAsk` (how many answers one button gives), `paused`. It only counts and writes into `Watchbook`; what refuses are the callers |
| `src/server/Security/GateService.lua` (new, in the bootstrap's list) | counts every message of every client (`Flood`), runs `Habits.look`, forgets who leaves |
| `Combat/BallisticsService`, `Combat/MeleeService` | count what is asked for; a direction of 1e30 is no direction; nothing in a pause |
| `Round/PauseService` | `refuses(player)`: nothing is done in a paused round; whoever goes on asking for six seconds ends the pause |
| `Combat/ProjectileService`, `Survivors/InventoryService`, `Survivors/SurvivorService`, `Level/PuzzleService`, `Round/Campaign/TowerPuzzles`, `Abilities/AbilityService` | ask `Habits.paused` at the place where they take the word; abilities (turrets, strikes, the walrus) stand still in a pause |
| `Economy/PassService` | `askAgain`: Roblox is asked again 4 and 12 minutes after "I have bought it" |
| `Round/LobbyService` + one line in `UI/PlayController` | `mayInvite`: four invitations from one player to the same other in two minutes; the fifth reads YOU HAVE ASKED THEM A LOT. GIVE THEM A MINUTE. |
| `Round/RequisitionService`, `Economy/CodeService`, `Round/RoundService` (READY) | `Habits.mayAsk`: eight at once, then one every 0.4 s |
| `Round/VersusService` | tells `Habits.played` where the body is, four times a second |
| `Survivors/NativeToolService` | a Tool that goes on firing without a reload is counted |
| `tests/rig/server/engine.luau` | `G.listeners()` names the remotes somebody answers, and not all 160, now that one service listens to every one |
| `tests/rig/scenarios/gates_*.luau` (10), `pause.luau` | see below. `pause` had its player shoot on behind the open menu: she rests now, as the real menu makes her |

## Switches (all in `src/server/Security/GateRules.lua`), as handed over

`Enabled = true` (all the noticing), `Paused.Refuse = true`, `Invites.Times = 4` (0: no limit), `Answers.Burst = 8` (0: no limit),
`Pass.Ask = { 240, 720 }` (empty: never), `Shots.Ahead = 8`, `Stray.Far = 12`, `Again = 5 in 30 s`, `Reach = 1.5 times and 12 studs`,
`Played`, `Flood = 1200 in 10 s`, `Paused.Acts = 5`. With the first five off the game is 80c (`gates_off`), but for one thing without a
switch: a direction longer than a million studs is refused, which no honest game sends.

## What was found, and is closed

1. **A pause was a shooting gallery.** Somebody alone pauses; the horde, the clock and the Director stand still; a changed client goes on
   shooting, throwing, looting, solving. Every kill was paid, counted, ranked and good for badges. Nothing asked for in the round is done now
   while it is paused.
2. **And a turret did it for everybody**, with no changed client at all: put one up, press P, and it shot the frozen horde for as long as the
   menu was open. Turrets, strikes and the walrus stand still in a pause now. Their time runs on, as it did.
3. **An invitation in somebody's face for ever.** INVITE, leave the party, INVITE: 51 cards in 110 seconds on somebody else's menu, and
   NOT NOW never counted, because it was taken back before it could be pressed. Four in two minutes now.
4. **An answer for every message.** Requisitions and codes answered each of 2000 messages a second. Eight at once, then one every 0.4 s.
   READY flickered on everybody's screen as fast as a client liked: the same limit.
5. **A pass that was only said to be bought** is asked about again and stands in the book when Roblox still says no. Nobody loses one.
6. **A direction of 1e30** passed as a number (it becomes 0 or not-a-number as a unit vector in Roblox).

## What is noticed and not refused

`Shots` (three times too fast is there after 5 s, two guns by turns after 3 s), `Hits` (shots from 12 studs and more beside one's own body,
round a corner, over and over: after about 13 s), `Reach` (USE from half again as far as an arm reaches and 12 studs more, five times in 30 s),
`Flood` (more than 120 messages a second for ten seconds), `Pass`, and `Fast` for a special somebody plays in VERSUS (MoveWatch looks at
survivors only). Whole rounds in four modes with four bots whose lines hang for up to six seconds: not one note (`gates_honest`).

## All remotes with a listener, by what a cheater would gain

| # | Remote | What the server takes the client's word for | Tried | Came of it |
|---|---|---|---|---|
| 1 | `FireWeapon` | where the camera was (18 studs), which way, which zombies were seen where | 3 times too fast with 8 guns, two guns by turns, from behind a wall, 60 studs off, round a corner, a zombie "seen" in the open, from the floor, a pin, the grave | held: never more shots than the gun has, none through a wall. Round a corner within 18 studs it hits: noticed now |
| 2 | `SetPause` | that somebody is in a menu | playing on in it | **was open, closed** |
| 3 | `PromptGamePassPurchaseFinished` (Roblox's) | that it was paid for | said without paying | has it for the visit, by design; **noticed now** |
| 4 | `SwingMelee`, `Shove`, `SlideTackle` | which way, which Commons | 100 a second at a Tank, 1e30 | held (0.85 of the pace); noticed |
| 5 | `BeginInteract`, `CancelInteract` | what is meant | a revive from 60 studs, begun and dropped 20 times a second, a kit in no time | held: a revive never takes less than its time |
| 6 | `SubmitVaultCode` | the code | 1200 codes in two minutes; looked for in every attribute and sign | held: about 20 real tries in two minutes, and the code is nowhere before the papers are read |
| 7 | `ClaimStockpile`, `CollectClue`, `OpenGenerator`, `SubmitGenerator`, `PullFuse`, `LightBeacon`, `UseDoorway` | which prop | all of them from afar, wrong and out of turn, and from inside the shut room | held on all four maps; from afar noticed |
| 8 | `TowerPuzzleAct`, `CampaignBlack`, `IntroDone` | which act and answer | every act on every prop from afar and with wrong answers, the escape before its time | held |
| 9 | `UseItem`, `ThrowItem`, `SwitchSlot`, `ReloadWeapon` | which slot, where from | healing with nothing, without the time, throwing nothing, rounds from nowhere (`newguns_rules`) | held |
| 10 | `RequestAbility`, `PurchaseAbility`, `SetAbilitySlot` | which slot, where to (clamped) | 240 asks in 12 s, slots swapped in between, not owned | held: one use |
| 11 | `PurchaseItem`, `BuyLook`, `SmithBuy`, `BuyGift` | an id | everything there is with an empty purse; two things for one price in one moment; bought and gone in one frame | held |
| 12 | `TakeGift`, `ClaimDailyLogin`, `TourDone`, `ClaimPassTier` | nothing | before the profile, 60 times over | held: once each |
| 13 | `SetLoadout`, `SetActiveLoadout`, `SmithFit`, `WearLook`, `SetWornReward` | ids | every gun, part, paint, card and title that is not theirs | held. A minute of changing clothes writes the store four times |
| 14 | `RequestMode`, `LeaveMatch`, `QuickMatch`, `FindAnotherServer` | a mode | ten trips to the menu for a new body | held: they watch |
| 15 | `PartyInvite` and the other party remotes | whom | the same person again and again; throwing out, starting and answering for others | **invitations were open, closed**; the rest held |
| 16 | `RequestInfectedSpawn`, and the ghost's own body in VERSUS | a kind; where the ghost is | before the fight, a kind not on offer, two bodies, as a survivor; three times too fast, across the map | held; the body goes where its player's game says: noticed now |
| 17 | `SetReady`, `CastMapVote`, `CastDifficultyVote` | yes or no, an id | two votes, READY for others, flicker | held; flicker **closed** |
| 18 | `RequestRequisition`, `RedeemCode` | an id, a text | codes tried, 2000 a second | nothing gained; the answers **closed** |
| 19 | `PingLocation`, `SendCallout` | a place and a part, a line | 400 in ten seconds | held: seven came through (the part `words` owns the lines) |
| 20 | `TurretInput`, `WalrusInput` | where to aim, trigger down | 2000 a second | held: the server has the pace |
| 21 | `SetSprintState`, `SetCrouchState`, `SetSlideState`, `SetAimState`, `SetIdle`, `MapReady`, `SetDifficulty` | what the player does | floods | held: wind, pace and cone are the server's |
| 22 | `CreateLobby`, `JoinLobby`, `RequestServerList`, `RequestLeaderboard`, `RequestProfile`, `RequestProgression`, `RequestSettings`, `SaveSettings`, `SetLoadoutName`, `SetPurchaseGoal`, `SmithName`, `SendFeedback`, `AskFeedback`, `RequestPassPurchase`, `RequestInitialState` | a word, or nothing | floods | held: none costs the server more than some 45 millionths of a second or sends more than a handful of answers |

## Decided

- Everything a bad line could look like is counted, never refused. A limit refuses only where no thumb gets (eight presses at once, then
  2.5 a second).
- A shot from up to 18 studs beside the body stays allowed, as it was: a slide or a rocket jump on a slow line is that far off.
- `Shots` is measured by how far somebody is ahead of the clock (8 seconds of shots), not by how many are refused: a line that hangs brings
  a burst and gets most of it refused already, as in 80c, and that is no sign of anything.
- The pass is asked about at 4 and at 12 minutes, and only a second no is written down. Whoever leaves before that is not noted.
- Whoever shoots on in a pause for six seconds has the pause ended. A menu cannot do that, a pause that got stuck can, and there the
  player would stand before a frozen horde with a gun that does nothing.
- VERSUS: the played special is looked at here and not by MoveWatch, because its body is the server's and only the ghost is the player's.

## Not closed, and why

- The first shot after changing guns needs no time to draw on the server, and a gun that has to spin up needs none either. Refusing it would
  cost somebody on a slow line their first shot. By turns over seconds it is noticed.
- The spread of a shot is known to the client before it fires (that is what makes the tracers true), so a changed one can aim against it.
  Nor can a server see an aimbot.
- The four Classic Tools run their own scripts, which only exist in the owner's place. An empty one can be fired past our magazine; noticed
  when it goes through `Activated`, not when a client talks to the Tool's own remote. The engine has no such scripts, so that is not proven.
- A pipe bomb or a rocket that was in the air when the pause came still goes off in it.
- Roblox may go on answering "no" for a while about somebody it was asked about before they paid (it keeps its answers for a time, and
  how long is not known here). Then an honest buyer would get the line for the pass after 12 minutes. Nothing happens to them, but the owner
  must read it as "look at the sales page" and never as a reason to ban. If the line shows up beside people who did pay, make the second
  number in `GateRules.Pass.Ask` larger, or the list empty.
- Flying into a shut loot room is `watch`'s. Inside it nothing can be taken before it is open.

## For docs/ARCHITECTURE.md (under "Server modules")

    ### `Security/GateRules.lua`, `Security/Habits.lua` (plain modules), `Security/GateService.lua` → `"GateService"`

    What a client says that cannot be. Every handler refuses for itself, silently and by its own rules; Habits is told of what was asked for
    and finds out whether it goes on (`hurry`, `shotFrom`, `reach`, `played`, `strange`), and only that is written into `Security/Watchbook`.
    GateService hears every remote beside whoever answers it and counts (`Flood`). `Habits.mayAsk(player, what)` is for a handler that answers
    every press in words. `Habits.paused(player)` is asked by everything a survivor can do: in a paused round (PauseService) nothing is done.
    A new remote that acts on the round asks it too. The numbers are GateRules' and never go into `src/shared`.

## For docs/BACKLOG.md (under "Still open")

    ### Throwables and rockets do not stand still in a pause
    A pipe bomb that was thrown before P is pressed goes off among a horde that stands still (ProjectileService, the fuses run on os.clock).

    ### The Classic Tools and an empty magazine
    Their own scripts fire whether our magazine is empty or not. Noted when it shows (NativeToolService); to close it the owner's Tool scripts
    would have to ask the server's count.

## For tests/rig/README.md (table of scenarios)

    | `gates_flood` | `per=2000` messages a second to every remote with a listener, in the menu and in a round: what one costs, what comes back, what the others get, and who is noticed for it. `table=1` for all of them |
    | `gates_guns` | more shots, hits and rounds than there are: too fast, two guns by turns, blades, from behind a wall, round a corner, from the floor, a pin and the grave, an empty Tool; and an honest hand whose line hangs (`only=` `hang=`) |
    | `gates_honest` | whole rounds in every mode with lines that hang: nobody stands in the book (`mode=` `map=` `hang=` `every=` `skill=`) |
    | `gates_money` | guns, looks, parts, abilities, gifts and titles for nothing; a pass that was only said to be bought, one Roblox answers late for, one it does not answer for (`only=things/pass`) |
    | `gates_off` | every switch of Security/GateRules off: alpha 80c |
    | `gates_pause` | playing on in one's own pause, and a turret that was there before |
    | `gates_people` | what can be done to others: invitations, votes, READY, a pause in company, revives and heals in no time, an ability twice, the menu for a new body, pings |
    | `gates_rooms` | the loot room of each map, the vault's code and the light towers without the work |
    | `gates_versus` | the infected side of VERSUS: a body before its time, and one that outruns its legs |

## To try in real Roblox

1. **Pause alone.** Classic alone, a turret up, P: the horde and the turret stand still. RESUME: both go on, and the first shot fires.
   Hold the trigger while pressing P: at most one shot is lost, the menu stays, the pause stays.
2. **A pass.** Buy one (or use a test account): the gun is there at once and still there after a quarter of an hour. In the Output there is no
   error of PassService.
3. **Invitations.** Two accounts in the menu: INVITE, LEAVE, INVITE and so on. The fifth within two minutes reads YOU HAVE ASKED THEM A LOT.
   GIVE THEM A MINUTE.
4. **An evening with a friend on a bad line** (a phone on mobile data): the owner's list says nothing about them.
