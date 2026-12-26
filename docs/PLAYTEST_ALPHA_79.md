# Playtest: alpha 79, the one the ads bring people to

The owner's ads run on this version: "make this Alpha 79 to be as stable as possible". So this time the sheet begins with a look at the
**published** game on real devices, as a stranger meets it. New are: no red cross anywhere, the modes in the owner's own words with the
owner's pictures, a furnished loot room behind VOLT, eight new sounds, and about twenty mends for a server full of people who do not know each other.
**What is in `docs/PLAYTEST_ALPHA_72.md` to `docs/PLAYTEST_ALPHA_78.md` and has no tick yet is looked at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw, the map, the mode, the device, and the yellow or red lines of the
Output.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha79**, and the client's line says **92/92 controllers
      loaded**.
- [ ] **Nothing has to be imported.** `models/Cutscenes-2.glb` is a cleaner helicopter for later (section 3); with the old one in Assets the
      game covers the red cross itself.
- [ ] The Output has no red line, in the menu and in one round.

## 1. The dress rehearsal: the published game, before the ads begin

Publish, then play from the **Roblox app**, not from Studio, with an account that is **not** the owner's: a picture, a sound or a model
can work for its owner and for nobody else. One round on a computer, on an **iPad 9**, on an **iPad 10** and on an **iPhone 14**, or as many of
them as there are.

- [ ] **Can a stranger open it at all?** Creator Hub, this game, **Publish Settings → Manage Audience** says who may play, and from
      which age. Look before any money is spent.
- [ ] From the Roblox page to the menu: black, then the logo, then the first film, which can be skipped, on every device. Nobody waits before
      a black screen for longer than a few seconds.
- [ ] A new account gets the short tour of the menu. It can be ended at any moment.
- [ ] Every card of a mode has its picture (Classic a drawing, until its picture is in), and every map in the vote has its own.
- [ ] **PLAY**, each of the four modes. Classic and Campaign begin alone. EVERY MAN FOR THEMSELVES with one player and VERSUS with fewer than four
      say who they wait for, and another mode can be picked meanwhile.
- [ ] A round to its end, won or lost: the poster, then PLAY AGAIN, then a second round. **LEAVE MATCH** out of the middle of one, and into another.
- [ ] On the iPads and the iPhone: move, look, jump, shoot, reload, change weapons, slide, use a medkit, pick something up, read a note, all with
      thumbs. The SHOP and the GUNSMITH scroll, and something can be bought.
- [ ] Two devices together: a party by its code and by INVITE. Then one of the two closes Roblox in the middle of a round and comes back.
- [ ] Somebody joins while a round runs, in Classic and in Campaign.
- [ ] Buy one thing, leave, join again: money, level and what was bought are still there.
- [ ] Sounds: shots, zombies, music, the film's voices. Nothing is silent for the second account.

## 2. What was mended for a server full of strangers

- [ ] **Players walk through each other now.** Walk into a friend, stand in a doorway and let them by. A zombie is as solid as ever, for both. Up on a
      ledge, in the turret's seat, on a car: nobody is pushed or thrown. *(This is a change of the rules, on purpose: nobody can shut a door with
      their body any more, and the usual trick of flinging people off the map has nothing to touch.)*
- [ ] **Off the map is a death.** In a round, in the server's command bar:
      `game.Players:GetPlayers()[1].Character:PivotTo(CFrame.new(3000, -300, 3000))`. About a second after the body is gone you are dead like any other:
      alone the round is lost, with others you watch them, and the next breather brings you back as always. You are never "alive" without a body.
- [ ] **PLAY AGAIN is quicker.** Lose a round alone and press it at once: the next one starts about 30 seconds after the end in Classic and 42 in
      Campaign. It was 50 in both.
- [ ] **Black from the first moment.** Join on the iPhone: no bare map is seen before the logo. The black goes away by itself, always.
- [ ] **HOLD ON always ends.** On the published game, with two servers running, pick a mode that moves you to the other one: you arrive. If a move ever
      fails, HOLD ON goes away after 40 seconds at the most and the cards can be pressed again.
- [ ] In the main menu: PAUSE, then BACKPACK, and wait there until a round starts under it. Then P, P again, and close it: you can shoot, and the
      crosshair is there. The same with REQUISITIONS.
- [ ] With a controller: PAUSE over the open SHOP, then close PAUSE. The stick moves on in the shop.
- [ ] Alone on **Crossroads**, with the fires of the BEACON puzzle lit: PAUSE for a minute. They burn on afterwards.
- [ ] **Clinton**: the clue says HEAD TO THE FRIED CHICKEN DOOR.
- [ ] Put an enchantment on a **Sawn-Off** or a rocket launcher, go down, be picked up: the gun has it still.
- [ ] Open a party, leave it, open one again: the same code.
- [ ] With three: win a round of Classic (`EndRound:win`), two of you leave the poster and pick **EVERY MAN FOR THEMSELVES**, the third touches nothing.
      As it starts the third is in the menu, and **nobody stands about on the map in their place**. A mode picked then is answered as always.
- [ ] With three: one picks CLASSIC, one CAMPAIGN, and the third changes their mind every few seconds. The round starts after a minute at the most.

## 3. The helicopter without a red cross

The red cross is a protected emblem and may not be in a game. The helicopter of the escape has a **life ring** on each side now (an
orange ring with four white bands on a white plate), and the first-aid box in its cabin is **green with a white cross**. Whichever
helicopter flies has them.

**First as your place is, with the old `Cutscenes-1` in Assets:**

- [ ] Play. The server's Output says, with whatever else it says about the helicopter:

      [Fading Light] the imported helicopter is an older one with a red cross painted on it, which the game covers with a life ring. models/Cutscenes-2.glb is the one without: import that, and then Cutscenes-1 can be deleted from Assets.

- [ ] A Campaign round on **Zombieville** (or Crossroads, Clinton), press **F8**: the escape. Watch both sides of the helicopter as it comes in, and
      the slid door while the team climbs in. **No red cross, nowhere, from no side**, not even a thin red line at the edge of the white plate when you see
      it from the front or from behind. The box on the cabin's front wall is green.
- [ ] Is it a life ring at first sight, in the dark and from far off? Or does it look like something else (a target, a wheel)?
- [ ] The plates, the rings and the box do not flicker, and none of them hangs in the air beside the helicopter.

**Then the new file:**

- [ ] **Import 3D**, `~/Documents/mygame/models/Cutscenes-2.glb`, changing nothing. Drag `Cutscenes-2` from the Workspace into **ReplicatedStorage →
      Assets**. Leave `Cutscenes-1` where it is for now, and save.
- [ ] Play. The line about the red cross is gone, and the Output says these two, both with the **2**:

      [Fading Light] the street of the Campaign's first film is the one out of Cutscenes-2.glb: all 25 pieces.
      [Fading Light] the helicopter of the escape is the one out of Cutscenes-2.glb: all 16 pieces.

- [ ] **F8** again. The client's Output says `[Cutscene] the helicopter out of Blender flies, all 16 meshes of it`. The rings are painted on now, worn like the
      rest of the paint, with a few chips. The box in the cabin is green.
- [ ] Nothing else about the helicopter has changed. The house and the street of the first film are as they were (`workspace:SetAttribute("FL_DebugTest",
      "Intro")` in the server's command bar).
- [ ] Now delete `Cutscenes-1` from Assets, save, Play: the same two lines and the same helicopter. It is not needed any more.
- [ ] Send three pictures of the escape: the right side, the left side with the door, and one into the cabin with the green box.

**The iPad, the iPhone:**

- [ ] One escape each, once the version is published. The ring can be made out on both, and the film is as smooth as before.

**If you have a helicopter of your own** in Assets > Objectives > Helicopter: it always flies, and nothing is put on it. If it began as a copy of the game's (from
`BuildHelicopter.lua`), its two red crosses are gone in the game, the white plates stay, and its first-aid box is green. The model in your place is not
changed: for an ad or a thumbnail out of Studio, take the red parts called `Cross` out of it yourself, or build a new copy.

**Ads and thumbnails**: any picture of the helicopter from before this version has the red cross in it. Take new ones.

## 4. No red cross on the maps, in the menu and in the vote

A red cross is an emblem the law protects, so it may not be in the game or its ads. The game looks every map over as it goes up and paints
the crosses it finds, white or green. Your own maps stay as they are; it is only so while the game runs.

- [ ] **Zombieville, the green army tent**, any device: the crosses on **both** slopes of its roof are not red any more. White or green are both
      right. The rest of the tent is as it was. Send a picture of each slope.
- [ ] The Output of the server says so once, as the map goes up:
      `[RedCross] 2 red cross(es) in Zombieville painted over, for this game only: ...` with the full name of what it painted. Send that line.
- [ ] **If the crosses are still red**, and there is no such line, they are in a picture or in a shape the game cannot see. The next box
      finds out which.
- [ ] Not playing, with Rojo connected, paste `studio-scripts/CheckCrosses.lua` into the command bar and press Enter. It changes nothing. Send all
      it prints. `CROSS` is sure, `MAYBE` and `PICTURE` are things to look at: click the name in the Explorer, look, and say which of them have a
      red cross in them. (The medkit's label, a white cross on a red plate, will be among the pictures. Known.)
- [ ] **Clinton, Crossroads, Backrooms**: nothing that was red and is no cross has changed its color: doors with a red X, beams, window
      frames, stripes, roofs. If the Output has a `[RedCross]` line for one of these maps, send it with a picture of what it names.
- [ ] Main menu, sheet TONIGHT with **Zombieville** (computer, iPad, iPhone): no cross on the tent, and no spot either. The roof is one plain
      color. Look at it for half a minute, for the picture moves in and out slowly. A pink edge or a pale square: send a picture.
- [ ] The map vote, on the same three: the card of Zombieville the same. Move over it and off again (it gets brighter), and vote for it: while its
      picture grows with NEXT on it, the roof stays plain.
- [ ] The big dark picture **behind** the cards while Zombieville is in focus: between two cards, a little right of the middle, no red fleck. Go to
      Clinton and back a few times: nothing flashes there.
- [ ] A **medkit** in the hand, on the back, on the floor and on the hotbar tile: as before.
- [ ] Yellow or red lines with `RedCross`, `PicturePatches` or `PictureConfig` in them: send them. There should be none.

## 5. The mode cards: what each mode is, and your pictures

Main menu, **PLAY**. The four cards say what you say about the modes. On a computer and on both iPads; a phone's card has its name alone, as
before.

- [ ] **CLASSIC**: "Survive all 15 waves. Loot the loot rooms." **VERSUS**: "Half of you are the infected. Needs 4 players."
      **CAMPAIGN**: "Work together. Light the towers. Escape in a helicopter." **EVERY MAN FOR THEMSELVES**: "Classic, but survive the other
      players too. Last one standing wins."
- [ ] The small line at the foot says the rest and nothing twice: `1–8 · SOLO OK · 17 MIN`, `4–8 · TWO HALVES · SIDES SWAP`,
      `1–8 · SOLO OK · PUZZLES`, `2–8 · 3 LIVES · UP TO 10 MIN`.
- [ ] **Computer**, full screen and in a small window: no word is cut off, none stands on another, and the four names stand on one line.
- [ ] **iPad 9 and iPad 10**: the cards have the line under the name for the first time. Easy to read? Nothing touches the little drawing at
      the right.
- [ ] **iPhone**: name, number and drawing, nothing else, and every card is easy to press.
- [ ] The first film (`workspace:SetAttribute("FL_DebugTest", "Intro")`) still says under its title: "Light the towers. Power the mast. Get
      out."
- [ ] The tour's last step says the same in short: **15 WAVES AND LOOT ROOMS**, **HALF OF YOU ARE THE ZOMBIES**, **SURVIVE ZOMBIES AND
      PLAYERS**.

**Your pictures** are on CAMPAIGN, VERSUS and EVERY MAN FOR THEMSELVES. CLASSIC has its drawing until its number is in (how to get one is in
`docs/ASSET_WISHLIST.md`, *Mode card pictures*). Nobody has seen the three on the cards yet: **send a picture of this page** from a computer and from an
iPad.

- [ ] Each of the three has its own picture, **from edge to edge**: no stripe of dark at the left or right, on a computer, an iPad and a phone.
- [ ] What the picture is about stands in the card. If it is cut off or at the edge, say "more to the left" or "more to the right": that is
      one number.
- [ ] Every word can be read over it, also with the mouse on the card, when the picture is at its brightest.
- [ ] The Output has no `[ImageCheck]` line with "mode card" in it. If it says **is a DECAL**, the other number is needed. A picture that Roblox
      has not let through yet leaves the drawing.
- [ ] Look once with a **second account** on the published game: a picture can show for you and for nobody else.

## 6. VOLT, the loot room of Zombieville

The room behind the five generators was bare. Now the game furnishes it at the start of every round, on the copy that is played, and
lights it as the gate goes. Nobody has measured the real room yet, so **the first line of the Output is the most important thing here**.

The quick way, in Studio, in a **Classic** round on **Zombieville** from wave 1 on, in the server's command bar:

```lua
workspace:SetAttribute("FL_DebugTest", "Calm:on")
workspace:SetAttribute("FL_DebugTest", "LootRoom")
```

- [ ] The Output has one line that begins `[LootRoom] Zombieville: VOLT's room is ...` soon after the round starts. **Send it whole**: it
      says how wide, deep and high the room is, what stands in it and how many parts. If it says `the loot room stays as it is, for ...`
      instead, send that, and a picture from inside.
- [ ] **Before the gate opens**: look through it with the flashlight. Shelves and signs can be made out, and nothing in there is lit.
- [ ] **LootRoom**: the gate goes, the lamps of the switch cabinet come on, then the lamps under the ceiling one after another from the gate
      to the back, then the Tesla coil begins to spark. All of it is steady after two seconds. It is a flicker or two and no strobe.
- [ ] With **REDUCE MOTION** on in the settings the lamps come on without a flicker.
- [ ] **Would you want to walk in?** Say what looks like a toy, too dark, too bright or too yellow. Every corner can be seen, and it is
      still a room at night.
- [ ] **Nothing is in a wall, in the floor, in the ceiling or in the air**, and nothing stands in something of the owner's.
- [ ] The rifle is seen from the gate as before. The way to it and to the money is wide, and both can be taken from every side.
- [ ] Walk along all the walls, jump on the crates and on the workbench: nobody gets stuck, and nobody gets on top of a high shelf.
- [ ] With Calm off (`Calm:off`) the horde comes in after you and does not hang on a shelf. On the workbench and on the crates they get you.
- [ ] Look at the street before the gate, and at the outer walls beside it: does the light fall through them in a way that looks wrong? **And
      nothing of the furniture stands out there**, on the sidewalk or on the front of the shop.
- [ ] **Sounds**, quiet and from their place: a switch, a tick for every lamp, a low hum of the tubes, the hum of the coil and now and then
      a crackle. Say if one is too loud beside the horde.
- [ ] Words are not mirrored and can be read: VOLT ELECTRICAL SUPPLIES, STOCK ROOM (in a passage), THEY LIKE THE DARK, the board with the
      missing axe, the clock three minutes before midnight.
- [ ] **A round played properly** (five generators by hand) opens it the same way. A second round on Zombieville without another map
      between: furnished again, dark again, rifle and money there again.
- [ ] A second player who joins while it is open sees it lit.
- [ ] **Campaign** on Zombieville: the gate stays shut and there is no `[LootRoom]` line. **Crossroads, Clinton and Backrooms** are as they were.
- [ ] **iPad 9 and iPhone**: stand in the gate and look in with the lamps on and the horde behind you. Does it stutter more than the
      street does?
- [ ] Send pictures: from the gate shut and open, from the back towards the gate, each long wall, the coil and the rifle.

## 7. Eight new sounds

Your recordings of 26 December, each for a moment that had something borrowed. `studio-scripts/CheckSounds.lua` with `NEW = true` at its top says
which of them this game may play, how long each is, and plays them (Play, command bar on **Client**, paste).

- [ ] **Car horn**: shoot a car in a round, or `workspace:SetAttribute("FL_DebugEvent", "CarAlarm")` in the server's command bar. One honk after
      the other, on and off with the car's lamps, and not one long note.
- [ ] **Thunder** in a thunderstorm, a moment after the flash (`FL_DebugEvent`, `Thunderstorm`).
- [ ] **Slide**: run and crouch. It begins with the slide and ends with it, and is not too loud: you hear it all the time.
- [ ] **Breaker**: a light tower's lamps come on in Campaign, and the smaller one as VOLT gets its light (switch `LootRoom`).
- [ ] **Metal clang**: a Tank at a lit light tower, before he knocks it out.
- [ ] **Electric spark**: the fuse puzzle at a light tower, as the wires are joined; and now and then from the coil in VOLT, quietly.
- [ ] **The Tank's grunt** (`FL_DebugTest`, `Tank`): it comes as his arms go up, **before** the blow. If the blow comes first, the recording has a quiet
      beginning: say so.
- [ ] **Syringe**: use an adrenaline shot.
- [ ] None of them is much louder or quieter than what is round it. Say which, and "half as loud" or "twice as loud".

## 8. The ads

- [ ] `docs/STORE_PAGE.md` has the text for the Roblox page, one line for under the name, and the words for the six pictures. Read it aloud:
      is it how you would say it?
- [ ] **Take the picture of the mode menu again** on this build. The old one has the old words on the cards, and the red cross on the roof.
- [ ] Look at the Campaign picture from close up before it goes out: no red cross on the helicopter. And no logo from the restaurant on Clinton
      in any of the six.
