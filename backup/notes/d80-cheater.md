# cheater: the watch, the owner's buttons and the new messages, as somebody who means harm

Base: d80b1. New tests: `tests/rig/scenarios/cheater_watch.luau`, `cheater_book.luau`, `tests/rig/scenes/cheater_page.luau`.

## The ten things I thought most likely, and what came of them

| # | Thought | Came of it |
|---|---|---|
| 1 | `excuse` can be had again and again with a Tool of the pack | **true**, closed |
| 2 | Hovering low counts as standing | **true, and worth more than flying**: 5 to 8 studs up, or over the horde's heads, no claw reaches; closed |
| 3 | Somebody else can be made to look like a cheat | **true** (thrown or pushed with something loose one's own machine moves), and with Act on they were put out of the round; closed |
| 4 | The book is empty after going out and in again | **true**, closed |
| 5 | The owner's count of the day can be filled by one person who comes and goes | **true**, closed |
| 6 | Flying fast is easier to miss than flying slowly | **true** (from about 45 studs a second on), closed |
| 7 | A press can be made to look like USE from far away | **true** (a downed friend who steps out from under it), closed |
| 8 | BouncerAct, BouncerNews, MenuSeen, LeaveMatch: something to gain or an answer to get | held |
| 9 | Memory that grows with joins or messages | held: 200 people who came and sent everything left 47 KB each in the test engine, 41 in 80c, and most of both is the engine's own |
| 10 | A first round's short clocks, a new account that never finishes | held: 35 seconds less to wait, and nothing paid. The medkit for newcomers was there every round in 80c already |

## Findings

All shown by `cheater_watch` / `cheater_book`: they fail on the first tree and pass here.

1. **An honest player could be put out of the round, or banned, for what a cheat did to them.** A changed client gives something loose that its machine moves an enormous speed and throws a friend with it. The second time in 20 seconds the friend had JUMPED ACROSS THE MAP in the book, at the fifth (Act on) they were out of the round. Pushed along in front of it: TOO FAST. Now a body that goes by its own speed is written down as `Flung`, WAS THROWN ACROSS THE MAP, is put back with Act on, and is never put out for it; and nothing is said about somebody who has something loose beside them that another player's machine moves. (`part=others`)
2. **Honest: hopping over a bad line was FLEW.** On a line that brings a place now and then, somebody who hops was "in the air". Two causes, both the watch's own: signs of life from before a hang were counted for it, and a glide after a hang counted as flying. (`part=lines`, first tree, seeds 1 and 12.) Whoever hangs in the air while their messages come in is noticed after 3.5 s and not 2.5.
3. **Hovering at 4.6 to 8 studs over the ground, or as far over the horde's heads, was standing.** A Common's reach shrinks by 2.2 for each stud of height, so nothing of it arrives there. Over a horde that runs nothing at all was looked at ("carried"). Now: higher than their legs over whatever is there, nothing beside them, three seconds, within three studs up and down: `Air`.
4. **One shot of the pack's Slingshot every two seconds, and one could fly for ever.** Whoever is excused by their own Tool is asked now whether they come down (20 studs of up and down in 2.2 s, a thrown body does four times that).
5. **Flying in circles at 45 to 160 studs a second was never noticed.** Every look was a "leap", and a leap was never something of their own. Two leaps in a row, each another way, are now.
6. **Riding something loose of one's own** that says it moves: nobody looked. Closed, but not for what belongs to the map (lifts, carts).
7. **Out and in again and the book was empty.** It goes on where it was, for the half hour BouncerService keeps those who left; also when the old line has not been noticed to be dead yet.
8. **One person who came 20 times was 20 in LOOKED LIKE CHEATING, and 20 of those who played.** Counted by account now, in memory, until the day is over.
9. **USED THINGS FROM TOO FAR for a friend:** five presses on somebody who is down and whose game says they are elsewhere at that moment. A press on a person is not written down any more (it was refused before and is).

## What gets away still, and what it would cost to close

- **A fling and a teleport look the same.** Whoever gives their own body the speed that fits, and lands on the floor, is written down as thrown and not as a cheat (the first in 20 s not at all, as before). To tell them apart one would have to know what touched them; only their own machine does.
- **Within 2.5 s of a shot of the Slingshot or the rocket launcher a jump across the map is not looked at.** Asking for it would need the speed the Tools' own scripts throw with, which is only in the owner's place.
- Up to 1.2 times the speed, 42 a second while sliding, within 2.5 studs of a wall, 6 s after a throw: as in `watch`'s notes.
- Bobbing up and down by more than three studs between 5 and 8 over the floor looks like hopping. It brings one back into reach.
- Moving in bits of 1.4 s with 0.7 s of standing still in between, high in the air. (The price of finding 2.)
- **Honest, very rarely:** on the worst made-up lines (a place a second and a stop of 2.6 s on top, hopping all the while) one line in about sixty still brings one `Air`; on the first tree the same seed brought four. And one `Fast` in about 2,000 minutes of walking on bad lines (`watch_lines only=fuzz map=Clinton seed=71`): the trail had begun anew in the middle of a hang, so the drift the server had made up was not taken off again, and they were over the limit by one stud. That is in the old code; it was too small to touch a rule for. It is why one line under a name says nothing, and why `Act` stays off.
- Two who help each other: something loose of the one's beside the other keeps `Fast` and `Wall` quiet.
- **The numbers are not secret.** `WatchRules` and `GateRules` say that no client can read them. That is so, but the repository is public, and everybody can read them there. To make it true they would have to come from the owner's place (a ModuleScript in ServerStorage that is not in the repository). Not built: it is the owner's decision.

## Tried, and held

| What | How |
|---|---|
| every act of BouncerAct as a stranger, 200 of them, the owner against themselves | `bouncer_strangers`, both signals |
| nonsense to every remote, the new ones too | `bad_input` (1735 checks) |
| 200 strangers who come, send nonsense to all remotes and go | `cheater_book`; nobody else is touched, no error |
| invitations turned round: can somebody else's limit be used up? | read: it is counted by who asks and whom; no. Going out and in again starts it anew, which takes longer than the two minutes are worth |
| LEAVE MATCH with more arguments, twice, in the menu | read all six listeners: each takes the player and nothing else, and closes its page first |
| can a pause be ended, begun or kept by somebody else | `gates_pause`, `gates_people`; and read: only its owner's acts count |
| a purchase that is only said, 60 times over | read: one question to Roblox for each pass and visit |
| a wall, a board or a turret put where somebody walks, so that they are "through a wall" | read: all of them stand in Workspace beside the map, and only the map is walls |
| lifted on something, and it goes away | they fall, and who falls is nobody |
| places that are no numbers, or without end | an endless one would have spoiled the sums of that body for good; one line, closed |
| hovering with Act on | put back onto the floor each time, out at the fifth |

## With the others' mends

The mends of `honest` and `company` go into mine by lines without a conflict (tried with diff3 on their trees of 09:45), and the joined one was run: `cheater_watch`, `watch_cheats`, `watch_honest`, `watch_acts`, `gates_guns`, `honest_dice`, `honest_cost`, `watch_lines only=round` in four modes. Without `honest`'s `Habits.wasThere` the last one writes `Hits` against bots whose line hangs: my tree alone still does that, it is theirs to mend and they have.

## Changed

`src/server/Security/MoveWatch.lua`, `WatchRules.lua` (new words `Legs`, `Low`, `LowDoings`, `Bob`, `OwnDoings`, `OwnShots`, `Hangs`), `Watchbook.lua` (kind `Flung`; counts by account), `BouncerService.lua` (`earlier`), `BouncerConfig.lua` (`Flung`, in `Order`), `NativeToolService.lua` (one word: `excuse(..., true)`), `SurvivorService.lua` (one condition).
All of the watch still only counts (`Act = false`).

## For docs/ARCHITECTURE.md

- `Security/MoveWatch`: `excuse(player, seconds, why, own?)`: `own` when not the server moves the body but something in the player's hand; then it is still looked at whether they come down again.
- `Security/Watchbook`, `Flung`: thrown at a speed of the body's own. It can be somebody else's doing, so nobody is put out for it.

## For docs/BACKLOG.md

- `WatchRules` and `GateRules` are in a public repository. Whoever reads them knows how much is just little enough.
- A line of the client's own ("I am here", once a second) would close the largest gap of the watch (see `watch`), and tell a fling from a teleport if it said what touched it.

## For tests/rig/README.md

| `cheater_watch` | ways past Security/MoveWatch for somebody who has read it, ways to have it write somebody else down, and the honest things that look like either (`part=self`, `others`, `honest`, `lines` with `seed=` and `sets=`) |
| `cheater_book` | the owner's pages against somebody who wants them wrong: out and in again, twenty times in a day, and `joins=200` strangers who send everything there is |
| scene `cheater_page` | WHAT PLAYERS SAY with every kind of thing that can be noticed |

## Real Roblox

1. Two players in the published game or Studio (2 clients), `FL_DebugTest = "Watch:on"`. Client A's command bar: `local h = game.Players.LocalPlayer.Character.Humanoid; h.HipHeight = 6`, walk about for five seconds over open ground. `Watch`: `Air`. Set it back to what it was.
2. Slingshot of the pack: shoot the floor over and over for half a minute, high and low. `Watch`: nothing noted.
3. Hop (space held) for a minute with Incoming Replication Lag 0.5. `Watch`: nothing noted.
4. The owner: a friend who has a line under their name leaves and comes back. The line is still there.

## Last results

`all signals=immediate` on this tree, on the final code: 170 of 172 fine. The two:
- `gates_flood`: it looks into the book after Eve has been sent to another server, and her page goes with her since the parts were joined. The game notices her every ten seconds. The same on the first tree; `honest` and `company` have mended the test.
- `watch_lines` (the round): one `Hits` against a bot whose line hangs. The same fault as above; `honest` has mended it in `Habits`, and with that it is clean.

`cheater_watch` both signals, `part=lines` on the final code with seeds 6, 18, 32, 42, 47, 48, 51 to 56: one `Air` (seed 53). The check scripts ran once before the last changes in MoveWatch: all but `pad_glyph_previz`, as before; afterward selene (0 errors, 7 old warnings), audit and remotes once more.
