# Playtest: alpha 76, both films in their real models

The house, the street and the escape's helicopter are modeled now, and they come in one file. What they are and how they
come in is in [`docs/CAMPAIGN.md`](CAMPAIGN.md#the-film-before-it-the-last-quiet-night). **What is in
`docs/PLAYTEST_ALPHA_72.md` to `docs/PLAYTEST_ALPHA_75.md` and has no tick yet is looked at on this build as well.** The first page of
alpha 75, "With a finger, before anything else", comes before everything here.

Tick a box when it behaves. When one does not, write down what you saw, the map, the device, and the yellow or red lines of
the Output. A picture says more than all of it.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the build line ends in **alpha76b**, and the client's line says **92/92
      controllers loaded**.

## What alpha 76b changed: look at these first

The first pictures of a real round showed what no drawing could: the shop and the gunsmith stood squeezed in a corner the first time
they were opened, nobody solid was on the TV, the lamps were several times too strong, the house and the helicopter stood without
their paint the first time, and the rain fell as dashes. **Nothing has to be imported again.** The first film plays from the server's
command bar as often as you like: `workspace:SetAttribute("FL_DebugTest", "Intro")`. For each line a picture out of the running game
is worth more than a tick.

**The screens, each right after joining, for it is the first opening that was wrong:**

- [ ] **SHOP** fills the whole screen the **first** time it is opened, on a computer, an iPad and an iPhone. Nothing is squeezed into the
      top left, every stat has its whole row of cartridges, and the list goes down to the foot of the screen.
- [ ] **GUNSMITH** the same: the clipboard is at the right edge, the drawer runs along the bottom, and every tape can be pressed.
- [ ] On an **iPad 10th generation**, by hand: scroll the shop's list, tap a gun, tap BUY, tap CLOSE. Then the same at the gunsmith.
- [ ] On a computer, change the size of the window while the shop is **closed**, then open it: it fits. And again while it is open.

**Paint and charms:**

- [ ] Every paint and every charm the gun is too low for shows its level **and** its price in ◈ (on a phone a can's tag may have room for the
      level only; tap it, and the line under the button has both). Below the level nothing can be bought; with the level and without the
      Scrip the button says how much more it takes; with both it says BUY, the Scrip goes down once, and it is on the gun.
- [ ] What was on a gun before this version is still on it, and it counts as yours.
- [ ] **GOLD** shines like the lid of its own can, at the bench and in the hands in a round. It is not a flat mustard yellow any more.
      In the small pictures (the hotbar, LOADOUTS) it is gold too, and not dark or gray.

**The escape (F8; the first time it may take up to 7 seconds to begin, for it waits for the paint):**

- [ ] The helicopter is olive green with its rivets from the moment it is seen for the **first** time, not white. Win a real Campaign round to be
      sure: there it has been fetched during the round.
- [ ] In the searchlight, white clothes, the mast and the walls keep their drawing. By day its beam is only a hint.

**The first film:**

- [ ] The TV has its people: **Wally**, the size of a pillow, with his lamp on in the advert; a **newsreader** at the desk; and **Dana**
      in the rain, with what comes up behind. None of them stands before a black square, and nothing round them flickers.
- [ ] **Your own News Reporter**, straight in **ReplicatedStorage → Assets** under exactly that name: he is the one at the desk, both
      times. He sits, his hands lie on the desk and not in it, and his suit, his shirt and his hair are on him. He nods as he speaks, looks
      over as he asks for Dana, and the second time he has a hand at his ear and leans in. The model in Assets has not changed. Without
      him the plain newsreader reads. Send the two pictures of him, and the line of the client's Output that begins with `[Intro]`.
- [ ] The first picture of all: the house has its boards, its peeling paint and its green bushes at once. Not one second of plain beige.
      How long is the black before it, on the computer and on an iPad or iPhone?
- [ ] The light: the room is warm and not white. A white shirt, a white helmet, the calendar and the popcorn keep their drawing. The
      siren is red and blue in a dark room, and after the crash the light is orange.
- [ ] Out of the window the wreck burns with a real fire. The plant stands before the road and not before the fire.
- [ ] Rain falls in upright streaks, on the street and past the window. A drop of blood and a spark fly long ways too.
- [ ] The light under the street lamp is soft at its edge. So is the searchlight of the helicopter (**F8**), and so are the lamps of a light
      tower after you have lit it.
- [ ] The workbench on a map: its lamp lights the bench warm and nothing on it is plain white. No wall behind it has a hard round edge of
      light. (The big bench of the gunsmith is lit as it was on a computer and an iPad. On a
      **phone** it has one more soft lamp in front: can the cans on the shelf be told apart now, and is the wall behind them not black any more?)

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

- [ ] **F8** again (it may take up to 7 seconds to begin). The Output of the client says `[Cutscene] the helicopter out of Blender flies, all 16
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
      new ones **from the first picture on**, and the black before it is at most about a second longer than it was.
- [ ] Does the picture stutter in the first four seconds, or in the escape while everybody boards?
- [ ] CAMPAIGN INTRO off in SETTINGS: no film, and the round starts at once.

## 6. Still open from alpha 75

- [ ] The shop and every other page answer a finger on a real iPad (first page of alpha 75).
- [ ] Three numbers for the voices on the TV: `workspace:SetAttribute("FL_DebugTest", "Voices")`.
- [ ] The gunsmith's three files are in, and WALLY NIGHT has **light** Wallys on a dark ground.
