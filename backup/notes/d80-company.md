# company: rounds with several people

## What I expected to be wrong before I ran anything

1. somebody carried or held is removed and the special keeps holding nobody
2. a helper is removed and the one on the floor keeps half a bar, or can be helped by nobody else
3. a thing the round needs (fuse, gas can, key, golden gun, Wally) goes with whoever is removed
4. a turret's seat, a bench, a hold or a generator's panel stays taken
5. the READY gate or a vote goes on counting them
6. a BAN Roblox takes long for, or never answers, leaves the owner without an answer and the person in the round
7. somebody removed comes back again and again: what do the others notice of it?
8. LEAVE MATCH heard twice, or in another order, through the new door
9. the wheel with a filter that is late or silent
10. the watch, with Act on, hurts somebody in a crowd of eight

1 to 5, 8 and 10 hold. 6, 7 and 9 were wrong and are mended.

## Findings

| # | What | Who suffers | Shown | Mended |
|---|---|---|---|---|
| 1 | A line off the wheel waited for Roblox's filter as long as it took. After eight seconds HELP was still said, about a moment that was over; and with a filter that never answers `record.lineAsked` stayed set, so that player could say nothing more for the rest of the visit, and read no reason. | every player whose filter call is slow; how often is Roblox's doing | `company_words` (6 fails before) | `SurvivorService`, the `SendCallout` handler; `CalloutConfig.LineLate = 3`. Later than that is NOT SENT. TRY AGAIN IN A MOMENT, and the wheel is ready again. A late answer is still remembered, so the second try goes at once |
| 2 | Whoever was removed could knock at the door as often as they liked, and each time everybody in the round read "ANA has dropped out." | the whole team: the one who was put out can go on bothering them | `company_acts` (6 captions in 18 s before, none now) | `BouncerService:turnedAway(player)`, asked by `RoundService`'s PlayerRemoving |
| 3 | A BAN that Roblox never answers kept its lock on that person until the server closed: LET BACK IN and every other press on them were ignored without a word, while the page says TRY AGAIN. | the owner, and somebody banned by mistake | `company_acts` | the lock ends after 20 seconds (`BUSY_FOR`), which is when the owner's screen says NO ANSWER CAME |
| 4 | After a dropped line somebody can be back before Roblox has taken out the Player they had (the game knows that and provides for it in several places). REMOVE and BAN then put out one of the two, the old one, and the person played on; the owner read "IS OUT OF THIS SERVER". | the owner; rare | `company_acts` (6 fails before) | `BouncerService.putOut` goes over everybody with that UserId, and the check four seconds after a BAN calls it as well |
| 5 | `gates_flood` failed on the joined tree: Eve is sent to another server in its last step, and `MoveWatch` now takes her page out of the book as she goes. The game is right, the test asked too late. | nobody | the scenario itself, on `first/tree` | the test remembers what stood about her before each step |

No finding of mine changes what the others in a round are left with when somebody is removed or banned: that was right.

## The table: every state against every way out

Six people each time, a server of its own for each cell, looked at after 1 s, after 6 s, and in the next round. "=" is: the others are left with what they are left with after somebody has closed the game; nobody is held, helped or counted by somebody who is gone; the next round comes with a body for everybody.
SLOW BAN: Roblox takes ten seconds; the person plays on for four and is then put out.

| She is | cell | REMOVE | BAN | SLOW BAN | LEAVE MATCH | what the others are left with |
|---|---|---|---|---|---|---|
| well, in a wave | `healthy` | = | = | = | sound |  |
| dead | `dead` | = | = | = | sound |  |
| on the floor | `down` | = | = | = | sound |  |
| on the floor, Ben is getting her up | `helped` | = | = | = | sound | Ben's hands are free at once, he walks as fast as before |
| getting Ben up | `helping` | = | = | = | sound | Ben is down with an empty bar; Cat gets him up. Slow ban: she finishes it in her four seconds |
| hanging | `hanging` | = | = | = | sound |  |
| being pulled up | `pulled_up` | = | = | = | sound |  |
| under a Hunter | `hunter` | = | = | = | sound | it lets go and goes for the next one |
| ridden by a Jockey | `jockey` | = | = | = | sound | the same |
| carried by a Charger | `charger` | = | = | = | sound | the same |
| on a Tongue | `tongue` | = | = | = | sound | the same |
| healing herself | `healing` | = | = | = | sound |  |
| healing Ben | `heals_ben` | = | = | = | sound | Ben's bar is gone, nobody by him |
| being healed by Ben | `healed_by_ben` | = | = | = | sound | Ben still has his medkit |
| with a defibrillator over Ben | `defibbing` | = | = | = | sound | Ben is dead as before |
| in her own turret | `in_turret` | = | = | = | sound | closed, removed, banned: it stands and shoots until its time is up, nobody in it. LEAVE MATCH takes it away. As in 80c |
| in Ben's turret | `others_turret` | = | = | = | sound | Ben can sit down in it |
| carrying Wally | `wally` | = | = | = | sound | he stands on the ground |
| at the workbench | `bench` | = | = | = | sound |  |
| as a walrus | `walrus` | = | = | = | sound |  |
| a pipe bomb in the air | `pipe_bomb` | = | = | = | sound |  |
| a molotov burning | `molotov` | = | = | = | sound |  |
| with the golden gun | `gold` | = | = | = | sound | it lies there, Ben can take it |
| the last one up | `last_up` | = | = | = | sound | the round is lost, not later than otherwise |
| at the READY gate, not ready | `gate` | = | = | = | sound | 2 of 5 |
| at the READY gate, the only one it waits for | `gate_last_one` | = | = | = | sound | it opens |
| in the first second of the first wave | `first_second` | = | = | = | sound |  |
| in the frame before the round is won | `last_second` | = | = | = | sound |  |
| over the results | `poster` | = | = | = | sound |  |
| in the escape's film | `escape_film` | = | = | = | sound |  |
| in the film at the start | `film` | = | = | = | sound | it goes on |
| carrying the fuse | `fuse` | = | = | = | sound | Ben finishes the puzzle |
| carrying the gas can | `fuel` | = | = | = | sound | the same |
| with the key | `key` | = | = | = | sound | the same |
| pouring | `pouring` | = | = | = | sound | the same |
| at the fuse box, connecting | `panel` | = | = | = | sound | the same |
| in the light tower's circle | `ring` | = | = | = | sound |  |
| Clinton's clues, one found | `clues` | = | = | = | sound | Ben opens the room |
| Zombieville, a generator's panel open | `generators` | = | = | = | sound | the same |
| Crossroads, a beacon lit | `beacons` | = | = | = | sound | the same |
| Backrooms, a box switched | `boxes` | = | = | = | sound | the same |
| EVERY MAN FOR THEMSELVES | `rival` | = | = | = | sound | their place is kept as after a lost line; LEAVE MATCH gives it up |
| VERSUS, a ghost | `versus_ghost` | = | = | = | sound | the sides are filled up again |
| VERSUS, a special | `versus_special` | = | = | = | sound | the same |
| VERSUS, a special that holds somebody | `versus_holds` | = | = | = | sound | whom it held is free |
| VERSUS, a survivor | `versus_survivor` | = | = | = | sound | the same |

"Sound" for LEAVE MATCH: the same rules hold (nobody held, helped or waited for, the next round comes); by design it is not the same as closing the game. LEAVE MATCH pressed twice, and done by the server (`LeaveMatch.putOut`), is in every cell what one press is; pressed in the moment the game is closed it is sound in every cell.

Before there is a round (`company_lobby`: host of a party, guest, asked, asking, on the way to the party's server, searching, map vote, difficulty vote, map loading): REMOVE, BAN and SLOW BAN are "=", and those who are left get their round.


## How to run it

    python3 -I tests/rig/server.py . company_table [only=whole, or hunter,fuse] [ways=leaves,removed,banned,slowban,leavematch]
    python3 -I tests/rig/server.py . company_table only=whole ways=leavematch,twice,putout,matchgone


## What else was tried

| What | How | What came of it |
|---|---|---|
| REMOVE twice in one frame, two people in one frame | `company_acts` | each out once, an answer for each |
| REMOVE while Roblox still thinks about a BAN of the same one | `company_acts` | not listened to; they are out four seconds after BAN all the same, and the ban holds |
| the owner on the floor, dead, in the menu, with the film running, gone from the server in the same moment | `company_acts` | everything works; a ban goes on without the owner and is on the page when they come back |
| the lobby, the READY gate and the film while a removed person knocks every two seconds | `company_acts` | the round begins, the gate opens |
| evenings of the dice (`att_rounds_evening`, `att_rounds_chaos`) in which people are removed and banned instead of leaving, Roblox slow or down now and then, everybody talking | `company_evening` | what those two hold everybody to holds |
| whole rounds by eight bots, the watch allowed to act, one removed, one banned, one out by LEAVE MATCH, everybody talking | `company_round`, all modes | nobody noticed, moved or put out |
| eight people on the wheel for a minute | `company_words` | never less than ten seconds between two of one person, 40 to 56 lines for each |
| who hears whom: VERSUS only one's own side; EVERY MAN nobody but oneself; whoever is dead is heard, whoever has left the match or the game is not | `company_words`, `company_round` and a small one of its own | right |
| a player whose chat is off and one whose chat is on | read `PlayerText.filtered`: `GetNonChatStringForBroadcastAsync`, no question about chat anywhere | both see the lines. Roblox's page allows that for ready-made words about the game |
| the server puts somebody out with the wheel, PAUSED or WHO IS HERE open, on a computer and a phone | scene `company_live` | the menu is up, nothing of the round stays (WHO IS HERE stays open over the menu and closes as ever), the others play on |

## Left alone

- While a turret's owner is gone the turret shoots on until its time is up; after LEAVE MATCH it goes at once. As in 80c, and it hurts nobody.
- Whoever closes the game with a medkit in use, a fuse in hand or a hold begun loses nothing for the team: that was all right in 80c already.
- A second owner who presses on somebody while the first one's BAN is still under way gets no answer for up to 20 seconds. There is one owner.
- The infected side of VERSUS cannot say lines off the wheel while they are ghosts or specials (the server drops them without a word). As in 80c.

## For docs/ARCHITECTURE.md

In "Remove and ban", at the end: `turnedAway(player)`: sent away at the door as they came in; `RoundService` says nothing of their going.
Under `Survivors/SurvivorService.lua`, in the line on `SendCallout`: later than `CalloutConfig.LineLate` seconds a line is not said any more.

## For tests/rig/README.md

| `company_table` | every state a survivor can be in, against every way out of a round (closing the game, REMOVE, BAN, a slow BAN, LEAVE MATCH, that twice, by the server, and with the game closed in the same moment): what the others are left with, and whether the next round comes (a handful; `only=whole` for all, a quarter of an hour; `ways=`) |
| `company_lobby` | the same before there is a round: parties, the search, both votes, the map loading |
| `company_acts` | the owner's buttons at the owner's worst moments, a Roblox that never answers, and whoever was removed knocking at the door |
| `company_words` | eight people on the message wheel, and a filter that is slow or silent |
| `company_evening` | the two evenings of the dice with REMOVE and BAN in the place of leaving (`which=evening` or `chaos`) |
| `company_round` | a whole round by eight bots with the watch allowed to act, a REMOVE, a BAN and a LEAVE MATCH in it (`mode=`, `map=`, `help=1`) |

Scene `company_live` (boot=0; `open=wheel`, `pause`, `list`): what somebody said goes with them; NOT SENT after three seconds; put out by the server and in the menu.

## To try in real Roblox

1. Two people in a round, one more friend: REMOVE the friend. They press play again on the same server three times: Roblox's window each time, and nobody in the round reads anything about it.
2. The friend is on the floor while the other one helps them: REMOVE. The helper can walk and shoot at once.
3. The friend carries the fuse of a light tower: BAN, 1 DAY (ask them first). The fuse lies where they stood and somebody else can take it.
4. Hold PING and say HELP right after joining, on a phone with a bad line: either the others see it at once, or NOT SENT. TRY AGAIN IN A MOMENT within about three seconds.

## What was run, on the final code unless it says otherwise

- All scenarios of the tree once with `signals=deferred`, one after the other (137, beside those that were run by themselves; `all` never got a place): no fail but one. `finds_round` with seed 1 and deferred has no free pad for the golden gun in any break; alpha 80c does the same with that seed; with immediate and with seeds 2 and 3 it holds.
- `company_*`: all fine; `company_acts` and `company_words` both ways of signals. The whole table was run before mend 4 and before the question to the bouncer moved a few lines up in `RoundService`; after them the handful it does by default, and dead, hanging, pulled up and healing.
- `bouncer_round`, `bouncer_strangers`, `words_wheel`, `words_rules` both ways; `bouncer_ban`; `bouncer_off` and `words_off` on a copy with the switches off; scenes `bouncer_live`, `words_live` (pc1080), `company_live` (pc1080, iphone14).
- Check scripts: only `pad_glyph_previz` fails, as before. `selene` 0 errors, 7 old warnings.
