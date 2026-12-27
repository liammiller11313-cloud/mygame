# Playtest: alpha 79x, the ten issues of alpha 79

A small version in front of alpha 80. It mends the ten things the owner and the tester found in alpha 79, and four more that players
told us about. **What is in `docs/PLAYTEST_ALPHA_72.md` to `docs/PLAYTEST_ALPHA_79.md` and has no tick yet is looked at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw, the map, the mode, the device, and the yellow or red lines of the
Output.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha79x**, and the client's line says **92/92 controllers
      loaded**.
- [ ] **Nothing has to be imported.** The Output has no red line, in the menu and in one round.

## 1. The guns are weaker, and where you hit counts (issues 1 and 2)

A headshot no longer kills whatever the gun is. The head is worth two and a half times the chest, an arm half of it, a leg a little more than
half, and every gun but the M24 does less. Knives and bats do what they did.

One plain zombie, close up, in Studio with `workspace:SetAttribute("FL_DebugTest", "Calm:on")` in the server's command bar:

| Gun | Head | Chest | Arm |
|---|---|---|---|
| M1911A1 | 2 | 3 | 6 |
| UMP-45 | 2 | 3 | 6 |
| M4A1 | 1 | 3 | 5 |
| MK11 | 1 | 2 | 3 |
| .357 Magnum | 1 | 2 | 3 |
| Shotgun, up close | 1 blast | 1 blast | 1 blast |

- [ ] The numbers above, one gun after the other. (Every third zombie has armor and takes about twice as many. A clothed one with no plates is a plain one.)
- [ ] **The first of two headshots does not look like a kill**: the mark, the number and the crosshair are **orange**, one tick is heard, and the zombie
      nearly stops for a moment. The one that kills is **gold**, with a thump under the tick. Can you tell them apart with the sound off? And with your eyes shut?
- [ ] A **knife** kills a plain zombie with one swing wherever it lands, and so does a bat.
- [ ] A whole round alone and one with friends: do the guns feel right? Say which gun is too weak or still too strong, and at what.
- [ ] **Ammunition**: a zombie takes more bullets, so a magazine goes further down. Do you run dry? In which wave, with which gun?
- [ ] The **pump shotguns** against an M4A1, up close: the shotgun should be the better one there.
- [ ] The Classic **Paintball Gun** says 30 instead of 42 on the screens. What it really takes off a zombie is written in its own Tool in your
      place. If it should be weaker, that number has to go from 42 to 30 there too: open the Tool's script, look for the damage, and tell us what it says.

## 2. Playing alone, and the Tank with friends

The weaker guns would have made every round a lot harder. So fewer zombies come: about a quarter less for a team, and much less for somebody alone.

- [ ] **Alone, Classic, a whole round**: at most about five at once, a few at a time and not as a wall, and after an alarm or a crying Witch up to about ten. Is it
      still a fight, or an empty street? How far do you get, and what ends it?
- [ ] Alone, **ELITE WAVE** is never the rule of the round, and **every kill pays double**: a round alone should bring about the money it did.
- [ ] **With two, three or four**: harder than alpha 79, on purpose, but not hopeless. Which wave do you get to?
- [ ] **The Tank with three players**, in wave 5 and without fire: about a **minute** from the first bullet to his death (in alpha 79 it was 20 to 30 seconds).
      Time it with a phone. Too long or too short? It is one number.
- [ ] He walks after whoever is nearest and throws his rocks at **whoever stands furthest away**. Nobody shoots in peace.
- [ ] While he is up, no new crowd comes for up to 25 seconds, and also not when he is left over from the wave before.
- [ ] Fire is still the answer to him: one bottle, and friends who go on shooting, about 17 seconds. Is that too easy?
- [ ] Two Tanks at once come only with four players or more, and the second has less health.

## 3. Things on the floor (issue 3)

- [ ] **Medkit, pipe bomb, adrenaline shot**: they lie on the floor now, not a hand over it, on all four maps. Their glow is round them and not under
      the floor.
- [ ] The others (pills, molotov, jerry can, guns, ammunition) lie as before.

## 4. VOLT, the loot room of Zombieville (issue 4)

The building was too big for the game to measure, so nothing was put in. Now every way in but the gate has a shutter that says **CLOSED, NO
POWER** until the five generators run, and inside are shelves, crates, cable drums, a counter, the VOLT board with its lightning bolt and four lamps, plain blocks
in flat colors like the rest of the map. All of it is measured on your own building when a round starts, and stands on it. **In the Studio editor the building is as you made it**: look in a round.

- [ ] Classic on **Zombieville**. Walk round VOLT at 0 of 5: all seven doorways on the ground are shut, with no gap, and the two upstairs. Zombies walk
      round the building and do not pile up at a shutter.
- [ ] `FL_DebugTest`, `LootRoom`: the gate and the shutters go up together, and the lamps come on. **Send three pictures**: from the gate, the hall, and
      one of the side rooms. Does anything float, stick out of a wall or stand before a window?
- [ ] Does it fit the map's simple look? Say what is still too much, and what is missing.
- [ ] The money lies beside the rifle and not at the far end of the hall.
- [ ] In the calm before wave 1, two or three run into VOLT together: each is set down outside the gate, side by side. Wally is never inside.
- [ ] Walk in by every doorway, to the rifle, to the money and up the stairs: nothing is in the way.
- [ ] Send every line of the Output (Server) that begins with `[LootRoom]`, and the one that begins with `[GunBench]`: the workbench must not stand in VOLT.
- [ ] Your medkits and ammunition in VOLT and on its roof (16 places and two crates) can only be reached once the generators run. Is that all right, or
      should some of it be free earlier?
- [ ] An iPad 9 or a phone in the hall: does it stay smooth?
- [ ] EVERY MAN FOR THEMSELVES on Zombieville: there the building stands open, with all of it inside.

## 5. Sounds

- [ ] **The Tank's swing** (issue 5; `FL_DebugTest`, `Tank`): the grunt comes as his arms go up, **before** the blow. If it is still late, or begins in the
      middle of a noise, play once, choose **Client** beside the command bar, paste `studio-scripts/CheckStarts.lua`, and send all it prints. It also looks at the
      warnings of every other special: each line that says `LATE` has the number that mends it.
- [ ] **Every shotgun is heard when it fires**: Shotgun, Tactical Shotty, Nostalgic Pump, Sawn-Off, M1014, DAO-12, FlintLock. Yours of 27 December is in
      the Sawn-Off, the M1014 and the DAO-12, and it steps in for the pump guns when theirs does not load.
- [ ] **Reload** a Shotgun, a Tactical Shotty and an M1014 from empty: one shell after the other, never two at once, and no magazine sound at the beginning.
      Then shoot in the middle of it and reload again at once: the old sound stops.
- [ ] Any gun with a magazine: press R, shoot, press R again at once. The magazine is heard coming out both times.
- [ ] The same beside a friend who reloads.

- [ ] **The gunsmith's bench has music of its own**, the owner's: it fades in when the bench opens from the menu and is gone when you leave it. MUSIC in the settings
      turns it. Is it too loud or too quiet, and does it start again without a hole when it comes round?
- [ ] At the workbench **inside a round** it plays in the break, and stops for the pulse before the wave.

## 6. The menu and the last screen

- [ ] **Mode cards on a computer** (issue 6): on VERSUS the whole Tank and the survivors, on EVERY MAN FOR THEMSELVES the rivals, over the words and not behind
      them. No seam in the sky. If the clouds of EVERY MAN look streaky, say so. iPad and iPhone as before. **Send a picture of the page.**
- [ ] **STARRING** (issue 8): two play EVERY MAN FOR THEMSELVES, a third reads the menu. The card says 2 / 8 and names the two, on all three screens.
- [ ] **The LEVEL stamp** (issue 9): finish a short round that brings a level. While the stamp stands, the `+... XP` beside it can be read.
- [ ] The small gray bar at the right of the card TONIGHT is gone.

## 7. The clue card in Clinton (issue 7)

- [ ] Classic on **Clinton**, all clues found: the card says `TYPE nnnn AT THE DOOR`, and under it **HEAD TO THE FRIED CHICKEN DOOR**. On a small phone it says
      HEAD TO THE FRIED CHICKEN DOOR until you stand at it, and then the code.
- [ ] The other three maps as before.

## 8. A vote for a map (issue 10)

Voting for the next map keeps you with your team when the next round is against the zombies. Into **VERSUS** or **EVERY MAN FOR THEMSELVES**, where players
fight each other, you only go by picking that mode yourself, or when the host of your party does.

- [ ] With three: win a round of Classic (`FL_DebugTest`, `EndRound:win`). One goes to the menu and picks EVERY MAN FOR THEMSELVES, one votes for a map, one does
      nothing. The vote's card says **EVERY MAN NEXT · PLAY TO JOIN** to the other two, and they are not in it when it starts, unless they press PLAY.
- [ ] The same with CLASSIC or CAMPAIGN next: whoever stayed or voted is in it.
- [ ] After a win, with EVERY MAN next: is it clear to a winner who wants in what to press?
- [ ] A party in its own server plays VERSUS with four. One closes the game between two rounds and comes back by the code: the next round is VERSUS again.
- [ ] VERSUS starts with four who picked it. Whoever picks another mode while it is getting ready, or comes onto the server while it runs, is not put into it.

## 9. A name for your gun, on a phone and an iPad

- [ ] A **brand new gun**, GUNSMITH, one tap on **NAME**: the keyboard comes up. Close it, press **TYPE A NAME**: it comes up again. Type small letters, press DONE:
      the name is punched onto the strip. (A new name within a minute is refused: that is Roblox's rule.)
- [ ] On a computer and with a controller as before.

## 10. GUNSMITH on every phone

On an iPhone 17e the button did nothing. The bench shut itself in its first frame on a screen that is upright, and there are iPhones on which
Roblox turns a game upright although it is set to sideways.

- [ ] **The friend's iPhone 17e**: GUNSMITH opens, from the menu and from SHOP and LOADOUTS. If it does not, a line at the top of the menu says why
      (`THE GUNSMITH DID NOT OPEN. TELL US: ...`): send that line, and whether the picture was upright.
- [ ] Turn a phone upright in the menu: the game stays sideways.
- [ ] In Studio's device emulator, an iPhone turned upright: GUNSMITH opens all the same, says TURN YOUR SCREEN SIDEWAYS FOR MORE ROOM, and BACK can be pressed.
