# The look

Everything about how this game reads is in `UITheme` and nothing is a literal in
a controller. This is the map of which number does what, and why the ones that
look arbitrary are not.

## The palette is three colours

Near-black, an off-white, and one orange. That is the whole system.

| | |
|---|---|
| **Background / Panel** | warm near-black. Not pure black — `#000` is a hole punched in an OLED panel and it makes the orange beside it look radioactive |
| **TextPrimary** | off-white, never `#fff` |
| **Accent** | the orange. Objective lines, prompts, wave calls — anything meant to be read before the player thinks |

Red is the one colour that means *something is wrong*, which is exactly why it
works. It is spent on health, danger and the damage vignette and nowhere else.

The single deliberate exception is `SurvivorColors`: telling four teammates apart
through a wall is a **function**, not decoration, and four shades of orange
cannot do it. They stay distinguishable but are all pulled warm. To somebody who
does not see red and green apart that is not enough, so the PLAYER COLORS
setting has a second set, `SurvivorColorsBlind`, with a teal and a violet in it.
Those two are the only cold colours in the game, and nobody sees them who did not
ask.

One texture tint, not a palette colour: `UITheme.Outbreak.DriedBlood`, used only
for the poster's claw grooves and the vote's QUARANTINE stamp. It is never on a
number, a pressable or anything that changes, so red still means only that
something is wrong.

## The dread layer

Two full-screen effects under and over everything, for the whole session. Neither
says anything — that is the point. Every other layer in this game is a readout,
and a game that only ever draws information is a game played in a clean
rectangle.

Full-screen means the glass. On a phone with a notch both run on past the safe
area that everything readable keeps to (`SafeArea.bleed`): a darkness at the
edges that stops 47 points short of the edge is a line down the picture.

### The edges

A black vignette that is always there and **breathes** on an eighteen-second
period. Slow enough that nobody consciously sees it move: a still frame reads as
a picture, a frame that is never quite still reads as a place.

This is not the vignette in `UITheme.Vignette` — that one is a readout, it
reddens as you get hurt and is honestly blank when you are fine. The consequence
nobody noticed for a long time is that a **healthy survivor played inside a
perfectly clean frame**. The dread edges draw *under* the red one, so at full
health you get only black edges and the red composites over a frame that already
had them.

The main menu does not get them, deliberately: it draws its own, stronger, tuned
against its own photograph and its own two text columns. Two vignettes over one
picture is a muddy corner and a number nobody can tune.

### The haze

Two full-screen gradients at angles that share no common factor, re-randomised
fourteen times a second. Where they cross they interfere, and the frame develops
a slow uneven cast that keeps moving — light through dirty glass.

**It is not film grain and is deliberately not called that.** A `UIGradient`
interpolates smoothly between at most twenty stops, so the finest thing it can
draw is soft banding tens of pixels across, not speckle.

> **Want real grain?** Upload a seamless noise tile and put its id in
> `UITheme.Dread.HazeImage`. The layers become that tile, repeated at
> `HazeTileSize` and jerked to a new offset on the same clock — per-pixel
> speckle, no code change. It is empty by default because an image that fails to
> load is a broken square over somebody's HUD, and an atmosphere layer must never
> be able to do that.

The haze draws **over** everything including the menu, because it is grime on the
glass the whole game is seen through and a menu exempt from it reads as a
different, cleaner screen. At 4.5% black it costs nothing legible even over body
text. Above the fade, so a transition to black keeps its texture at the one
moment there is nothing else to look at; below the splash, so the boot logo is
the one image not seen through dirt.

**Turning it down:** `EdgeStrength` and `HazeTransparency` are the two numbers.
Bigger transparency = fainter. Phones and tablets get `MobileScale` of the edge
strength. It is over 1 because these bands are the only edges they have: the four
in `UI/OverlayController` and the second haze layer are left off there, which saves
more than two full screens of blending in every frame.

## The loading screen

A torch finds the studio's picture in the dark, a breaker goes home, and on the chime
all of it is lit; a tip and a bar stand at the foot while the menu's pictures and
sounds are fetched. It lasts as long as that takes, 4.5 seconds at the least and 12 at
the most, and any press ends it once the picture is lit.

| What | Where |
| --- | --- |
| The studio's picture, how long it lasts, on or off (`LOADING_SCREEN`) | `UI/SplashController` |
| The torch, the lamp and the dust | `UI/SplashLight` |
| The bar, the tip and the line that says how to skip | `UI/SplashFoot` |
| What is fetched | `UI/SplashLoad` |
| The tips' words, and tips on or off (`Enabled`) | `Shared/Config/TipConfig` |

- **The light lies over the picture and never behind it.** So it does not matter whether
  the picture has a clear ground or a black one. A white one would show as a white box.
- **A round soft light is two straight gradients**, one in a `CanvasGroup` with the other:
  a bell curve times a bell curve is round.
- **Never more than three changes of brightness within a second.** Count again after
  moving any of the times in `UI/SplashLight`.
- **Every tip has to be true.** Each says in `from` where; whoever changes that place
  reads the tip again.

## The main menu

A photograph, and everything that makes it this game's photograph is stacked on
top in `UITheme.Backdrop` rather than baked into the upload. A grade written into
an asset is a grade nobody can change without re-exporting.

| | |
|---|---|
| `Tint` | multiplied into the image. The only number here that is purely taste |
| `DimDark` / `DimBright` | a black sheet, and what the flicker actually drives: 0.20 to 0.48, the same 2.4 apart, so the middle is about half dark at the bulb's brightest |
| `TitleSafe*` | a black sheet down the left, 62% of the width: 90% black from the edge out to `TitleSafeHold` (28% of its own width, 0.17 of the screen), then clear by `TitleSafeFalloff` (60% of it, 0.372). At the bulb's brightest FADING averages 92% dark on 16:9, 86% on 4:3 and 88% on a 640x360 phone (84% on a 5:4 monitor); from 0.372 across the picture has only the dim over it |
| `VignetteExtent` | two side gradients (0.30), **measured against `COLUMN_X`** in `MainMenuController`; anything that moves the columns has to come back to this number. The top and bottom edges are the letterbox's |
| `MatteLip*` | the lips on the letterbox's bars: 36 px from 0.45 at the bar to clear |
| `PhotoDrop` | moves the photograph down if Studio shows the top bar covering the bulb (0 until then; 0.065 if it does) |
| `Overscan` / `Drift*` | the image is oversized and never stops moving |

The scrim is not decoration. `DimBright` is the *lightest* the backdrop is ever
allowed to be: about half black in the middle, where nothing is written, and
with the title-safe sheet about 98% black where the title starts and at least
85% black across FADING on 16:9, 4:3 and a phone, because the menu draws white
headline type straight over it. **A background that looks beautiful in isolation
and eats the word PLAY has failed.** Raise it and check the title, not the
picture.

### The flicker

One number from 0 to 1, built from three things that disagree: a slow breath, a
**stutter** every few seconds, and a rare **brown-out**. The stutter is the one
that reads as a failing bulb rather than a dimmer — real filaments do not fade,
they interrupt. It is one drop of 0.06 to 0.16 s, half of the time with a second a good second later. It never reaches zero, because a backdrop that goes fully black
reads as the game having crashed.

The title runs its own fixture on the same idea (`TitleFlicker`), so the word
LIGHT and the rule under it flicker together as one failing tube.

**Nothing in the menu changes brightness more than three times in any second**, the bulb, the word LIGHT and the photograph
on the sheet counted together (a change is one way, on or off; `fix_menu_light` and `fix_menu_lightsout` count them). LIGHT, a
stutter, a brown-out and the footfalls overhead are kept a second apart (`BulbFlicker.wait`, `MenuBackdrop:wait`), LIGHT's own
dip is one drop without a buzz in it (`TitleFlicker.new(true)`), and THE STREET, INVENTORY and the shop have it from the same
bulb. Lights on: a flick at 0.12, the bulb and LIGHT together at 0.55, LIGHT out at 1.21, LIGHT and the photograph on at 1.31.
Lights out at zero: one dip and down, and no dip when something has flickered in the second before (`MenuBackdrop:powerDown`).

### The letterbox

The menu is the first shot of a film (UI/MenuCinema). The bars fill margins the
layout already leaves empty. The top one is 0.13 of the height less 2 (115 at
900), where Roblox's buttons, the nameplate and the kicker live; the bottom one
runs from the nav row's band to the foot, 120 tall at every height. Lips on
their inner edges replace the old top and bottom vignettes, and thin gate marks
sit in the picture's corners on a desktop. The film grain draws over the
photograph and the bars and under every word, so a scratch can never cross a
line of text or a button: about one scratch at a time and a few specks a frame,
at 0.15 to 0.30 opacity, none under Reduce Motion. The photograph itself is the
user's own and is never edited, covered or replaced; only the grade round it
changed.

### Type

`UITheme.Face` is the cold open's type, built-in families only. Oswald Bold for
PLAY, countdowns and map names; Oswald Medium for the nav labels and buttons;
Roboto Condensed Regular for the kicker, credits and small print (Roboto
Condensed ships no Medium); its italic for blurbs; Special Elite for stamps.
FADING and LIGHT stay on `Font.Stencil`, the brand. LIGHT carries a halation, an
Accent UIStroke at 0.55 that MainMenuController's updateFlicker writes alongside
LIGHT's own transparency, so the glow flickers and browns out with the tube
instead of burning round an unlit word.

A `TextSize` is the height of a whole line, not of its letters: Oswald's capitals
stand 0.55 of it, Roboto Condensed's 0.60. A size taken off a design drawn in CSS
pixels has to be multiplied by 1.48 for Oswald and 1.17 for Roboto Condensed to
draw the same letters, and none can be over 100. So PLAY is 100 (80 on a phone),
the sheet's countdown 100 (72), its map name 80 (44) and a mode card's title 80
(44). Nothing on the menu is bigger than PLAY, and a label's box is always a few
pixels taller than the lines in it.

### Tonight's sheet and the mode cards

Paper on a wall, not panels: `Panel` at 0.06 (a card at 0.25) with the house grime, a 2
px edge and square corners. The edge says what state a thing is in, one step at a time:
`Border` at rest, `BorderBright` under a mouse, a pad or a thumb, `Accent` for the one
that is current. `AccentBright` is for what is lit: a title being looked at, the mast's
lamp, the last ten seconds. PARTY has both for as long as somebody's invitation waits
behind it. The party's row over PLAY is round, as people are: a colored plate with a
letter under each face, a green ring and tick for READY (`UITheme.Party`), the one green
in the menu. A mode with a photograph (`UITheme.ModeCard.Pictures`) has it dimmed until it
is looked at, its words a step brighter and a dark edge round every letter. A card that
lies down (a tablet's, a phone's) has it over the whole card, with the dark rising under
its name. An upright one (a computer's) has it over its words, never behind them: from
`left` to `right` of the picture across the card, running out into the card's own ground
behind the name, with its sky drawn out up to the top. One without draws what its rules come down to, out of the
configs: a tube for every wave, the two sides of the tape, the light towers wired to the
mast, one of four still standing. Under a card's name stands what the mode is, a
sentence to a line where there is room, on a computer and on a tablet; under that who
can play it and how long it takes, and neither says what the other does. A phone's card
has its name alone. The sheet has three faint claw marks in the one corner nothing is
written in and a strip of the case files' tape, and neither moves.

### The outside

The outbreak is outside the safe room, and mostly you hear it. About once a minute
while the menu's first page sits idle: groaning, somebody trying the door, the
horde a few streets away, glass, crying, a radio. Each is one row of
`AudioConfig.MenuOutside`, sound and caption together; on a desktop or tablet the
caption types into the subtitle line as the sound starts, and a phone hears it
alone. The first of every session, and one in eight after that, is something heavy
overhead: the bulb dips twice and a little dust falls from under the top bar. It is
quiet during the intro, on the mode page, under the vote or any panel, and from 14
seconds on the lobby clock. Nothing is ever painted on the photograph, a map's
picture or a vote backdrop.

### The shop

The menu is a photograph of a bulb. The shop is the room that bulb hangs in: a gun
counter at night, and it fills the screen as the menu and the vote do. The lamp is the
menu's own, all of it: the owner's photograph (`UITheme.Backdrop.Image`) in the same tint,
the same trouble holding steady (`UI/BulbFlicker`) and the same scratches on the film
(`UI/FilmGrain`). It is smaller here, so that socket and glass both hang over the gun, and
a little brighter, because nothing is written over it (`UITheme.Shop`). A new picture for
the menu changes the shop with it; measure `Backdrop.BulbAt` again then.

- **The gun under the lamp is the brightest thing.** Next the price on its tag, then BUY.
  The rack is dim, and the picked gun's place on it is lit.
- **Paper is what costs, a stamp is what is yours.** A tag you cannot pay yet is the same
  paper with the lamp far off; the one you save for is orange.
- **Shells are the numbers.** Brass both guns have, bright brass you would gain, a hollow
  ring you would lose. Told by light and shape, so red still only means something is wrong.
- **A gun with no model is its painted outline,** as a workshop paints one behind each tool.
- **Nothing in the rack is turned.** A `ScrollingFrame` does not cut off what is rotated.
  Only the counter's tag and stamp hang crooked.

### Text on the world

A line of HUD text with no plate behind it gets a dark edge, `Widgets.outlined(label)`:
the wave's number, the clock, the round's modifier, the countdown, a boss's name and
health, the kill feed, a prompt on a computer, the lines under YOU ARE DOWN. The greys and the orange were picked against a dark room, and in daylight, in
front of a pale stone wall, two of those lines could not be read at all. The crosshair's
ticks have the same edge, from `UITheme.Crosshair`. On a dark screen neither shows. The
edge fades with its text by itself, so a fade needs to touch `TextTransparency` only.

## Motion

Everything animates fast. A HUD element that takes 300ms to appear is one the
player has already stopped looking for. `UITheme.Motion` holds the whole scale
from `FastIn` (0.08) to `Cinematic` (0.9).

## Shape

What is played and pressed is round: the HUD, the boards of the mini games and every
panel. The bigger the thing, the rounder its corner, and the numbers are in one place,
`UITheme.Shape`, in reference pixels: 6 for a key cap or a chip, 8 for a row or a button
with a word on it, 12 for a tile, a card in a grid or a key of a keypad, 14 for a card
that stands on the HUD by itself, 22 for a panel or a board. `Widgets.round`, `edge` and
`glow` draw it.

- The line round a box is 1.5 px, half see-through while it is the resting grey and solid
  in any other colour, because then it is saying something.
- A bar, a pip, a dot and a wire have round ends. A fill is never narrower than it is tall
  (`Widgets.setFill`), or it would stick out of the round end of its bar; with nothing in
  the bar there is no fill.
- A colour down the side of a card is a short pill clear of the corners (`Widgets.stripe`).
  Under a panel's title is a line of light that is gone before it reaches either side.
- A corner does not clip what is in the box. A fill, a stripe or a picture that reaches one
  has a corner of its own or stands clear of it.
- A controller's outline has the corner of what it goes round, and its margin more
  (`GamepadFocus`).
- A board is drawn in the screen's own pixels (`UI/BoardPieces.lua`), so that its dots are
  round and its gaps equal. Nothing on one is turned but a needle and a knob, and those are
  made of discs: Roblox gives the side of a turned Frame no smooth edge.

The main menu's page, the mode cards, the map vote and the lobby clock stay cut square,
with their tape and brackets: they are paper on a wall, not something to press in a fight.

## Scale

`UITheme.Scale` owns the reference-pixel convention with a 0.75 floor on phones,
so two layers never disagree about how big a stud of interface is. See
`ScaleLayer`.

## The HUD's cards and bars

Everything drawn over the game is round, by its size (`UITheme.Shape`):

| | |
|---|---|
| `Piece`, 6 | a key cap, a ping's sign, the sign over a friend who is down |
| `Row`, 8 | a team card, the bonus card, a message and the wheel's plates, CLEARED |
| `Tile`, 12 | a hotbar tile, an ability, the prompt's plate, the card while you watch, SAVED |
| `Card`, 14 | the ammo panel, the walrus's |
| `Modal`, 22 | the infected side's picker, and the two brackets round LAST LIGHT, which are one round line faded out in the middle |

- **Two cards never touch.** A line is drawn outside its card, so two cards four apart
  showed one thick line between them. Tiles and team cards stand 6 apart: two thin lines
  and air.
- **A bar is `UI/RoundBar`.** A corner does not clip, so a fill cut to a share of its bar
  stands out of the bar's round end when it is short. RoundBar's is a dot until it is as
  long as the bar is tall, and never smaller than half that while there is anything in
  it: one point of health still shows. Two colours in one bar both start at the left with
  the longer one underneath, so there is no notch where they meet.
- **What a line of words does not need, it does not take.** A name gives the word beside
  it what that word needs and has the rest (`TeamPanel.fit`), so a long name is cut only
  when the two really do not fit. A dead player's name is struck out by a line as long
  as the name.
- **Edges line up.** The balance ends over the last digit of the reserve; an ammo panel's
  name, digits and warning end on one line; the reload runs along the panel's own foot
  from one round corner to the other.
- **Nothing to press got smaller.** What takes the tap is still the whole square of the
  tile, corners and half the gap beside it included.
- **YOUR BEST** stands under REACHED on the results poster, dim, and NEW BEST in orange and a size
  larger, with one stamp. A phone has no line to spare: YOUR BEST is left out there, and NEW BEST
  takes the place of the wave's name in REACHED (WAVE 9 OF 15 · NEW BEST), which keeps the line
  as long as it was.

The crosshair keeps its square ends: its ticks are a few pixels, and a round one would be
a blur in the middle of the screen.

## Item icons

Each hotbar tile is a picture of what is in the slot, and the picture is the item
itself: `UI/ItemIcon` puts a copy of the item's own model in a `ViewportFrame`.
The gun the shop spins, the medkit standing in the map. Change a model and its
tile changes with it. The one thing drawn twice is a pickup nobody has made a model
of: a tile is forty pixels high, so it has its own version of those (below).

**It keeps the model's own colours, materials and textures.** The wooden stock, the
first-aid case and the orange bottle are what say which thing it is. Most of the guns are
black, though, and a black gun on a black tile is a hole, so three things help it:

- **A plate**: a soft patch of lamplight behind the picture, brightest behind the gun
  and gone by the ammo count. On it a black gun is a clear dark shape. It is warm
  because bare steel is about as bright as the plate, and on a grey one a steel gun
  would disappear.
- **Light from the upper left**, set so the side of a gun facing you comes out at the
  part's true colour, its top a little brighter and its muzzle end darker.
- **A small lift** for a part that is nearly black and has no texture, so its faces
  are not all one black. Red, green and blue rise by the same amount, so the hue
  stays where it was.

The tile's state is said twice, on the picture and on the plate, because a tint
multiplies the picture's own colours and does nothing at all to a black gun:

| The tile | The picture | The plate |
|---|---|---|
| in your hands | its true colours | nearly solid |
| in your kit | a little dimmer | a step fainter |
| out of reach (downed: everything but the sidearm) | dimmer, and 40% see-through | nearly gone |
| an enchanted weapon | leans toward the enchantment's colour | leans further |
| just picked up | leans orange | solid orange for a third of a second, then fades |

Over a dark room a near-black gun stands 4.2:1 against its plate in your hands and
3.3:1 in your kit, where 3:1 is the usual bar for a graphic. With no plate the one in
your kit would be 1.1:1, which is not there at all. The table for steel, wood, a medkit
and a pill bottle sits with the numbers, in `UITheme.ItemIcon`. The border, fill and
underline ladder is unchanged.

**The orange flash means something landed in that slot**: an item it did not hold, or
rounds from an ammo crate or from the restock between waves. Drawing a weapon,
reloading and using a medkit do not flash. Your three weapon tiles flash once when you
spawn, because that is your kit arriving.

**A `ViewportFrame` does not draw everything.** It has no shadows, lights, particles,
beams, highlights or GUIs, so those are taken out of the copy. Neon and Glass draw at
their lowest quality, and there is no sky to reflect, so polished metal shows as its
plain colour. See-through parts and thin edges blend into the frame's own background
colour even though that background is not drawn, so it is kept the plate's colour.

**Muzzle to the right, the right way up.** A gun is seen from its right side, turned by
the same answer it is held by, in your hands and in everybody else's view of you. So a
picture that is the wrong way round means the gun is too, and one number puts all of it
right: `modelRotation` in `WeaponConfig`. The four Classic Tools are held by Roblox
itself, so their pictures, here and in the shop and the loadout, have a turn of their
own, `iconRotation`, which no hand reads. The dual pistols are laid out for the picture,
side by side with the second a little behind, so it reads as two.
`studio-scripts/IconSheet.lua` puts every picture on one screen and finds the number for
a gun that is the wrong way round; `docs/WEAPON_MODELS.md` says how.

**Where the model comes from.** A weapon: `ReplicatedStorage.Assets.Weapons`,
where the server publishes a prepared copy of any gun the client could not
otherwise read. A consumable: a supplied `Assets.Pickups` or `Assets.Throwables`
model, then a live pickup of the same item lying in the map, then the kit on your
own back, then a stand-in. The stand-in, the kit on your back and a pickup lying
outside the map itself (a drop, a Director pad's) are all swapped out the moment
the map's own pickup turns up, because each of them can still be the last map's
medkit just after a map vote. So a medkit's tile is that map's medkit.

**The stand-ins are the game's own pickups, drawn for this size.** The defibrillator
is the one everybody sees, because no map places one. `STAND_INS` in `UI/ItemIcon`
has the same shapes and colours as `Assets/PickupModels`, which builds the ones on
the floor, in fewer and bolder parts: 9 to 26 of them. The tile uses its own even
with the real one lying there. Change one, change the other.

The copy in a tile has its tags and pickup attributes taken off, so nothing in the
game mistakes a picture for something lying on the floor.

**An item with no model anywhere shows its name**, exactly as the tile did before
it had pictures. Today that means the LMGs, the launchers and the three specials
(Flamethrower, Tesla Rifle, FlintLock) until somebody supplies models for them,
because those classes have no grey-box.

**An empty slot shows what it is for, as a picture.** The touch pad's own sign for
the slot, small and dim in `TextDim` (`EmptySign`, `EmptySignSize`), with its key
in the corner as before: a cartridge for the two gun slots, a knife for melee, a lob
for a throwable, a cross for health and a capsule for pills, the same pictures
FIRE shows with each slot up. That sign is what tells a new player the slot exists
at all, the job the THROWABLE, HEALTH and PILLS labels used to do. Apart from an
item with no model, the bar carries no words, only pictures and numbers. The words
come back only if `UI/PadGlyph` has no drawing for a slot.

**It costs nothing per frame.** A picture is built when a slot's item changes and
at no other time: not on a shot, not on a reload, not on a selection. The plate is one
Frame whose gradient is set once. Nothing on the tile moves, so Reduce Motion has
nothing to change. Past `MaxParts` parts
(`MaxPartsHandheld` on a phone) the parts with the smallest faces are hidden,
which at forty pixels nobody can see, and then removed from the copy, so every
clone costs only what it draws. A phone also keeps fewer prepared weapons
(`CacheSizeHandheld`).

> **Want a drawn icon instead?** Put an image id in `UITheme.ItemIcon.Images`,
> keyed by item id. That tile shows the picture instead of the model, tinted the
> same way, and the id goes through `UI/ImageCheck` like every other image. It is
> empty by default and nothing needs it.

The touch pad's pictures are drawn, not rendered — see `docs/CONTROLS.md`. The
empty-slot signs are those same drawings.

---

## Light, drops and screens: what Roblox really draws

A lamp in the code is a guess until somebody has seen it in the game. These are measured: from forty pictures of the
Campaign's first film in a real round, taken on alpha 76, with every lamp's numbers known.

**A lamp on a surface** gives `1.75 × Brightness × (1 − x^1.96)^0.4 × its color × (0.07 + 0.93 × cos)`, where `x` is the
distance over its `Range` and `cos` how squarely the light falls. A white wall is white at a sum of 1.

| distance, of the Range | 10 % | 25 % | 50 % | 80 % | 95 % |
|---|---|---|---|---|---|
| what is left of it | 100 % | 97 % | 89 % | 66 % | 39 % |

So a lamp is nearly as bright halfway out as beside it, and then it stops. **The Range is the shape of a light and the
Brightness only how much of it there is.** Two lamps of 0.5 in one room are a white room already: what looks like a small
number is the right one, and a lamp that should stay in its corner needs a short Range, not a low Brightness.

**No lamp throws a shadow** in the owner's place, whatever its `Shadows` says (the sun does). Each one shines through walls,
through the couch, and through the house from the street. A lamp for the outside is turned down for the shots inside
(`Intro/Room`, `STREET` and `ROAD`), and what must stay dark behind a wall is out of its Range.

*One place does not fit.* The gunsmith's bench stands 4,000 studs up, and by this its SpotLight (2.4, Range 22) would burn the
mat out. In a real picture there is nothing of it to be seen: the sun alone lights the bench. Nobody knows why yet. The bench
looks right as it is, so its lamps are left alone (a phone only got the soft one in front, which the other screens always had), and
nothing about any other lamp is to be read off it.

**Metal is metal only as far as the sky is mirrored**, and an evening in this game has next to nothing to mirror.
`Lighting.EnvironmentSpecularScale` is how much of a metal Roblox makes of what is one; at 0 it is lit like wood. Gold was flat mustard
twice: as a coat that was all metal and polished (its picture for that was eight pixels wide, and may not have come through the import
either), and on Roblox's own `Metal` with a little `Reflectance`. The round lid of its can shone in that, and the flat side of a gun
did not. **So what has to shine has its shine in the picture.** A golden gun wears a picture of itself in gold (`Gold-1.glb`,
`GunPaint`): for every texel it is worked out what the gold would mirror there in a studio with a sky, two windows, two long lamps and
the dark under the horizon (`models/source/coats/make_coats.py`, `studio`). The deep brown beside the thin pale line is what makes gold
of a yellow, and now it is there in any light. The game's own lamps only put a glint on it. Where that file is not imported gold is the
plain metal as before, and for that `EnvironmentSpecularScale` still goes from 0.31 to 0.61 while a golden gun lies on the gunsmith's
bench (`UI/Gunsmith/Light`, `GILT`). The picture is a quarter metal and no more, so there it should hardly show.

**A drop that flies** (`ParticleOrientation.VelocityParallel`) lies with the **width** of its picture along its way. `Squash` over
0 makes a picture taller, so it pulls such a drop out *across* its flight: the rain of the first film fell as dashes. Under
0 it is a streak. (A drop that faces the camera is the other way round, and falls as it should: `EventController`'s rain.)

**A Beam is a flat shape with a hard edge.** Over a dark street a cone of light made of one is a sheet of paper.
`Shared/Util/SoftShaft` has two ways out of it. The street lamp of the first film and the searchlight of the escape have Roblox's own
puff of smoke on them (`mist`): a puff is nothing at its border, so neither is the light. The lamps of a light tower, which the server
builds and which are seen from afar, are several Beams one inside the other (`fill`). From near by that shows: the eight of the
searchlight were eight stripes in a real picture, with a grid across them where all eight went down by a shade in one place. And a Beam
with `Segments = 1` goes straight from its first point to its last: every other point of its `Transparency` is lost.

**A Highlight's fill is a coat of paint.** At 0.42 of a gray blue the helicopter far out was a gray cut-out, whatever it is painted with
underneath. Over the game's own helicopter the fill is the hull's own green now, and 0.28 (`CutsceneNight`, `SHEEN_DRAB`, `FAR_DRAB`).

**A `ViewportFrame` on a `SurfaceGui` in the Workspace is not drawn at all**: everything flat on that screen is there, and
nobody solid is. The gui has to lie in the `PlayerGui`, with `Adornee` set to the part (`Intro/Television`).

**A picture that has been asked for is not yet on the wall.** `PreloadAsync` brings the shapes, and does nothing with what a mesh
is painted with (`SurfaceAppearance`): Roblox fetches that when the mesh is first drawn, and for one to four seconds it is plain
white or beige. The house was, for all of the film's first picture, and the helicopter as it came over the roofs. So whatever a
film shows is drawn before it is seen: behind the menu in the lobby and behind the black (`IntroController`), and in the middle of
a round in a corner of the glass that lets all but a fiftieth through (`PaintAhead`).

**A `ScreenGui` that has never been drawn is 800 by 600**, on every screen, until the end of the first frame it is switched on in. A
screen that measures itself as it opens is laid out for that. Ask `SafeArea.usable`, which knows, and lay out again on
`SafeArea.changed`. A test bench that always answers right will never show it.

---

## Where the guards are

Two `scripts/audit.py` checks exist because of bugs in this area:

- **A cue that does not exist.** Every sound played by name must have a row in
  `AudioConfig`. A missing one warns once at startup and is then silent forever.
- **A picture that never arrives.** Not an audit check — it cannot be one,
  because whether an asset resolves is a fact about the client running it, not
  about the source. Every image id in the game goes through `UI/ImageCheck`,
  which validates its shape immediately, fetches it once, and warns **by name**
  when it fails. Its callers: the menu photograph, one card per map, the
  splash mark and the shop's pass images, plus the optional ones if they are
  ever set: the dread haze tile, and a hotbar or touch-pad picture.

  This exists because the menu backdrop was set to a **decal** id for a day.
  Uploading a picture makes two assets — the image, and a `Decal` that wraps it
  — and the id shown on a Creator Store page, an inventory tile and the toolbox
  is the *decal's*. An `ImageLabel` wants the one inside and draws nothing when
  handed the wrapper. Both ids are real and the same length; nothing about the
  config tells them apart. Insert the decal in Studio and read the id off its
  `Texture` property.

  The same check exists for **sound**, in `Audio/SoundCheck`, and audio needs it
  more rather than less. Roblox does print a line when a sound fails — which it
  does not for an image — but that line names a bare number, is invisible to
  script, and appears only in the console of the player it failed for. Audio is
  licensed per *place*, so an id uploaded under the wrong account is silent for
  everyone and plays perfectly in Studio for whoever uploaded it: the developer
  is the one person structurally guaranteed not to hear the problem. And
  `AudioConfig` ships deliberate blanks, so a missing cue reads as a row nobody
  has filled in yet rather than as a failure. Each id is fetched as a `Sound`: up to
  alpha63 the bare id went in, Roblox asked for the wrong kind of asset, and every
  join printed about 105 yellow `Asset type does not match requested type` and
  checked nothing. The sounds of a fight come first, four at a time, once the join's
  own downloads are through.

  Every one of these failures leaves behind something that looks like a design
  decision — a black menu, a blank map card, a boot glow over nothing — which is
  the whole reason the check has to exist. Nobody files a bug against a screen
  that looks intentional.
- **A tint that stops at the notch.** Not an audit check either:
  `scripts/screen_edges.py` lists every ScreenGui as decoration, a backdrop or
  words, and fails on a new one, on anything full-size that does not reach the
  edges of the glass, and on words that go past the notch with it. It exists
  because every vignette, haze, scrim and fade in the game ended 47 points short
  of both ends of an iPhone, and nothing drawn in a window on a desk could show
  it. `docs/UI_MOTION.md` says which call to make.
- **A sheet nobody sees.** On a touch screen a press is given to what lies on top,
  seen or not; a mouse goes through it. (That is our reading: Roblox does not write
  it down.) The shop opens in the dark, under a sheet that went clear and stayed, and
  on an iPad nothing in there could be tapped or scrolled, up to alpha74b. So a layer
  that has gone clear is `Visible = false`; a flourish has no layer of its own over the
  buttons (`UI/Confetti`); a clear frame over something that takes a press takes it too
  (`Active`: the shop's and the gunsmith's `Front`); and a button lies over the words
  beside it. No mouse shows any of this: try every new page with a finger, in Studio's
  device emulator at the least.
  Two boards of the light towers and generators had the same fault up to alpha79z: the wires of the fuse board and the
  arrows between the dials of ALIGN EVERY DIAL each hung in a clear sheet over what has to be pressed.
  The hand that shows how a board is worked hangs inside the button it points at (`BoardSigns.hand`, `on`), for the same
  reason: over it from outside, it took the very press it was asking for.
  `tests/rig/scenes/buttons_every.luau` fails on every button that something of its own screen lies over.
- **Every button answers.** Make it with `Widgets.button` and it goes dark under the finger and ticks by itself. A round
  or rotated piece drawn in a clear button is named `Plate`, or named with `Widgets.downOn`, or the dark is a square.
- **A property the class does not have.** Setting one throws, and inside a
  controller's `init()` the boot runner swallows it and reports one failed
  service among forty — the symptom is a layer of the interface that silently
  does not exist. This check exists because the dread layer set `Active` on a
  `ScreenGui`, which is a real property on `GuiObject` and not on that.
