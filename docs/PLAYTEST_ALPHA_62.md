# Playtest: alpha 62 and 63

Everything new since alpha 61, in the order worth testing. Alpha 63 is alpha 62 with
two guns made smaller. None of it has been run in Studio yet: it was checked by reading
it, by `scripts/check.sh`, and by running the real code on a stand-in for the engine.
What is left is what only Studio can show: how it looks, how it feels, and whether
Roblox behaves as its documentation says.

Tick a box when it behaves. When one does not, write down what you saw, the screen
size, and the yellow or red lines of the Output.

Test switches are typed in the command bar with the Test tab on **Server**:
`workspace:SetAttribute("FL_DebugTest", "God:on")`, and the same with `Calm:on`,
`Tank`, `LastLight`, `Restock`, `EndRound:win`, `EndRound:wipe`, `Poses`.

## 1. The first ten minutes, one person

- [ ] Pull, connect Rojo, press Play. The Output says `FADING LIGHT — build` with
      `alpha63` in it and `0 failed`. Send every red or yellow line after that.
- [ ] Command bar on Server, paste `studio-scripts/GunFacingProbe.lua`. The last line
      reads `42 guns AGREE, 0 DIFFER`. Send the whole Output.
- [ ] Command bar on Client, paste `studio-scripts/IconSheet.lua`, take a picture. Set
      `HANDS = true` at its top, run it again, take another. Every gun points right
      with its top up in both.
- [ ] `Poses` switch on, then paste `studio-scripts/PoseWeldProbe.lua` once on Server
      and once on Client. Both end in `RESULT 0 guns off the hand`.
- [ ] Hold the Fire Axe in first person: does the blade hang down, or the pick? One
      picture settles it.
- [ ] In a round, hold the trigger, the sights and crouch, and let a Common hit you
      from full health: none of the three lets go, and no second health bar comes up at
      the top right. The same while you drag the window to another size.

## 2. The menu, the mode cards and the map vote

- [ ] The first page: your picture, PLAY, one countdown and no second one anywhere.
      The number turns orange at ten.
- [ ] PLAY goes straight to CLASSIC, CAMPAIGN and VERSUS. BACK and Escape go back. A
      card you press says YOU'RE IN, and still says so when the lobby comes back.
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
      pistol, and both are in one piece. As the game starts the Output says `made 7 studs
      long, was 18.7` and `made 1.6 studs long, was 7.8`.
- [ ] Ten headshots with a rifle take the head and leave the body. A Boomer always
      bursts. A shotgun past 25 studs never does.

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
- [ ] iPad: drag a finger across PING, PUSH, CROUCH, JUMP and FIRE as when turning: none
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

## 6. Campaign and the escape

- [ ] F8 at night on each map that has the mast. Your own avatar runs, climbs in and
      sits in the door, with every arm and leg on it, and the shot where the helicopter
      spots you shows your head and shoulders with nothing in front.
- [ ] Two players through a real finale: both screens show both avatars board. Stand in
      the gap between the radio mast and its hut as it ends, which is where the shot used
      to be blocked: from 12 to 15 seconds in, your whole head is in the picture with
      nothing in front of it. Send that frame and the `[CutsceneSpotted]` line.
- [ ] A picture for the menu: F8 at night on the map with the tall tower, frames
      between 5 and 8 seconds in, the helicopter and the tower in the upper half,
      cropped to 800 x 1200 with no black bars. Do not upload it or change the place.

## 7. Items near the start

- [ ] Zombieville: the Output has one line saying the game laid automatic pads round
      the spawn. Before the first wave there are about 8 to 11 items on the map, 3 or 4
      of them near the start, none in a doorway or on a roof.
- [ ] Crossroads, Clinton and the Backrooms: load each once and say whether that line
      comes, and whether the pads look sensible.

## 8. Settings

- [ ] Five tabs, and each lists only what works on the device in hand: no keyboard rows
      on the iPad. Hold a + or - and it goes on stepping; lift the finger or drag the
      list and it stops.
- [ ] FIELD OF VIEW at 60 and at 90, with a pistol, a rifle and the shotgun: the gun
      sits in the same corner at the same size, with no gap at the wrists, and aiming
      still zooms in.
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
      friend looks: the first is as long as the longest rifle, the second the size of a
      pistol.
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
- [ ] Both open a party, then one invites the other: ACCEPT works.
- [ ] START before the other has answered: their JOIN page opens with the code typed in.
- [ ] Leave and come back later: money, weapons, level and settings are as they were.
- [ ] How fast the iPad runs. Keep keyboards, mice and trackpads off it, vote for
      Zombieville first, and turn on Performance Stats (the Roblox menu, Settings). A
      picture of the numbers in the menu, at the map vote, in waves 1, 8, 13 and 15, in
      the finale, in the film, and once more after forty minutes. Expect 40 to 60
      frames a second and dips towards 30 in the biggest crowds. If it stays under
      that, set Graphics Mode to Manual and the quality to 3 on the iPad.
