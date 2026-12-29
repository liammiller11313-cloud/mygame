# newcomer: a new player's whole first evening

**Where would a stranger of eleven years stop?** At the vote for the map: they pressed PLAY NOW and look for 20 seconds at four places they have never seen. It is the longest stretch left without anything to do and without a SKIP, and it is as long as in 80c. Everything behind it is better than in 80c: with SKIP, a map and READY the first zombie is there 35 seconds after PLAY NOW (80c: 52), and somebody who presses nothing waits 128 instead of 165. The second place is the first fight: the horde comes from behind (in 80c too), and with the shorter clock they were told how to walk only as it arrived. That is mended.

## Second by second (iphone14; ipad9, pc1080 and pcpad are the same within half a second)

Somebody who presses PLAY NOW and nothing else, after the mends.

| s | sees | can press | |
|---|---|---|---|
| 0 to 4.5 | loading screen, a tip | TAP TO SKIP from 3.3 | |
| 4.6 to 7.5 | the menu comes on, letter by letter | little of it | |
| 7.5 | HI, I'M WALLY: three pictures | PLAY NOW, SHOW ME AROUND FIRST | no way to ALL MODES past this card (as in 80c) |
| 10 to 30 | VOTE FOR THE NEXT MAP | four cards; one press ends it about 3 s later | **bored: 20 s for whoever does not know that a press ends it** |
| 30.3 | black | nothing for 0.6 s | |
| 30.9 | SKIP, large; the film's first picture at 32 | SKIP | |
| 40 | TURN ON THE TV | anything; goes on by itself after a while | |
| 95.3 | TONIGHT'S JOB, about 25 words, the big number | READY, SHOP | 25 s is enough: read aloud slowly it is 15 |
| 120.5 | Move out. BRACE 7 | the pad | |
| 125 | **WALK, SLIDE YOUR LEFT THUMB** | | was 135, after the zombies were on the map |
| 128.3 | WAVE 1, THEY'RE COMING | | |
| 131.6 | **[THE HORDE, FAR OFF] BEHIND** | | was not there at all |
| 134 | the first of them is on the map, 80 to 114 studs away | | |
| 138 | within 40 studs | | |
| 140 | at arm's length; down after 15 more seconds of doing nothing; Wally gets them up twice | | |
| the end | results, the pay | PLAY AGAIN | |
| the menu | YOU GOT PAID, A REWARD IS READY (two cards to put away), the badges one by one, IN YOUR INVENTORY, HOW WAS THAT ROUND? | PLAY is free from the third on | the strip about Beta gives way to all of them and came with the second visit to the menu |

## Findings

1. **How to walk was said after the first zombies were on the map** (80d only). ALPHA SURVIVOR's card took the first four of the eight seconds of the prep, the tip WALK began to count again, the wave's card came over it, then OUT OF FUEL went first. In 80c the prep was 15 s and it fitted. Who: every new player who does not walk by themselves; on a phone it is the only word about how. Shown: `newcomer_evening skip=2` on the tree as joined: WALK at 72.8, wave 1 at 66.0. Mended: `LessonController:isHandsNext()`, asked by `BadgeCard`: a badge waits while WALK or LOOK AROUND is about to come, and in the wave until SHOOT is known or told. Now WALK is up 3 s before wave 1, 13 before the first of them is near. Whoever walks and looks round at once has the badge in the prep as before.
2. **The howl's words were never there in a first round** (80d only): "[THE HORDE, FAR OFF] BEHIND" may wait 1.5 s for a free line, and two seconds into the wave the radio and THEY'RE COMING have it. The first horde comes from behind on every map. Who: everybody who plays without sound, which is most phones: an ambush. Mended: `AudioConfig.Infected.HordeHowl.captionWaits = 6` (as long as the howl is heard), and in a first round's short clock THEY'RE COMING is only on the wave's card, not a second time as a caption. Now 6 to 3 s before they are near, also for whoever presses READY at once. **The first part is for everybody:** a howl that found the line taken is written down up to 6 s late instead of not at all.
   (`scripts/campaign_ladder.py` quotes the line in `_enterWave` and is changed along: one quoted line.)
3. **A clock that says -0** for up to a second as the vote for the map ends (80c too; HOW HARD IS TONIGHT? has the same line). `math.max(-0, 0)` is -0 in Luau. Mended by turning the two round.

## Tried, and it held

| What | How | |
|---|---|---|
| SKIP in the first moment, twice, in the middle, with TURN ON THE TV up, eight times at the very end | `skip=0`, `skips=2 gap=0.05`, `skip=9.5`, `skip=61 skips=8`, on touch, mouse, SPACE, B | one IntroDone, nothing goes through to TONIGHT'S JOB |
| the shop at the gate, and staying in it | `shop=2 skip=0` | closes as the gate opens, WALK comes |
| Classic instead of PLAY NOW | `mode=Classic` | short clocks, no film |
| a friend at 19 different seconds, both modes | scenario `newcomer_friend` | a team's gate from the first moment there are two; nobody is robbed of time; steps right |
| a friend, seen from the new one's screen | `friend=22 skip=1`, `friend=50 skip=12` | the number goes up by 20, 0 / 2 READY |
| a friend asks them into a party in the film | `invite=5` | the film is left alone, nothing comes up later |
| LEAVE MATCH in the film, the app closed in it, PLAY three times, QUICK MATCH, left in wave 1, the next round of a won night | scenario `newcomer_ways` | film once a server, short clocks until a round is over, steps right |
| somebody with three rounds, 80c against 80d, word by word | `rounds=3 map=1` on both | the same to a tenth of a second; new are only the strip and one message |
| all four maps | `map=2 3 4`, both versions | the same distances as 80c |
| PLAY NOW on a server where somebody is in wave 1 already | `running=Campaign` | they watch, YOU JOIN IN 0:31, FIND ANOTHER SERVER, a body in the break; no film; steps 4 and 5 only with the body |
| they walk and look round by themselves | `moves=1` | the badge's card is up in the prep, no tip about walking |
| two rounds and all the menu between them | `att_wire_play_now second=1 win=1` | its one fail is the scene's: it wants THE STREET, which there is none of without a season |

## Left alone

- **The vote for the map in a first round alone** is 20 s. A shorter clock there (8 s, say, in `GameModeConfig.FirstRound`) would do more than anything else that is left. It changes how the game feels, so it is the owner's.
- As the film goes, the number says 105, 95 or 40 for as long as the answer takes to come back, then 25. In 80c 125, then 45. A tenth of a second or two.
- SHOP at TONIGHT'S JOB is a page on which somebody new can buy nothing (0 Scrip, three times SHORT). As in 80c.
- A first round of Classic alone can have FAST ZOMBIES. As in 80c.
- After the first round two cards want to be put away before PLAY can be pressed. As in 80c.
- `StairsConfig.Since` is 29 December, noon. Whoever finishes their first round between then and the publish, still on 80c, will be on step 7 with nothing before it, and Roblox fills the first six in. A handful of people.

## For tests/rig/README.md

| Scenario | Looks at |
|---|---|
| `newcomer_friend` | a friend who joins somebody's first round at another second each time (19 of them, Campaign and Classic): the gate, the prep, the steps (`case=`, `friend=0`) |
| `newcomer_ways` | what strangers do instead: leave in the film, close the app, press three times, leave in wave 1 and come back (`case=`) |

| Scene | Looks at |
|---|---|
| `newcomer_evening` | (boot=0) every word that comes onto the glass with its second, real client and real server; `skip= skips= map= ready= shop= mode= friend= invite= rounds= until=fight every=5`; fails when WALK or the howl's words come too late |

## For the tester, in real Roblox

1. A new account on an iPhone with the sound off: PLAY NOW, SKIP, do nothing. WALK has to be on the left before WAVE 1, and BEHIND, LEFT, RIGHT or AHEAD at the foot before the first zombie is near.
2. The same, but walk and look round as soon as TONIGHT'S JOB is gone: ALPHA SURVIVOR comes up in the next seconds, not in the fight.

## For whoever joins

- `gates_flood` fails one of its 799 checks on the joined tree as it was handed out, both ways of signals: "whoever sent 2000 a second is not noticed" (gates_flood.luau:375). Not from here, and not looked into.
