# Playtest: alpha 62 to 65

Alpha 66 has a list of its own: `docs/PLAYTEST_ALPHA_66.md`. Test that one first.

Everything new since alpha 61, in the order worth testing. Alpha 63 is alpha 62 with
two guns made smaller. Alpha 64 fixes what the alpha 63 tests found, and alpha 65 gives
every object this game builds in code a better model; their own steps are in section 0.
What alpha 64 and 65 changed was checked by reading it, by `scripts/check.sh`, and by
running the real code on a stand-in for the engine, not in Studio yet. What is left is
what only Studio can show: how it looks, how it feels, and whether Roblox behaves as its
documentation says.

Tick a box when it behaves. When one does not, write down what you saw, the screen
size, and the yellow or red lines of the Output.

Test switches are typed in the command bar with the Test tab on **Server**:
`workspace:SetAttribute("FL_DebugTest", "God:on")`, and the same with `Calm:on`,
`Tank`, `LastLight`, `Restock`, `EndRound:win`, `EndRound:wipe`, `Poses`, `Models`.

## 0. New in alpha 65: the models

Every model of yours stays exactly as it is and wins over ours. These are the things the
game builds by itself.

- [ ] `Models` in a Play session: 47 objects in rows in front of you, each with its name and
      `ours` or `yours` over it. A picture by day and one at night. The Output names whatever
      found no room; walk to an open place and set it again.
- [ ] One picture each of `Models:pickups`, `Models:puzzle`, `Models:round`, `Models:books`,
      `Models:ammo`, `Models:floors` and `Models:weapons`. `Models:off` clears it.
- [ ] `Models:floors` at night, the four balls in front: is the stretched Neon ball as bright
      as the round one beside it, and the stretched Glass one as clear? Say yes or no for each.
- [ ] `Models:puzzle`: the code note, the switch tag and the box's screen can be read from
      where you would stand, and the lamps show red and green at night.
- [ ] The Sawn-Off in the shop, in your hands, aimed (the brass bead between the two hammers),
      through a reload and on a friend. It throws no empty shells when it fires.
- [ ] Your Glock-18 and your Machete: on the hotbar, in the shop, in your hands and on a
      friend. Both are yours and not ours in each of the four.
- [ ] `LastLight`: the red circle is round close up and from far away, and does not flicker on
      the ground. `workspace:SetAttribute("FL_DebugEvent", "SupplyDrop")`: the crate stands
      on the ground, its parachute lies on the ground and through nothing, and all five items
      can be taken.
- [ ] `Tank`, and stand 40 studs away: it tears a piece of road out of the ground, the piece
      does not cover its head, and nothing of it is left lying after it bursts.
- [ ] A Spitter's pool and a Bacteria Monster's patches: one foot on the bright rim burns,
      one step off it does not. At night the edge is easy to see.
- [ ] A Campaign round on the iPad, standing beside the first light tower at night, then with
      several patches or pools round you: does the picture stutter? Write down where.
- [ ] The four switches beside the masts are still the plain ones. In Edit mode paste
      `studio-scripts/BuildPowerSwitch.lua` as it is and send what it prints: it changes
      nothing until its owner says so.

## 0b. New in alpha 64

- [ ] Shoot zombies with a shotgun from about 8, 12 and 18 studs: the body stays on the
      floor with an arm or a leg off, a few steps back at the most. Only a shot from
      arm's length still bursts it.
- [ ] Kill ten zombies with body shots from the UMP-45 or a rifle, and ten with
      headshots, and watch each body for ten seconds. Does any of them vanish, sink into
      the floor or slide away? Say which gun, which map, and how long it took. Command
      bar on Server, paste `studio-scripts/BodyProbe.lua` first and it writes that down by
      itself: it only reads, follows the next thirty bodies and ends with a RESULT line.
- [ ] Zombies are a little slower: walking away, one still catches you; sprinting, it
      does not.
- [ ] A muzzle flash is a flame and not a box; a bullet hole is a dark pit in a chipped
      rim, and in a nailed-up board the splinters lie along the board.
- [ ] Heavy Rain or a Thunderstorm: rain outside, none under a roof, none in the Backrooms.
- [ ] The Tongue's line is wet and round, and all of it goes when it lets go.
- [ ] Hold the RPG-7 (grips down, rocket at the front) and each melee weapon (a hand
      closed round the end of the handle).

## 1. The first ten minutes, one person

- [ ] Pull, connect Rojo, press Play. The Output says `FADING LIGHT — build` with
      the build you pulled in it and `0 failed`. Send every red or yellow line after that.
- [ ] Command bar on Server, paste `studio-scripts/GunFacingProbe.lua`. The last line
      reads `42 guns AGREE, 0 DIFFER`. Send the whole Output.
- [ ] A weapon model of yours whose name is a letter off is used anyway, and the Output
      says so once: `[Fading Light] "Machette" in … is used for the Machete`. Rename it in
      Studio and the line is gone.
- [ ] Your machete, on the hotbar, in your hands, on a friend and in the shop: it points
      away from the hand, the hand is round its handle, and the blade stands on its edge
      with the sharp side down. If one of those is wrong it is wrong in all four: set
      `WEAPON = "Machete"` at the top of `IconSheet.lua` and send the number under the
      picture that is right.
- [ ] Command bar on Client, paste `studio-scripts/IconSheet.lua`, take a picture. Set
      `HANDS = true` at its top, run it again, take another. Every gun points right
      with its top up in both.
- [ ] `Poses` switch on, then paste `studio-scripts/PoseWeldProbe.lua` once on Server
      and once on Client. Both end in `RESULT 0 guns off the hand`.
- [ ] The Fire Axe in first person: the blade hangs down, the pick stands up, and your
      hand is closed round the end of the handle, also through a swing. The same hand on
      the bat, the knife, the machete, the pipe, a pistol and each of the dual pistols,
      fingers toward the front. One picture of each.
- [ ] As you join, the client's Output has no yellow `Asset type does not match requested
      type` (alpha 63 had about 105). A `[SoundCheck]` line names a sound this game may
      not use: send it. The first shot of a round is heard with the shot.
- [ ] In a round, hold the trigger, the sights and crouch, and let a Common hit you
      from full health: none of the three lets go, and no second health bar comes up at
      the top right. The same while you drag the window to another size.

## 2. The menu, the mode cards and the map vote

- [ ] The first page: your picture, PLAY, one countdown and no second one anywhere.
      The number turns orange at ten.
- [ ] PLAY goes straight to CLASSIC, CAMPAIGN and VERSUS. BACK goes back, and so does
      Backspace on a keyboard, the key a Mac calls delete. Not Escape: that opens
      Roblox's own menu, and a game cannot take it. A card you press says YOU'RE IN, and
      still says so when the lobby comes back.
- [ ] Computer: open a panel from the menu and press Backspace: it closes, and the page
      behind it stays. In the code box, the join-code box and a loadout's name Backspace
      rubs out letters and closes nothing. In a round open BACKPACK, then P: one
      Backspace closes PAUSED, the next BACKPACK. Once more with a Classic weapon in your
      hands. With nothing open it does nothing. The same with B on a controller.
- [ ] Open SHOP, LOADOUTS, CAREER, RANKS, CODES, SETTINGS and PARTY from the menu: a
      small countdown stands over each and goes with it.
- [ ] The map vote: your four pictures and four backdrops, and the result goes away as
      the round starts.
- [ ] End a round (`EndRound:win`, then another with `EndRound:wipe`). The poster's
      buttons, names and awards are all inside the picture, on a computer and on both
      devices below. The card with the XP touches no letter of the big word, and no
      countdown is drawn across it.

## 3. iPad 9 and iPhone 14 (Test tab, Device, landscape)

- [ ] Nothing lies on anything else in a normal wave, a break, with a Tank, with a
      bonus objective, downed, dead and watching, and in SETTINGS, BACKPACK, CAREER.
- [ ] The first seconds of a round, a picture on each: PICK A LOADOUT is on none of the
      buttons and not on the seconds to the start, every word in it is whole, and a tap
      takes each card and EDIT. After it REQUISITIONS says STARTS IN with the same
      seconds beside READY, and no hotbar is seen through its last line.
- [ ] The two ability buttons are on the pad, go dark with their seconds while they
      cool, and open the placement bar with its X.
- [ ] Start a revive and tap TURRET with the other thumb: the revive goes on, with the
      placement bar under it on the iPad and after it on the iPhone.
- [ ] Go down, hang from a ledge, and die in the last ten seconds of a break: the words
      are clear of JUMP and of the big number.
- [ ] A medkit on yourself reads HEALING YOURSELF with its seconds, and tapping it does
      nothing.
- [ ] The ammo counter under FIRE swaps guns with one tap and never by accident while
      you fire fast.
- [ ] PING has its own button on the iPad. A tap pings; holding it opens the message
      wheel.
- [ ] iPhone: the dark edges, the blood and every panel's shade run to both ends of
      the glass, with no bright strip under the notch.
- [ ] With six or more zombies round you, stand at a medkit and then at an ammo crate:
      TAKE and RESUPPLY still come up.

## 4. Fighting

- [ ] One flick of the mouse wheel swaps the two guns, once. Y goes back to the weapon
      before. After a bomb, pills or a medkit you hold what you held before.
- [ ] Shove with the wheel button in a fight: the gun never swaps by itself.
- [ ] Fire about ninety rounds and walk past an ammo crate: you take it without
      pressing anything. Walk past one with a nearly full gun: it stays.
- [ ] Hold the trigger of a nearly empty rifle and back over a crate: the big number
      jumps at once and the gun goes on firing, with no reload. On the iPad too.
- [ ] The magazine and the reserve turn orange at a quarter and red at nothing, with
      LOW AMMO, LAST MAGAZINE or NO AMMO under them.
- [ ] Shoot a Common, a Hunter and a Tank: head and chest jolt away from you and
      settle at once. With REDUCE MOTION on there is no jolt.
- [ ] Before a heavy blow the arms go up (Hunter, Charger, Boomer, Spitter, Tank). A
      Tank also grunts just before it swings. A picture of one with its arms up: they
      should look raised to strike, not folded behind the head.
- [ ] A Boomer and a Spitter are heard before they are seen, and the line at the
      bottom reads `[BOOMER GURGLES]` with the right direction as you turn.
- [ ] Alone, on the owner's account, which has every gun: take the RPG-7 into one round
      and the Flare Gun into the next (both are sidearms, and LOADOUTS cannot be opened
      in a wave). Hold it, set the Test tab to **Server** and look at your own body from
      the side. The first is as long as the longest rifle, the second the size of a
      pistol, and both are in one piece. The RPG-7's two hand grips hang under the tube,
      also on the hotbar and in your own hands; your right hand is on the rear one, and
      the tube goes over the shoulder. As the game starts the Output says `made 7 studs
      long, was 18.7` and `made 1.6 studs long, was 7.8`.
- [ ] Shots the server refuses (the counter stayed at 5 with 8 in the gun): let go of
      the trigger, and within a second the counter shows what is really in the gun.
- [ ] Ten headshots with a rifle take the head and leave the body. A Boomer always
      bursts. A shotgun past 25 studs never does.
- [ ] The turret: press its key looking at the sky, and again at a spot across the
      street. Its outline is red from the first moment, the whole of it, as long as the
      bar says NO SOLID GROUND THERE or TOO FAR AWAY, and green where it may stand. On
      the iPad the same.

## 5. Two players (Test tab, Clients and Servers, 2 players)

- [ ] Say aloud which colour each of you is: panel, name tag, outline, captions and
      backpack agree on both screens.
- [ ] One goes down behind a wall: a small square with a cross stands over them
      through it, with DOWN and the distance. Turn away: it slides to the edge of the
      ring.
- [ ] Revive them: the same seconds on your prompt, on their card with your name, and
      on the panel. Take a hit half way: it all goes back to HELP!.
- [ ] Ping a medkit, an ammo crate, a door, a zombie and the floor: the other player
      sees the mark with its name and distance. Each line of the wheel reaches them.
- [ ] Computer: hold Q, move the mouse to a line, let go. The view stands still while the
      wheel is up, does not jump, and turns as usual straight after. Then tap Q ten times
      as fast as you can: the wheel always goes away.
- [ ] iPad: drag a finger across PING, SHOVE, CROUCH, JUMP and FIRE as when turning: none
      of them does anything. Hold PING and slide to each line, over the other buttons:
      only the line is said.
- [ ] iPad: hold USE to revive somebody and hold PING with another finger. REVIVING and
      its seconds can still be read, with the wheel standing over them.
- [ ] Dead and watching: ping something past the friend you are watching. The other
      player sees that thing's name, not their own.
- [ ] Both ping the same Tank: two marks side by side that do not tremble.
- [ ] One stops touching everything for a minute: AFK on the panel and the name tag,
      gone with the first touch, and the ready gate does not wait for them.
- [ ] Put the iPad down as the ready gate comes up: after 25 seconds it reads AFK and
      the round no longer waits for it.
- [ ] Before wave 1 one of you closes REQUISITIONS with CLOSE and the other presses
      READY: the round goes on at once, and wave 1 comes 15 seconds later. On the
      computer T brings the panel back while the round still waits.
- [ ] Open SETTINGS from PAUSE while the shop is up at the start of a round: it is in
      front, and closing it brings the shop back. The message wheel is in front too.
- [ ] Start a round with one of you, and join with the other in the middle of a wave:
      they watch with a countdown and are in at the next break. Before the first wave
      they are in at once.
- [ ] The friend swaps between rifle, pistol, melee and medkit, standing and running.
      Each sits in their hand, the right way round, on your screen.
- [ ] The friend takes a UMP-45 (or any submachine gun), stands, holds the trigger
      through a whole magazine and reloads. On your screen it is level, like a rifle,
      while they stand and while they fire. It may dip once for the reload, and comes
      back level.

## 6. Campaign and the escape

- [ ] F8 at night on each map that has the mast. Your own avatar runs, climbs in and
      sits in the door, with every arm and leg on it, and the shot where the helicopter
      spots you shows your head and shoulders with nothing in front.
- [ ] Two players through a real finale: both screens show both avatars board. Stand in
      the gap between the radio mast and its hut as it ends, which is where the shot used
      to be blocked: from 12 to 15 seconds in, your own head is in the picture with nothing
      in front of it, and so is the helicopter. A few studs apart in there it has all three;
      right beside each other there may be no place that shows both of you and the
      helicopter, and then the line ends `the helicopter not in the shot` and it films the
      two of you from the side the light falls on. Send that frame and the
      `[CutsceneSpotted]` line of both screens.
- [ ] A picture for the menu: F8 at night on the map with the tall tower, frames
      between 5 and 8 seconds in, the helicopter and the tower in the upper half,
      cropped to 800 x 1200 with no black bars. Do not upload it or change the place.

## 7. Items near the start

- [ ] Zombieville: the Output has one line saying the game laid automatic pads round
      the spawn. Before the first wave there are about 8 to 11 items on the map, 3 or 4
      of them near the start, none in a doorway or on a roof.
- [ ] Crossroads: the same line comes, with two to four pads (up to alpha 63 it got
      none). Send it whole: in brackets it counts what was wrong with the floor there
      and names the part the team starts on. Before the first wave most of those pads
      have something on them, near the start. Take every one.
- [ ] Clinton and the Backrooms: load each once and say whether that line comes, and
      whether the pads look sensible.

## 8. Settings

- [ ] Five tabs, and each lists only what works on the device in hand: no keyboard rows
      on the iPad. Hold a + or - and it goes on stepping; lift the finger or drag the
      list and it stops.
- [ ] FIELD OF VIEW at 60 and at 90, with a pistol, a rifle and the shotgun: the gun
      sits in the same corner at about the same size (a wide view draws a long one a
      little longer), with no gap at the wrists, and aiming still zooms in. Down the
      sights a gun may look about a quarter smaller at 90 than at 70. If one shrinks from
      the hip, send a picture and what `print(workspace.CurrentCamera.NearPlaneZ)` says on
      **Client**: some devices draw nothing within half a stud, and a gun stays clear of it.
- [ ] MASTER, MUSIC, AMBIENCE and SOUND EFFECTS at 0 one after the other, with two
      players: only the right sounds go, and the other player still hears everything.
      Fire each Classic Tool with SOUND EFFECTS at 0: silence.
- [ ] LEAVE MATCH while the other player fights on: the fight is faint behind the menu,
      and full again when the menu closes.
- [ ] CROSSHAIR: colour, size, thickness, dot and opacity change the picture in the
      panel and the real one.
- [ ] CONTROLS on the computer: put INTERACT on another key. The prompt and the hotbar show
      the new key at once, and again the next time you join.
- [ ] With Studio's API access on: change four settings and one key, leave, come back.
      They are as you left them.

## 9. Rewards and records

- [ ] Win a round: FIRST WIN +500 on the card, and not on the second win of the day.
- [ ] CAREER, claim the day: the button says + DAILY DROP before, and the card says what
      it was after. The wallet moves by exactly the two together.
- [ ] CAREER on the iPad: the daily orders, THIS WEEK, and SERVICE RECORD with a row for
      each kind of weapon (HEAVY WEAPONS is the last) can all be read, scrolled and
      tapped. The line over the week's orders ends with ALL 3 EARN ◆ SEVEN NIGHTS.
- [ ] Finish one of the day's orders in a round on the iPad: its row reads like
      +300 XP ◈ 40 PENDING, with no word cut off.
- [ ] With two players, one presses LEAVE MATCH in a wave, picks the same mode again and
      watches to the end: no XP card and no money for that one, all of it for the other.
- [ ] `FL_DebugEvent` (not FL_DebugTest) set to `BonusObjective` during a wave: a goal
      comes up with a count and a clock under the round's clock. Reach it: DONE, and 75
      more on the orders card.
- [ ] `EndRound:win` with two players: one award each on the poster, and each one true
      beside the numbers.
- [ ] Escape a Campaign twice, the second time faster: NEW RECORD with the same time as
      TIME SURVIVED on the poster.
- [ ] The owner's own account holds every title from the start, so watch NEW TITLE and
      BADGE EARNED on the other player's screen.

## 10. Only the published game can show these

- [ ] After publishing, restart every running server on the Creator Dashboard before
      either of you joins. A server still on the old build saves without the new
      records, and going straight from one into a new server can cost the last minute.
- [ ] Two real devices: the friend presses Join on the owner's profile and lands on
      the same server.
- [ ] The owner takes the RPG-7 into one round and the Flare Gun into the next, and the
      friend looks: the first is as long as the longest rifle, over the shoulder with
      its grips hanging down, the second the size of a pistol.
- [ ] Close the game on the iPad in the middle of a wave and join again: they are back
      at the next break with 50 health, with nothing to pick. When the round ends the
      poster has all their kills, from before and after, and they are paid for all of
      them. If it ends while they are still waiting for the break, their row says
      WATCHING. The same in the last wave of Classic, where no break is left: the XP
      card, the money and the win come all the same.
- [ ] Close it on the iPad while the round's map is loading, and once more in the time
      before the first wave, and join again: nothing to pick, in as soon as the game has
      loaded, at full health.
- [ ] As it closes, the other one reads that they have dropped out. Open the pause menu
      then: the horde stands still, the line says who is loading in once they connect,
      and everything moves again as their game comes up, not before.
- [ ] Close it in the last wave of a Campaign finale and come straight back: they watch,
      stand with the team as the picture goes black, board, and their poster says
      ESCAPED.
- [ ] Win a Classic round and both press RETURN TO LOBBY at once: no map vote comes up.
- [ ] PARTY, START, and both arrive on the same private server. The code can be read
      there, and typing it on the JOIN page brings back somebody who dropped out, also
      in a round of another mode than START was pressed for.
- [ ] In that server, after a lost round, one of you picks a mode: PLAY on the other
      screen says who and what (HIDE the map card if it lies over it). Let the countdown
      go by, then press PLAY and the mode while the first is still buying: in at once.
- [ ] Between two rounds, before anybody has picked, close the game on the iPad and come
      back by the code: nothing starts until one of you picks.
- [ ] Both open a party, then one invites the other: JOIN on the card works.
- [ ] START before the other has answered: their JOIN page opens with the code typed in.
- [ ] Leave and come back later: money, weapons, level and settings are as they were.
- [ ] How fast the iPad runs. Keep keyboards, mice and trackpads off it, vote for
      Zombieville first, and turn on Performance Stats (the Roblox menu, Settings). A
      picture of the numbers in the menu, at the map vote, in waves 1, 8, 13 and 15, in
      the finale, in the film, and once more after forty minutes. Expect 40 to 60
      frames a second and dips towards 30 in the biggest crowds. If it stays under
      that, set Graphics Mode to Manual and the quality to 3 on the iPad.
