# Playtest: alpha 76, both films in their real models

The house, the street and the escape's helicopter are modeled now, and they come in one file. What they are and how they
come in is in [`docs/CAMPAIGN.md`](CAMPAIGN.md#the-film-before-it-the-last-quiet-night). **What is in
`docs/PLAYTEST_ALPHA_72.md` to `docs/PLAYTEST_ALPHA_75.md` and has no tick yet is looked at on this build as well.** The first page of
alpha 75, "With a finger, before anything else", comes before everything here.

Tick a box when it behaves. When one does not, write down what you saw, the map, the device, and the yellow or red lines of
the Output. A picture says more than all of it.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha76**, and the client's line says **92/92
      controllers loaded**.

## 1. Before you import anything: the rotor

Until alpha 75 the big rotor turned head over heels, its blades through the helicopter and down to the ground, and the last
shot of the escape never came. Both are mended, with and without the new model.

- [ ] In a round on Zombieville or Crossroads, press **F8**. The big rotor turns **flat above the roof**, the small one upright at the tail. No blade goes
      through the helicopter.
- [ ] Watch to the end: the last shot rides along **beside the open door**, with whoever sits in it, and looks forward. (If the helicopter leaves in a
      direction where that would flip the picture, the film stays on the ground instead. Try F8 from another place then.)
- [ ] Nothing in that last shot is in front of the camera: no blade, no tree, no wall.

## 2. The import

- [ ] **Import 3D**, `~/Documents/mygame/models/Cutscenes-1.glb`, changing nothing. Drag `Cutscenes-1` from the Workspace into
      **ReplicatedStorage → Assets**, and save. (`LivingRoom-1` stays where it is.)
- [ ] Play. The server's Output says these, word for word. Send any other line about them:

      the living room of the Campaign's film is the one out of LivingRoom-1.glb: all 58 pieces.
      the street of the Campaign's first film is the one out of Cutscenes-1.glb: all 25 pieces.
      the helicopter of the escape is the one out of Cutscenes-1.glb: all 16 pieces.

- [ ] Nothing of the house, the street or the helicopter stands about in the map or in the menu.
- [ ] After you publish: restart **all** servers (Creator Dashboard > Configurations > Server management > Restart Servers).

## 3. The escape

- [ ] **F8** again (it may take up to 3 seconds to begin). The Output of the client says `[Cutscene] the helicopter out of Blender flies, all 16
      meshes of it`. It has rivets, worn olive paint, a quilted cabin, red canvas seats and rounded skids.
- [ ] Nothing is there twice, nothing is missing, nothing pops in while you watch. Look at the nose, the door, the tail and both rotors.
- [ ] Is it as easy to see against the night sky as before, above all far out and as it comes in? Do the blades disappear in the dark?
- [ ] The searchlight: the bright disc sits in the lamp's ring under the nose all the time, and the lamp turns with the beam.
- [ ] Boarding: everybody climbs in through the door and sits on a seat. A short brush against the rope or the net is known. Nobody goes through the
      door frame.
- [ ] The last shot, through the small window in front of the door: the cockpit's screens are lit and show drawings. Not black, not plain colored squares.
- [ ] Win a real Campaign round, on a computer and on an iPad or iPhone. Everybody has the new helicopter, and the round ends as always. If a screen shows
      the plain one, open its Output (F9 in the live game) and send the line that begins with `[Cutscene]`.
- [ ] A second Campaign round on the same server ends with the new helicopter again.

## 4. The first film

From the server's command bar: `workspace:SetAttribute("FL_DebugTest", "Intro")`. Or start a Campaign round.

- [ ] The client's Output says `[Intro] 83 of 83 meshes of the house and its street are here`.
- [ ] The first picture: a wooden house with peeling paint, a porch, leafy bushes, a red bicycle, trash cans, a blue mailbox, and **42** beside the porch. Does
      anything float, stand inside something else, or flicker as the camera comes closer?
- [ ] The siren (at about 38 seconds): red and blue light goes over the walls, there is a crash, and the light turns orange. No car jumps.
- [ ] Out of the window: a black and white patrol car with its hood up stands at the power pole and burns, beside the plant and not behind it. A green car is
      parked at the lower left, and the houses across have lit windows with curtains. **Is the street too dark?**
- [ ] The door bursts open: outside is the porch with its rail. No hole beside the door frame, no gray gap.
- [ ] A Campaign round on the **Backrooms**: behind that door is only the yellow hallway, and no piece of a porch or a house in it.
- [ ] Skip the film while the screen is still black: the round begins at once, and nothing of the house is left anywhere.

## 5. On an iPad and an iPhone

- [ ] iPad 9, iPad 10 or iPhone 14, in the published game: wait in the lobby until the countdown to a Campaign round is over. The house and the street are the
      new ones **from the first picture on**, and the black before it is no longer than it was.
- [ ] Does the picture stutter in the first four seconds, or in the escape while everybody boards?
- [ ] CAMPAIGN INTRO off in SETTINGS: no film, and the round starts at once.

## 6. Still open from alpha 75

- [ ] The shop and every other page answer a finger on a real iPad (first page of alpha 75).
- [ ] Three numbers for the voices on the TV: `workspace:SetAttribute("FL_DebugTest", "Voices")`.
- [ ] The gunsmith's three files are in, and WALLY NIGHT has **light** Wallys on a dark ground.
