# Playtest: alpha 75, the gunsmith

A workbench for your guns: parts, paint, charms, a name, and a level for every gun. What it is, what everything costs and how
the files come in is in [`docs/GUNSMITH.md`](GUNSMITH.md). **What is in `docs/PLAYTEST_ALPHA_72.md` to `docs/PLAYTEST_ALPHA_74.md` and has no tick
yet is looked at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw, the map, how many players, and the yellow or red lines
of the Output. Section 0 to 2 come first: they decide whether the rest is worth doing.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha75**, and the client's line says **92/92
      controllers loaded**.
- [ ] Look at the bench once **before** you import anything (GUNSMITH in the main menu). It is built out of blocks then, and
      everything has to work all the same.
- [ ] **Import** `Gunsmith-1.glb`, then `Paint-1.glb`, then `Paint-2.glb` (Import 3D, `~/Documents/mygame/models`), changing nothing.
      Drag each from the Workspace into **ReplicatedStorage → Assets**, and save. The paint files take a few minutes each.
- [ ] Play. The server's Output says `the gunsmith's workbench is the one out of Gunsmith-1.glb: all 76 pieces.` and
      `the coats of paint are in: 160 coats for 31 guns.` Send any other line about them.
- [ ] At the bench, put the paint **WALLY NIGHT** on a gun: the Wallys on it are **light** on a dark ground. Dark ones mean that the
      import lost a part of the pictures.
- [ ] After you publish: restart **all** servers (Creator Dashboard > Configurations > Server management > Restart Servers).

You own the game, so everything on the bench is yours without paying. To see it as a player does, use the server's command bar:
`workspace:SetAttribute("FL_DebugTest", "Smith")`. It gives money and levels to try with, and you have to buy. `"Smith:off"` puts
everything back as it was, and nothing you do in between is saved.

## With a finger, before anything else

On an iPad 10 nothing in the shop could be tapped or scrolled (alpha 74b): an unseen sheet lay over it. A real iPad or iPhone is best,
Studio's device emulator will do. A mouse cannot show this.

- [ ] Main menu, SHOP: tap three guns, drag the wall of guns up and down, tap SECONDARY, turn the gun with a finger, tap CLOSE.
- [ ] LOADOUTS, SETTINGS (a slider too), RANKS, PLAY: tap, scroll and leave. An empty spot of a page never presses something behind it.
- [ ] After a round: RETURN TO LOBBY and PLAY AGAIN answer at the first tap. While the confetti flies as well.
- [ ] GUNSMITH: every tape, drawer and arrow answers, and LOOK AT IT turns the gun under a finger.

## 1. The bench on the screen

- [ ] Is it warm and lit, with the lamp's shadow falling on the mat? Not black, not glaring?
- [ ] First join of the day, best on the iPad: wait ten seconds in the menu, then open GUNSMITH. Wood, tools and parts have their
      pictures at once. Does anything small float in the menu, or as a round begins? It must not.
- [ ] Leave it: does the menu look exactly as before (light, sky, music)?
- [ ] SIGHT: the drawer slides out, a part flies onto the gun when you tap it, and the clipboard says what gets better (orange) and
      worse. BUY: the Dollars go down, it is on the gun, and the button says IT IS YOURS. Press BUY twice, fast: it stays on. Press BUY and at once BACK, or go to
      another gun: a moment later the part is on the gun you bought it for.
- [ ] PAINT: open it, wait two seconds, and tap a camouflage. The can sprays the gun from the front to the back, and the pattern is there
      while it does, the same as on the little card. It costs Scrip. Turn the pages: nothing small flickers at the front of the drawer.
- [ ] CHARMS and NAME: is the charm on the gun, and the name on a red strip? (Names are filtered only in the published game.)
- [ ] Name a gun, and name it again at once: A NEW NAME IN about 55 SECONDS, and the first name stays. A minute later it works.
- [ ] LOOK AT IT: turn the gun with a finger, the mouse and a controller's right stick.
- [ ] The board (press the gun's name at the top): your guns hang there, and the ones you do not have are dark flat shapes, each one
      clearly that gun.
- [ ] **iPad 9 and iPhone 14:** open and close drawers, try several paints. Does it stay smooth? Does the gun lie on the mat with a shadow
      under it, or does it seem to float? Can you press everything, and nothing by accident? In NAME, tap the red tape: it sits just above the phone's keys, so you can
      read what you type. Tap BACK with the keys still up, and open NAME again: the tape lies at the foot of the bench.
- [ ] From the shop and from LOADOUTS: GUNSMITH opens with that gun, and BACK leads to where you were.
- [ ] Controller: NAME, then A brings up a keyboard. While a friend's invitation hangs over the bench, X joins them and buys nothing. In a quiet break,
      open NAME at the bench in the map, press A, and wait for the wave: the D-pad and A work in the round as always.

## 2. In your hands

- [ ] Put a HOLO SIGHT, SUPPRESSOR, FRONT GRIP, LONG MAGAZINE, a paint, a charm and a name on the **M4A1**, and start a round. Everything
      there? The counter says 38. The reload holds the new magazine by its end, and nothing hangs in the air.
- [ ] Aim: the red mark is in the middle of the glass, easy to find, and it stays there during a long burst.
- [ ] With a CHEEK REST: aim at a zombie's feet. You see the ground before it about as well as without. On iPad and iPhone, is the back of
      the gun cut open near your eye?
- [ ] A charm on the **M4A1**, **UMP-45**, **M1911A1** and **Sawn-Off**: you see it at the hip, and it is not stuck in your arm.
- [ ] A name and DICE on the **M249**: the whole name can be read. Give it a HOLO SIGHT and reload it.
- [ ] The suppressor is a soft dull thump, not a cut-off click. Far zombies do not come for it.
- [ ] A pistol with RED DOT and SUPPRESSOR, a shotgun with SHELL HOLDER, the Dual Pistols with paint.
- [ ] LASER in a dark street: can you find the dot at 40 studs?
- [ ] GUN LIGHT down a long dark street: one beam, brighter and longer than without it, no second patch of light ahead of you. Is it too
      bright? Then stand before a white wall: it does not glare.
- [ ] A friend's gun: do you see their parts, paint, charm and name? Drop yours and let them pick it up: is it all still on it?
- [ ] If one of your own gun models is still used in the game, give it a name at the bench and drop it: the whole gun lies there, in one piece.
- [ ] Reload the **Sawn-Off** and the **Vector** with a charm on: say if the hand going through the charm bothers you.
- [ ] A friend with a named gun and a laser uses a medkit: no name and no red line hangs in the air, and both are back afterward.
- [ ] Drop the Dual Pistols: they lie flat beside each other. Drop an M249 with a front grip: it lies on the floor.

## 3. Levels, money and what is saved

- [ ] Kill about 15 zombies with a fresh gun: the card at the top left says LEVEL 2 and +10 ◈, and the Scrip goes up at once.
- [ ] A gun you used a lot before starts with a level for its old kills, once. Leave and join again: the Scrip is the same number.
- [ ] After a won round: does a new player have enough Scrip for a first camo? (It should be 300 to 400.)
- [ ] Leave and come back: levels, parts, paint and names are all there, the name within a few seconds, for you and for a friend.

## 4. The bench in the maps

- [ ] Classic on each of your four maps: read the `[GunBench]` line of the Output (where it stands) and walk there. Is it a sensible
      wall, clear of every doorway and in nobody's way? If it says that there is no workbench, send that line.
- [ ] Before wave 1: use it, change a part, leave. It is on the gun in your hands, and you can walk and shoot.
- [ ] Pick up a plain gun of a kind you have worked on, and sit down there: it has your parts and paint when you get up.
- [ ] In a breather: the warning comes six seconds before the wave, you are up three seconds before it, the lamp goes out and the
      prompt says WAIT FOR A QUIET MOMENT. **Is that long enough to be of use, or should the bench stay open into the first quiet
      seconds of a wave?**
- [ ] Go behind the wall it stands at: no USE THE WORKBENCH there. With a friend between you and it, or a dead zombie lying over it, the
      prompt is there.
- [ ] Take a hit while you sit there: you are up at once with your controls back.
- [ ] Lead a wave around it, then stand on it. No zombie gets stuck, and you are not safe up there.
- [ ] VERSUS and EVERY MAN FOR THEMSELVES have no bench.

## 5. The voices on the TV (alpha 74b)

- [ ] `workspace:SetAttribute("FL_DebugTest", "Voices")` says one line in twelve voices, with the numbers on the screen. Send three numbers:
      for the newsreader, for Dana and for the Wally advert. They go into `IntroConfig.Voices`.
