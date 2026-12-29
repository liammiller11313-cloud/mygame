# stairs: what was built

## 1. The count of the first steps
- `src/shared/Config/StairsConfig.lua` (new): `Enabled = true`, the nine names, `RoundEvent = "RoundEnd"`, `Since` (29 Dec 2026 12:00 UTC).
- `src/server/Economy/StairsService.lua` (new, registers `StairsService`): keeps where each new player stands while they are here, sends each step once and upwards (`LogOnboardingFunnelStepEvent`), and one `LogCustomEvent` "RoundEnd" for everybody at the end of their round (value: the wave; fields: mode, map, difficulty or "None"). In Studio it prints and sends nothing.
- `RoundBook.written` (new Signal: player, row, left, again), fired where RoundBook writes the row of a round into the history. So the event says the same as RECORDS, a VERSUS match is one round, and whoever leaves has theirs then. `settle` has one more argument for it.
- One remote: `MenuSeen` (C->S, nothing in it), sent by `UI/SplashController.finish` when the loading screen goes and the player is not in a round. Everything else is heard from what is there: ProfileService.loaded, RequestMode, QuickMatch, PartyLaunch, and once a second StatsService.since, the wave and FL_RoundKills of those who are still on the way (nobody else is looked at).
- Test switch `FL_DebugTest = "Stairs"`, and `"Stairs:new"`.

## 2. The film in a first round
- `IntroConfig.FirstRound` = `"Film"` (handed over), `"BigSkip"`, `"Later"`. **It is this one word.**
- `src/server/Round/FirstRound.lua` (new, a plain module): `isNew(player)`, `isAlone(mode)`.
- `Round/Campaign/Intro.lua`: `goesWithout` ("Later"); `Intro.show(how)` for `FL_DebugTest = "Intro:BigSkip"`.
- `Effects/IntroController.lua`: `isNew`, `run.big`, and with "Later" the meshes are not asked for ahead. `Effects/Intro/Titles.lua`: `BIG`, `_dressBig`. The usual SKIP is untouched.

## 3. The waiting
`GameModeConfig.FirstRound = { Enabled = true, ReadyCap = 25 (45), Prep = 8 (15), Quiet = 2 (8 to 12) }`, used by RoundService (`short`, `readyCap`, `prepSeconds`, `stillShort`), Classic and Campaign only, only for somebody new and alone in the round. `scripts/campaign_ladder.py`: one quoted line of `_releaseHold` changed along.

### Timeline (scene `stairs_timeline`: real client, real server; seconds from the first frame)
Somebody new who presses PLAY NOW and nothing else. Phone (iphone14); the computer (pc1080) is the same within 0.5 s.

| | before | now |
|---|---|---|
| the loading screen is over | 4.6 | 4.6 |
| the menu's lights are on | 6.6 | 6.6 |
| presses PLAY NOW | 9.8 | 9.8 |
| the map vote opens | 10.1 | 10.1 |
| the vote and the lobby's countdown are over (both 20 s) | 30.1 | 30.1 |
| the film: black | 30.3 | 30.3 |
| the film: first picture | 32.1 | 32.1 |
| the film is over, TONIGHT'S JOB is up | 95.3 | 95.3 |
| the gate opens (nobody presses READY) | 140.5 | 120.5 |
| wave 1 | 155.3 | 128.3 |
| the first zombie is on the map | 170.5 | 133.9 |
| and within 40 studs | 174.5 | 138.1 |
| **from PLAY NOW to that** | **164.7** | **128.3** |

With a map picked after 3 s and READY pressed after 6 s: 117.5 before, 101.1 now. The same with "BigSkip" and SKIP pressed 3 s into the film: 40.8. With "Later": 35.9.
Not in it: what a real machine needs for the map, the avatar and the pictures.

# Decided, and why
- **What was cut and what not.** 63 s are the film (the switch), 20 s the vote for the map (a choice, so it stays), 45 + 15 + 12 s are a team's time to talk, to meet and to be frightened. Alone there is nobody to talk to or to meet, and the quiet comes after a minute of film. The first tips (WALK and so on) go on into those seconds.
- **25 s at the gate:** TONIGHT'S JOB is about 25 words. Twice the time a slow reader takes.
- **A friend who comes while the gate is up** makes it 45 s again, for both, and the prep and quiet are a team's.
- **"Later" in a team where somebody else still has the film to see:** the new one sees it with them. The gate waits for that one anyway, and a minute before a finished page is worse than the film.
- **The large SKIP is at the top on the right,** not where the usual one is. At the foot it would take the captions' room (three rows on a phone). It is in the loud button's amber, 63 points high on a phone; on keys it says HOLD TO SKIP from the start, because a pressed key that does nothing is what a new player gives up on. A click works at once.
- **Whose first round:** `lifetime.rounds == 0` in a profile that was really read, as PLAY NOW and the medkit have it. For the count EVERY MAN is a round too.
- **Second round on another day:** somebody with exactly one finished round, finished since `StairsConfig.Since`, starts on step 7 and gets 8 and 9. Without that the second round would be missing for everybody who comes back tomorrow, which is what the owner wants to know. Nothing is stored for it: it is read off their history.
- **RoundEnd also for whoever leaves in the middle.** Where people give up is the most useful wave of all, and somebody alone who leaves never sees a round end.
- **Steps that were skipped** are not sent; Roblox fills them in. So "First kill" is a little too high (lost without a kill) and so is "Pressed PLAY" (taken along by a friend). Said in docs/FIRST_STEPS.md.

# For the join
- `src/server/init.server.lua`: `"Economy/StairsService"` right after `"Economy/RoundBook"`.
- `Remotes.lua`: `"MenuSeen"` right after `"IntroDone"`. `gates` counts messages: this is one a visit.
- `TestSwitches.lua`: header, one row in `CLASSIC` (`stairs`), the intro branch, the list in the refusal.
- Engine: `E.patch` in `tests/rig/core/env.luau` (a scenario writes another word into a frozen config before a boot, then `S.restart()`), and `X.charts` in `tests/rig/server/cloud.luau` (what went to AnalyticsService; it refuses what Roblox refuses). If `watch` has built one of its own, keep one.

## ARCHITECTURE.md
Under the services of Economy, after `Economy/RoundBook.lua`:
| `Economy/StairsService.lua` | `"StairsService"` | counts the first nine steps of somebody new for Roblox's onboarding funnel, and one `RoundEnd` event for everybody at the end of each round (`StairsConfig`); keeps nothing |

Under Round, after `Round/AloneBook.lua`:
`Round/FirstRound.lua` (a plain module) says who has never finished a round and whether the round that is on is one player's first and nobody else's. RoundService takes the short gate, prep and first quiet of `GameModeConfig.FirstRound` by it, and `Round/Campaign/Intro` the film (`IntroConfig.FirstRound`).

Remotes: `MenuSeen` (C->S, empty): the loading screen is gone. Only counted.
Signals: `RoundBook.written(player, row, left, again)`.
Test switches: `Stairs`, `Stairs:new`, `Intro:BigSkip`.

## BACKLOG.md
Under "Still open":
- **A first round alone still votes for the map.** 20 of its seconds for somebody who presses nothing, about four maps they have never seen. Could be the shorter clock of `GameModeConfig.FirstRound` as well, or no vote at all. Left as it is: it is a choice.
- **The funnel cannot say "lost without a kill".** Roblox fills in step 6.

## tests/rig/README.md
### What came with alpha 80d, the first steps
| Scenario | Looks at |
|---|---|
| `stairs_count` | the steps of somebody new as Roblox gets them: each once, upwards, when true; old players, profiles that could not be read or come late, leaving, a dropped line, another day, VERSUS, the switch (`case=`) |
| `stairs_studio` | the same in a Studio: nothing goes out, and the switches Stairs, Stairs:new and Intro:BigSkip |
| `stairs_clock` | the gate, the prep and the first quiet of a first round, alone, with somebody, with somebody who comes, paused, and switched off (`case=`) |
| `stairs_film` | who has the film with each of the three words of IntroConfig.FirstRound (`case=`) |

| Scene | Looks at |
|---|---|
| `stairs_timeline` | (boot=0) second by second from the first frame to the first zombie, real client and real server; `first= off=1 map=1 skip=1 ready=1 rounds=` |
| `stairs_film` | the large SKIP through the whole film on every device: on the glass, over no word; touch, click, held and let go too soon |
| `stairs_whose` | (boot=0) who has the large one |

And in "How to write a scenario": `S.G.core.E.patch = function(path, source) return newSource or nil end`, then `S.restart()`: another word in a config that is frozen. `S.E.charts`: what went to AnalyticsService.

# For the tester, in real Roblox
1. **Studio, `FL_DebugTest = "Intro:BigSkip"`** on the phone and iPad emulator: SKIP is amber, large, top right, hides no face that matters; one tap ends it; on the keyboard SPACE held.
2. **Studio with API access, an account with no rounds** (or `Stairs:new`): Output says `[Stairs] name: 1 Came in`, `2 Sees the menu` as the loading screen goes, `3 Pressed PLAY`, `4 In the round`, `5 First wave`, `6 First kill`, `7 First round over`.
3. **Published game, a new account, alone, a phone with a clock beside it:** PLAY NOW, then nothing. TONIGHT'S JOB says STARTS IN 25, wave 1 comes 8 seconds after it, the howl 2 seconds later. Write down when the first zombie comes and what a real phone adds.
4. **The same with a friend who joins while TONIGHT'S JOB is up:** the number jumps up by 20.
5. **The day after: Creator Hub > Analytics > Funnel > Onboarding** has nine bars with the names of `StairsConfig.Steps`, and Custom events has `RoundEnd` with three fields to split by.

# Tested
- `all` (signals=immediate): 148 of 148 ok, `stairs_*` among them; the four `stairs_*` also with signals=deferred. The other scenarios were not run deferred here.
- Scenes: stairs_film on pc1080, pcpad, ipad9, ipad10, iphone14, e17, small, half; stairs_whose; stairs_timeline with every option; boot on all nine; alone_play_now, att_wire_play_now, menu, vote, first_round, joined_evening, hud on iphone14 (and pc1080).
- Check scripts: all but `pad_glyph_previz`, as before. selene 0 errors, 7 old warnings.
- Is a first round harder by it? 30 whole Classic rounds by a new bot alone (EASY, skill 0.2, the same seeds): 18 won before, 20 now, nobody out before wave 9 in either. No.

# Not proven
- Whether Roblox takes an event for a player who is just leaving (RoundEnd of somebody who closes the game). It is in a pcall; at worst that one is missing.
- What the funnel's page looks like with these names.
- Real loading times.
