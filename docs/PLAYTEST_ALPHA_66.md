# Playtest: alpha 66

What is new since alpha 65, in the order worth testing: a touch pad with JUMP, sliding,
smoother zombies, new gore, bullets that leave the barrel, a mini game for the fuse, a
Campaign that says what to do next, tips for new players, LB and RB through your guns,
a new helicopter film and a round, soft HUD. All of it was read by a second pair of eyes
and run on a stand-in for the engine, not in Studio yet. What is left is what only Studio
or a real device can show: how it looks, how it feels, and how fast it runs.

Tick a box when it behaves. When one does not, write down what you saw, the screen size,
and the yellow or red lines of the Output. The older steps are in
`docs/PLAYTEST_ALPHA_62.md`, with the test switches (`FL_DebugTest`) at its top.

## 1. Before anything else

- [ ] Pull, connect Rojo, press Play. The Output says `FADING LIGHT — build` with
      `alpha66` in it and `0 failed`. Send every red or yellow line after that.
- [ ] Play it once with the Play window made very small, and once with two players. Still
      `0 failed` for everybody.

## 2. iPhone and iPad

The device emulator first, then the real thing.

- [ ] JUMP is beside FIRE and every button has its word. Tap it on the ground, hold it for
      three seconds (you keep jumping), tap it in water and in a turret's seat (GET OUT).
- [ ] Hold FIRE and slide that finger sideways: the view turns while you shoot.
- [ ] Run: CROUCH says SLIDE. Tap it: you slide and run on. Standing, a tap crouches and
      the next one stands you up.
- [ ] Tap exactly between JUMP and FIRE ten times: always one of the two.
- [ ] Hold JUMP, leave the app with the home gesture, come back: JUMP still works.
- [ ] A full horde on the real iPad: does the picture stutter? Write down the map and what
      was on the screen.

## 3. The fight

- [ ] The UMP-45, the M1911A1, a shotgun and the RPG-7: the bullet starts at the end of the
      barrel, standing, running, aiming and right after changing guns.
- [ ] Your Machete: the hand is at the handle, on you and on a friend. Your Glock-18 as well.
- [ ] Shotgun a zombie at arm's length in front of a wall: limbs come off with torn ends,
      blood hits the wall and runs down, a pool grows once the body lies still. No blood
      hangs in the air: try it on stairs, at a door and at a window.
- [ ] Command bar on Server, paste `studio-scripts/BodyProbe.lua`, then kill 30: 10 with the
      UMP-45 in the chest, 10 in the head or legs, 10 with a shotgun. Send its RESULT line.
      All should have stayed, none farther than about 15 studs.
- [ ] A pipe bomb into a horde: does it stutter, and does a body vanish while you look?
- [ ] SETTINGS, GORE: LOW, OFF and back to FULL in the middle of a fight.
- [ ] Stand still and let ten zombies reach you. You can count them, no arm jumps, none runs
      on the spot. Walk away: they follow smoothly. Get out of a corner: is it too easy?
- [ ] Watch zombies that have not seen you for half a minute: none hops.

## 4. Sliding

- [ ] Run and press C (B on a controller): you drop at once and shoot forward about 20
      studs. If you barely speed up, say so: that is one number (`FORCE_G`).
- [ ] Tap C: up and running afterwards. Keep it down: crouched until you let go. The same
      with TOGGLE CROUCH on.
- [ ] Slide into a wall, off a roof, down stairs and up a ramp: no shaking, never through
      anything, never still sliding afterwards. Jump out of one.
- [ ] Slide into a group: up to four fall aside, the fifth stops you, a Tank stops you.
- [ ] Kill something in a slide: SLIDE KILL and $1 more. Watch a friend slide.

## 5. Campaign, two players

- [ ] PAUSE, HOW TO PLAY, SHOW TIPS AGAIN first if you have played a lot. Start a round:
      TONIGHT'S JOB is there before it. Press READY.
- [ ] The card at the top says GO TO LIGHT TOWER 1 and how far. Turn your back to it: the
      sign beside the crosshair turns you round.
- [ ] At the tower with your back to the fuse: FIND THE FUSE, and the arrow points behind
      you all the way to it. One of you takes it: the other reads COVER and the name.
- [ ] PUT IN THE FUSE: the board opens at once and the box says CONNECT IT. Turn the tiles
      until the lamp lights: it closes by itself and the box says READY. With few wasted
      turns: CLEAN JOB! +$50 EACH and the tower starts at 30%.
- [ ] Close the board half done, or go down with it open: you can fight at once, and the
      tiles stand as you left them. A friend can finish it. Try mouse, thumb and controller.
- [ ] Stand in the white circle, then let zombies in: KILL THE ZOMBIES IN THE CIRCLE. Lit:
      the card says so and the box says LIT.
- [ ] Do nothing for 45 seconds: the radio says the step again.
- [ ] Two zombies close to you: SHOVE THEM BACK comes up and the button glows. Do it: a tick,
      and it never comes back, not after leaving the game either.
- [ ] F8 in Studio plays the new helicopter film. Then win a round and see it with both of
      you in the helicopter.

## 6. Controller

- [ ] RB three times goes pistol, melee, rifle; LB the other way. Five fast presses are five
      steps. The right stick pressed in shoves, D-pad left pings, held it opens the wheel.
- [ ] SHOP, SETTINGS, LOADOUTS, RANKS, CAREER: LB and RB go through the tabs, and the gun in
      your hands does not change behind them.

## 7. Wally the Night-Light

- [ ] Find him by his tune with your throwable slot empty: under TAKE WALLY it says A LAMP
      TO KEEP SAFE: TEAM BONUS. Take him: everybody reads what he is for, and in a calm
      moment a tip says how to set him down.
- [ ] Set him down on the floor, then at the edge of a roof or a truck: he stays beside you.
- [ ] Leave him near a few zombies and step back: his name and a health bar stand over him.
      Turn away: it points to him.
- [ ] Set him on something taller than the zombies reach and stand close: after a few
      seconds they come for you. Set him on a crate and break it: he drops to the ground.
- [ ] Slide, hang from a ledge and sit in a turret with him in hand: he is never lost.
- [ ] Win with him in one piece: WALLY MADE IT on the results, and +150 by name on the XP
      card of a computer.

## 8. The lobby and the party, two players

- [ ] Same server, main menu: each sees their own face, three places with a + and INVITE with
      the other's name. One presses it. The other gets a card with JOIN and NOT NOW, with the
      shop open as well.
- [ ] JOIN: both menus show both faces, the host has a small crown. READY UP: a green tick
      on that face, on both screens.
- [ ] The host presses PLAY and a mode: the other reads whose pick it was, both get the map
      vote, and both start in the same round. After the round the same again.
- [ ] During a round the friend uses LEAVE MATCH, then the host leaves too and picks the same
      mode: the friend stays in the menu.
- [ ] Press the faces: the PARTY page. The x on the friend's face asks once, then they are
      out. On an iPhone, INVITE, your party and START are all there without scrolling.
- [ ] Controller: get invited while in the shop, press X. The highlight stays where it was.
- [ ] Published game only: read the code to a friend on another server. They type it under
      JOIN CODE and land in your party. INVITE FRIENDS WHO ARE NOT HERE opens Roblox's own
      window, and whoever comes by it is in your party.

## 9. The round, soft screens

- [ ] The HUD on a computer, an iPad and an iPhone: every tile and card is round, none
      touches the next. Take damage to a few health, then use pills: the bar has no notch.
- [ ] Shoot a Tank: its red bar flashes at the end when you hit it and breaks when it dies.
- [ ] Each of the five generator boards once, and the keypad and the switches of light
      towers 2 and 3. With a controller the orange outline follows the round shape.
- [ ] One Classic round and one Versus round: the arrow, the objective line and the counter
      are as they were, and nothing of the Campaign shows.
