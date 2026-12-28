# Playtest: alpha 80b

The patch before Beta. It has five new guns, and otherwise nothing that is new: it mends what was left open in 80a and what somebody would stumble over. **What has no tick yet in
`docs/PLAYTEST_ALPHA_80A.md` is looked at on this build as well**, its chapter 2 first.

Tick a box when it behaves. When one does not, write down what you saw, the map, the device, and the yellow or red lines of the Output.

A line like `Special:Charger` is typed in Studio, in the **server's** command bar (Test tab, **Current: Server**), as
`workspace:SetAttribute("FL_DebugTest", "Special:Charger")`. Nothing typed like that works in the published game.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the client's line says that all controllers are loaded (the two numbers are the same), and no line in the Output is red.
- [ ] **For the five new guns one file has to be imported:** `models/Guns-6.glb`, like the ones before it (not playing, **Import 3D**, change no settings, then drag it out of the Workspace into
      ReplicatedStorage > Assets, and save). **Without it the five are not in the game at all**: nobody sees their names, in the shop or anywhere else.
- [ ] Their paint is in `models/Paint-4.glb`, imported the same way. The Output then says `the paint and the gold of the new guns
      are in, for 5 of them.` Without it a paint on one of the five is only a color.
- [ ] After you publish: restart **all** servers (Creator Dashboard > the game > Configurations > Server management > Restart Servers).

## 1. What is new

| | Where | What it is |
|---|---|---|
| **MAC-10** | $2,400 | very fast, very loose, for up close. The second gun a new player can pay for |
| **P90** | $7,200 | fifty rounds in the clear magazine on top, easy to hold on them, slow to reload |
| **DESERT EAGLE** | $5,000, a sidearm | seven heavy rounds. It kicks |
| **LEVER-ACTION** | $6,000 | one round, one body, and through two more behind it. The lever is worked after every shot, and it is loaded round by round. A shot can come out in the middle of that |
| **CROSSBOW** | $5,400 | one bolt that goes through three in a row, nearly without a sound. Drawn again after every shot |
| **Specials that stand too near** | every mode | a Charger, Hunter, Jockey or Tongue right in front of you goes back a few steps, facing you, and then attacks. Before, it only clawed for as long as you stood still |
| **The golden gun** | CLASSIC | whoever dies with it or leaves lets it lie where they were, still in gold |
| **The screens after a round** | VERSUS, EVERY MAN, a phone held upright | who won as the zombies reads YOU GOT THEM, not WIPED OUT, and hears the winner's music. EVERY MAN counts PLAYER KILLS. The last screen of VERSUS stays for 14 seconds. Everything fits |
| **Buttons** | phones and tablets | everything that is pressed takes a finger on at least 42 points, drawn as before |
| **The menu** | everywhere | holds about 40 percent less while nothing is open: INVENTORY, GUNSMITH, CAREER, THE STREET and the difficulty page are built when somebody reaches for them |
| **Game passes** | SHOP | the price is Roblox's own. A pass that is off sale is not shown, except to whoever owns it |
| **News in a round** | the line in the middle | two or three things that happen at once are said one after the other. A warning waits for nothing |

## 2. First: what only real Roblox can tell (about 25 minutes)

### The five in the hand (Studio, 10 minutes)

The Output says which guns came out of `Guns-6.glb`. For each of the five, from the owner's account (every gun is there):

- [ ] It points forward, it is the right way up, the hands are on it and not in it, and the sight is in the middle when you aim.
- [ ] A bullet comes out of the muzzle, not out of the middle of the gun.
- [ ] **MAC-10**: the knob on top runs back and forth while it shoots. The magazine comes out of the grip.
- [ ] **P90**: the back end of the magazine is lifted, then it slides out from under the sight toward you and goes off over the left side of the gun. The new one comes the same way and is
      pressed down. One can see the rounds in it. The empty casings fall out underneath, not to the side.
- [ ] **DESERT EAGLE**: the slide goes back, the hammer lies back, and with the last round the slide stays open.
- [ ] **LEVER-ACTION**: after a shot the lever swings down and home, the bolt comes back over the hammer and not through it. While loading, one round after the other goes in at the gate on the
      right. Shoot in the middle of loading: it shoots.
- [ ] **CROSSBOW**: the string is drawn before a shot and loose after it. The bolt lies in it, is gone when it is shot, and is laid in again at the end.
- [ ] All of that also in **somebody else's** hands, seen from the side (two players). Look at the **lever** above all: when a friend shoots the LEVER-ACTION, does it swing?
- [ ] The five in the SHOP, INVENTORY and at the GUNSMITH: the gun itself is shown and not a gray outline, with the right words, and its parts sit on the gun and not beside it.
- [ ] A shot from the CROSSBOW in a room full of sleeping ones: the others go on sleeping.

### The gun that is not there (Studio, 3 minutes)

- [ ] Buy the MAC-10 and put it in your first loadout. Stop. Take `Guns-6` out of Assets (keep it somewhere), play again: no red line, you carry another gun, and the MAC-10 is nowhere.
      Put the file back and play: it is in your loadout again, with its kills and its level.

### Do they still only claw? (Studio, 6 minutes)

Alone, `God:on`. Stand still with your back free and bring one after another: `Special:Charger`, `Special:Hunter`, `Special:Jockey`, `Special:Tongue`.

- [ ] Let it come right up to you. Within about five seconds it goes back a few steps with its face to you, and then it charges, pounces, leaps or grabs.
- [ ] Do the feet go the way the body goes, or does it slide?
- [ ] It never goes back into a wall, off a roof or for longer than two seconds.
- [ ] `Special:Spitter`: after she has spat she backs off and stares at you. When her acid is ready she spits at you again, also when something low stands between you.

### Pages that are built when they are asked for (the published game, 5 minutes, on the oldest device you have)

- [ ] The menu comes up sooner than in 80a, or at least not later. Write down how it feels.
- [ ] Open INVENTORY, GUNSMITH, CAREER and THE STREET, each for the first time after joining. **Does the screen stand still for a moment?** Write down which one, and for how long.
      `Enabled = false` in `src/client/UI/Later.lua` brings the old way back.
- [ ] Every page is complete in the moment it is there, and right the second time as well.

## 3. On phones and tablets (iPad 9, iPad 10, an iPhone, about 10 minutes)

- [ ] CAREER, SETTINGS, RANKS and ABILITIES on an iPhone: the title stands right of Roblox's two round buttons, not under them.
- [ ] CLOSE, the tabs, minus and plus, Reset, REDEEM: each takes the first press.
- [ ] INVENTORY, LOADOUT: a press on the picked loadout's middle brings **no** keyboard. A press on its name does.
- [ ] GUNSMITH, **NAME**: the first press brings the keys, and a quick second one does not take them away.
- [ ] A friend invites you while THE STREET or INVENTORY is open: the invitation lies where nothing has to be pressed, never on **< BACK**.
- [ ] The pause button in a round takes a thumb at the first try. Is it ever pressed by accident?
- [ ] The names under the lamps of THE STREET are whole: KEEPS THE LIGHTS ON, ALL NIGHT DINER.
- [ ] NEW on a name card or a callsign lies beside the words, never on them.
- [ ] Hold the phone upright when a round is over: every word of the end screen fits.

## 4. The rest, when there is time

- [ ] **VERSUS**, as the zombies: take the last one. **YOU GOT THEM**, with the music of a won round. If they last all fifteen waves: **THEY HELD OUT**, with the other music. The table under it is headed
      PLAYERS. After the second half it says who won the match, with the points, and there is time to read it (14 seconds).
- [ ] **VERSUS, playing a Hunter**: press for the attack where it cannot come. Right in front of somebody: TOO CLOSE.
      STEP BACK FIRST, and if you step back within two seconds it still goes off. Far from everybody: NOBODY TO GRAB
      FROM HERE. Behind a wall: SOMETHING IS IN THE WAY. Straight after an attack: NOT READY YET. Charger, Jockey and
      Tank answer the same way. Nobody but you reads these lines.
- [ ] **VERSUS twice in one evening**: on the last screen one of you picks another mode while the others ask for VERSUS again. Whoever picked something else is in the menu and has nobody in the fight, and the
      sides are as even as they can be.
- [ ] **EVERY MAN**: the card when you are out and the end screen say how many **PLAYER KILLS** you had.
- [ ] Die in a round with lives left: YOU ARE BACK AT THE NEXT BREATHER is said once at a time. On a phone or tablet the two arrows for watching the others are both there, **BACK** and **NEXT**.
- [ ] After any round: **PLAY AGAIN** asks for the mode you just played. If that one cannot start, it says what comes instead.
- [ ] `Gold:here`, take it, and let yourself be killed: it lies there in gold, with the rounds that were left, and the others read that you LEFT THE GOLD (gun) BEHIND. Somebody else can take it.
- [ ] Carry the golden gun to the workbench and change your own gun of the same kind: the one in your hands stays gold.
- [ ] Two of you, one has not picked a mode yet: only the one who has counts.
- [ ] **FIND SERVERS** shows the ones that are best to join first.
- [ ] The menu's light: it still flickers, and nothing in it flashes more than three times a second.
- [ ] On a computer, open the SHOP with a gun picked that hangs far down (CROSSBOW, M24): its card is whole on the wall, with its name and its price. The same in INVENTORY, WEAPONS.
- [ ] INVENTORY, WEAPONS: the three buttons under a gun say **PUT IN** or **IT IS IN**, and which loadout.
- [ ] After a round, back in the menu: the picture behind it is there and stands still.
- [ ] The SHOP: the RPG-7 says **Four rockets. Kills a horde, and you. Hurts a Tank.** BRICKBATTLER'S PACK costs what it costs on Roblox.
- [ ] Two things at once, as when a friend takes the medkit and the power comes back: both are said, one after the other.
- [ ] THE STREET says when THE LONG NIGHT ends in **your** time: in America on the evening of February 21, in Europe and east of it on February 22.

## 5. If something is wrong

| What is wrong | The switch |
|---|---|
| specials stand still or run away from you | `InfectedConfig.Near.Enabled` in `src/shared/Config` |
| a page stands still when it is opened, or comes up half | `Enabled` in `src/client/UI/Later.lua` |
| the shop shows a wrong price, or a pass is missing | `PassController.AskRoblox` in `src/client/UI/PassController.lua` |
| a button takes presses that were not meant for it | `UITheme.Panel.Thumb = 0` |
| an invitation lies somewhere odd | `UITheme.Panel.StepAside = false` |
| the five guns are wrong in some way | take `Guns-6` out of Assets: they are gone, and nobody loses anything |

It has only been played in a stand-in for Roblox so far, which draws no guns. What nobody can judge there: how the five sit in the hand, whether a page that is built when it is opened
is felt on an old phone, and whether Roblox says what a pass costs.
