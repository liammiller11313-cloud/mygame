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

    python3 -I tests/rig/server.py . company_table [only=hunter,fuse] [ways=leaves,removed,banned,slowban,leavematch]
    python3 -I tests/rig/server.py . company_table ways=leavematch,twice,putout,matchgone

