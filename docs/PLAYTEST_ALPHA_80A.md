# Playtest: alpha 80a

The largest version so far. Four things belong to one evening: you vote on how hard it is, a harder night pays more, some things you do earn a badge, and what you have
is in one place where you can put it on. And a Classic round has more in it than waves: six parts with names, jobs the radio asks for, boards to nail up in doorways, a
golden gun some nights, and a morning for whoever holds out. **What has no tick yet in `docs/PLAYTEST_ALPHA_79Z.md` is looked at on this build as well.**

Tick a box when it behaves. When one does not, write down what you saw, the map, the device, and the yellow or red lines of the Output.

**Chapters 2 to 4 are the hour for two people.** Chapter 2 comes first: it is what only real Roblox can tell, and what would hurt most if it is wrong. Everything from
chapter 5 on is for when there is time.

A line like `Boards:3` is typed in Studio, in the **server's** command bar (Test tab, **Current: Server**), as
`workspace:SetAttribute("FL_DebugTest", "Boards:3")`. The Output says what it did, or why it did not. Nothing typed like that works in the published game.

## 0. Before you start

- [ ] `git pull`, `rojo serve`, **Connect**, Play: the client's line says that all controllers are loaded (the two numbers are the same), and no line in the Output is red.
- [ ] **Nothing has to be imported.** Two files make things look better, each imported once as the ones before it: `models/Puzzle-1.glb` (the gas can, the key, the fuse, its case and
      the tower's box of Campaign, `docs/CAMPAIGN.md`) and `models/Paint-3.glb` (the six paints of THE LONG NIGHT, `docs/GUNSMITH.md`; without it they wear older patterns).
- [ ] After you publish: restart **all** servers (Creator Dashboard > the game > Configurations > Server management > Restart Servers).
- [ ] Your Dollars, Scrip, level, guns and loadouts are what they were.

## 1. What is new

| | Where | What it is |
|---|---|---|
| **HOW HARD IS TONIGHT?** | after the vote for the map, in Classic and Campaign | EASY, MEDIUM, HARD or DEVIL. The team votes for 12 seconds. A tie goes to the easier one |
| **INVENTORY** | the menu, where LOADOUTS was | your loadouts, weapons, cosmetics, name cards, badges and records, with your own avatar under the light |
| **Badges** | a card when you earn one, and in INVENTORY | nineteen of them. Three can be pinned to your name card |
| **Name cards** | INVENTORY, and by your name | thirteen, and eight colors for your name. Bought with Scrip after a level, or earned |
| **WHO IS HERE** | hold or press **Tab**; on a phone the button with the people on it | everybody on the server, with their card, badges and kills. It is in the place of Roblox's own list |
| **Alone** | whoever plays a round alone | one special at a time, more time between two who hold you, and you can tear yourself free more often. Wally the Night-Light gets you up when you go down |
| **A Classic round** | CLASSIC | six parts, the radio's jobs after waves 2, 5 and 8, boards from the workbench, a golden gun in one round out of four, and it gets light when you win. All of it is in `docs/CLASSIC.md` |
| **For somebody new** | the menu, and the first rounds | PLAY NOW, a medkit and pills to start with, and $750 for the first match |
| **Every day** | CAREER | the first match of the day pays, won or lost |
| **When you die** | the red line, and while you wait | what got you, and a tip about it |
| **LEAVE MATCH** | PAUSE | asks first, and says what it costs |
| **THE LONG NIGHT** | THE STREET in the menu, where CODES was | the battle pass, for no Robux at all: a dark street with thirty lamps. Every round lights a bit of it, and under every lamp lies a gift. MISSIONS is its second page |
| **TELL SPACECASE201** | SETTINGS, PAUSE, the menu | a note to the owner. After the 1st, 4th and 12th round Wally asks HOW WAS THAT ROUND? |

**THE LONG NIGHT is on**, from December 28 to the evening of February 21 (`docs/SEASON.md`). Codes are typed in on THE STREET now, at **GOT A CODE?**, and in SETTINGS.

MEDIUM is the game as it was, for two players and more. What each one does and pays is in `docs/DIFFICULTY.md`.

## 2. First: what only real Roblox can tell (about 25 minutes)

### Boards: do they come through? (Studio, one of you, 8 minutes)

Start a round of **CLASSIC** on Zombieville. When the round runs, type `God:on`, then `Calm:on`, so that nobody disturbs you, then `Boards:3`.

- [ ] There are three boards on your back, and a small count of them beside your slots.
- [ ] Find a room with **one** door and go in. Stand in the doorway: the prompt says **NAIL BOARDS UP** and pale planks show where they go. Hold **USE** until all four are up.
- [ ] Wait ten seconds. **The set has to stay up.** If it comes down by itself with **THAT WAS THE ONLY WAY. KEEP ONE OPEN**, the horde finds no way through planks in real Roblox.
      **Write that down first of all.** Boards then have to be switched off until it is mended: `Boards.Enabled` in `ClassicConfig`.
- [ ] `Calm:off`, and stay inside. **Do they come to the boards, tear them off and walk in?** They must not stand in front of the wall beside the door, and not stand still.
- [ ] `Boards:3` again. Nail up one of **two** doors that are close together. They should mostly take the open one.
- [ ] `Boards:3`, nail a door up, then type `Special:Charger`. When he runs into it, all of it goes in one blow.

### Is anybody ever locked in? (two of you, 5 minutes)

- [ ] One nails the other into a room with one door. The one inside has **no boards**: hold USE at them, **TAKE DOWN THE BOARDS**. You are out.
- [ ] The same from outside.
- [ ] Nail one up and leave it alone with `Calm:on`. After **four minutes** it comes loose by itself. (Go on with something else meanwhile.)
- [ ] At the start of the map, at the workbench and in front of the loot room's gate the prompt says **NO BOARDS** and why. Try to shut a friend in there all the same.
- [ ] The generator, the antenna and the nest (`Job:Power`, `Job:Signal`, `Job:Nest`, one after another): each stands where one can walk to it. Not in a wall, not on a roof, not in a locked room.

### Is it still there after a second visit? (the published game, two of you, 6 minutes)

- [ ] Write down your Dollars, Scrip and level. Buy something small, put on a name card, play one round until it is over (losing it is fine), and write the three down again.
- [ ] **Leave the game.** Wait a minute, come back. Dollars, Scrip, level, what you bought, the card, the loadouts and the record in SERVICE RECORD are what you wrote down.
- [ ] Do that once more, on **another device** with the same account.
- [ ] Somebody who has an account from an older version: nothing of it is gone.

### Does the light come back after the morning? (Studio, 4 minutes)

- [ ] In a Classic round, type `Stage:6`. The radio's line comes, and the next card says **FINAL STAND**.
- [ ] Type `EndRound`. You have won, and it gets light in about seven seconds: gray first, then a low sun. The results come up over it, and it stays light.
- [ ] Vote for the **same map again**. The next round begins as dark as the first one did: the same sky, the same fog, the same street lamps. Take a picture of both beginnings.
- [ ] The same with `EndRound:wipe`: it does not get light.
- [ ] Once on the **Backrooms**: no sun, only a little lighter, and right again in the next round.

## 3. The pages on real phones (iPad 9, iPad 10, an iPhone, about 15 minutes)

One of you holds the device, the other reads this out. Hold it sideways. In the published game.

- [ ] Every button goes **dark under the finger and makes a sound**, on every page. Write down one that does neither.
- [ ] **PLAY**, a mode, the map vote, HOW HARD IS TONIGHT?: every card can be hit with a thumb, and no word is cut off.
- [ ] INVENTORY, SHOP, GUNSMITH, CAREER, RANKS, SETTINGS: open each, scroll to the end with a finger, close it. Nothing is under the notch.
- [ ] **THE STREET**: how long does it take to open the first time on the oldest device? Slide along it to the thirtieth lamp and back. Press a lamp that is lit: **TAKE IT**. Then **MISSIONS**, and back.
- [ ] An account that has **never finished a round**: **PLAY NOW** is there, and one press leads to a map. ALL MODES beside it is easy to hit too. **A MEDKIT AND PILLS TO START WITH** comes up in the round.
- [ ] In a round, the pause button, then **LEAVE MATCH**: **STAY** is under your finger, LEAVE on the other side, and what it costs stands over them. Press **LEAVE MATCH** twice quickly: you
      are still in. Six seconds without a press: the list is back.
- [ ] SETTINGS, GAMEPLAY, **TELL SPACECASE201**: the keyboard comes up, you see what you write over it, **SEND** works with one press, and it says **THANKS**.
- [ ] In Campaign, when a tower wants a fuse or its dials set: tap the tiles. They turn, also where a wire lies over them. The four dials of **ALIGN EVERY DIAL** can be pressed, too.
- [ ] In Classic, after wave 1 go to the workbench: **TAKE BOARDS** can be held with a thumb, and so can **NAIL BOARDS UP** in a doorway, without the camera turning.
- [ ] While a job is on, its count under the clock is readable and lies on nothing else.

## 4. One evening from the start to the end (about 20 minutes)

- [ ] Press **PLAY**, then **CLASSIC**, and vote for a map. Then **HOW HARD IS TONIGHT?** comes up with four sheets of paper: one claw mark on EASY, four on DEVIL.
- [ ] Press **HARD**. **YOUR PICK** is stamped on it at once. Alone that settles it.
- [ ] The wait before the round says **PREPARE · HARD**. When everybody has picked, it is only a few seconds long.
- [ ] Do the zombies hit harder, and are there more of them, than you know it?
- [ ] The card of wave 1 says **PREPARATION**. After wave 2 the radio asks for something: follow the sign and do it. It pays **$60 and 75 XP** to everybody.
- [ ] Between two waves, at the workbench: **TAKE BOARDS**, two at a time. Nail a doorway up before wave 5.
- [ ] Did any wave feel too long or too full because of a job? Were the boards worth the trouble?
- [ ] When something gets you, the red line says what it was: **A CHARGER GOT YOU**. While you wait there is a tip about it.
- [ ] Let one job run out: the radio says so, nothing is taken from you, and the next wave comes as always.
- [ ] The results say **YOUR BEST**, or **NEW BEST** if you got further than ever. (On a phone only NEW BEST.)
- [ ] After the round: if you won, the results say **SURVIVED ON HARD**, and what it paid: `HARD +$575, +15 SCRIP`.
- [ ] The card after the round says how many **WATTS** it was and what the next lamp still needs, also for a round that was lost.
- [ ] **THE STREET** in the menu: the first lamps are lit. Take what lies under one. It is in INVENTORY, with **NEW** on it, and a second press on the same lamp gives nothing more.
- [ ] Back in the menu the card **BADGE EARNED** comes up: FIRST NIGHT for your first round, FIRST LIGHT for a win, SURVIVED HARD for a win on HARD. One after the other, and never over
      something you are reading. If you had played before, there is first one card for everything you had done so far.
- [ ] The word INVENTORY has an orange square. Press it: it opens where the new things are, and they have **NEW** on them.
- [ ] **RECORDS** has the round you just played on top: the map, the difficulty, the wave, your kills.
- [ ] **NAME CARDS**: press one. It lies at your avatar's feet with your name on it before you buy it. Buy one and press **WEAR IT**.
- [ ] Press **Tab**: your new card is on your row, and the others see it too.

To look at one without a vote, in Studio, in the **server's** command bar: `workspace:SetAttribute("FL_DebugTest", "Hard:Devil")` before a round (`Hard:off` takes it back), and
`"Badge:Lifeline"` or `"Badge:before"` for the badge cards. Nobody earns a badge by that.

# If there is time

## 5. How hard is it?

This is the one thing only people can say. The numbers were set with simple bots.

- [ ] **EASY with friends**: you should win about two rounds in three.
- [ ] **MEDIUM with friends**: about two in five.
- [ ] **HARD**: about one in six. **DEVIL**: nearly never.
- [ ] **EASY alone**: about every second round. Is it fair now when a Hunter or a Jockey has you and nobody can help? Tap **SHOVE** six times to tear free.
- [ ] Is there enough to heal with on HARD and DEVIL, or is it only unfair?

Write down for every round: the difficulty, how many you were, won or lost, and the wave.

## 6. With friends

- [ ] Two vote HARD and two vote EASY: it is EASY.
- [ ] Somebody changes their vote. Somebody votes from the menu. Somebody joins while the vote is on.
- [ ] Open the SHOP or INVENTORY while the vote is on: the way back says **VOTE NOW**, and leads there.
- [ ] After a won round the next one begins about 50 seconds later, and sooner when everybody has picked.
- [ ] **WHO IS HERE** in a round: hold **Tab** and go on walking and shooting. Let go and it is gone. Press it shortly and it stays, with the mouse free.
- [ ] Press the row of somebody who is not your friend: **ADD FRIEND** opens Roblox's own window. In the menu there is **INVITE TO PARTY** as well.
- [ ] Somebody who is down, dead, AFK or in the menu: it says so.
- [ ] Two people play together who wear different cards. Leave, come back: the card is still on.

## 7. INVENTORY, page by page

- [ ] **LOADOUT** does everything the LOADOUTS screen did.
- [ ] **WEAPONS**: every gun you have, as you made it at the GUNSMITH, with its name and level. Press one and put it into kit 1, 2 or 3. BRICKBATTLER'S PACK is on top for whoever has it.
- [ ] Buy a gun in the SHOP: a strip says **IN YOUR INVENTORY**, and a press on it goes there.
- [ ] **COSMETICS**: paint and charms lead to the GUNSMITH, name colors are bought here, callsigns and accents are put on here.
- [ ] **BADGES**: press one that you have and pin it to the first, second or third place.
- [ ] Your avatar turns under the mouse or a finger. Is it the right one, and does it stand well?

## 8. On a phone, an iPad and a controller

- [ ] iPhone, iPad 9, iPad 10: the four sheets of the vote fit, and every one can be hit with a thumb.
- [ ] INVENTORY on a phone: every label on the locker can be hit, the tiles scroll, and nothing is under the notch.
- [ ] The button with the people on it is left of the pause button in a round, and at the right in the menu. Do you ever hit it by accident?
- [ ] A badge that comes in the middle of a round is not on your thumbs and not on the crosshair.
- [ ] Controller: the vote starts on MEDIUM, and A picks. **View and D-pad down** opens WHO IS HERE.

## 9. More of Classic

- [ ] `Gold:here`: the gun is gold on the floor, in your hands and on your back, and one sees the light of it from across a street. Then `Gold`: it lies where one can walk to, and the radio says
      that somebody left something gold out there. Whoever takes it is named to everybody.
- [ ] `Stage:2` to `Stage:6`, one after another: each card has the name of its part, and there are new supplies on the map after each.
- [ ] `Job:Signal`: the count stays when you step out of the circle and is faster with two. Half way more of them come. At the end supplies land there.
- [ ] `Job:Power`: the lamps go out, and **all of them come back**, whether you start the generator or not. Two at the cord are faster.
- [ ] `Job:Nest`: they sleep. Shoot one: the others wake.
- [ ] Look at their hands at the boards: they reach the wood, five at one door and the rest behind them. Shove one off through a gap.
- [ ] Do the hammer blows sound like hammer blows? The sounds are put together out of others so far.
- [ ] Do the drums get heavier with the parts, and is the last wave the loudest?
- [ ] 25 kills in a row, each soon after the last: you say something about it, once.
- [ ] The picture for the owner, for each map: `studio-scripts/MapAudit.lua` in the command bar, and send the line **wood the horde could tear** with the ones under it. That part is off until
      somebody has looked at them.

## 10. Alone

- [ ] MEDIUM, Classic, with Wally in your hand or near you: go down. **WALLY IS GETTING YOU UP**, five seconds, then you stand and those round you stumble. A second time he does not.
- [ ] On EASY twice. On DEVIL never. After a zombie has smashed him: never, and he says so when it happens.
- [ ] With a friend in the round he does not help. The friend does.
- [ ] Hang off a ledge: **WALLY IS PULLING YOU UP**.
- [ ] On a day with GET 4 TEAMMATES BACK ON THEIR FEET: the card says **REVIVE 4 OR WAVE 8** while you are alone, and it is paid at the end of the round.
- [ ] Is MEDIUM alone too easy now? Write down the wave.

## 11. Small things, one after another

- [ ] Stand on the other side of a thin wall from a medkit, a crate and a friend who is down: nothing is offered. Over a car or a railing it is. If a press ever says **THERE IS A WALL IN BETWEEN**
      where there is none, write down the spot. After the second time it lets you.
- [ ] Press USE at an empty crate, or use a medkit with full health: a sound and a word say why nothing happens.
- [ ] Four of you start a round: nobody stands inside somebody else.
- [ ] Bleed out on the floor: the line is **YOU ARE DEAD**. Your own Molotov: **YOUR OWN FIRE GOT YOU**.
- [ ] iPhone: while you watch a friend the tip is left of the card with the friend's name. Tap it: gone until your next death.
- [ ] CAREER: the first match of the day stands beside the first win and is paid for a lost round as well. SERVICE RECORD has LONGEST RUN and MOST KILLS IN A ROUND.
- [ ] VERSUS, as a zombie: your kind, your health as a number, and what your key and JUMP do stand on the screen.
- [ ] Campaign, with `Puzzle-1.glb` imported: the Output says `all 21 pieces`. `Puzzle:Fuel`, `Puzzle:Key` and `Puzzle:Fuse`: the can, the key, the fuse and its open case look modeled, and the orange band, the tag and the wire in the fuse glow in the dark. Without the file they look as before.
- [ ] The same, at every tower's box: the screen and the words under it can be read, JB-1 stands on the number plate, and WIRING DIAGRAM on the open door is not mirrored.
- [ ] The owner: SETTINGS, GAMEPLAY, last row, **WHAT PLAYERS SAY**. What somebody wrote in chapter 3 is there after a minute, without a name (`docs/FEEDBACK.md`). Nobody else has that row.

## 12. All of THE LONG NIGHT

In Studio: press Play and type `Season:900` for nine hundred watts, `Season:4000` for the whole street. Nothing of it is saved, and `Season:off` puts back what you had.

- [ ] The menu has **THE STREET** where CODES was, with a word about gifts. The lit lamps are lit, on a computer and in the emulator's iPhone and iPad.
- [ ] Press a lamp, **TAKE IT**, put it on. It has **NEW** on it in INVENTORY. A second press on the same lamp gives nothing more.
- [ ] A round to its end: the card says how many watts it was and what is missing for the next lamp.
- [ ] A flashlight with another color is as bright on a gray wall as the plain one, and a friend sees the color too.
- [ ] The CANDLE, the LITTLE FLASHLIGHT, the LITTLE TV and the STREET LAMP on a gun glow a little and do not blind.
- [ ] **MISSIONS**: Campaign to the end, then open it: ESCAPED is stamped on that map's sheet before your eyes, once.
- [ ] With `Paint-3.glb`: LATE EDITION on the M4A1 is dark print on light paper, and the Output says `the 6 paints of THE LONG NIGHT are in, for 31 guns.`
- [ ] `Season:off`: the street is as lit as it was before.

## 13. If something is wrong

Each part has a switch of its own in `src/shared/Config`: `HardnessConfig`, `InventoryConfig`, `BadgeConfig`, `LookConfig` (cards and colors) and `PlayerListConfig`, each with
`Enabled = false`. `ALONE_FAIR = false` in `GameModeConfig` takes back what is new for somebody alone. Switched off, that part is as it was in alpha 79z.

| What is wrong | The switch, in `src/shared/Config` |
|---|---|
| zombies do not come through boards, or a door is shut for good | `ClassicConfig`: `Boards.Enabled` |
| a job lies where nobody can get to, or the lamps stay out | `ClassicConfig`: `Jobs.Enabled`, or one of `Jobs.Signal`, `Jobs.Power`, `Jobs.Nest` |
| the next round begins in daylight | `ClassicConfig`: `Morning.Enabled` |
| USE does not reach what is right before you | `GameConfig`: `Interaction.WallsClient` and `Interaction.WallsServer` |
| anything else of Classic | `ClassicConfig.Enabled`, all of it at once |
| Wally gets people up who should not be | `WallyConfig`: `Alone.Enabled` |
| PLAY NOW leads somewhere wrong | `TourConfig.PlayNow` |
| the notes to the owner | `FeedbackConfig.Enabled` |
| THE STREET, or its gifts | `SeasonConfig.Enabled`: no page, no watts, and what somebody has taken stays theirs |
| the mission sheets | `SheetConfig.Enabled` |

The badges you have not uploaded to Roblox yet show their letter in the game and work all the same. Where an id is pasted is in `docs/BADGES.md`.

It has only been played in a stand-in for Roblox so far. What nobody can judge there: how hard it really is for people, how the paper and the cards look on a real screen, whether
your avatar stands right under the light, whether Roblox gives out the badges that are uploaded, whether the horde finds its way through boards, and how all of it runs on an old iPad.
