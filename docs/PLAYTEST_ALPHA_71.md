# Playtest: alpha 71

Your own guns, rebuilt with details, and hands that load each of them the way it is loaded. They
come in parts: this page grows with every file of guns. What came before is in
`docs/PLAYTEST_ALPHA_70.md`.

**New to import in `alpha71`:** `Guns-2.glb` (part 1). Parts 4 to 6 need no import. The guns that are not in a file yet
are yours as they were; their files come one after the other.

Tick a box when it behaves. When one does not, write down what you saw, the gun and the map, and
the yellow or red lines of the Output.

## 1. Bring the guns in, once for each file

- [ ] **Import 3D**, pick the file out of `~/Documents/mygame/models`, change nothing, **Import**.
      Then drag the model that stands in the Workspace into **Assets → Weapons**, beside your
      other guns, and save. Do not delete yours: they wait there, and are back when you take the
      new one out.

      | file | guns |
      |---|---|
      | `Guns-1.glb` | UMP-45, M1911A1 (since alpha 70) |
      | `Sawn-Off.glb` | Sawn-Off (since alpha 69) |
      | `Guns-2.glb` | AKM, AKS-74U, M4A1, HK416D, Shotgun, M9 |

- [ ] Press Play. The Output says for each `the AKM is the one out of Guns-2.glb.` Send any other line
      that starts with `[ImportedModels]`.

## 2. Is it your gun?

- [ ] **Take each one and look at it for a moment** (press its number twice to turn it over). Is it the
      gun you know, only better? If something on one is wrong, missing or was never there, say
      which gun and what.
- [ ] From the hip, aiming, running, on the floor, in a friend's hands, in the shop, on its tile in the
      hotbar: the right way up everywhere, the muzzle forward, no plain gray, no hole.
- [ ] **Aiming:** the crosshair's place is where the sights point. On the HK416D that is the red dot.
- [ ] On the iPad and on the iPhone: can you tell the guns apart by their tiles? Does the picture stay
      smooth with four players?

## 3. In your hands

- [ ] **AKM and AKS-74U:** the handle on the right runs with every shot. Shot empty, the hand brings a
      new magazine and then draws that handle. With rounds left it does not.
- [ ] **M4A1 and HK416D:** shot empty, the bolt stands open in the port. After the new magazine the hand
      draws the handle at the back.
- [ ] **Shotgun:** after every shot the left hand pulls the pump back, the red hull flies out of the
      side just then, and it goes home. The sound and the pump are one thing.
- [ ] **Its reload:** the gun turns over, a red shell after the other comes from below and is pushed in,
      and at the end the pump is worked once. Fire in the middle of it: the shell in the hand is gone
      and the gun shoots.
- [ ] **M9:** the slide stays back when it is empty. The old magazine drops, the new one goes in, the slide
      snaps shut.
- [ ] **In the middle of a reload** change guns, open the menu, go down, use a medkit. Never may a
      magazine, a shell or a hand hang in the air.

## 4. In your eyes

- [ ] **The flashlight up close.** Walk up to a white wall, a paper, the money in the Backrooms' loot
      room. It gets softer as you come near, and is all there again when you look down a hall. A
      zombie in front of you does not make it darker. Is anything too dark now?
- [ ] **The money pile:** can you see that it is money? If it is still plain white, its picture is gone
      from Roblox, and it needs another one.
- [ ] **Things to pick up** show what they are now: a thin line round them and a light tint, and not a flat
      orange shape. In plain sight they are behind your gun and not painted over it. Behind a wall, a
      closed cupboard door or a floor they still shine through, also when a window is in between. The
      same for a teammate.
- [ ] **The M24's scope.** Take the M24 and aim: the gun comes up, the black closes in, and you look through a
      round glass with a cross in it, lit in your crosshair's color in the middle. On a computer, an iPad
      and an iPhone: is the cross in the middle of the screen, is it black out to every edge (beside the
      notch as well), and does the shot go where the cross is? Turn quickly: a soft shadow comes in from
      one side. It is gone the moment you let go, reload, change guns, open a menu or go down.
- [ ] **The last shells you have:** load a shotgun with one or two left in reserve. After the last one the
      hand does not go for another, and the gun is ready at once.

## 5. Your own Bacteria Monster

`FL_DebugTest` = `Special:BacteriaMonster` on the Backrooms (Server command bar: `workspace:SetAttribute("FL_DebugTest",
"Special:BacteriaMonster")`), or the finale there.

- [ ] **It is your model** and no green box figure: black wire, the heavy head, a ring at each side of it.
- [ ] **He moves by his own limbs.** Standing he leans on his long arm and feels about with the other claw. Walking, he
      limps: up over the long leg, down onto the short one, and the long arm catches him. No foot slides, none goes
      into the floor. A picture of him walking, please, from the front and from the side, about ten studs away: do his
      arms and legs bend, and do they stay bent, with no flicker back to a stiff figure?
- [ ] **His strike:** you see it coming, it reaches you when it hurts, and not before. Then he bends down and looks at you.
- [ ] **He roars:** he unfolds to his whole height, his claws hanging down round you, and drops back onto them.
- [ ] **Shoot his head, an arm, a leg.** Each counts, the head as a head, and he shudders. A shot hits where the wire is
      seen, and goes through the gaps between his wires.
- [ ] **Turn away until only one arm of him is in the picture.** He must not blink out.
- [ ] **A rocket or a barrel beside him:** he is still there, whole, and hunts on.
- [ ] **He dies:** he falls like a bundle of wire, nothing of him hangs in the air, his claws lie still, and nobody runs
      into him.
- [ ] The Output says `[SpecialPoses] BacteriaMonster: server and pose agree`. Send any other line that names him, or a
      word about an Accessory without a Handle.
- [ ] On the iPad and on the iPhone: is he smooth? The frames a second with him in the picture and with him out of it.

## 6. Wally flies, and the guns in the loot rooms

- [ ] **RPG-7 Walrus Spec:** shoot it at something far away. A tiny Wally flies out of it, nose first, rolling,
      with two stripes behind him. **He blows up** where he lands, on a zombie, a wall or the floor: a bigger blast
      than the RPG-7's (32 studs against 26, 550 damage against 400). Shoot him into a crowd: every ordinary zombie
      within about twenty studs of him dies, and the screen shakes. Not at your own feet, he takes you as well.
      Load it: the next Wally goes in at the front.
- [ ] **A loot room's gun is the new one as well**, once its file is imported: the Flamethrower in Clinton, the
      Tesla Rifle in Zombieville, the FlintLock in the Backrooms. Does it lie where yours lay, the same
      way round, on the table and not in it? Take it: it is the one you hold. Then play the same map
      again: it lies there again.
