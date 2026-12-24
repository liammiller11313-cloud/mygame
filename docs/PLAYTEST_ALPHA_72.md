# Playtest: alpha 72

A film before the round, Wally for new players, guns that answer every press, a horde that breathes, frights, and a
team that needs each other. What came before is in `docs/PLAYTEST_ALPHA_71.md`: its section 2 and 3 (the six guns of
`Guns-2.glb`) are still open, because the file was not in the place yet.

Tick a box when it behaves. When one does not, write down what you saw, the map, how many players, and the yellow or red
lines of the Output.

**Test switches** go into the command bar while a round runs, with the Test tab on **Current: Server**, for example
`workspace:SetAttribute("FL_DebugTest", "God:on")`. Below only the last word is given. Random events have a switch of
their own: `workspace:SetAttribute("FL_DebugEvent", "Knocking")`.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha72**.
- [ ] **Import**, each once, changing nothing (Import 3D, pick the file in `~/Documents/mygame/models`), then drag what
      comes out of the Workspace into the folder named here, and save. Your own models stay where they are.

      | file | what | where |
      |---|---|---|
      | `Guns-2.glb` | AKM, AKS-74U, M4A1, HK416D, Shotgun, M9 | Assets → Weapons |
      | `Guns-3.glb` | Kriss Vector, MP7A1, M249, M60E4, DAO-12, Flamethrower, Tesla Rifle, FlintLock | Assets → Weapons |
      | `LivingRoom-1.glb` | the room of the film | Assets |

- [ ] If the Output says `copies that studio-scripts/GunPhotos.lua left`, run the line it prints, in Edit mode, and save.
- [ ] Load each of the four maps once. A yellow `[MapService]` line about a loot room that `was not held still` names a map
      whose loot room has a prop nobody foresaw. The map is there all the same: send the line.

## 1. The last quiet night (the film a Campaign opens with)

It comes by itself before your first Campaign round on a server. To see it at any time: `Intro`.

- [ ] **The couch:** everybody in the round sits there as their own avatar, you in the middle on your own screen. Big
      hats, long hair, very small and very tall ones: does anybody sit through the couch or through a friend?
- [ ] **You turn on the TV:** CLICK, TAP or the button does it. If you wait five seconds the thumb does it by itself.
- [ ] Can you follow it without being told: the advert, the news, the reporter, the siren, the window, the door, your own
      street? Is any part too dark on the iPad or the iPhone?
- [ ] **Sound:** rain, the TV, voices, the siren, the crash, the hands on the glass, the door. Which one sounds wrong? Do
      the people on TV speak at all? (If they do not, there are captions.)
- [ ] **Skip:** hold the key or tap. The round goes on, the others are not held up longer than the film.
- [ ] **Once each time you join.** A second Campaign round on the same server starts without it. Is that right for people who
      play every day, or should it come once and never again? SETTINGS, GAMEPLAY turns it off.
- [ ] **On the Backrooms** the door opens onto a yellow hallway instead.
- [ ] With `LivingRoom-1.glb` in: is it the modeled room? The Output says how many pieces it found.

## 2. Wally shows a new player around

`Tour` shows it in the menu, or SETTINGS, GAMEPLAY, **TAKE THE TOUR**. `Tour:paid` is the card after a first round.

- [ ] You own every gun, so Wally leaves the counter out for you. Somebody with a new account sees BUY IT, OR DON'T and
      TAKE IT WITH YOU.
- [ ] Only the lit thing can be pressed; SKIP TOUR is always there; nothing is covered on the iPhone.
- [ ] A new account gets it by itself, once, and $500 at the end, once.

## 3. Shooting

- [ ] **Swap and click at once.** The gun fires the moment it is up, once.
- [ ] **Tap a pistol empty.** The reload starts by itself. Click just before it ends: it fires as the magazine goes in.
- [ ] **A machete in rhythm:** every click a swing.
- [ ] **Legs, arms, head:** a leg gives way and it limps, an arm flies back, a head snaps. The puff and the thud come with
      the flash. The hit marker comes a moment later, and that is right.
- [ ] **A close shotgun blast** that does not kill knocks it back. No gun may hold a zombie in place.
- [ ] **A Tank** rocks under it, and staggers with a roar at three quarters, half and a quarter of its health.
- [ ] **AIM HELP** (touch and controller): the view gets a little slower across a zombie and never moves by itself.
      Glue? SETTINGS, CONTROLS.
- [ ] **VIBRATION** (iPhone and controller): a tick, a knock, a punch. An iPad does nothing.
- [ ] **Aim the UMP-45 and the M1911A1 at a wall for ten seconds,** standing and walking: the front sight stays on the
      crosshair. Send any `[ViewmodelController]` line that says something moves the camera.
- [ ] **White sleeves and white walls:** they have a shape under the flashlight, and dark halls are as bright as before.

## 4. The horde breathes

- [ ] **A wave has a shape:** a nearly empty street, a howl from one side, a low pulse, then drums and one big rush out of
      that side, then calm. `Wall` brings the next one now, `Wall:fake` a howl that nothing follows.
- [ ] Do you hear which side the howl comes from, on headphones and on the iPad's speaker?
- [ ] Is it quiet when it should be, and frightening when it is not? Too long, too short?
- [ ] **Campaign:** a tower that comes on buys 18 seconds of peace. Half way through, the wall comes.
- [ ] **How hard is it?** Bots got one or two waves further than in alpha 71. Alone up to wave 8: fair, too easy or too
      hard, and which wave ended it? With three or four: harder than with two, or only more crowded? A Campaign with two:
      too easy now?

## 5. What comes at you

God first (`God:on`), and wait for wave 1.

- [ ] **`Crying`:** a woman cries somewhere, and nobody says her name. Walk past at 50 studs, or crouch closer: she stays.
      Come near or shoot near her: she wakes.
- [ ] **`Caller`** (`FL_DebugEvent`): one stands with its back to you. Kill it in one go, or a crowd comes.
- [ ] **`Knocking`**, **`ZombieSurge`** (silence, a howl, then the crowd), **`EmergencyBroadcast:sees`** (a voice that knows how
      many you are, and who is alone).
- [ ] **`Nest`** from wave 4 on: you hear them breathe before you see them.
- [ ] **`CarAlarm`:** the Output names the cars it found on your map (`[AlarmService]`). Shoot one: the horde goes to the car.
      Shoot it again: it stops. A car that is not in the line has a name without Car, Truck, Van, Taxi, Bus, Police,
      Ambulance, Jeep, SUV or Pickup in it.
- [ ] **`Dark`** (`FL_DebugTest`): on Clinton and the Backrooms the lamps go out one by one toward you, elsewhere the sky fails.
      Every lamp is back afterwards.
- [ ] **`LastLight`** on Zombieville, Clinton and Crossroads: a flare on open ground, an arrow, 40 seconds. Can you get there?
      `[OpenGround]` says how many places it found.

## 6. A team that needs each other

Two players or more (**Test, Clients and Servers**).

- [ ] **Revive under claws:** a Common's claw holds the bar still for half a second and never empties it. Let go and take
      hold again within 4 seconds: it goes on. Pressing the key again and again is no quicker than holding it.
- [ ] **Shove or shoot a Hunter off a friend:** SAVED on your screen with XP and money, SAVED BY on theirs, and they say
      thanks. The one who is held reads who has them and how far help is.
- [ ] **GIVE:** pills, a bomb or a kit in your hand, look at a friend who has none, press USE.
- [ ] **An ammo crate** fills whoever opens it and gives half to everybody beside it.
- [ ] **Alone and held:** tap SHOVE six times fast. Once in 90 seconds. Let a Hunter end a round that way and play another:
      SHOVE works as it always does.
- [ ] **A friend in trouble, on the iPhone and the iPad:** their mark stands beside the buttons, never behind them, and
      nothing lies over HUNTER HAS YOU.
- [ ] **Survivors speak up:** a chip over the head and a caption. Too much, too little, silly? SURVIVOR CALLOUTS in
      SETTINGS turns it off. `Voice:Pinned`, `Voice:Thanks`, `Voice:Alone` say one at once.
- [ ] **Walk away from the team** in a wave: YOU'RE ALONE, and how far the nearest friend is.
- [ ] A friend's panel says LOW AMMO, NO AMMO, BLIND, and shows whether they carry a kit, pills and a bomb.

## 7. The end

- [ ] **A Campaign with two or more:** `EndRound:win`. A card for everybody with their Roblox face, a title and why, and the
      team's numbers. **NOBODY LEFT BEHIND** if nobody was dead: +$150 and +150 XP for each. It stays 20 seconds.
- [ ] With one dead first there is no stamp, and their card says CARRIED OUT.
- [ ] `EndRound:wipe`, Classic, and one player alone: does it look right?

## 8. The Bacteria Monster and the loot rooms

- [ ] **He comes on the Backrooms only,** as their last boss, every time. Never on another map.
- [ ] **His voice:** a screech as he comes and every ten seconds or so. Turn round and have him in front of you: the
      jump-scare, on your screen alone. His claws put somebody down: the third one. `Special:BacteriaMonster`.
- [ ] **Shoot through the gap** between his arm and his body: nothing counts. His head, chest and legs do.
- [ ] **Stand still in front of him:** he keeps an arm's length off, and his claw comes down on you. The Tank and the Metallic too.
- [ ] **RPG-7 Walrus Spec:** Wally looks out of the front when it is loaded, nothing when it is empty, and he flies nose first.
- [ ] **The FlintLock** lies in the Backrooms' loot room. A loot room's gun is in your hand as soon as you take it.
- [ ] **The money pile** is green bundles with a band.
- [ ] **A bullet hole** close up on a painted wall: round, no gray squares.

## 9. The iPad and the iPhone

- [ ] A whole Classic round and a whole Campaign with the cousin: frames a second in a wall and in the film, and anything that
      covers a button.
- [ ] Turn quickly beside a wall in a big wave. If it stutters more than alpha 71 did, look with the flashlight off: that is
      the first thing to suspect.
- [ ] **A controller:** after a Campaign the highlight starts on PLAY AGAIN, and SETTINGS, CONTROLS has AIM HELP and VIBRATION.
