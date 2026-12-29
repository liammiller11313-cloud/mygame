# Controls, on all three platforms

Generated from `InputController`'s own keymap. If this table and the game
disagree, the game is right and this file is stale — regenerate it rather than
editing it by hand.

| Action | Keyboard | Controller | Touch |
|---|---|---|---|
| Fire | Left mouse | RT | FIRE button |
| Aim | Right mouse | LT | AIM button |
| Reload | R | Y | RELOAD button |
| Shove | Middle mouse | R3 | SHOVE button |
| Next weapon, weapon before | — | RB, LB | — |
| Melee weapon | V | LB from the primary, RB from the secondary | MELEE button |
| Sprint | Shift | L3 | *always on* |
| Jump | Space | A | JUMP button |
| Crouch | Ctrl / C | B | CROUCH button |
| Slide | Ctrl / C while you run | B while you run | CROUCH button while you run |
| Revive / pick up / open | E | X | the button that says REVIVE, TAKE, OPEN |
| Boards: take, nail up, mend, take down | hold E | hold X | hold the button that says TAKE, NAIL, MEND, TAKE DOWN |
| Pull the cord of the generator (Classic, THE POWER) | hold E | hold X | hold the button that says PULL |
| Use the held item | H, or **fire** | **Fire** (RT) | **USE button** (FIRE's place) |
| Heal with a gun out | H | D-pad ▼ twice | HEAL button, when you are hurt |
| Put a medkit away again | switch to a gun | switch to a gun | the same button, which says STOP |
| Throw | G, or **fire** | **Fire** (RT), or D-pad ► twice | **THROW button** (FIRE's place), or the tile twice |
| Swap your two guns | Mouse wheel | RB from the primary, LB from the secondary | tap the ammo counter |
| Last weapon | Y | — | — |
| Primary | 1 | RB, LB | hotbar tile |
| Secondary | 2 | RB, LB | hotbar tile |
| Throwable | 3 | D-pad ► | hotbar tile |
| Health item | 4 | D-pad ▼ | hotbar tile |
| Pills | 5 | D-pad ▲ | hotbar tile |
| Ability 1 / 2 | Z / X | hold View, then X / Y | the ability's own button |
| Special (as a walrus) | F | View | SPECIAL button |
| Ping | tap Q | tap D-pad ◄ | PING button; on a phone it is the REVIVE and TAKE button, when there is nothing to take |
| Say something | hold Q | hold D-pad ◄ | hold PING |
| The tab before, the next tab | click it | LB, RB | tap it |
| Backpack | B | pause menu | pause menu |
| Requisitions | T | pause menu | pause menu |
| Notes (the papers your team has read) | N | hold View, then D-pad ▲ | the paper tile at the hotbar's end |
| Who is here | hold Tab for a look, press it to keep the list | hold View, then D-pad ▼ | the button with the people on it, beside the pause button |

**At the workbench** (`UI/Gunsmith/Keys`), which has the screen to itself:

| Action | Keyboard | Controller | Touch |
|---|---|---|---|
| Open one of the six places on the gun | 1 to 6, or click its tape | stick or D-pad to it, A | tap its tape |
| Along the drawer or the board, and take it | arrows, Enter | stick or D-pad, A | tap it |
| The big button (BUY, PUT IT ON, TAKE IT OFF) | click it | X | tap it |
| Another gun; with a drawer open, another page | Q, E | LB, RB | the two arrows |
| Look at the gun, and turn it | R, drag | Y, right stick | LOOK AT IT, drag |
| Type the gun's name | click the red tape | A on the red tape | tap the red tape |
| Back | Backspace | B | BACK |

**On the dashes that are not gaps.** Touch has no sprint button because
touch *always* sprints — the pad is eight buttons wide on a five-inch screen and
a ninth for something a player wants on permanently is a button that is always
held. The five slot rows have no touch button of their own because the hotbar is
already on screen saying what is in each slot, and its tiles are the tap targets.
One tap selects; a second tap on a consumable uses it, the same press-again rule
the D-pad follows. A keyboard has a key for every weapon, so nothing goes round
them there; SETTINGS has rows for both, NEXT WEAPON and PREVIOUS WEAPON, if you
want them on keys. Last weapon is the keyboard's alone because the other two do not
need it: on a controller every weapon is one press from every other, and under a
thumb the swap goes back to the gun from anything else and the melee button puts
the melee weapon away again.

## Two guns, and getting back to one

**One flick of the mouse wheel is one swap**, whichever way it turns and however
many notches it sends. It is the same verb as the ammo counter on a touchscreen: the
other gun; or, with an item or the melee weapon out, the gun you had before it.
Where the wheel already has a job it keeps it: scrolling a menu, and moving the
camera while you are behind a turret or dead and watching a teammate. And a shove is
not a swap: SHOVE is a press of the same wheel, and pressing one often turns it, so
a flick does nothing with a shove right behind it (0.08 seconds) or in the 0.4
seconds after one.

**Y is the weapon before this one**, the melee weapon included, and Y again comes
back. With an item out it is the weapon you put away for it. Items themselves are
never remembered, so it cannot hand you a slot that a bomb left empty. Whichever
key brought the melee weapon out, V puts it away for what you drew it over.
SETTINGS has Y under CONTROLS, as LAST WEAPON, if you want another key.

**On a controller RB is the next weapon and LB the one before**, round the three in
the hotbar's order: primary, secondary, melee, and round again. A slot with nothing
in it is passed over. With a bomb, a medkit or pills out either one is the weapon you
put away for it. Every press is one step on from the last, however fast you press
and however far away the server is. LB and RB are drawn over the three tiles, one at
either end. With only one weapon to your name they turn it over in your hands, as
pressing its number again does.

**A weapon comes up on the press**, on all three platforms, and not when the server
has answered: the hands, the tile and the counter all go at once, and a shot fired
straight after is the new gun's. If the server never answers, or you go down first,
what you had comes back.

**Using an item gives you back what you were holding.** Throw the bomb, take the
pills, finish the medkit, and the rifle is in your hands again if it was before.
It used to be the pistol every time, and on a controller or a phone, where an
item has to be selected before it can be used, that was after every item.

## Every press counts

A trigger pulled a moment too soon is kept, and the weapon answers as soon as it can.
The same with a mouse, a trigger and a thumb.

| You press fire while | It is kept for | And then |
|---|---|---|
| the gun is still coming up after a swap | 0.6 s | it fires the moment it is up |
| the magazine is going into an empty gun | 0.35 s, or the time of one shell | it fires as the round goes in |
| a blade is still coming back | 0.2 s | it swings again |
| a gun is between two shots | 0.14 s | it fires |

With the finger still down it is kept for as long as it takes. **One press is one shot at
the most**, and only from the weapon you pressed it for. Swap again (and back), reach for
an item, a medkit or a bomb, press RELOAD, go down, get pinned, sit down in a turret, open
a screen, or come to the end of the round, and it is forgotten. A trigger held since the
last gun never fires the next one. **Launchers and the classic Tools keep nothing**: a
rocket goes when you pull the trigger and at no other time.

**Tap away the last round and the reload starts by itself**, a tenth of a second after the
gun could have fired again. Not over a medkit, which a reload would put away.

**Your sights come back up after a run.** Hold AIM, press SPRINT and they go down; let go of
SPRINT and they are up again, if AIM is still held. With TOGGLE SPRINT that is the second
press. A swap and a shove never take them down.

## Hold to reload

HOLD TO RELOAD, in SETTINGS under CONTROLS, is off until you turn it on. With it
on, the reload button does nothing until it has been down for 0.3 seconds, on all
three. It is there for a thumb most of all: RELOAD is in the row a thumb rests on,
and a stray tap in a fight costs a whole reload. A press that was too short says HOLD
TO RELOAD on the ammo counter. Once a reload has started you can let go, and pulling
the trigger on an empty gun still reloads at once. Swapping guns with the button
still down reloads neither of them.

## Sliding

**Run, and press crouch.** You go down on one leg and shoot forward, for a moment
faster than anybody runs, and about 20 studs on it is over: crouched if the key is
still down, up and running if it is not. The press is enough, so let go when you
like. That is so with TOGGLE CROUCH on as well: the press you slide on is a hold,
and letting go of it always stands you up. Standing, walking or down the sights the
same key crouches as it always has. A thumb always runs, so on a touch screen every
CROUCH with the stick right over is a slide.

**On a touch screen a tap on CROUCH is enough**, because a thumb cannot stay on it and
fire: you go down and stay down, and the next tap stands you up. Keep the thumb there
for more than about a third of a second and you are down for as long as it stays. At a
run a tap is a slide and nothing else, and you come out of it running. A jump, a menu or
leaving the app stands you up too. TOGGLE CROUCH changes none of this, so SETTINGS does
not show it there.

- **It is a dodge, not a way to outrun anything.** One takes 15 of your 100 wind,
  the next can start 0.7 seconds after the last is over, and a minute of sliding as
  often as you can gets you a little less far than a minute of running. Without the
  wind for it the key crouches.
- **Shoot, aim and reload all through it.** A gun shoots as well from a slide as
  from a crouch, and SPRINT, held or pressed again, does not lower your sights.
- It goes the way you were going, not the way you look, and leaning on the stick
  bends it a little. Pull back and it stops sooner. Down a ramp or a flight of
  stairs it gathers speed and goes on for up to 1.6 seconds; up one it is soon over.
- **Jump out of it** and most of the speed comes along: 13 studs across, where a
  running jump clears 11. Over an edge it comes along too.
- **Commons in your way are knocked aside**, four in one slide, the way a shove
  does it and without a scratch. The fifth stops you, and so does anything bigger.
  You do not slide, or walk, between a Tank's legs.
- **A kill in a slide**, or in the half second after one, pays $1 more and says
  SLIDE KILL beside the crosshair. It has to be the weapon in your hands.
- A wall ends it. So does going down, being caught, a menu, the message wheel, and
  starting to type.

Your friends see you do it: down on one leg with the gun still up, and the dust. The
view leans and widens, which REDUCE MOTION turns off; it still goes down.

The numbers are all in `GameConfig.Slide`.

## What a melee weapon does to them

What comes off is not luck. It is the weapon, the way you swing, which goes left and
right by turns, and where the blade meets the body: look at the neck, the chest, the
waist or the legs.

- **Machete, Fire Axe, Classic Sword**: a clean cut. The head flies the way the blade
  went, an arm goes on the side it came from, low swings take a leg or cut them in two.
- **Knife**: a slit throat from in front, a stab in the back from behind.
- **Baseball Bat, Lead Pipe**: nothing is cut. The head snaps round, or bursts under the
  pipe, and the body goes where the swing went.
- **From behind, or while they stagger from a shove, it is a finisher**: always the big
  one, with HEAD OFF, CUT IN HALF, SLICED or CRUSHED beside the crosshair. It pays
  nothing extra.

A boss is never cut, and none of this changes how much a hit does.

## Going back

**Backspace** (a Mac's keyboard calls it **delete**) goes back on a keyboard and **B** on
a controller: off the mode page, out of any panel, out of the map vote, and out of a
placement. The screen in front closes and only that one; press again for the one behind
it. In a round with nothing open Backspace does nothing, and B is crouch as ever. While you are typing
(a join code, a code, a loadout's name) Backspace rubs out a letter, and on a
keypad it does for as long as there is a digit. SETTINGS will not give the key to
anything else: GOING BACK HAS IT. A finger has BACK and CLOSE on the screen.

**Not Escape.** That opens Roblox's own menu in every game, and a game cannot take
it away. Nothing on the screen may say otherwise.

## Through the tabs

**LB and RB go through the tabs of a menu** on a controller: the categories in the
SHOP and in SETTINGS, the pages of INVENTORY, the three loadouts at the start of a round,
the boards in RANKS, and THE PASS and the SERVICE RECORD in CAREER. They go round again at the ends. Both are drawn at the ends
of the tabs for as long as a controller is what you are using, and the highlight lands
in the new tab: on its first row, on the same slot of the other loadout, or on the tab
itself where the list has nothing to press.

They are the screen in front's and no other's. Nothing changes weapon behind it, not
even in a round that started while it was open; and with Roblox's own menu up, or
while you are typing, they do nothing here.

## Who is here

Roblox's own player list is gone. **WHO IS HERE** is in its place: everybody on this server, each with the name card
they wear, their badges, what they are doing (IN THE ROUND, DOWN, DEAD, WATCHING, IN THE MENU) and their kills this
round; in VERSUS the side they are on, in EVERY MAN FOR THEMSELVES the place they finished in. You are first, then your
party, then the others by their kills, then the menu. A friend and somebody who is AFK are marked.

**Hold Tab and you only look.** You go on walking, aiming and shooting, and nothing on the list takes a press; let go
and it is gone. **Press Tab** and it stays: the mouse is free, and Tab again, Backspace or CLOSE puts it away. On a
controller hold View and press D-pad ▼; under a thumb tap the round button with the people on it, left of the pause
button. In the menu the button is in the margin at the right for everybody. SETTINGS has WHO IS HERE under CONTROLS, if
you want another key. It never stops the round.

**Press somebody's row** and it says what can be done: ADD FRIEND, which opens Roblox's own window, and in the menu
INVITE TO PARTY, by the rules of the PARTY page. On your own row there is CHANGE MY CARD, in the menu. `UI/PlayerListController`,
`PlayerListConfig`.

## In the shop

Press a gun on the wall and it lies under the lamp. Drag it there, with the mouse or a
finger, to turn it; let go and it turns by itself. The one big button is BUY, SAVE FOR IT
when you are short, and CARRY THIS when the gun is yours: that puts it in the loadout you
spawn with. CLOSE says VOTE NOW while a vote for the next map is waiting behind the shop.

## In the inventory

Press a thing, and the strip under it says what can be done with it. Your avatar turns under a
finger or the mouse, with **A** and **D**, and with the right stick. On a controller the thing you
stand on is the one the strip is about: **A** goes on to what can be done with it, and **B** comes
back to it. BACK says VOTE NOW while a vote is waiting behind it, for the map or for how hard tonight is.

## On a console with a pointer

A PS5 drives a cursor with the DualSense touchpad, and an Xbox has a virtual
cursor. Both arrive as ordinary mouse input, and the menus now get out of their
way: while the pointer is moving, the orange selection highlight is cleared and
the cursor clicks whatever it is over. Touch the stick or the D-pad and the
highlight comes straight back where it was.

A console also stays a console. Clicking the touchpad used to flip the game to
the desktop scheme and show keyboard glyphs on hardware with no keyboard
attached; a ten-foot interface now refuses that outright.

## The trigger spends what is in your hand

With a **gun** out, the fire button shoots. With anything else out, it uses that
thing — because a player holding a medkit and clicking has told you exactly what
they want, and the alternative is a click that does nothing at all.

| Selected | Fire button does |
|---|---|
| Primary / Secondary / Melee | shoot or swing |
| Health item | start healing yourself with a medkit; nothing with a defibrillator, which is used on a teammate with USE |
| Pills / Adrenaline | take them |
| Throwable | **throw it, where you are looking** |

The throwable was the last one to join, and it is the one that mattered most:
until it did, a pipe bomb on the trigger produced no throw, no sound and no
message — silence a player cannot tell apart from a broken item. `G` and `H`
both threw it and nothing on screen said so. On a controller or a phone there
was no throw binding at all, so the fire button is now the *only* way those
players can throw without knowing an undocumented gesture.

It aims down the **camera**, not the character. A bomb goes where the crosshair
is — up onto a balcony, down a stairwell — rather than flat out in front of you.
That is true on **all three** schemes now. It was not: selecting a throwable
twice on a pad or a phone used to send it through the *use* path, which carries
no direction at all, so the server aimed it with a level look vector and every
console and mobile throw went at the floor in front of the player however far up
they were looking. H with the bomb in your hands is one of them now as well.

**The arm goes and the swing is heard as you press**, whatever your connection. The bomb is
in the air when the server has it, a tenth of a second later on a good one. An empty slot,
a survivor on the floor or in a turret, and a second press for the same bomb do nothing.
Wally is set down, not thrown, so nothing swings.

## Telling your team

**A tap on ping marks what you are looking at**, for everybody on your side. A
square of your colour with a picture in it stands over the thing for six seconds,
through walls, with what it is over it (MEDKIT, AMMO, TANK, DOOR, LIGHT TOWER 2)
and your name and the distance under that. Off the screen it goes to the ring
round the crosshair, on the side the thing is. It follows an enemy and goes when
the enemy dies, and it goes with a pick-up somebody takes. Anything with no name
of its own is OVER HERE. You do not have to be exact: with nothing under the
crosshair, a pick-up, a crate or an infected just beside it is what you meant. The
same with a light tower or a door under it and the thing in front of that: pills at
the foot of a tower are PAIN PILLS. The dead can ping too, and point past the friend
they are watching.

A friend who is down, hanging or held gets no mark. The rescue marker is on them
already, and a ping never stands on top of one, nor passes across it: it moves over.
It keeps off the waypoint's arrow and the big seconds between waves in the same way.

**Held for a fifth of a second it is the message wheel**: HELP, LET'S GO, AMMO
HERE, THANKS, RELOADING, WAIT, I NEED HEALING, YES. Move the mouse, slide the
thumb or push the right stick toward one and let go to say it; let go in the middle
to say nothing. Where there is a cursor, behind a turret or dead and watching, take
it to the line. The mouse and the stick do not turn you while it is open, and you
can still walk and shoot. On a controller the left thumb holds the wheel open on the
D-pad and the right one chooses, so there you stand still for as long as it is up.
The others see the line over your head for three seconds, or on the ring when you
are off their screen. A slow tap is still a tap: let go within 0.35 seconds and it
was a ping, though the wheel has flashed up.

Both make a sound and both are written in the captions, and with SUBTITLES off
the mark, the message and the sound are still there. The server names what was
pinged and only ever passes on one of the eight lines, so neither can be made to
say anything else. A ping every 1.6 seconds, and ten seconds between two messages.
Until then the wheel opens with its lines dimmed and says NEXT LINE IN 7 SECONDS;
keep holding, and it is ready the moment the count is through. What each is called,
and all the numbers, are in `CalloutConfig`.

The ten seconds are Roblox's, and so are the missing exclamation marks: ready-made
words that players send each other must not look like chat (its "Preset system
guidelines"). The server also asks Roblox's text filter about each line, once for each
player. When the filter does not answer within three seconds, or takes a word out, nothing is said, the
player reads NOT SENT. TRY AGAIN IN A MOMENT or ROBLOX DOES NOT ALLOW THIS LINE, and
the next line is ready at once.

**And some of it nobody has to press.** Survivors speak up by themselves: when something has
them, when they are on their last life, to say thanks for a rescue, a medkit or a gift, when
a special comes into sight, before a wall of them, when they are hurt, lost or out of ammo.
Two or three lines a minute at most, and none for ten seconds after you have used the wheel.
SURVIVOR CALLOUTS in SETTINGS turns them off.

## What the prompt says

The same words on all three platforms, with PRESS or HOLD beside the key on a
keyboard and a controller, and TAP TO or HOLD TO under a thumb.

| | Says |
|---|---|
| Something to take | TAKE and its real name. With that slot full, a second line says what goes on the floor for it: DROPS YOUR M4A1 |
| A boss's book | TAKE EMBER BOOK. It goes on the weapon in your hands, and with an item in them the second line says TAKE OUT A WEAPON FIRST |
| Something to work | what pressing does: POWER UP, SWITCH ON, TYPE THE CODE AT, SET THE SWITCHES AT, FIX THE WIRES AT, GO THROUGH, READ, PUT IN, CONNECT |
| A Campaign light tower's box, without its fuse | NEEDS A FUSE and where it is, with nothing to press |
| A doorway, with boards on you, in Classic | NAIL BOARDS UP, and how many you have left. Where none may be nailed up, the reason instead |
| Boards that are up already | MEND them while a plank is missing and you have boards, else TAKE DOWN, from either side |
| While a hold runs | what is happening and the seconds left: REVIVING NICK · 3 |
| A medkit on yourself | HEALING YOURSELF · 4, with no key, because it goes on by itself |
| A friend with less than 70 health, or a fall against them, and a medkit on you | HEAL NICK |
| A friend who has none of what is in your hand (a medkit or defibrillator, pills, a bomb) | GIVE PAIN PILLS TO NICK, one press. Only with the crosshair on them. They read NICK GAVE YOU PAIN PILLS |
| While a claw holds a revive up | the same, with the bar standing still in red for half a second. Let go, and what you had is kept for 4 seconds |
| A friend an infected has hold of | SHOVE NICK FREE, with the shove's key. Under a thumb a tap on it is the shove. Only from where a shove would reach them |

If somebody is already helping the friend you are holding USE on, a line says so:
NICK IS ALREADY BEING HELPED.

With an infected holding YOU and nobody on the team left standing, SHOVE tapped fast (six
times in four seconds) tears you free for 25 health, and then not again for 90 seconds.
Whoever plays the round alone pays 15 health for it and can do it again after 12 seconds.

## Tips, and HOW TO PLAY

The game says how a thing is done when it is the thing to do, and only to somebody
who has not done it: SHOVE THEM BACK with two of them on you, RELOAD with the gun
nearly empty, HELP BEN UP with Ben on the floor. The key, the button or the pad's own
picture beside the words is the one the verb is on at that moment, moved or not. On a
touch screen the button itself glows as well.

A tip goes with a tick when you do it, and what you have done once is never mentioned
again, on any device you play on. So somebody who knows the game sees next to none.
Under a thumb a tap on the card puts it away for good. **SETTINGS, GAMEPLAY, TIPS**
switches them off.

**HOW TO PLAY**, on the pause page and in SETTINGS under GAMEPLAY, has what there is
to do and every button on what you are holding. SHOW TIPS AGAIN on it starts all of
them over.

## Three deaths and your round is over

A survivor gets **three deaths per round**. The first two are recoverable — a
teammate's defibrillator, a rescue closet, or the breather's own respawn. The
third ends your round: no defib, no closet, no breather, and the prompt to
defibrillate you stops being offered so nobody spends one finding that out.

The death card counts down to it, so nobody discovers their last life by
spending it. Being out is **not** the same as leaving: you keep your body, you
keep your score, you spectate the team, and the next round starts you at full
health with a clean ledger.

Together with the incap ledger — a third down kills you — that is nine falls
before the game stops handing you another one.

`GameConfig.Survivor.DeathsPerRound`.

## When you die you watch the team

Dying used to unlock the camera and leave it pointed at your own body, so a
player killed early spent the rest of a fifteen-minute round looking at the
spot they died in while the fight walked away from them.

Now it follows a teammate. **Fire cycles forward, Aim cycles back** — the same
two buttons on all three platforms, chosen because both already exist everywhere
and neither means anything while you are dead. A card under the round clock names
who you are watching and which button changes it. On a phone the pad's FIRE and
AIM turn into a forward and a back arrow while you watch, the buttons that need a
body are put away, and the card says to tap the arrows.

It is a camera choice and nothing else: no remote, no server state, no
permission. Everyone's character is already replicated to everyone, so the worst
failure available is looking at the wrong person.

With a mouse, Aim is a short right click. Hold the right button down and it looks
round instead, as it does behind a turret.

## Connecting the fuse

Campaign's first light tower has a board of wires behind its fuse
(docs/CAMPAIGN.md, *Connect the fuse*). A tap or a **left click** turns a tile a
quarter, and a **right click** turns it back. On a controller the left stick or the
D-pad goes from tile to tile, **A** turns and **X** turns back. B, Backspace and
CLOSE leave it, as they leave any panel, and what you turned stays turned.

## The trigger uses what is in your hands

With a **medkit or pills** selected, the fire button uses them on yourself — the
same button, on all three platforms. `H` still works, and so does pressing the
slot key a second time; they were the only two ways before, and a player who knew
neither reasonably concluded the game would not let them heal.

The heal runs on its own timer with a bar (HEALING YOURSELF · 4), so a click
starts it and holding the button down is harmless, and clicking again does nothing. Your
gun goes down and your hands do it: they open the kit, wind a bandage round your arm and
press it down, for as long as it really takes, twice as quick on adrenaline. A shot, a
reload or another weapon ends it and the gun is back at once; a shove does not, and the
hands go on where they were. A teammate sees you go down on one knee with the kit open beside
you, or bend over your arm if you keep walking. It is gated on the slot rather
than on what you are carrying: pull the trigger with a **throwable** out and
nothing is spent.

## Touch

**The prompt is the button.** When something is usable, the prompt in the middle
of the screen becomes a panel you tap — "TAP TO TAKE UMP-45", "HOLD TO REVIVE
NICK". Press and hold for anything with a bar; a plain tap for everything else.
There is a button in the pad for it as well, and that one says what it would do:
REVIVE, TAKE, PULL UP, READ, OPEN. The prompt is where a thumb
actually goes, because it is what the eye is already reading. A tablet has room for
PING as well, over that button and always up, so the very thing it would pick up can be
pointed out first; a phone has one button that is either. It is a thumb tall,
no wider than its words, and never within 12 pixels of another button, so a thumb
meant for the pad cannot pick a gun up. A name too long for a small phone is set
smaller rather than cut.

**A button is pressed by a finger that comes down on it**, or beside it by no more
than half the gap to the next one, so a near miss still counts. Not beside an
ability's: a stray tap there costs minutes. A finger that slides over a button on the
way somewhere else does nothing: not a thumb turning the view, and not one on its way
from PING to a message on the wheel.

**JUMP is beside FIRE, and does what Roblox's own button does.** Hold it and you go
on jumping. Tap it up to 0.15 seconds before your feet land and it still counts. It
works in water and on a ladder, it gets you out of a turret (a line at the foot of the screen
says so while you sit in one, but for a thumb, whose JUMP says GET OUT), and it never jumps off
nothing. Roblox's own is taken off the screen: it draws in the corner where the pad
is, and the two fought for the same thumb. CROUCH is right over JUMP, and is SLIDE
while you run.

**A thumb on FIRE can turn you.** Slide the one that is on FIRE, JUMP or CROUCH and
the view turns as it does for a thumb anywhere else, at your LOOK and AIM
SENSITIVITY. The first 6 points of it count for nothing, so a tap on the trigger does
not nudge your aim.

**The view is a little slower over a zombie.** On a touch screen and on a controller a turn
is a third slower while the crosshair is on a living zombie you can see, up to 90 studs away
and within 2.5 degrees. It never turns the view by itself: take your thumb off and it stands
still, whatever walks past. Not in EVERY MAN FOR THEMSELVES, not behind a turret, and not with
your eye at a scope. AIM HELP, in SETTINGS under CONTROLS, turns it off.

**A phone buzzes as you shoot**, and so does a controller: a tick for a pistol, a punch for a
pump gun, a thump for a kill, and a hard one when a bomb, a Tank or a Charger lands on you or
close by. Never more than ten a second, never with a screen open. VIBRATION, in the same
place, turns it off, and REDUCE MOTION does too. An iPad has no motor, so there it does
nothing and SETTINGS does not show the row.

**The hotbar is the other button.** Tap a slot to select it, tap it again to
spend a consumable. That goes on working, but nobody has to know it any more:

**With an item in your hands the big button is USE.** With a medkit or pills out, FIRE
is not there; in its place is a green button with the item itself on it that says USE.
With a bomb it is orange and says THROW. The word is always there, whatever BUTTON
NAMES says, and these are the only filled buttons on the pad. While a medkit runs the
button's edge fills round with the time and it says STOP: tap it and the kit is put
away. That costs you the time and never the kit. A tap within half a second of the
first is a double tap and stops nothing. At full health USE is dark, because it would do
nothing, and says so if you try.

**HEAL is for when you have a gun out.** It is green too, over the pad, with a picture
of what it would use. One tap does all of it; your gun stays the gun in your hands. It is there
at 75 health or less with a medkit, and at once after you have been down; at 60 or less
with pills and 45 or less with adrenaline, counting what you have borrowed. The medkit
goes first, as with H. It waits a third of a second before it comes and most of a second
before it goes, so it does not blink in a fight. With a full bag and full health it is
not there at all. A teammate's medkit is still held on them: that button says HELP.

**One word is one thing.** USE uses what you hold, HEAL heals you, THROW throws.
The button for doors, friends and things on the floor was called USE as well, and is
now called what it does.

**So is the ammo counter: tap it to swap your two guns.** It is right under FIRE
and JUMP, where the gun tiles are the far end of the row, and the tab on its left with
an arrow each way is there to say so. A finger that lands on it within 0.2 seconds of
either going down or up does nothing. On a small phone they are a few pixels apart,
and that close behind a shot or a jump it was meant for the button. There the top
edge of the counter is the pad's as well, for a thumb that comes down a little low.

**While you are in a round the pad is on the screen**, and so is the HUD. Whatever
else switches either of them off, they put themselves back at once. For a picture
without them, hide what is in them: the frame called Scaled in `FL_Touch` and in
`FL_Hud`.

**The buttons are pictures.** A thumb reads a shape at a glance; it does not
read CROUCH. Every pad button shows a picture built from the same plain shapes
as the rest of the interface (`UI/PadGlyph`), so there is nothing to upload and
nothing that can fail to load. The names in the table at the top are still the
buttons' names. A picture turns orange with its ring while the button is held. FIRE
and JUMP are the two a thumb goes to without looking, so they are larger, with a
heavier ring.

**In your first rounds the word is under the picture too**, because somebody has to
have seen a picture before to read it. Until level 10 they stay. Past it they are
there for one whole round, once, because the buttons moved in alpha66 and whoever
knew the old pad has to find JUMP as well. They go between two rounds, never in the
middle of a fight. BUTTON NAMES, in SETTINGS under CONTROLS on a touchscreen, keeps
the words for good (ON), or does without them from the start (OFF).

| Button | Picture | Changes when |
|---|---|---|
| FIRE | a cartridge | a knife with melee up; a grey cross with the defibrillator up; a forward arrow while you watch a teammate. With an item up it is not there: see the next |
| USE, THROW | the item itself | in FIRE's place with a medkit, pills, adrenaline or a throwable in your hands; STOP while a medkit runs, its edge filling; dark at full health |
| HEAL | the medkit, pills or adrenaline it would use | only while it would do something, with a gun or a knife out; STOP while the medkit runs |
| AIM | a scope | lit orange while aiming; a back arrow while you watch a teammate |
| RELOAD | a circular arrow | |
| SHOVE | an open palm | |
| MELEE | a knife | lit orange while the melee weapon is out |
| JUMP | an arrow up from a line, as on Roblox's own jump button | its word is GET OUT while you sit in a turret |
| CROUCH | somebody on one knee | lit while crouched; SLIDE, somebody sliding along the floor, while a press would be a slide, and lit until the slide is over |
| REVIVE, TAKE, OPEN ... | a hand with a finger up | its word is what a press would do, and is always there; it comes and goes with the prompt; on a phone it is PING the rest of the time, and stays PING under a thumb that is on it |
| PING | a map pin | a tablet's own button, always up |
| ABILITY 1 / 2 | the ability's own picture | dark with the seconds left over it while on its cooldown; lit while you pick a spot; only there with an ability in the slot |
| SPECIAL | a fan of jets | only while a walrus, in the place of the ability that made you one |

FIRE's picture follows the slot because the trigger spends what is in your hand
(see above): the button says what a press will do before you press it. The one
item the trigger cannot spend is the defibrillator. It rides the health slot,
but a defib is used *on* somebody, with REVIVE on their body, so FIRE keeps the
cross and greys it rather than promise a heal.

A grey button is one a press would do nothing on: an ability on its clock, FIRE
with a defibrillator, and for somebody who cannot use them most of the others. On
the floor FIRE, AIM, RELOAD and PING stay lit; hanging from a ledge or held by an
infected, PING alone. In a turret AIM, RELOAD, SHOVE and CROUCH go grey, FIRE is its
trigger and JUMP the way out. A walrus has no use for FIRE and SHOVE: SPECIAL is its
fire. The fill darkens with it, so the grey picture still reads against a bright sky.

**An ability's button is all there is of it on touch.** A keyboard or a controller
has a card in the corner for each ability; under a thumb the button says all of
it: which one, whether it is ready, and how many seconds are left. Both read the
same clock (`AbilityController:getReadout`), so a tablet that has a controller
paired to it swaps one for the other and the number carries on. Pressed too
early, the HUD's warning line says "STILL COOLING DOWN."

MELEE switches to the melee weapon and back rather than swinging it, so it stays
lit while the melee weapon is out, like AIM while aiming. That is also what
tells it apart from FIRE, which shows the same knife then.

Placing an ability takes two taps on its button: one to start picking a spot,
which lights it, and one to put it there. While you pick, a bar under the
crosshair says so, in the place of the prompt, and the **X** at its left end is
the way out. A revive you are holding goes on through all of that: it keeps the
prompt, and the bar is right under it on a tablet and waits for it on a phone.
FIND ANOTHER SERVER, under a late joiner's spectate card, keeps its words: it is a
sentence, not a verb. A verb with no drawing shows its word instead, and so does
every button if `UITheme.PadIcon` is missing.

Where every button is, on which screen, is `UI/TouchLayout`'s `Pad`, because the
prompt, the kill feed and the cards under the clock all keep off it;
`scripts/touch_hud.py` checks that they do on every phone and tablet it knows, and
draws them all with `--sheet`.

The colours and the picture's size are `UITheme.PadIcon`. The shapes are data in
`PadGlyph.lua`; `scripts/pad_glyph_previz.py` draws every one at phone and
desktop size, idle, held and greyed, and is the way to look at a change before
it ships. An uploaded image can stand in for any one of them through
`UITheme.PadIcon.Images`, and none is needed.

## Controller

Fifteen buttons, and every one has its verb:

- **RT** fires and **LT** aims. **X** is use, revive and pick up. **Y** is reload.
  **A** is jump, **B** is crouch.
- **RB** is the next weapon, **LB** the one before. See "Two guns" above. The melee
  weapon is one of the three, so it needs no button of its own: LB from your primary,
  RB from your secondary, and RT swings it.
- **R3**, the right stick's own click, shoves. It is the panic button, and this is
  the one place for it that costs the aiming thumb nothing. **L3** sprints.
- The **D-pad** is items and your voice: ► throwable, ▼ health, ▲ pills, and ◄ pings.
  Held, ◄ opens the message wheel, and the right stick chooses.
- **Notes** are on the view button too: **hold View, then press D-pad ▲.** LB and
  RB turn the pages and B puts them away.
- **Abilities** are on the view button: **hold View, then press X or Y.**
  Every other button on the pad is spoken for and Start belongs to Roblox, so the
  pause menu was the only thing that could afford to share — a tap still opens
  it, and a hold opens the ability layer instead. For a walrus the same button is
  SPECIAL.
- Every menu takes the stick, A and B, and LB and RB for its tabs.

On a PlayStation controller the screen says L1, R1, L2 and R2 where this page says LB,
RB, LT and RT.

**If you had changed a button before LB and RB went round the weapons**, you keep it
unless it is one that another verb has now. Then your verb goes back to the button it
ships with, because one press may not do two things. SETTINGS, CONTROLS says which
button each verb is on.

Nothing draws a keyboard glyph on a controller. If you see a letter on a prompt
that is not a face button, that is a bug — report it with the screen it was on.

## What to look for when testing

| | Check |
|---|---|
| **Computer** | Does one flick of the wheel swap your guns once, and never with a menu open or right after a shove? Does Y come back to the weapon you had? Swap to the shotgun and click at once: does it fire as it comes up, once? Does it ever fire when you had thought better of it? |
| **Touch** | Is JUMP the first button you find? Held, does it go on jumping, and does a tap just before you land still count? Does the view turn, at the speed it always does, while the thumb that slides is on FIRE? In your first rounds, does every button have its word? Can you revive a downed teammate? Take a medkit and use it, and have your rifle back after? Does a tap on the ammo counter swap your guns? Place and confirm an ability? Does every pad button read without its word? Do the seconds on an ability's button count down to a bright picture? Can a thumb on the pad ever set the prompt off? On the floor, is what works still lit and the rest grey? Dead, do FIRE and AIM show arrows that change who you watch? |
| **Controller** | Do RB and LB go round your weapons one step for every press, however fast? Does R3 shove? Does D-pad ◄ mark a thing, and held, does the right stick choose from the wheel? In the shop, do LB and RB go through the categories and leave your weapon alone? Does every prompt name a face button rather than a letter? Can you reach every menu without touching a mouse? |
| **Tablet** | Does the JUMP button work? This is the one open report on the list — see docs/BACKLOG.md #1. |
| **Touch and controller** | With AIM HELP on and off: does the view stop sliding past a running zombie, and does it ever feel like glue? On a phone or a controller: is the buzz of a pistol, a rifle and a pump gun three different things, does a long burst stay a rattle and not a hum, and is it ever too much? On an iPad, is there no VIBRATION row? |
| **All three** | Does a tip ever tell you something you had just done, or come back once it had its tick? Does it name the button that verb is really on, after you have moved it in SETTINGS as well? |
| **All three** | Does the round-timer area of the screen ever stack two cards on one another? Does a tap on ping mark the thing for the other player, with the right name? Does holding it open the wheel, does the view hold still meanwhile, and does the other player see and hear the line? |
