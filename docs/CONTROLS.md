# Controls, on all three platforms

Generated from `InputController`'s own keymap. If this table and the game
disagree, the game is right and this file is stale — regenerate it rather than
editing it by hand.

| Action | Keyboard | Controller | Touch |
|---|---|---|---|
| Fire | Left mouse | RT | FIRE button |
| Aim | Right mouse | LT | AIM button |
| Reload | R | Y | RELOAD button |
| Shove | Middle mouse | RB | PUSH button |
| Melee weapon | V | LB | MELEE button |
| Sprint | Shift | L3 | *always on* |
| Jump | Space | A | JUMP button |
| Crouch | Ctrl / C | B | CROUCH button |
| Use / revive / pick up | E | X | USE button |
| Use the held item | H, or **fire** | **Fire** (RT) | **FIRE button** |
| Throw | G, or **fire** | **Fire** (RT), or D-pad ► twice | **FIRE button**, or the tile twice |
| Swap weapon | Mouse wheel | D-pad ◄ | tap the ammo counter |
| Last weapon | Y | — | — |
| Primary | 1 | — | hotbar tile |
| Secondary | 2 | — | hotbar tile |
| Throwable | 3 | D-pad ► | hotbar tile |
| Health item | 4 | D-pad ▼ | hotbar tile |
| Pills | 5 | D-pad ▲ | hotbar tile |
| Ability 1 / 2 | Z / X | hold View, then X / Y | the ability's own button |
| Special (as a walrus) | F | View | SPECIAL button |
| Ping | tap Q | tap R3 | PING button; on a phone it is the USE button, when there is nothing to use |
| Say something | hold Q | hold R3 | hold PING |
| Backpack | B | pause menu | pause menu |
| Requisitions | T | pause menu | pause menu |

**On the dashes that are not gaps.** Touch has no sprint button because
touch *always* sprints — the pad is eight buttons wide on a five-inch screen and
a ninth for something a player wants on permanently is a button that is always
held. The five slot rows have no pad or touch button of their own because the
hotbar is already on screen saying what is in each slot: on touch its tiles are
the tap targets, and a controller reaches the three that matter on the D-pad.
One tap selects; a second tap on a consumable uses it, the same press-again rule
the D-pad follows. Last weapon is the keyboard's alone because the other two
already have it between them: their swap also goes back to the gun from anything
else, and their melee button puts the melee weapon away again.

## Two guns, and getting back to one

**One flick of the mouse wheel is one swap**, whichever way it turns and however
many notches it sends. It is the same verb as the D-pad's ◄ and the ammo counter
on a touchscreen: the other gun; or, with an item or the melee weapon out, the
gun you had before it. Where the wheel already has a job it keeps it: scrolling a
menu, and moving the camera while you are behind a turret or dead and watching a
teammate. And a shove is not a swap: SHOVE is a press of the same wheel, and
pressing one often turns it, so a flick does nothing with a shove right behind it
(0.08 seconds) or in the 0.4 seconds after one.

**Y is the weapon before this one**, the melee weapon included, and Y again comes
back. With an item out it is the weapon you put away for it. Items themselves are
never remembered, so it cannot hand you a slot that a bomb left empty. Whichever
key brought the melee weapon out, V puts it away for what you drew it over.
SETTINGS has Y under CONTROLS, as LAST WEAPON, if you want another key.

**Using an item gives you back what you were holding.** Throw the bomb, take the
pills, finish the medkit, and the rifle is in your hands again if it was before.
It used to be the pistol every time, and on a controller or a phone, where an
item has to be selected before it can be used, that was after every item.

## Hold to reload

HOLD TO RELOAD, in SETTINGS under CONTROLS, is off until you turn it on. With it
on, the reload button does nothing until it has been down for 0.3 seconds, on all
three. It is there for a thumb most of all: RELOAD is beside FIRE, and a stray tap
in a fight costs a whole reload. A press that was too short says HOLD TO RELOAD on
the ammo counter. Once a reload has started you can let go, and pulling the
trigger on an empty gun still reloads at once. Swapping guns with the button still
down reloads neither of them.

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
they were looking.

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

**Held for a fifth of a second it is the message wheel**: HELP!, LET'S GO!, AMMO
HERE!, THANKS!, RELOADING!, WAIT!, I NEED HEALING!, YES! Move the mouse, slide the
thumb or push the right stick toward one and let go to say it; let go in the
middle to say nothing. Where there is a cursor, behind a turret or dead and
watching, take it to the line. The mouse and the stick do not turn you while it is
open, and you can still walk and shoot. The others see the line over your head for
three seconds, or on the ring when you are off their screen. A slow tap is still a
tap: let go within 0.35 seconds and it was a ping, though the wheel has flashed up.

Both make a sound and both are written in the captions, and with SUBTITLES off
the mark, the message and the sound are still there. The server names what was
pinged and only ever passes on one of the eight lines, so neither can be made to
say anything else. One every 1.6 seconds, and at most five messages in fifteen.
What each is called, and all the numbers, are in `CalloutConfig`.

## What the prompt says

The same words on all three platforms, with PRESS or HOLD beside the key on a
keyboard and a controller, and TAP TO or HOLD TO under a thumb.

| | Says |
|---|---|
| Something to take | TAKE and its real name. With that slot full, a second line says what goes on the floor for it: DROPS YOUR M4A1 |
| A boss's book | TAKE EMBER BOOK. It goes on the weapon in your hands, and with an item in them the second line says TAKE OUT A WEAPON FIRST |
| Something to work | what pressing does: POWER UP, SWITCH ON, UNLOCK, SET THE SWITCHES AT, GO THROUGH, READ, FIT, REWIRE |
| While a hold runs | what is happening and the seconds left: REVIVING NICK · 3 |
| A medkit on yourself | HEALING YOURSELF · 4, with no key, because it goes on by itself |
| A friend an infected has hold of | SHOVE NICK FREE, with the shove's key. Under a thumb a tap on it is the shove. Only from where a shove would reach them |

If somebody is already helping the friend you are holding USE on, a line says so:
NICK IS ALREADY BEING HELPED.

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
player killed early spent the rest of a seventeen-minute round looking at the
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

## The trigger uses what is in your hands

With a **medkit or pills** selected, the fire button uses them on yourself — the
same button, on all three platforms. `H` still works, and so does pressing the
slot key a second time; they were the only two ways before, and a player who knew
neither reasonably concluded the game would not let them heal.

The heal runs on its own timer with a bar (HEALING YOURSELF · 4), so a click
starts it and holding the button down is harmless. It is gated on the slot rather
than on what you are carrying: pull the trigger with a **throwable** out and
nothing is spent.

## Touch

**The prompt is the button.** When something is usable, the prompt in the middle
of the screen becomes a panel you tap — "TAP TO TAKE UMP-45", "HOLD TO REVIVE
NICK". Press and hold for anything with a bar; a plain tap for everything else.
The corner USE button still works and is still there; the prompt is where a thumb
actually goes, because it is what the eye is already reading. A tablet has room for
PING as well, over USE and always up, so the very thing USE would pick up can be
pointed out first; a phone has one button that is either. It is a thumb tall,
no wider than its words, and never within 12 pixels of another button, so a thumb
meant for JUMP cannot pick a gun up. A name too long for a small phone is set
smaller rather than cut.

**A button is pressed by a finger that comes down on it.** One that slides over it
on the way somewhere else does nothing: not a thumb turning the view, and not one
choosing from the message wheel, which stands beside PUSH, CROUCH and USE.

**The hotbar is the other button.** Tap a slot to select it, tap it again to
spend a consumable. That is how a phone player takes a medkit or pills — there
is no separate USE-ITEM button and there does not need to be one.

**So is the ammo counter: tap it to swap your two guns.** It is right under FIRE,
where the gun tiles are the far end of the row, and the tab on its left with an
arrow each way is there to say so. A finger that lands on it within 0.2 seconds of
FIRE going down or up does nothing. On a small phone the two are a few pixels
apart, and that close behind a shot or a burst it was meant for the trigger.

Roblox's own jump button is suppressed and replaced, because it draws in the
bottom-right corner where the pad already lives and the two fought for the same
thumb.

**The buttons are pictures.** A thumb reads a shape at a glance; it does not
read CROUCH. Every pad button shows a picture built from the same plain shapes
as the rest of the interface (`UI/PadGlyph`), so there is nothing to upload and
nothing that can fail to load. The names in the table at the top are still the
buttons' names. A picture turns orange with its ring while the button is held.

| Button | Picture | Changes when |
|---|---|---|
| FIRE | a cartridge | a knife with melee up, a lob arc with a throwable up, a cross with the medkit up, a capsule with pills or adrenaline up; a grey cross with the defibrillator up; a forward arrow while you watch a teammate |
| AIM | a scope | lit orange while aiming; a back arrow while you watch a teammate |
| RELOAD | a circular arrow | |
| PUSH | an open palm | |
| MELEE | a knife | lit orange while the melee weapon is out |
| JUMP | two chevrons up, on the orange-filled button | |
| CROUCH | a chevron down onto a line | lit while crouched |
| USE | a hand with a finger up | comes and goes with the prompt; on a phone it is PING the rest of the time, and stays PING under a thumb that is on it |
| PING | a map pin | a tablet's own button, always up |
| ABILITY 1 / 2 | the ability's own picture | dark with the seconds left over it while on its cooldown; lit while you pick a spot; only there with an ability in the slot |
| SPECIAL | a fan of jets | only while a walrus, in the place of the ability that made you one |

FIRE's picture follows the slot because the trigger spends what is in your hand
(see above): the button says what a press will do before you press it. The one
item the trigger cannot spend is the defibrillator. It rides the health slot,
but a defib is used *on* somebody, with USE on their body, so FIRE keeps the
cross and greys it rather than promise a heal.

A grey button is one a press would do nothing on yet: an ability on its clock,
or FIRE with a defibrillator. Its fill darkens with it, so the grey picture
still reads against a bright sky.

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

The layout is Left 4 Dead 2's, not Roblox's default:

- **X** is use, revive and pick up. **Y** is reload. A is jump, B is crouch.
- **LB** swings the melee weapon, **RB** shoves.
- The **D-pad** is items, in L4D2's order rather than the 1-5 order: ► throwable,
  ▼ health, ▲ pills, ◄ swaps between primary and secondary.
- **Abilities** are on the view button: **hold View, then press a face button.**
  Every other button on the pad is spoken for and Start belongs to Roblox, so the
  pause menu was the only thing that could afford to share — a tap still opens
  it, and a hold opens the ability layer instead.
- **R3**, the right stick's own click, pings; held, it opens the message wheel and
  the same stick chooses.
- Every menu takes the stick and A/B.

Nothing draws a keyboard glyph on a controller. If you see a letter on a prompt
that is not a face button, that is a bug — report it with the screen it was on.

## What to look for when testing

| | Check |
|---|---|
| **Computer** | Does one flick of the wheel swap your guns once, and never with a menu open or right after a shove? Does Y come back to the weapon you had? |
| **Touch** | Can you revive a downed teammate? Take a medkit and use it, and have your rifle back after? Does a tap on the ammo counter swap your guns? Place and confirm an ability? Does every pad button read without its word? Do the seconds on an ability's button count down to a bright picture? Can a thumb on JUMP ever set the prompt off? Dead, do FIRE and AIM show arrows that change who you watch? |
| **Controller** | Does every prompt name a face button rather than a letter? Can you reach every menu without touching a mouse? |
| **Tablet** | Does the JUMP button work? This is the one open report on the list — see docs/BACKLOG.md #1. |
| **All three** | Does the round-timer area of the screen ever stack two cards on one another? Does a tap on ping mark the thing for the other player, with the right name? Does holding it open the wheel, does the view hold still meanwhile, and does the other player see and hear the line? |
