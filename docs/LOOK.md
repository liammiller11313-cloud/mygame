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
cannot do it. They stay distinguishable but are all pulled warm.

## The dread layer

Two full-screen effects under and over everything, for the whole session. Neither
says anything — that is the point. Every other layer in this game is a readout,
and a game that only ever draws information is a game played in a clean
rectangle.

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
Bigger transparency = fainter. Phones get `MobileScale` of the edge strength — a
smaller screen held closer, with the least frame budget to spend on something
nobody is looking at.

## The main menu

A photograph, and everything that makes it this game's photograph is stacked on
top in `UITheme.Backdrop` rather than baked into the upload. A grade written into
an asset is a grade nobody can change without re-exporting.

| | |
|---|---|
| `Tint` | multiplied into the image. The only number here that is purely taste |
| `DimDark` / `DimBright` | a black sheet, and what the flicker actually drives |
| `VignetteExtent` | four edge gradients, **measured against `COLUMN_X`** in `MainMenuController` — anything that moves the columns has to come back to this number |
| `Overscan` / `Drift*` | the image is oversized and never stops moving |

The scrim is not decoration. `DimBright` is the *lightest* the backdrop is ever
allowed to be and it is still 60% black, because the menu draws white headline
type straight over it. **A background that looks beautiful in isolation and eats
the word PLAY has failed.** Raise it and check the title, not the picture.

### The flicker

One number from 0 to 1, built from three things that disagree: a slow breath, a
**stutter** every few seconds, and a rare **brown-out**. The stutter is the one
that reads as a failing bulb rather than a dimmer — real filaments do not fade,
they interrupt. It never reaches zero, because a backdrop that goes fully black
reads as the game having crashed.

The title runs its own fixture on the same idea (`TitleFlicker`), so the word
LIGHT and the rule under it flicker together as one failing tube.

## Motion

Everything animates fast. A HUD element that takes 300ms to appear is one the
player has already stopped looking for. `UITheme.Motion` holds the whole scale
from `FastIn` (0.08) to `Cinematic` (0.9).

## Scale

`UITheme.Scale` owns the reference-pixel convention with a 0.75 floor on phones,
so two layers never disagree about how big a stud of interface is. See
`ScaleLayer`.

## Item icons

Each hotbar tile is a picture of what is in the slot, and the picture is the item
itself: `UI/ItemIcon` puts a copy of the item's own model in a `ViewportFrame`.
The gun the shop spins, the medkit standing in the map. Change a model and its
tile changes with it; there is no second picture to keep in step.

**Every model is repainted in one light grey.** Each part keeps its own
brightness, squeezed up into `LumaFloor`..1, and textures, decals and surface
maps go. That is not taste. Most gun models are black metal and would draw as a
hole on a black tile, and a green ammo can or a red cross would be the only
colours on the bar while meaning nothing. One tone makes models by a dozen
different artists read as one set, and it leaves the tint free to say what the
tile's words used to:

| The tile | The picture |
|---|---|
| in your hands | `TextPrimary`, the brightest |
| in your kit | `TextSecondary`, a step down |
| out of reach (downed: everything but the sidearm) | `TextDim`, 40% see-through |
| an enchanted weapon | the enchantment's own colour, softened toward `TextSecondary` when it is not in your hands |
| just picked up | the same short orange flash the border takes |

The border, fill and underline ladder is unchanged. The numbers are
`UITheme.ItemIcon`: `Ambient` and `Light` are the whole lighting model (lit faces
come out white, shadowed ones at about 70%), `LightLocal` puts the light in the
same corner of every tile, and `Fill` is how much of the box a model may take. A
gun is always seen from its right side with the muzzle pointing right, turned by
the rule the weapon pipeline poses it by: the gun in a survivor's hands. That is
also the first-person gun for every model the server prepares; where a model read
straight out of `ReplicatedStorage` can differ is in `docs/WEAPON_MODELS.md`.

**Where the model comes from.** A weapon: `ReplicatedStorage.Assets.Weapons`,
where the server publishes a prepared copy of any gun the client could not
otherwise read. A consumable: a supplied `Assets.Pickups` or `Assets.Throwables`
model, then a live pickup of the same item lying in the map, then the medkit on
your own back, then a plain stand-in. The stand-in, the medkit on your back and a
pickup lying outside the map itself (a drop, a Director pad's) are all swapped out
the moment the map's own pickup turns up, because each of them can still be the
last map's medkit just after a map vote. So a medkit's tile is that map's medkit.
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
at no other time: not on a shot, not on a reload, not on a selection. Nothing on
the tile moves, so Reduce Motion has nothing to change. Past `MaxParts` parts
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
  has filled in yet rather than as a failure.

  Every one of these failures leaves behind something that looks like a design
  decision — a black menu, a blank map card, a boot glow over nothing — which is
  the whole reason the check has to exist. Nobody files a bug against a screen
  that looks intentional.
- **A property the class does not have.** Setting one throws, and inside a
  controller's `init()` the boot runner swallows it and reports one failed
  service among forty — the symptom is a layer of the interface that silently
  does not exist. This check exists because the dread layer set `Active` on a
  `ScreenGui`, which is a real property on `GuiObject` and not on that.
