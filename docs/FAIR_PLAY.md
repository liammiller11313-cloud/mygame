# Fair play

Since alpha 80d. For the owner of the game: what the server notices, where you read it, and what REMOVE and BAN do.

**The game never punishes anybody by itself.** It counts, and you decide. What it counts is a hint and no proof.

## What it notices

| You read | It means | An honest reason there can be |
|---|---|---|
| TOO FAST | farther than their legs could take them, for seconds on end | a very bad connection, once |
| FLEW | in the air for some seconds and not coming down | a very bad connection, very rarely |
| WAS THROWN ACROSS THE MAP | something hit them so hard that they flew far | **A cheater can do this to somebody else.** Never ban for this one |
| JUMPED ACROSS THE MAP | in another place from one moment to the next | a very bad connection, once |
| THROUGH A WALL | on the other side of something nobody walks through | a map part that was not there yet |
| SHOT TOO FAST | more shots or blows than the weapon can do, for many seconds; or a classic weapon that goes on firing with nothing in it | a connection that was gone for more than ten seconds with the trigger down |
| HITS THAT CANNOT BE | shots from a place where they never were | a very bad connection |
| USED THINGS FROM TOO FAR | doors, crates and machines from across the room, again and again | a very bad connection |
| FAR TOO MANY MESSAGES | more than a hundred a second, for ten seconds | none |
| A PASS ROBLOX DID NOT CONFIRM | their game said they bought one, and Roblox says no | **Switched off for now.** Roblox can say no about people who have really paid. One real purchase shows whether it can be used (`docs/BACKLOG.md`, "After a week of alpha 80d") |

`TOO FAST ×3, UP TO 2.4 TIMES` is three times, and at the worst 2.4 times as fast as possible. FLEW counts on every two seconds for as long as it lasts, so
`FLEW ×18` can be one single flight.

## Where you read it

- **WHO IS HERE** (TAB, or the round button at the top): a line in orange under a name, while they are in your server. Most have none. Only you see it. Whoever leaves
  and comes back within half an hour still has their line.
- **REMOVED AND BANNED**, at the head of that list: the same for whoever left in the last half hour.
- **SETTINGS, WHAT PLAYERS SAY**, at the foot of the count: how many people that day, in all servers together. No names, because none are kept. Everybody
  who played is in it, strangers too, and WAS THROWN ACROSS THE MAP there counts people it was done to.

It cannot see everything. Nobody can tell from the server that a computer is doing the aiming, and somebody who runs a little too fast is let go on purpose: it is worse to
pull an honest player around than to miss a cheater.

## What to do about it

| You see | Do |
|---|---|
| one word, once | nothing. Everybody has a bad moment |
| the same word again and again, or several of them | watch them for a minute. If you see it yourself: REMOVE |
| they come back and go on, or ruin rounds on purpose | BAN, 1 DAY or 7 DAYS |
| the same person again after that | BAN, FOR GOOD |

## The two buttons

| | REMOVE | BAN |
|---|---|---|
| What it is | out of this server, and not back into it while it runs | out of the whole game |
| For how long | until the server closes | 1 DAY, 7 DAYS or FOR GOOD |
| Other accounts of the same person | can come in | for a day or a week they can (brothers and sisters share an iPad), for good they cannot |
| What they read | "You were removed from this server. You can keep playing on another one." | "The owner of Fading Light has paused your visits for one day. You can play again after that." |
| Works | everywhere | only in the published game, with **Players > BanningEnabled** ticked in Studio. It is, unless somebody has switched it off (`docs/CREATOR_HUB.md`) |

Each asks twice, with the name in the question. A mistake is taken back on REMOVED AND BANNED with LET BACK IN. For somebody who is not here any more, type the name with the @ there.

Whoever you remove loses nothing they have earned: for the game it is the same as if they had closed it. Trying to come back in shows nothing to the others.
If only one server is running, Roblox sends them to that one each time, and then REMOVE keeps them out of the game until it closes.

**Never try FOR GOOD on an account of your own, or of somebody who plays on your devices.** It also keeps out the other accounts Roblox takes for the same person.

## After a week

The question is whether a line ever stands under somebody you know to be honest. Real cheaters are counted too, so a few people in LOOKED LIKE CHEATING are no
fault of the watch. If no honest player had one in a whole week, the watch can be allowed to act: `WatchRules.Act = true` in `src/server/Security/WatchRules.lua`. Then
whoever flies, runs far too fast, goes through a wall or jumps across the map is put back to where they last stood, and is out of the round at the fifth time. (Whoever was
thrown is only put back.) They can play the next one. Until then it only counts. If you are not sure, leave it as it is: nothing breaks.

To switch all of it off: `WatchRules.Enabled = false` there, `Enabled = false` in `GateRules.lua` beside it, and `BouncerConfig.Enabled = false` for the two buttons.
