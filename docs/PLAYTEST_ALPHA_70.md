# Playtest: alpha 70

New in this one: guns made for this game, which move in your hands; ten special infected that
each move in a way of their own; a USE button for the medkit and hands that use it; a new
shop; a guide to the loot room's clues in Classic; guns balanced against each other; and the
owner's own sounds. Everything here was run on a stand-in for the engine and on test maps,
never in Studio and never on the owner's own maps. What came just before is in
`docs/PLAYTEST_ALPHA_69.md`; if nobody has played that one yet, its first part goes first.

Tick a box when it behaves. When one does not, write down what you saw, the map and the
spot, and the yellow or red lines of the Output.

**The first five minutes, whoever tests:** sync, press Play, and read the Output. The build line
says `alpha70b`. There is no red. Send every line that starts with `[SpecialPoses]`,
`[SoundCheck]`, `[AudioService]` or `[ImportedModels]`.

## 1. The new guns, ten minutes

- [ ] **Bring them into the place,** once for each file. Import 3D, pick the file out of
      `~/Documents/mygame/models`, change nothing, Import, and drag the model that stands in
      the Workspace into Assets → Weapons, beside the other guns. Save.
      - `Guns-1.glb`: the UMP-45 and the M1911A1. One model with both of them in it is right.
      - `Sawn-Off.glb`, if that has not been done yet.
- [ ] Press Play. The Output has a line for each: `the UMP-45 is the one out of Guns-1.glb.`,
      `the M1911A1 is the one out of Guns-1.glb.`, `the Sawn-Off is the one out of
      Sawn-Off.glb.` If a line says something else, send it.
- [ ] **Your own UMP and pistol are still in the folder.** While the game runs they are called
      `... (yours, not used)`; after Stop they have their old names. Take the new model out of
      the folder, press Play, and yours is back in your hands. Then put the new one back.
- [ ] **The M1911A1, first person:** the slide runs back with every shot and the hammer falls and
      comes back. The eight amber lights in the back of the slide go dark one after the other as
      you shoot; the small one on the front sight never does. After the last round the slide
      stays back.
- [ ] **Its reload:** the pistol comes up and turns over, the empty magazine drops out of the grip
      and tumbles away, the left hand brings a new one from below and pushes it in, the slide
      snaps forward, all the lights are on again.
- [ ] **The UMP-45,** shot empty: its magazine drops, a new one comes in, and then the hand draws
      the handle. With rounds left: the hand takes the old magazine out itself, and the handle is
      left alone.
- [ ] **The tags** on their chains swing when you run and turn. They never sink into the gun, and the
      pistol's magazine does not go through its tag.
- [ ] **Look at both of them** on the computer and on the iPad: from the hip, aiming, running,
      on the floor, in a friend's hands, in the shop. No plain gray, no hole in them, nothing of
      them over the crosshair, and the lights can be told apart on the small screen.
- [ ] **Change guns in the middle of a reload,** go down in the middle of one, and open the menu in
      the middle of one: no magazine is left hanging in the air.

## 2. The special infected, fifteen minutes

Drawn on plain test bodies only. Your own models have arms, heads and bellies of their own, so
this part is the one that most needs somebody to look.

- [ ] **One after the other, in peace.** In a round (wave 1 or later), command bar on Server:
      `workspace:SetAttribute("FL_DebugTest", "God:on")`, then `"Calm:on"`, then `"Special"` again
      and again. Each time the next of the ten stands 24 studs in front of you and comes.
      `"Special:Hunter"` for that one.
- [ ] **The line that matters most:** `[SpecialPoses] <kind>: server and pose agree`. One for each kind
      that has been up. If a yellow line says that one `moves by its clips again, as before alpha
      70`, send it: the game has seen that shots at its head would miss, and has gone back to the
      old motion for that one by itself.
- [ ] A line `[SpecialPoses] <kind> is not posed` says why. That one then moves as it always did.
- [ ] **Walk round each:** no part through another, no hole at a joint, nothing floating, the feet
      on the ground. The head you see is the head you hit: three shots at it, three headshots.
- [ ] **Hunter:** creeps on all fours, folds up and goes still before it leaps, lands on your chest.
- [ ] **Jockey:** hops, squats with its arms back, and rides with its legs round your neck. A miss
      is a roll, and it does not claw out of the middle of it.
- [ ] **Charger:** scrapes the ground before it goes, holds you in its small hand and strikes with the
      big one.
- [ ] **Boomer:** waddles behind its belly, throws its head back before it is sick.
- [ ] **Spitter:** bent and crooked, its neck goes back and whips forward.
- [ ] **Tongue:** leans back with a hand at its throat, then hauls you in hand over hand.
- [ ] **Witch:** really sits, rocks and cries with her face in her hands. Wake her: the hands come
      down first, then the head comes up.
- [ ] **Tank:** goes on its fists. Do they touch the ground on your model, or hang over it? It swings
      with one arm and then the other. The rock comes out of the road with its hands.
- [ ] **Metallic:** walks like a machine, locks its feet before a charge, lets everything hang when it
      overheats.
- [ ] **Bacteria Monster:** gropes with long arms, strikes like a whip.
- [ ] Shove a Hunter, a Jockey, a Boomer, a Spitter and a Tongue from in front, from behind and from
      the side: each goes the way you pushed it.
- [ ] Two players: what one sees a special do is what the other sees.
- [ ] iPad 9, a wave with four specials up: the picture stays smooth.
- [ ] Settings, REDUCE MOTION on: they still move, without the shakes.

## 3. The USE button, HEAL, and the hands with the medkit

### On a touchscreen, ten minutes

- [ ] **A medkit in your hands** (tap its tile once, after losing some health): FIRE's place is
      a green button with the medkit on it that says USE. Is it the first thing you find?
- [ ] **Tap it.** Its edge fills round in five seconds and it says STOP. The ring is one smooth
      line, with no gap at the top or the bottom.
- [ ] **Tap STOP** half way: everything stops, the medkit is still there. Two quick taps at the
      very beginning do not stop it.
- [ ] **A gun in your hands and under 75 health, with a medkit:** a green HEAL comes, over
      MELEE on the iPad, over the pad's right half on the iPhone. One tap heals, and the gun is
      back by itself. It never blinks while you are being hit.
- [ ] **HEAL with only pills** (under 60 health): its picture is the bottle. With a full bag at
      full health there is no HEAL.
- [ ] **A bomb in your hands:** orange, THROW. **Over a friend who is down:** the button by
      CROUCH says REVIVE, over a gun on the floor TAKE.
- [ ] BUTTON NAMES on OFF: USE, HEAL, THROW and REVIVE keep their words, the others lose them.

### The hands, on anything

- [ ] **Use a medkit with a rifle out.** The gun goes down, both hands bring up YOUR map's
      medkit, its front swings open, a roll comes out, four turns go round your left arm, the
      end is pressed down, and the gun comes back. **The kit's two halves are the part to look
      at:** they are your own model pressed flat twice. Does it look right shut, and open?
- [ ] They are your avatar's own arms and shirt. Try an R6 avatar and one with very thin or
      very big arms: does the bandage sit on the arm?
- [ ] **In the middle: fire.** The gun is there at once and the medkit is kept. Shove: the gun
      dips in, and the hands go on where they were. Open the pause menu and close it. Get pinned,
      go down, die. Never may a hand, a kit or a bandage stay in the picture.
- [ ] With adrenaline in you it is all twice as quick and still ends with the bar.
- [ ] Pills: a bottle, two shakes, to the mouth. Adrenaline: down into the thigh. Neither
      keeps you from shooting.
- [ ] A Classic weapon (a real Tool) disappears while you heal and is back after.
- [ ] FIELD OF VIEW at its lowest and its highest: the hands stay at the foot of the screen.

### Two players

- [ ] **Watch a friend heal, standing still:** down on one knee, the kit open on the floor
      beside them, the right hand going round the left arm, a white band more for every turn.
      Their gun and the kit on their back are gone meanwhile and back after.
- [ ] **Watch them walk while they heal:** bent over the arm, the legs walk on, nothing slides.
- [ ] **Heal a friend** (medkit in your hands, HOLD TO HEAL): your hands reach out to them;
      they see you with both arms out.
- [ ] `FL_DebugTest` = `Poses:HealKneel` and `Poses:HealFriend` stand them up in every rig.

## 4. The way to the loot room, ten minutes

A Classic round. The new card is at the left, under the orders.

- [ ] **Clinton:** from the first second the card says `LOOT ROOM 0/4`, `FIND CLUE 1` and what it is,
      with an arrow and the way there. A sign `CLUE 1` stands over it, through walls. Turn round:
      the sign comes beside the crosshair, with an arrow the way to turn.
- [ ] Read it. The mark is on clue 2 at once, on both screens. So on to clue 4, and then
      `TYPE ... AT THE DOOR` with the code. The keypad says the code too. It opens the door.
- [ ] **Zombieville:** the same with the five generators, and at the end `GET TO THE LOOT ROOM`. Go in:
      the card and the sign are gone, and do not come back when you leave. Before that, run past the
      back of it: they stay, because you have not found the way in.
- [ ] **Backrooms:** clue 1 to 4, then `SWITCH ON FUSE BOX ...` in the order the clues say, then the
      door. Read clue 3 first: the mark stays on clue 1, and passes over 3 afterwards. The card says
      `PAPERS READ 1/4` and on, then counts the boxes.
- [ ] **Crossroads, two players:** each is sent to beacons of their own. The card counts down the one
      that goes out next. Let one be knocked down: the other's arrow does not move.
- [ ] **On the phone and the iPad:** the sign is never on a button, and the card never on the health
      bars.
- [ ] **The last wave:** when the flare goes up the sign is gone, and the arrow says EVAC.
- [ ] SETTINGS, GAMEPLAY, LOOT ROOM GUIDE, off: the card counts as it did before, no sign.
- [ ] Is it too much on the screen during a wave? Say so.

## 5. The shop

Drawn and pressed on a stand-in for the engine, never in Studio. Ten minutes: once on the
computer, then on the iPad and the iPhone.

- [ ] Open SHOP. It is dark for a blink, the lamp catches, and it is the bulb of your main menu: your
      own photo, the same scratches running over it, and it flickers and now and then nearly goes
      out, as it does there. The guns are there. They fill
      in one after another on the wall; nothing stutters while they do.
- [ ] The guns on the wall are your own models, muzzle to the right. A black gun can be seen
      against the board. One without a model is a painted outline, and that looks meant.
- [ ] The gun under the lamp is large and whole all the way round, and lit from above. It is
      slow side on and quick end on. Drag it with the mouse, and with a thumb: it follows.
- [ ] Scroll the wall fast, up and down, on the iPad. Nothing is drawn over the tabs or past
      the end of the wall. The pictures come back.
- [ ] Pick a gun you do not carry. Bright shells and orange numbers are what you gain,
      hollow shells what you lose. The small numbers belong to the gun it names.
- [ ] Buy one. The tag falls, the stamp comes down with its sound, the light jumps once, the
      money rolls down. Press CARRY THIS: it says YOU CARRY THIS, and you spawn with it.
- [ ] Press CARRY THIS while you stand in a round's prep: the gun is in your hands when you
      close the shop.
- [ ] Pick one you cannot pay. It says how much you are short and about how many wins that
      is. After a round it says ROUNDS, from what your rounds really paid. SAVE FOR IT, close,
      open again: it lies under the lamp.
- [ ] PASSES: the picture is pinned up straight and sharp, on the wall and under the lamp.
- [ ] iPhone: SHOP stands clear of Roblox's buttons, the wall goes to the edge of the glass
      behind the notch, and BUY, CLOSE and the tabs are easy for a thumb.
- [ ] Open the shop while the lobby counts down: the clock is over it. When the map vote
      opens behind it, CLOSE turns orange and says VOTE NOW. The round starts: it shuts.
- [ ] Controller: the highlight starts on the gun under the lamp, LB and RB change the tab,
      the stick gets from the wall to BUY and to CLOSE, B closes it.
- [ ] REDUCE MOTION: no flicker, no dip, no falling tag, no slam.
- [ ] LOADOUTS: the gun that turns there looks as it always did.
- [ ] iPad 9: with the shop open for a minute, the picture stays smooth. If it does not, tell
      us; the number of pictures on the wall is the first thing to lower.

## 6. The new sounds

- [ ] Press Play, set the command bar to Client, run `studio-scripts/CheckSounds.lua`. The
      Output lists the new recordings: `ok` with a length, or `FAILED`. Send all of its lines.
- [ ] Look in the Output for `[SoundCheck]` and `[AudioService] ... is refused here`. There should
      be none for the new ones. A refused one plays the old sound, so nothing is ever silent.
- [ ] A person listens while CheckSounds plays them: is one too loud, too quiet, or wrong for what it
      is on?
- [ ] Fire the MP7, the Vector, the PPSh, the M249 and the M60E4 for a whole magazine: one shot for
      each bullet, and no mush. When the trigger is let go the last shot rings out, and nothing goes
      on after it.
- [ ] The Pump Shotgun: one blast, then one pump. Not two pumps.
- [ ] Reload a rifle with an empty magazine: magazine out, magazine in, bolt. Three different sounds.
- [ ] `workspace:SetAttribute("FL_DebugTest", "Poses")` or a Classic round: Charger roars before it
      charges, Hunter shrieks in the leap, Spitter hisses, Tongue coughs, Boomer gurgles and retches,
      Metallic's drills spin up, its steam lets go when it overheats.
- [ ] Rain (the storm event) can be heard and follows AMBIENCE. The helicopter in the escape is a helicopter.
- [ ] Buy a gun in the shop: a cash register, about two seconds.
- [ ] Say which sound is too loud or too quiet: nobody has heard them next to the others yet.

## 7. The guns against each other

The numbers were worked out on paper and in a simulation of the server's rules, never played. What
only playing can say is how it feels. The guns side by side are in `docs/WEAPON_BALANCE.md`.

- [ ] **The UMP-45, in the first waves:** two shots to the chest drop a plain zombie, within 95 studs.
      Alone with it and the M1911A1, waves 1 to 4 do not feel like a punishment.
- [ ] **The M1A EBR:** still one body shot for a plain zombie, one to the head for a Hunter. It fires
      slower (200 a minute); clicking faster than that keeps it at its full pace. Three
      plain zombies in a line fall to one round.
- [ ] **The MK11 beside it:** quicker and calmer, two in a line. Somebody who owns both can say in a
      sentence when they would take which.
- [ ] **The M24:** one shot in the head drops a Charger, a Hunter, a Jockey, a Tongue. One in the
      chest drops a Boomer or a Spitter. Is there somebody who wants to be the one who does that?
- [ ] **The DAO-12:** three a second instead of four. It still feels like a drum gun and not like a
      pump gun. The pump guns beside it are worth taking.
- [ ] **The Shotgun:** a blast at arm's length still drops a Riot zombie. 88 shells last between two crates.
- [ ] **The M249 and the M60E4:** still the most for a long fight, but a round stops in the second
      zombie now. The reload takes 5.6 and 6 seconds. The hands on the screen and the
      sounds fill that time and do not stand still in the middle of it. The PPSh-41 the same, with 3.4.
- [ ] **The Dual Pistols:** 20 rounds, on the counter and in the backpack too.
- [ ] **Clicking fast** with the M1A EBR, the DAO-12, the M16A4 and a pump gun: a click a moment
      too early is kept now, and the shot comes as soon as the gun can. No shot comes that nobody
      asked for.
- [ ] **The Scoped Mk-18:** 20 rounds, on the counter too.
- [ ] **The Tesla Rifle** (Zombieville) **and the FlintLock** (Backrooms): worth the way there now?
- [ ] **The shop:** the DAMAGE bar is drawn against the hardest gun for sale, which is the M24 now
      (125, it was 95). The rifles' bars are a little shorter for it. Can they still be told apart?
- [ ] **EVERY MAN FOR THEMSELVES, two players:** both barrels of a Sawn-Off leave a healthy player
      just alive, and the M16A4 can win against an M4A1.
- [ ] **A whole round of four with everybody's usual guns:** the waves are as hard as they were. Send
      the lines `[Director]` prints for each wave, from one round before and one after, if there is one.
