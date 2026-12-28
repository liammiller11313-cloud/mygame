# Playtest: alpha 79y, beacons that stay lit, weaker guns, special infected that get you, Classic in 15 minutes, and a new loading screen

A small version in front of alpha 80, for what the owner said about alpha 79x: the beacons on Crossroads do not stay lit, the guns are far too
strong, the Tank is still easy to kill, Classic is too long, and its special infected have little health and hardly ever attack. **What has no tick yet in `docs/PLAYTEST_ALPHA_79X.md` is looked at on this build as well.** Where the two say
different numbers for the guns or for the Tank, these here are the right ones.

Tick a box when it behaves. When one does not, write down what you saw, the map, the mode, the device, and the yellow or red lines of the Output.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha79y**, and the client's line says **92/92 controllers loaded**.
- [ ] **Nothing has to be imported.** The Output has no red line, in the menu and in one round.

## 1. Crossroads: a beacon that is lit stays lit

They used to go out again after half a minute, on purpose, so that a team had to light all four at once. That was no fun and nobody could see why. Now each is
lit once.

- [ ] Classic on **Crossroads**, alone: light one, walk away, come back two waves later: it still burns, and there is nothing to press at it.
- [ ] The card says **LOOT ROOM** and counts 1/4, 2/4, 3/4, and under it **LIGHT BEACON 2** (the nearest dark one); the arrow shows the way there. The fourth
      opens the gate. (With LOOT ROOM GUIDE off in the settings: **BEACONS** and LIGHT ALL FOUR, and no arrow.)
- [ ] With friends: two light two at the same moment: both count, both stay.
- [ ] Someone who comes in later sees the lit ones burning.
- [ ] The next round begins with all four dark.
- [ ] The fourth beacon pays **$1,500** now and not $2,000, shared by the team: it is the easiest of the four rooms to open. The pile of money behind the gate is
      what it was.
- [ ] **Campaign** is another thing: there a **light tower** can still be put out, by a Tank or a crowd that stands at it. If that is what you meant, say so.

## 2. The guns

Every gun does about a third less than in alpha 79x. Knives and bats do what they did. One plain zombie, close up, with
`workspace:SetAttribute("FL_DebugTest", "Calm:on")` in the server's command bar:

| Gun | Head | Chest | Arm |
|---|---|---|---|
| M1911A1 | 2 | 4 | 8 |
| UMP-45 | 2 | 4 | 8 |
| M4A1 | 2 | 4 | 7 |
| AKM | 2 | 3 | 6 |
| MK11 | 1 | 2 | 3 |
| .357 Magnum | 1 | 2 | 4 |
| Shotgun, up close | 1 blast | 1 blast | 1 blast |

- [ ] The numbers above. (Every third zombie has armor and takes about twice as many.)
- [ ] A whole round with friends and one alone. Which gun is still too strong? Which is too weak now?
- [ ] **Ammunition**: do you run dry? In which wave, with which gun?
- [ ] The **M24 Sniper** is the one that got stronger (130, it was 104): one shot to the head for a Hunter where you are alone.

**To try another strength without a new version** (Studio only, server's command bar): `workspace:SetAttribute("FL_DebugTest", "Guns:70")` makes every gun do 70 of 100
until you stop, `Guns:100` is as it is. Tell us the number that feels right.

## 3. The Tank

Three things made him easy. **One fire bottle killed any Tank**, however much health he had: three players had him down in 16 seconds with one. **His head** took
two and a half times as much, and nobody misses a head that size. And he had **one health for everybody**, so that players who shoot well had him down in half the
time.

Now he burns for as long as he stands in the fire and eight seconds more, his head takes a quarter more and not two and a half times, a blade does half, and when he gets up the game looks at how well your
team has been shooting in this round and gives him health to match. The same for the Metallic and for the Bacteria Monster.

- [ ] **Three or four players, no fire**, wave 5: time him with a phone from the first bullet to his death. It should be **about a minute**, for good shots and for bad ones.
- [ ] **The same with one fire bottle**: eight seconds after he has left the fire the flames on him go out, and he comes on. About 40 seconds.
- [ ] **Alone**: 35 to 45 seconds. Can it be done? What ended it when it could not?
- [ ] While he is up no new crowd comes for up to 40 seconds.
- [ ] A round in which everybody shoots badly, and one in which everybody shoots well: is he longer in the second?
- [ ] VERSUS and EVERY MAN FOR THEMSELVES: there he is the same for everybody.

**To try another strength** (Studio only): `workspace:SetAttribute("FL_DebugTest", "TankHealth:150")` gives the next one half as much again, `TankHealth:100` is as it is.
`FL_DebugTest` = `Tank` brings one at once.

## 4. The special infected

They hardly ever got anybody, and here is why: every leap went fifteen studs up and came down where somebody had been a second before, and the Charger ran at the spot
where somebody had stood. Whoever kept walking was never caught. Now all three aim at where you are going, fly low, and have more health the more of you there are.
Bring one at a time with `workspace:SetAttribute("FL_DebugTest", "Special:Charger")` in the server's command bar (Hunter, Jockey, Tongue, Boomer, Spitter as well), with a friend if you can.

- [ ] **Charger**: he stops, bellows for a moment and comes at you in a straight line. Walk on in the open: he gets you more often than not. Step aside **late**: he goes past
      and stands there for two seconds. He carries somebody about 40 studs and no further, so a friend can be there in two or three seconds.
- [ ] **Jockey**: his leap is low, no higher than you are tall, and not over the roofs any more. He does not die in one shot (325 health).
- [ ] **Hunter**: he crouches and growls, and comes flat and fast. From far away it hurts (up to 35), from close by little (8).
- [ ] **A friend is held**: whoever holds them takes twice as much from every shot, and a shove takes him off at once. Plain zombies do a third of their damage to somebody who is
      held, and for three seconds after. Is there time to help? Does it still feel dangerous?
- [ ] In waves 1 and 2 there is none, in 3 to 5 one at a time. With three or more of you there are two and more from 6 on, and often two that come together; with two of you
      that begins in wave 9, and alone it is one at a time until the last wave. While the first Tank is up there is none.
- [ ] **The Witch** is out there in more waves: 4, 6, 7, 9, 10, 12, 13 and 14 may have one, beside the ones that wave 8 and 11 had before. Two or three in a whole round.
      She goes for whoever woke her. When that one is on the floor she sits down beside them and cries again: for half a minute you can get your friend up right beside her, as long
      as nobody goes for her (a stray bullet or two does not count).
- [ ] A whole round with friends: how often did one of them get somebody? Was it fun or was it too much? In which wave did it end?

## 5. Classic takes 15 minutes

- [ ] The clock starts at **15:00**, the card of the maps says **15 MIN**, and there are still 15 waves, with the big one at the end. The last wave starts with 2:10 left.
- [ ] Waves 1 to 3 are quiet: there is time for the loot room and the shop. 4 to 6 get harder, 7 to 9 leave little time to breathe, 10 to 14 are hard.
- [ ] The first Tank comes in wave 5, with a small crowd and no more.
- [ ] No storm, no blackout and no other event begins in the last wave.
- [ ] **Campaign** has the longer waves it always had: nobody is hurried at the light towers.
- [ ] VERSUS: a half is 15 minutes as well.

## 6. The new loading screen

A flashlight comes on in the dark, sweeps over the owner's BASIC Interactive picture and swings back, a breaker clacks, and on the chime the whole picture is lit. A tip
and a loading bar stand at the bottom the whole time. It has only been seen in a stand-in for Roblox, with a drawn logo: the real picture is private and nobody here can
open it.

- [ ] **The picture**: does the owner's own one come (and not the typed words BASIC INTERACTIVE)? Is it the right shape, and without a white box round it? Does it come for
      **another player** too, not just for the owner?
- [ ] The light: is it soft and round, and does the beam come from a corner? No hard edge and no square.
- [ ] The bar goes up and never back, and the menu comes right after it. How long does it take on a phone the first time, and how long the second time?
- [ ] The tip can be read on an iPhone and on both iPads, and one press (after the picture is lit) ends the screen.
- [ ] Coming back from another server it is over in two seconds. Somebody who comes into a round that is running does not get it at all.
- [ ] A new player's first three visits begin with these: stay together, aim for the head, shove.

`LOADING_SCREEN = false` in `src/client/UI/SplashController.lua` brings the old plain card back, `Enabled = false` in `src/shared/Config/TipConfig.lua` takes the tips away.

## 7. Two small things

- [ ] **Pain pills**: every bottle on every map has its new label, PAIN PILLS on a red band. Is it the right way up, and not mirrored? The Output says how many pictures got their
      stand-in. (Blank bottles and a yellow line with the number 113992219153076: that is a Decal's number and not the picture's.)
- [ ] **LOADOUT**, any slot: what you own comes first in the list. Whoever has the **Brickbattler's pack** sees its four weapons at the very top, each with YOUR PACK beside it, and
      can choose them. They were there before, under thirty locked guns. Somebody who buys the pack in the middle of a session has them at once.

## 8. One number in your own place

- [ ] The Classic **Paintball Gun** does its damage by its own Tool's script in your place, and that script says 42. The game's screens say **21** now, for that is what
      fits the other guns. If it should be weaker, that number has to be changed in the Tool: the tester does it only when the owner says yes, with a backup first.
