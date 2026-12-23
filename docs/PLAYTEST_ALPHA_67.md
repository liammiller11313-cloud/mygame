# Playtest: alpha 67

What the tester found in alpha 66c, mended. The first part takes ten minutes and is
enough before real players join; the second is for afterwards. Everything here was run on
a stand-in for the engine, not in Studio yet. The full list for what alpha 66 brought is
`docs/PLAYTEST_ALPHA_66.md`.

Tick a box when it behaves. When one does not, write down what you saw, the map and the
spot, and the yellow or red lines of the Output.

## 1. Ten minutes, before anybody joins

- [ ] Pull, connect Rojo, press Play. The Output says `FADING LIGHT — build` with
      `alpha67` in it and `0 failed`. Then once with two players: `0 failed` for both.
- [ ] **The main menu:** PLAY, and the CAMPAIGN card has the owner's helicopter picture on it.
- [ ] **Alone, in a wave:** PAUSE, then SETTINGS, and wait 20 seconds. The clock and the
      zombies stand still. CLOSE: the pause list is back. RESUME: the round goes on.
- [ ] **A Tank** (`workspace:SetAttribute("FL_DebugTest", "Tank")`): run at him and slide at
      him. You stop or go round him, never between his legs.
- [ ] **Stand still in the open and let the Tank walk onto you**, then with your back to a
      wall, then at the edge of a roof, then lying down. In the open you are moved aside
      slowly; in the other three he steps over you. You are never thrown, stuck or pushed
      through anything. This is the one that matters most.
- [ ] **Wally:** about 2 studs tall on the ground, TAKE WALLY can be read, and in your hand
      he covers no more than a medkit and leaves the crosshair free.
- [ ] **F8 beside the mast in Zombieville**, from three or four spots: the helicopter is in
      every shot, above all at HOLD ON TO SOMETHING. Afterwards every tree is back.

## 2. Afterwards

The pause and the screens:

- [ ] The same as with SETTINGS for HOW TO PLAY, BACKPACK, CAREER and REQUISITIONS, closed
      with CLOSE, Backspace, their own key and a controller's B.
- [ ] With SETTINGS open from PAUSE a second player joins: the round runs once they are in,
      and the list says THE ROUND IS STILL RUNNING.
- [ ] PAUSE, SETTINGS, and the round ends: no list over the results or the menu.
- [ ] iPhone, the start of a Classic round with REQUISITIONS up: PAUSE shows only the list,
      RESUME brings REQUISITIONS back with READY.
- [ ] With the loot room open, get hurt while you carry pills: the arrow and LOOT ROOM are
      never over the TAKE YOUR PILLS card.
- [ ] The shop's footer counts the guns you start with. iPhone menu: the orange dot stands
      beside CAREER.
- [ ] In a turret, with a big hat or something on the back: the crosshair is free. SPACE
      GET OUT is at the foot of the screen, on a controller its button, on a phone nothing.
- [ ] Campaign, a tower's note or tag: E opens it, E closes it, and so does walking away.

The fight:

- [ ] The Tank still walks, climbs stairs, comes through doors, punches and throws, and
      bullets hit him. The same for a Metallic and a Bacteria Monster.
- [ ] The Machete on a friend: a little longer than the Combat Knife, the hand on the handle.
- [ ] Wally on the ground: his name, his outline and his light do not run over each other.
      Look at him in a friend's hand as well.
- [ ] Zombieville Classic, the spawn at (-263, 34, -347): you look at open ground.
- [ ] A long round: once the Output has named `SpawnNode10` twice, no more zombies start
      there in that round.

The party, two players:

- [ ] The friend uses LEAVE MATCH. The host leaves too, waits a minute and picks Classic:
      the friend stays in the menu and reads PLAYER1 PICKED CLASSIC, PLAY TO GO TOO. Then
      READY UP, a vote on the map or PLAY brings them in, each tried once.
- [ ] After a lost round the friend presses RETURN TO LOBBY and the host PLAY AGAIN: the
      friend comes along.
- [ ] RANKS shows no USER -1 or -2, and a Studio round puts nobody new on it.

The film:

- [ ] Two players and a real win at the mast: both screens show the helicopter taking off,
      and both have all their trees afterwards.
- [ ] On the iPad: does the picture stick for a moment at a cut?
- [ ] No wall, house or piece of ground is missing in it. The line `the film goes on with
      whatever stands in its way` does not appear; send it if it does.
