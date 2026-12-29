# cost: what alpha 80d asks of servers and phones

**Does a server or an old iPad have noticeably more to do than with 80c?** No. The watch costs a server about 2 in 100 of what it does with eight players and sixty zombies;
a client's menu is about 4 in 100 dearer (the strip about Beta, ten looks a second), a fight costs a client the same as before. Nothing new goes over the wire all the time.
**Does anything grow for as long as a server runs?** Nothing new that matters: under 1 KB for each person who was ever there. Something old did, in 80c as well: three services
kept every player who had left. That is mended.

All numbers are the test engine's. They compare two trees; they are not Roblox's milliseconds. The machine was full (load 8 to 13): two runs of the same thing differ by up to 10 in 100.

## Measured

Server, eight players who run and shoot, never fewer than sixty Commons (`cost_crowd`), ms of the processor for a second of play:

| Pair | 80c | 80d |
|---|---|---|
| one after the other, seeds 1 to 4, the least of four stretches | 189, 179, 192, 188 | 199, 213, 192, 194 |
| both at the same time, seeds 2, 3, 4 | 178, 179, 177 | 179, 190, 186 |

80d is above 80c in nearly every pair, by 0 to 6 in 100 where both ran at the same time. By the stack (`parts=1`) all of `Security/` with everything it calls is 1.8 to 2.1 in 100, two thirds of
that the one ray under each body. The rest of the difference is in the zombies' and the guns' own rays, whose number depends on how the fight goes (6,500 to 9,200 a second, up and down in both trees).

Whole rounds, eight bots kept alive, one server (`cost_evening`), ms a second of play:

| Round | 80c | 80d |
|---|---|---|
| Classic, 15 waves, first, second, third (seed 2) | 86, 154, 134 | 103, 121, 119 |
| the whole evening of 50 minutes | 352 s | 321 s |
| Campaign to the helicopter, first and second | 100, 132 | 117, 147 (second one a wave longer, more rays) |
| menu after the third round: memory | 52.8 MB | 46.4 MB |
| connections, after each round | 251, 251, 251 | 441, 441, 441 |
| remotes down in a second, Classic | 545, 622, 690 | 517, 557, 584 |

The 190 more connections are GateService's, one on each remote, made once. No remote and no attribute was sent in 80d that 80c does not send; the new ones (MenuSeen, BouncerAct, BouncerNews, a refused
Callout) are single messages.

Client (`cost_phone`, iphone14, three pairs):

| | 80c | 80d |
|---|---|---|
| menu, with the strip | 34.0, 34.5, 34.0 ms | 36.0, 35.5, 35.0 ms |
| a round, trigger down | 51.0, 51.5, 55.0 | 53.0, 50.0, 52.0 |
| a Classic Tool in the hand | 43.5, 43.0, 47.0 | 45.5, 52.5, 45.0 |
| instances on the screens, menu | 5553 | 5635 |

`UI/LastCall` is 4 to 5 in 100 of the menu, `guardNativeTool` 0.5 to 1 in 100 of a frame with a Classic Tool. The 82 instances are the strip and its paper; nobody but an owner has anything of the bouncer's pages.

## Found

1. **Three services kept everybody who had ever been on the server** (80c as well). `CarryVisualService`, `NativeToolService` and `BoardService` put what listens to a player into the service's own
   trove, which is emptied when the server closes: 17 connections for each visitor, each holding the Player. Where Roblox destroys a Player who leaves, only the dead connections stay; where it does
   not, the whole Player with it. In the engine 37 KB for each visitor, 8 KB after the mend. Shown by `cost_twelve` (16 of 16 still held before, 3 after, and 3 with 80 visitors as well).
   Mended: a trove for each player, cut as they go.

## Run after the last change

Both ways of signals, 0 fails: `cost_twelve`, `boards_server`, `boards_horde`, `boards_off`, `inventory_pack`, `leaving`, `rejoin`, `leave_pay`, `joined_evening`, `classic_short`, `company_acts`, `gates_guns`, `newguns_round`,
`att_rounds_piles`, `boot`, `modes`. With immediate: `cost_evening rounds=3 seed=3` (441 connections after each round). Scenes `last_hands_friend` on pc1080 and iphone14, `cost_phone` on ipad9 and pc1080, `engine` on pc1080. All check
scripts but `pad_glyph_previz` (failed before). selene 0 errors, 7 warnings. `all` was not run.

## Read, and right

- `Security/MoveWatch`: each body 6.7 times a second, a ray, and a box where the ray finds nothing. A second ray for walls in a look that brings something new. The search for a way round a wall has its 360 rays as an
  end and is asked at most every 0.6 s for one body. `looks` holds 8 s, `heard` 40, `times` is emptied at each round's start, `watches` as the round ends and as somebody goes.
- `Habits`: `trail` 12 s, `strange` 5 for each of four words, `clocks` one for each gun in the hand, `tokens` three; all gone with the player, and a page made by a last message of somebody who has gone is thrown away at the next look.
- `Watchbook`: `counted` and `playedOn` by account, emptied each day; `pages` as they go.
- `BouncerService`: `left` at most 60, `bans` at most 200, `out` and `byRoblox` only who was removed. `names` keeps a name for each account until the server closes, some 150 bytes. `earlier`, `turned`, `copies`, `desks`, `lookers` are weak and hold nobody.
- `StairsService`: once a second, and only while somebody new is there. `LeaveMatch`: as many listeners as before.
- With all services but the three above, none of the four new ones keeps a Player who has left (tried with a server without those three).
- `GateService`: one addition for each message. The stores: one write of the day's page more now and then, one for each new account (`saves` has the count).

## Left alone

- **`shoved` in MoveWatch is the dearest thing in it.** It asks for every part within 12 studs of two places, at every look in which somebody was quicker than their legs, and not only when something is about to be held
  against them, as its comment says. With all eight on bad lines the watch is 4.6 in 100 of the server instead of 2 (3.5 of that is `shoved`); with eight who run three times too fast through a crowd 10 in 100. One
  cheat is about 1. Cheaper would be to leave the folder `Infected` out of the box (its bodies are the server's). Not done: it decides whom the watch believes, and that is not to be touched on the morning it goes out. For the BACKLOG.
- **Memory after each of eight rounds with two new guests each** (`att_rounds_piles`, garbage thrown out each time): 80c 31.8 to 41.9 MB, 80d 32.4 to 41.6, mended 32.1 to 41.5. About 1 MB a round in all
  three, with no table, connection or instance that the scenario counts growing. So it is not new. How much of it is the engine's own (it writes down every call to a store and every message) and how much the game's I have not found out.
- RoundBook keeps a page, and with it the Player, of everybody who was in a round until the next one begins. By design, and it does not add up.

## For tests/rig/README.md

| `cost_crowd` | no test but a measuring: what a second costs a server while eight fight sixty Commons (`parts=1` how much of it is Security/, `cheats=8`, `lines=1`), for one tree after the other |
| `cost_evening` | whole rounds one after the other on one server, kept alive: the processor's time, rays, what goes over the wire (`wire=1` by name), and memory, instances and connections in the menu after each (`mode= rounds=`); connections may not grow |
| `cost_twelve` | what a server keeps of people who have gone: `joins=` guests who fight and leave, and in the next round nothing holds their Players any more |
| scene `cost_phone` | what a second of the menu, of a fight and of a Classic Tool costs a client, and the share of what 80d added |

`client/main.luau` gives scenes `stacks` (the runner's `profile`), `collectgarbage` and `gcinfo`.

## For docs/ARCHITECTURE.md

What a service connects to one player goes into a trove of that player's, cut in PlayerRemoving, and never into the service's own.

## For docs/BACKLOG.md

- [ ] MoveWatch, `shoved`: without the folder `Infected` in its box, or asked only when something is about to be written down.

## To try in real Roblox

In a published server after an evening: F9, Server, Memory, `LuaHeap` and `Instances`, as eight are there and again hours later with eight. They should be about the same.
