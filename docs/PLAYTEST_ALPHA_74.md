# Playtest: alpha 74

The last nine of your own guns with better details. With them every gun of the shop and the loot rooms is a new one, but
for the ones that are to stay as they are (the Classic weapons, the Nostalgic Pump, the RPG-7 Walrus Spec and the melee
weapons). **What is in `docs/PLAYTEST_ALPHA_72.md` and `docs/PLAYTEST_ALPHA_73.md` and has no tick yet is looked at on this
build as well.**

Tick a box when it behaves. When one does not, write down what you saw, the map, how many players, and the yellow or red
lines of the Output.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha74b**, and the client's line says
      **90/90 controllers loaded**.
- [ ] **Import** `Guns-5.glb` (Import 3D, `~/Documents/mygame/models`), changing nothing, drag it from the Workspace into
      **Assets → Weapons**, and save. The other files stay as they are: do not import them again. Your own models stay
      where they are too.
- [ ] The Output says for each of the nine `the M16A4 is the one out of Guns-5.glb.` and so on. Send any other line about a
      gun.

## 1. The new guns

Each at the hip, aimed, while running, on the floor, in the shop, and in a friend's hands. Is it your gun, and is
anything gray, upside down or floating?

- [ ] **RPG-7:** blue tube, wooden heat shield, the green grenade in front. It is gone after the shot, and the left hand
      brings a new one. Aimed: the orange tip of the front sight stands in the notch.
- [ ] **M1014:** the red-brown barrel. Its bolt runs with every shot and stays back when the gun is empty.
- [ ] **Tactical Shotty:** the fore-end with the blue mark comes back after every shot, and the orange shell can be seen in
      the port.
- [ ] **M16A4:** the full black stock, the carry handle, the sand handguard with round holes, the pull loop under the
      magazine.
- [ ] **Mk 18:** sand stock, grip and magazine, brown rail handguard, both folding sights up.
- [ ] **HK416A5:** worn green-gray, the big honeycomb butt, the lone front sight on the barrel.
- [ ] **HK417:** gray stock and grip, near black rail handguard, the long light aluminum magazine. Aimed: you look through
      the short scope, an open tube, and put its red point on the target.
- [ ] **MK11:** the nearly white stock, grip and handguard cover, the blue-black body with its rust and violet stains, the
      copper ring, the sand foot of the magazine, both folding sights up.
- [ ] **Scoped Mk-18:** bronze body, the very long handguard with its slots, black stock, grip and magazine. It has folding
      sights and no scope in spite of its name, as yours has. Shot empty, the left hand pulls the black handle on its left
      side.

## 2. Reloads

- [ ] **M4A1, HK416D, M16A4, Mk 18, HK416A5, HK417 and MK11, shot empty:** once the new magazine is in, the left hand slaps
      the catch on the left side of the rifle and the bolt slams home. (It drew the handle at the back before, with the
      whole arm across the gun.)
- [ ] The same with rounds left: the magazine is changed and nothing else is touched.
- [ ] Reload every new gun twice, half full and empty. Is any arm in the way of what you want to see?

## 3. The people on the TV (alpha74b)

The Campaign's film has new words, new acting and more dread under it. Nobody could hear it before you, so your ear
decides.

- [ ] **The film once through**, on a computer and on an iPad: start a Campaign round, or in the Command Bar (Current:
      Server) `workspace:SetAttribute("FL_DebugTest", "Intro")`. Does the newsreader sound like a man on a TV in the room?
      Can you understand every word of Dana's on the iPad's own speaker?
- [ ] Only two lines are broken off on purpose: Dana's last "Get back! Get" and his "do not open the". Is any other cut
      short?
- [ ] After her camera falls: "Dana?", then something that is not her answers, then "Dana?" again, lower. Is the second
      one there?
- [ ] At the window the strings and the heartbeat stop just before the hands hit. Is that hit the loudest thing up to then?
- [ ] **Choose the voices.** Wait a minute after the film, then `workspace:SetAttribute("FL_DebugTest", "Voices")`. Twelve
      voices speak one after another with their numbers on the screen (two minutes). Send three numbers: the newsreader,
      Dana and the advert.
- [ ] On the Backrooms the news is another one. Dana speaks low there and is gone in the middle of her last line.
