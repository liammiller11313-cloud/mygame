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

(TABLE)

## How to run it

    python3 -I tests/rig/server.py . company_table [only=hunter,fuse] [ways=leaves,removed,banned,slowban,leavematch]
    python3 -I tests/rig/server.py . company_table ways=leavematch,twice,putout,matchgone

