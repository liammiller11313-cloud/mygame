# bouncer: REMOVE and BAN for the owner

## What was built

New files
- `src/shared/Config/BouncerConfig.lua`: the switch, the times, the three spans with what Roblox shows for each, the words for what the Watchbook says (`words(notes)`).
- `src/server/Security/BouncerService.lua` (`"BouncerService"`): `isOut(userId)`, `debug()`; the remote, the list of bans, who has left.
- `src/client/UI/BouncerButtons.lua` (a helper): one strip of buttons for one person, with its questions. WHO IS HERE and the page both use it.
- `src/client/UI/BouncerPage.lua` (`"BouncerPage"`): REMOVED AND BANNED.
- `tests/rig/scenarios/bouncer_lib.luau`, `bouncer_ban.luau`, `bouncer_round.luau`, `bouncer_strangers.luau`, `bouncer_off.luau`; `tests/rig/scenes/bouncer_list.luau`, `bouncer_page.luau`, `bouncer_live.luau`.

Changed files
- `src/client/UI/PlayerListController.lua`: the strip on an open row, the line with what was noticed, the head's button and its answer, and nothing moves while an owner has a row open.
- `src/shared/Net/Remotes.lua` (`BouncerAct`, `BouncerNews`, after `SaveSettings`), `src/server/init.server.lua` (before `Economy/SettingsStore`), `src/client/init.client.lua` (after `UI/PlayerListController`), `UI/Covering.lua`, `UI/PauseController.lua` (BEHIND), `UI/MainMenuController.lua` (one line: the page closes as a round takes the menu), `Round/TestSwitches.lua` (`Bouncer`), `scripts/screen_edges.py` (one line).
- Test engine: `tests/rig/server/engine.luau`, `server/main.luau`, `core/types.luau`.

Config words (`BouncerConfig`): `Enabled = true`, `SureFor = 6`, `SpanFor = 12`, `Settle = 0.6`, `LeftFor = 1800`, `LeftKept = 60`, `Store = "FL_Bans_v1"`, `BansKept = 200`, `Spans`, `Told`, `ToldAgain`.

## What was decided, and why

- **A question says the name**, and both names where they differ: SURE? BAN JUMPINGJACK (@XX_JACK_9) FOR 7 DAYS. Two people can wear the same display name.
- **What has just appeared takes no press for 0.6 seconds** and is drawn dim until then. SURE? stands where REMOVE stood, so two quick taps would otherwise have removed somebody. A controller is put on NO.
- **While an owner has a row open no row moves at all.** Whoever comes stands at the end, whoever goes keeps their place (LEFT) until the row is shut, the panel keeps its height, the order is not looked at. If the one whose row is open leaves, the question stays up and works. For everybody else the list is as it was, with one difference: somebody who joins while the list is open stands at the end for a moment and not on top.
- **An act names a UserId the server has shown** (here, left, banned, typed). Any other is refused with a line.
- **BAN waits up to four seconds for Roblox to put them out with its own window, then we do.** If Roblox refuses they are removed from this server and the owner reads why: BANNINGENABLED off, busy, or neither recognized (then it names both things to try). The words Roblox throws with are not documented, so the two are told apart by what is in them, and the rest gets the line that fits both.
- **A store that is down stops no ban.** The entry is written again every 30 seconds and when the server closes. If it is lost, the ban still holds and a typed name can be let back in; that is why a typed name that is not known as banned has LET BACK IN beside BAN.
- LET BACK IN also takes back a REMOVE, while that server runs. It asks once more too.
- More than 200 bans: the oldest falls off our list, not off Roblox's.
- The page does not say "cheater" anywhere, and under the notes it says that a bad connection can look like this once or twice.
- What Roblox shows whoever is banned: "The owner of Fading Light has paused your visits for one day. You can play again after that." (seven days; for good: "... has closed the game to this account.") Removed: "You were removed from this server. You can keep playing on another one."
- The notes of somebody who has left stay in the server's memory for the half hour they are on the page; never in a store. The private reason at Roblox holds them, the version and nothing about the person.
- It listens to `Watchbook.noted` and keeps the last copy, so it does not matter whether `MoveWatch` tears the page out (`forget`) before or after it hears that somebody goes. Tested.
- The words of the Watchbook are in a shared config, as the Watchbook's own comment has it. A client that is taken apart can read that such words exist; the numbers are the server's.

## For ARCHITECTURE

Under the client table, after `UI/PlayerListController.lua`:

| `UI/BouncerButtons.lua` | *(none, a helper)* | REMOVE, BAN and LET BACK IN for one person, with their questions: `new(parent, onDone, onAsk?)`, `set(person, can)`, `resize(w, h)`, `asking()`, `rest()`, `first()`, `destroy()`. A strip never changes its height, and what has just appeared takes no press for `BouncerConfig.Settle` |
| `UI/BouncerPage.lua` | `"BouncerPage"` | REMOVED AND BANNED, for the owner: who left in the last half hour, who is banned, a name to type. Opened from the head of WHO IS HERE, to which its CLOSE leads back (`close()` alone does not). Only built on an owner's machine |

In the row of `UI/PlayerListController.lua`, "No loop and no remote" becomes: No loop, and no remote but an owner's (`BouncerAct`).

After "### What players say":

### Remove and ban

`Security/BouncerService.lua` (`"BouncerService"`), for `GameConfig.isOwner` and nobody else. REMOVE is `Player:Kick` and a UserId in memory (`isOut(userId)`): whoever comes back to this server is sent away at the door. BAN is `Players:BanAsync` for the whole game, for a day or a week without the person's other accounts, for good with them; it needs `Players.BanningEnabled`, a tick in Studio that no script can read or set, and does not work in Studio. Roblox has no way to list bans, so they are written down in the DataStore `FL_Bans_v1`, key `bans`: `{ v, list = { { i = UserId, a = when, e = until, or -1 } } }`, at most 200, those that are over thrown out at each write. What stands beside a name is `Security/Watchbook`'s, sent to owners who are looking and to nobody else. Remotes: `BouncerAct` up, `BouncerNews` down. `BouncerConfig.Enabled`. FL_DebugTest `"Bouncer"` in Studio puts three made-up people on the page.

## For BACKLOG

- [ ] `FL_Bans_v1` holds UserIds. If Roblox ever asks for somebody's data to be deleted, their entry has to go out of it: LET BACK IN does that, and lifts the ban.
- [ ] REMOVE holds for one server. With only one server running, Roblox sends whoever was removed back to that one, and they stay out until it closes.

## For tests/rig/README.md

Scenarios:
| `bouncer_ban` | REMOVE, BAN and LET BACK IN on the server: who is out and for how long, what Roblox is asked for, what is kept of it, brothers and sisters, a ban that is over, Roblox refusing in every way, a store that is down, two servers, 260 bans |
| `bouncer_round` | somebody removed in a party, in the vote, in a wave with the golden gun, and as the last one alive: the same as if they had closed the game, done both ways and compared |
| `bouncer_strangers` | whoever is no owner, with a client of their own making; the owner against themselves; a flood (also `studio=true`) |
| `bouncer_off` | on a copy with BouncerConfig.Enabled = false |
| `bouncer_lib` | (no test itself) an owner who presses the buttons |

Scenes (all with boot=0):
| `bouncer_list` | the two buttons on a name, every question answered with yes, with NO and not at all, two quick taps, people who come and go meanwhile (`who=stranger`, `round=1`) |
| `bouncer_page` | REMOVED AND BANNED: empty, full, two hundred, a store that is down, Studio, no answer, nonsense, a name typed |
| `bouncer_live` | the same with the real server behind the real client: noticed, banned, removed, banned after leaving, found by name, let back in |

What the engine learned: `Players:BanAsync` and `UnbanAsync` with what they refuse (keys, lengths, ids, Studio, `X.banning = false`), whoever is banned does not get in (`S.join` gives back a client that is gone, with `refused`), other accounts of the same person (`others = { userId }` at a join), `X.banDelay`, `X.banDown`, `X.banKicks`, `X.bans`, `X.banCalls`; `client.kicked`, the words of `Player:Kick`; `GetUserIdFromNameAsync` whatever the capitals, and `usersDown`; `LT` in `DateTime:FormatLocalTime`.

## To be tried in real Roblox

Before: in Studio click **Players** in the Explorer, tick **BanningEnabled**, publish, restart the servers.

1. *Studio, the owner's account, Play:* in the command bar (Server) `workspace:SetAttribute("FL_DebugTest", "Bouncer")`, then TAB, REMOVED AND BANNED. Three people stand there, one with a line of what was noticed. REMOVE on one: "... CANNOT COME BACK TO THIS SERVER", the row says REMOVED. BAN on one: it says that nobody can be banned from Studio.
2. *Published game, the owner and a friend, friend in a round:* TAB, press the friend's name, REMOVE, SURE?. The friend sees Roblox's window with "You were removed from this server...". They press play: another server, or, if there is only one, the window again. The round goes on.
3. REMOVED AND BANNED, the friend, LET BACK IN, SURE?. They can come back to this server.
4. BAN, 1 DAY, SURE? on the friend (ask them first). They are out within seconds, with Roblox's own window that names the day, and cannot come in on any server. The page says until when.
5. LET BACK IN. They can play again at once.
6. The friend leaves by themselves; the owner bans them from the page, and lets them back in.
7. The friend's own TAB: no second row of buttons, no REMOVED AND BANNED.
8. 2 and 4 once with a thumb on the iPhone and on the iPad, once with a controller.
9. With BanningEnabled off: BAN says ROBLOX TOOK NO BAN and what to tick, and the friend is out of the server. **Send the text of the yellow line "[BouncerService] Roblox took no ban: ..." from the console (F9, Server)**: these are the words by which the game tells the reasons apart, and no page of Roblox's says them.

## Not proven

- The words Roblox throws with, and how long `BanAsync` takes. Both only show in the published game; whatever they are, the owner gets a line and the person is out.
- Whether a ban with `ExcludeAltAccounts = false` really stops a second account: that is Roblox's guess, not ours.
- What the keys of an iPhone cover: the box is at the very top of the page for that reason, but the test engine has no keyboard.

## What was run
All `bouncer_*` both ways (immediate, deferred) and on all nine devices; boot, lobby, votes, rejoin, saving, leaving, classic_short, bad_input, feedback_server both ways; the neighboring scenes; all check scripts (only `pad_glyph_previz` fails, as before; `audit` alone once more after a rename). The whole `all` was NOT run here: every slot of the machine was taken. It belongs to the joined tree.
