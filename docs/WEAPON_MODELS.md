# Where your weapon models go

Every weapon in the game draws a **grey-box stand-in** until it finds a model of
yours. This is the contract for handing it one.

The **Glock 18** and the **Sawn-Off** are the exception: without a model of yours
they are finished ones the game builds itself (`Assets/WeaponModels`). Yours wins
over those just the same.

And there are guns made for this game in Blender, in files that have to be imported once:
see [The guns out of Blender](#the-guns-out-of-blender). One that is in the folder is used
before a model of yours, which stays where it is.

## The short version

Put the model in **`ServerStorage` → `Assets` → `Weapons`** and give it one of
the names in the tables below. That is the whole thing. A `Model`, a `Tool` or a
single `MeshPart` all work — a Tool is what the toolbox gives you and what a free
model usually is, and it is accepted as-is. A name that is nearly right works too, and
the Output says what the right one is: see [Did it work?](#did-it-work).

```
ServerStorage
└── Assets
    └── Weapons
        ├── Machete
        ├── Fire Axe
        ├── Baseball Bat
        ├── Pipe
        └── Knife
```

> **A wrapper model is fine.** `Flare Gun` containing `SAIPH Flare Gun`
> containing the parts works exactly like parts sat directly in it — the
> pipeline collects them through `GetDescendants` and looks for a `Handle`
> recursively. Only the name of the OUTER entry is looked at.
>
> The flare gun also wants **two ammo models**, and they are in a different
> place: see `docs/AMMO_MODELS.md`. `Flare Shell` (live) and
> `Flare Shell (spent)` (fired) go in `ReplicatedStorage/Assets/Ammo/Magazines`
> and `.../Casings` respectively — not in `Weapons`, and not in ServerStorage,
> because casings are a client-side effect and only ReplicatedStorage is
> searched for them.

You do **not** need a second copy for first person. One model is used for both
the weapon in your hands and the one everybody else sees you carrying. Add
`Assets/Viewmodels/<name>` only if you deliberately want a *different*,
first-person-only model — one posed for a hand, or lower-poly. That direction is
one-way: a Viewmodels entry is never used as the world model, because a prop
built for a camera a stud from your eye is the wrong thing to hang off somebody's
shoulder across the street.

`ReplicatedStorage.Assets.Weapons` works too, and saves the model being copied to
every client at boot. ServerStorage is the simpler place to keep things and the
difference is a few hundred kilobytes.

## Did it work?

Press Play and read the server's Output. These lines answer it:

```
[Fading Light] "Machette" in ReplicatedStorage.Assets.Weapons is used for the Machete.
Rename it to "Machete" in Studio, and it will always be found.
[PlaceholderFactory] weapons 44 supplied / 1 grey-boxed · viewmodels 44 / 1 · ...
[PlaceholderFactory] 1 weapon(s) are drawn as grey-box stand-ins because no model
was found for them ... Glock18 (searched: Glock 18, Glock18)
```

**The first** comes once for every model whose name is not quite a weapon's. Capitals,
spaces and punctuation never count: `fire_axe` and `Fire Axe` are the same name, and
nothing is said about it. Past that, a weapon with no model under its own names takes
one from the same folder

- that is called by **another common name** of the weapon, one of those under "Also
  taken for it" in the tables below;
- or whose name is **one slip** away from any of its names: a letter added, missing or
  wrong, or two neighbors changed round. Never a digit, nor a letter that goes with one:
  a Glock 17 is not a Glock 18, and an HK416C is not an HK416D. A name of fewer than six
  letters and digits has to be right.

Your place file stays as it is, so do rename the model there. When the name fits two
weapons, or two models fit one weapon, nothing is guessed: the line says which they are
and what to call the right one.

**The last** names every weapon still on a stand-in **and the names it looked for**. If
your machete is in the folder and still listed there, its name is further off than one
slip, or there is not one part in it. A gun listed with `the game's own model` in its
brackets has no model of yours either, and is drawn as the game's.

Before you press Play, `studio-scripts/GunFacingProbe.lua` in the command bar says the
same about your folder, and which way the game will hold each model in it.

## Melee

```
ServerStorage → Assets → Weapons
```

| Weapon | Name the model one of these | Also taken for it | Length in your own view |
|---|---|---|---|
| Machete | `Machete` | | 1.6 studs |
| Fire Axe | `Fire Axe` · `FireAxe` | `Axe` · `Fireman's Axe` | 2.0 studs |
| Baseball Bat | `Baseball Bat` · `BaseballBat` | `Bat` | 2.1 studs |
| Lead Pipe | `Pipe` · `LeadPipe` · `Lead Pipe` | `Metal Pipe` | 1.5 studs |
| Combat Knife | `Knife` · `Combat Knife` | | 0.9 studs |

**About that length column.** In your own view a supplied model is measured along
its longest axis and scaled to the number shown, so it frames the same way whatever
scale it was built at. Anything already within about 45% of it is left exactly as you
made it. This is also why a knife is not a machete: they used to share one number, and
a combat knife was being blown up to a machete's size and drawn as a slab across
the bottom of the screen.

Everybody else sees the size you built, in your hand and on the floor. See
[How big it is](#how-big-it-is).

### Which end is held, and standing on its edge

A machete out of the toolbox mostly says nothing about how it is held, and what is true
of a gun is wrong for it: the biggest part of a gun is the one you hold, and the biggest
part of a machete is the blade. So a melee weapon with no `Grip` and no `Muzzle` is read
in its own way:

1. It is held by the part **named for it**: `handle`, `grip`, `hilt` or `haft` anywhere
   in the name. Not one that runs the whole length, which says nothing about the end.
2. Otherwise it is held at the end where its blade or its head is **not**. The part that
   is broadest and thinnest is taken for the blade. If that part runs the whole length,
   on under the grip, it is held at the end where something goes round it: a grip, a
   guard, rivets.

A `PrimaryPart` that is called something else, or a `Handle` that runs the whole length,
only counts when neither of the two gives an answer: it can just as well be the blade.
(The Baseball Bat and the Lead Pipe are held by their `PrimaryPart` or `Handle`, if they
have one.)

And a blade that lies flat, like a tray, is **stood on its edge**, when it is plainly
wider than it is thick: 1.3 times is enough for one that is all one part or has nothing
marked in it, any other has to be 2.5 times. The side its handle is on goes to the top,
which puts the sharp edge of most machetes and axes at the bottom. A blade with a
`PrimaryPart` or a `Handle` is stood up as well. One with a `Grip` or a `modelRotation`
is not, because those say how it is meant to be held. Nor are the Baseball Bat and the
Lead Pipe: they have no edge.

Two things nobody can measure from outside:

| What you see | What to do |
|---|---|
| It is held by the wrong end. A machete made of **one part** has a tip and a butt that look the same to the game | `GunFacingProbe` gives the `modelRotation` for it, after `TIP` |
| The sharp edge is on top | Run `IconSheet` with `WEAPON = "Machete"` and take the number under the picture that is right |

Any `modelRotation` switches off the turn onto the edge, `0, 0, 0` included. The numbers
from those two scripts have that turn in them. The ones in the table further down do not.

## Guns

Same folder, same rules.

| Slot | Weapon | Name the model one of these | Also taken for it |
|---|---|---|---|
| Secondary | M1911A1 | `M1911` · `M1911A1` | `1911` · `Colt 1911` · `Colt M1911` |
| Secondary | M9 | `M9` | `Beretta M9` |
| Secondary | .357 Magnum | `.357 Magnum` · `Magnum357` | `Magnum` · `Revolver` |
| Secondary | Desert Eagle | `DesertEagle` · `Desert Eagle` | `Deagle` |
| Secondary | Dual Pistols | `Dual Pistol` · `Dual Pistols` · `DualBerettas` | |
| Secondary | Glock 18 | `Glock 18` · `Glock18` | `Glock` · `Glock 18C` · `G18` |
| Secondary | Sawn-Off | `Sawn-Off` · `SawnOff` | `Sawed-Off` · `Sawed-Off Shotgun` · `Sawn-Off Shotgun` |
| Secondary | RPG-7 | `RPG-7` · `RPG7` | `RPG` |
| Secondary | RPG-7 Walrus Spec | `RPG-7 Walrus Spec` · `RPG7WalrusSpec` | |
| Secondary | Flare Gun | `Flare Gun` · `FlareGun` | `Flare Pistol` |
| Secondary | Fourth of July | only out of `Guns-7.glb`: [the two game passes](#the-two-game-passes) | |
| Primary | Shotgun | `Shotgun` | |
| Primary | Tactical Shotty | `Tactical Shotty` · `TacticalShotty` | `Tactical Shotgun` |
| Primary | M1014 | `M1014` | `XM1014` · `Benelli M4` |
| Primary | DAO-12 | `DAO-12` · `DAO12` | |
| Primary | Nostalgic Pump | `NostalgicPump` · `Nostalgic Pump` | |
| Primary | PPSh-41 | `(71 Mag) PPSh-41` · `PPSh41` · `PPSh-41` | `PPSh` |
| Primary | Kriss Vector .45 | `Kriss Vector .45` · `KrissVector` | `Vector` |
| Primary | MP7A1 | `MP7A1` | `MP7` |
| Primary | MAC-10 | `MAC10` · `MAC-10` | `Mac 10` |
| Primary | P90 | `P90` | |
| Primary | UMP-45 | `UMP-45` · `UMP45` | `UMP` |
| Primary | AKS-74U | `AKS-74U` · `AKS74U` | `AK-74U` |
| Primary | M4A1 | `M4A1` | `M4` |
| Primary | HK416A5 | `HK416A5` | |
| Primary | Mk 18 CQBR | `Mk 18 CQBR` · `Mk18CQBR` | `Mk 18` |
| Primary | AK-12 | `AK-12` · `AK12` | |
| Primary | AKM | `AKM` | |
| Primary | M16A4 | `M16A4` | `M16` |
| Primary | HK416D | `HK416D` | |
| Primary | HK417 | `HK417` | |
| Primary | M249 | `M249` | `M249 SAW` |
| Primary | M60E4 | `M60E4` | `M60` |
| Primary | Scoped Mk-18 | `Scoped Mk-18` · `ScopedMk18` | |
| Primary | M1A EBR | `M1A EBR` · `M1AEBR` | `M14 EBR` |
| Primary | MK11 Mod 0 | `MK11 Mod 0` · `MK11` | |
| Primary | M24 Sniper | `M24 Sniper` · `M24` | `M24 Sniper Rifle` |
| Primary | Lever-Action | `LeverAction` · `Lever-Action` | `Lever Action Rifle` · `Lever Rifle` |
| Primary | Crossbow | `Crossbow` | |
| Primary | Flamethrower | `Flamethrower` | `Flame Gun` |
| Primary | Tesla Rifle | `Tesla Rifle` · `TeslaRifle` | |
| Primary | FlintLock | `FlintLock` | `Flintlock Pistol` |
| Primary | Lamplighter | only out of `Guns-7.glb`: [the two game passes](#the-two-game-passes) | |

The four Classic Tools are the only ones that have to be a `Tool`, and have to be in
`ReplicatedStorage`: `ClassicSword`, `ClassicPaintballGun`, `ClassicSlingshot` and
`ClassicRocketLauncher`. See `docs/BRICKBATTLE_WEAPONS.md`.

### How big it is

In your own view every gun is fitted to its pose, so any scale works there. What
everybody else sees, in your hands and on the floor, is the size you built. The
rifles in the game are 3.5 to 7.5 studs long, the melee weapons 3 to 5.4 and the
pistols about 1.5, next to a survivor of a little over five. `GunFacingProbe` says `SIZE`
for a melee weapon shorter than 1.5 studs or longer than 6.5.

Two models were built much bigger than that, so `WeaponConfig` gives each a length
for the world, in studs from muzzle to butt:

| Weapon | Built | `worldLength` |
|---|---|---|
| RPG-7 | 18.7 | 7 |
| Flare Gun | 7.8 | 1.6 |
| Machete | 4.1 long, most of a survivor's height | 3.2, a little over the Combat Knife |

Change the number to make one bigger or smaller. If you rebuild the model at the
right size, delete the line.

## What happens to your model

It is never cloned into the world raw. A copy is prepared once at boot, and the
copy is what the game uses:

- **Scripts are stripped.** Nothing that ships inside a model gets to run.
- **Every part is anchored and made unqueryable**, so a weapon in your hands is
  not something bullets can hit or a zombie can walk into.
- **A `Muzzle` attachment is invented** at the end of the barrel if the model does
  not carry one: of the parts that reach the front, the one that is as wide as it is
  tall (`ModelFacing.bore`). A gun made of one mesh says nothing about its barrel,
  and gets it a quarter of the way down from its top, where most guns have it. Add
  your own named `Muzzle` and the flash and the shots come out of exactly where you
  put it — **and it also tells the game which way your gun points**.
- **A `Grip` attachment is invented** if the model does not carry one. It says
  **where the hand holds the gun, which way the barrel runs and which side is
  up**, so it is the one worth adding: see below.
- **A `Sight` or `AimPoint` attachment**, if present, is what gets put on the
  screen's centre line when you aim — so a scope's glass lines up with the
  crosshair instead of merely near it.
- **A scope one looks through is drawn by the game**, not by the model: a gun with
  `scope = "MilDot"` in WeaponConfig (the M24) shows the round picture with its cross
  once it is up at the eye, and goes down out of the way for as long. So give a
  scope's model dark glass at both ends and put `Sight` in the middle of the back
  one. A sight with a window (a red dot, a holographic one) is the other way round:
  its window has to be a real hole, because one does look through that.
- **What the gun is held by**, when nothing in the model says so, is taken to be
  your `PrimaryPart` if you set one, then a part named `Handle` directly inside the
  model, then the biggest part in it. The end furthest from that is taken for the
  muzzle. (A machete, a knife and an axe are held by what looks like a handle: see
  [above](#which-end-is-held-and-standing-on-its-edge).)

None of this is required. A bare model with no attachments and no PrimaryPart
works; the bullets above are what you get for free and what to add if you want it
exact.

### Where the hand goes, and why yours might be wrong

If the model carries a part named `Handle`, that part's own box says where the
hand is and the answer is the author's. If it does not, one is invented at the
centre of the model and the hold point is worked out from the model's
proportions and its **class** in `WeaponConfig`:

| Class | Hand sits |
|---|---|
| Shotgun, Rifle, SMG, LMG, Marksman, Launcher, Special | about **64% back** from the muzzle, below the bore |
| Pistol, Melee | about **78% back**, because the model is mostly grip |

The muzzle here is the finished answer, `modelRotation` included (see below), so a
gun that had to be turned round is still held at its stock end. That is a decent
guess for a rifle-shaped thing and a poor one for anything unusual. The two rocket
launchers are held further forward, by a grip near the middle of the tube, so each has
a number of its own in `HOLD_BACK` in `PlaceholderFactory`.

**In your own view a pistol, each gun of a pair and a melee weapon are held by one hand
that closes round the handle**: at your `Grip`, else round the part called `Handle`
where that is at the butt, else round the butt of a blade, or the back of a pistol where
its grip hangs. The hand is your avatar's own, drawn as small as the weapon is. Every
other gun has two, one behind the trigger and one under the front.

**A gun with no stock can have two hands of that small size**, as the game's own
Sawn-Off does: the right one at its `Grip`, and the left one at an `Attachment` called
`Support`. Put that just under the fore-end, where the palm goes. Pistols and melee
weapons take no notice of it.

The boot log names every supplied model that had to be guessed at:

```
[PlaceholderFactory] 3 supplied weapon model(s) carry no Handle part and no Grip
attachment, so where the hand holds them was guessed from their proportions ...
```

**The fix is one attachment.** Put an `Attachment` called `Grip` on your model
where the hand should close around it, **turned so its front (-Z) runs down the
barrel and its top (+Y) is up**, and none of the above runs: the gun is held
exactly where and how you said. Add `Muzzle` at the end of the barrel too and the
tracers and the flash become exact as well.

> If that weapon has a `modelRotation` line in `WeaponConfig`, delete the line in
> the same change. It corrected the guess your `Grip` replaces, and left in it
> turns a gun that is now right.

> This used to be broken rather than approximate. The offsets were measured
> against the *invented* handle — a 0.4-stud cube — instead of against the
> model, so they came out around a tenth of a stud and every supplied gun
> without a `Handle` part was held by its **geometric middle**: receiver in the
> palm, stock through the forearm. On a long weapon that reads exactly as "it
> does not fit in the hand".

## A pair: two guns, one in each hand

The dual pistols are the only one of these today. The model is **one Model
containing two child Models, each a whole gun with its own `Handle`** — which is
what you get by building one pistol and duplicating it:

```
Dual Pistol
├── CZ-75          ← a Handle somewhere inside
│   ├── Handle
│   └── … slide, mag, bolt, parts
└── CZ-75(2)       ← its own Handle
    ├── Handle
    └── …
```

Nothing about the naming matters. `CZ-75(2)` is what Roblox calls a duplicate
and it is fine; the pipeline renames the halves `FL_Right` and `FL_Left` itself.

**Which gun ends up in which hand is decided by geometry, not by Explorer
order** — whichever half sits further along the model's −X is the left one. So
arrange them the way you want them held and it will match. If you build them
stacked, or one exactly on top of the other, there is no left and right to read
and it falls back to child order.

**You do not need to pose them side by side.** The first-person view discards
your spacing and places them itself: the right gun goes exactly where a single
pistol's viewmodel already sits, and the left one across from it, both canted
slightly outward. Build them wherever is convenient.

Each half goes through the whole weapon pipeline on its own, so each gets its
own `Grip` and its own `Muzzle` — and each will use **your** attachment if you
put one in. A `Grip` in each half is the difference between the pair being held
exactly where you meant and being held where the proportions guess.

Which way each pistol points is measured from **its own `Handle`**, not from the
pair and not from the half's pivot. A pair is longest along whichever way you
arranged the two guns, which says nothing about their barrels, and a duplicate's
pivot is whatever duplicating it left behind.

What happens then:

| | |
|---|---|
| **Third person** | one gun welded to each hand, each at its own `Grip` |
| **First person** | both guns in frame, an arm posed on each |
| **Firing** | alternates hands; the flash and the tracer both come from the gun that fired |
| **Ammo** | one pool for the pair — `magSize` is the pair's, not one gun's |

Declared with `dualWield = true` in `WeaponConfig`. The flag is required: the
geometry alone cannot be trusted to mean "pair", because a rifle whose scope was
modelled as a child Model with a part called `Handle` in it looks identical from
the outside. If the flag is set and the model cannot be split, the boot log says
so and the pair is held as one gun in one hand rather than not at all.

## Which way your gun points, and which side of it is up

Three things draw your gun: its picture on the hotbar, your own hands, and
everybody else's view of you. All three want it the same way round, barrel down
**-Z** and top **+Y**. A gun modelled along X, or upside down, is an ordinary way
to build one, so the game works out which way yours was built, **once**, and all
three use that one answer (`Shared/Util/ModelFacing`). So does the gun that turns
slowly in the shop and the loadout.

1. **A `Grip` attachment**, if the model has one, or failing that a
   `GripAttachment`, a `RightGripAttachment` or a `HandGrip`. Its front (-Z) is the
   barrel and its top (+Y) is the top of the gun. Exact, and nothing else is asked.
2. **A `Muzzle` attachment.** The barrel runs toward it. Exact about the barrel, and
   it says nothing about which side is up.
3. **The longest side**, pointed away from the part the gun is held by. **A guess.** For
   a melee weapon with nothing marked in it, away from its handle or toward its blade.
4. Otherwise the gun is taken to be built right already. **Nobody measured
   anything.** This is what happens when the longest side is the model's own Z.

In the last three the top is the model's own +Y, or its +Z when the barrel runs
along Y. That is a guess too: nothing measurable from outside says which side of a
barrel the sights are on. A barrel already within 35° of -Z is left exactly as you
built it. A deliberate cant is yours to keep.

Then, on top of all of it, comes **`WeaponConfig.modelRotation`**: the number a
person writes down when the answer is wrong.

> **It used to be worked out three times.** The hotbar and first person read your
> model from its own pivot. Everybody else saw a copy measured from a part the game
> had just added to it, with another idea of which side was up. The AK-12 was
> upside down in its owner's hands and on its side in their friend's, and the Tesla
> Rifle was right on the hotbar and backwards in both. If a gun of yours has ever
> been right in one place and wrong in another, sync this build and look again.

## The boot log tells you what it decided about every gun

One line of the server's Output has the finished answer for every model you
supplied. Here it is with one gun to a line:

```
[PlaceholderFactory] which way each supplied weapon points and which side is its
top, as axes of its model's own pivot, and what that rests on. ...
  AKM: -Z, top +Y (nothing, ASSUMED as built)
  M4A1: -Y, top -Z (its longest side, then modelRotation 0, 0, 180)
  RPG7: +Y, top -Z (its longest side, then modelRotation 0, 0, 180; made 7 studs long, was 18.7)
```

The two directions are the barrel and the top, as axes of **your model's own
pivot**: the M4A1's barrel runs down its pivot's -Y, with the sights on the -Z side.
Corrections are already in them. The brackets say what they rest on:

| In the brackets | How far to trust it |
|---|---|
| `its own Grip` | You said it. Exact, barrel and top |
| `its own Muzzle` | The barrel is exact. The top is a guess |
| `its longest side` | A guess, barrel and top |
| `its longest side, held by the part named for it` | A melee weapon with a part called handle, grip, hilt or haft. As good as that name |
| `its longest side, held at the other end from its blade` | A melee weapon without one. A guess, and mostly right |
| `its longest side, held at the end its grip is on` | The same for one whose blade runs the whole length |
| `stood on its edge` | A blade that lay flat. Which edge is the sharp one is a guess |
| `nothing, ASSUMED as built` | Never measured at all |
| `then modelRotation 0, 0, 180` | Somebody looked at the gun and corrected it |
| `made 7 studs long, was 18.7` | Its `worldLength`, on a teammate and on the floor: see [How big it is](#how-big-it-is) |
| `a Tool, held by Roblox by its own Grip` | One of the four Classic Tools: see below |

**`ASSUMED` is the one that costs a day.** The gun was taken to be built the right
way round and nothing was changed, so nothing in the log looks odd. The HK416D, the
HK417 and the M24 are built with their muzzles toward +Z, and `ASSUMED` was all the
log ever said about them.

A gun that was turned on a guess nobody has corrected gets a line of its own as well:

```
[PlaceholderFactory] the "Shotgun" model is not built barrel-down-Z, so it was
straightened from its longest side, which is a guess. If it points the wrong way,
in the hands and on its hotbar tile alike, either add an Attachment called Muzzle ...
```

## If a gun is upside down, backwards or on its side

It is the same in all three places, so the hotbar is the quickest place to see it.
There are two ways to put it right, and either one fixes all three.

**In the model, with a `Grip` attachment.** The better one. Front down the barrel,
top up, where the hand closes. A `Muzzle` at the end of the barrel is enough for a
gun that only points the wrong way: it cannot tell the game which side is up.

**In the code, with `modelRotation`.** For a model that is somebody else's and
that you would rather not touch:

```lua
[Enums.Weapon.TacticalShotty] = {
    …
    modelRotation = Vector3.new(0, 0, 90),
```

Degrees, saying what the gun should do in the hand: x first, which lifts the muzzle,
then y, which swings it to the holder's left, then z, which rolls its right side up to
the top. The lines it turns about are the hand's, and they do not go round with the gun.

| The gun | `modelRotation` |
|---|---|
| is upside down | `0, 0, 180` |
| points at whoever holds it (left, on the hotbar) | `0, 180, 0` |
| is both | `180, 0, 0` |
| has its top on its right side (the hotbar sees it from above) | `0, 0, 90` |
| has its top on its left side (the hotbar sees it from below) | `0, 0, -90` |

For anything else, and for any turn that needs two of the three numbers,
`studio-scripts/IconSheet.lua` finds them. Paste it into the command bar of a Play
session with the view set to **Client**. With `WEAPON = ""` it puts every weapon and
item on one screen, with names. With `WEAPON = "M4A1"` it draws that gun every way it
can be turned, with the number under each: write the one under the picture that is
right in place of the number the gun has now. Run it again to clear the screen.

The hand and the muzzle go with the turn. A gun that is turned round is held at its
real stock end. Its muzzle flash, its tracers and a teammate's torch come from its real
front, on every screen; your brass flies out of its real right side and the magazine
drops out of its real underside. A gun with no model of its own is never turned: the
grey-box is already the right way round.

**A number belongs to the model it was read off.** Give that model a `Grip` or a
`Muzzle`, or replace it, and the guess underneath starts from somewhere else. Look at
its tile again; most likely the `modelRotation` line should simply go.

## The guns out of Blender

Guns made for this game in Blender. Roblox only draws a mesh that was uploaded, and
Studio is what uploads one, so each file takes these steps once:

| file in `models/` | what is in it |
|---|---|
| `Sawn-Off.glb` | the Sawn-Off |
| `Guns-1.glb` | the UMP-45 and the M1911A1 |
| `Guns-2.glb` | the AKM, the AKS-74U, the M4A1, the HK416D, the Shotgun and the M9 |
| `Guns-3.glb` | the Kriss Vector, the MP7A1, the M249, the M60E4, the DAO-12, the Flamethrower, the Tesla Rifle and the FlintLock |
| `Guns-4.glb` | the Glock-18, the Dual Pistols, the .357 Magnum, the Flare Gun, the AK-12, the PPSh-41, the M24 and the M1A EBR |
| `Guns-5.glb` | the RPG-7, the M1014, the Tactical Shotty, the M16A4, the Mk 18, the HK416A5, the HK417, the MK11 and the Scoped Mk-18 |
| `Guns-6.glb` | the MAC-10, the P90, the Desert Eagle, the Lever-Action and the Crossbow |
| `Guns-7.glb` | the Lamplighter and the Fourth of July, which are game passes |

1. In Studio, with the place open: **Import 3D** (on the Home tab, or under File), and
   pick the file out of the project's folder (`~/Documents/mygame/models`).
2. Leave every setting as it is, and press **Import**. The textures are in the file.
3. A model with the file's name stands in the **Workspace** now. Drag it into
   **Assets → Weapons**, beside your other guns, and save the place.

One model with several guns in it is right: the game takes it apart when it starts. Its
size, its turn and its place do not matter, and it needs no `Grip` and no `Muzzle`. Every
mesh has a name of its own, and by where they lie to each other the game knows how the
importer put the gun down (`Assets/ImportedModels`). Do not rename the meshes, join them or
move one of them.

**Your own model of the same gun is not touched.** As long as the new one is in the folder,
the game uses the new one, and yours waits there. Take the new one out, and yours is back.

**The five in `Guns-6.glb` are different: without the file they are not in the game at all.** Nobody sees their names, in
the shop or anywhere else. `Assets/ImportedModels` finds the meshes when the server starts and tells `Shared/Util/NewGuns`,
which is the one place that knows which of the five are in; `WeaponConfig`, `EconomyConfig` and `GunsmithConfig` ask it, and
everything else asks those. A gun with a mesh missing, or without its textures, counts as not there, and the Output says why.
Take the file out again and nobody loses anything: whoever bought one carries what a new player has in that slot, and has the
gun back in the same loadout, with its kills, its level and its name, when the file is back.

<a id="the-two-game-passes"></a>
**The two in `Guns-7.glb` are the same, and are game passes besides.** The LAMPLIGHTER (pass 2133763900) is a primary, the
FOURTH OF JULY (pass 2134233526) a sidearm. Four things have to be true before anybody sees one of them:

1. The file is in the place, as above. Without it there is no such gun and no such pass, for the owner of the game too.
2. Roblox has said that the pass is for sale. The game asks when somebody comes in, and every two minutes until it has an answer.
   Off sale, or not answered, nothing is said of it at all. The price on the tag is the one Roblox gives; there is no number of
   the game's own to keep in step.
3. Or it is yours already. Whoever has the pass keeps the gun when it goes off sale, and the owner of the game has both
   without buying.
4. It is in a loadout. Bought in the menu or in the middle of a round, it is in INVENTORY at once, and CARRY THIS under it in
   the shop's PASSES puts it into the loadout. It is never on a floor, in a crate, a prize, a tip, a request or a random pick, has no
   price in Dollars, and does not lie on the workbench: nothing can be put on it.

Their meshes have more names than a gun usually has, because more of them moves. Nothing here may be joined:

| mesh | what it is |
|---|---|
| `Lamplighter_Body`, `_Barrel`, `_Trigger` | the pole and what is held |
| `Lamplighter_Lantern` | the lantern, which swings where it hangs |
| `Lamplighter_Glass`, `Lamplighter_Flame` | its panes and the flame in it. Both swing with the lantern. The game makes one clear and lets the other glow, but both need a picture like every mesh, or the gun counts as one without its textures |
| `Lamplighter_Mag`, `Lamplighter_Valve` | the bottle of gas, which is screwed out and in, and its tap |
| `FourthOfJuly_Body`, `_Trigger` | the tube |
| `FourthOfJuly_Mag` | the rocket in it, which is gone after the shot |
| `FourthOfJuly_Crackers` | the string of firecrackers |
| `FourthOfJuly_Spare1`, `_Spare2`, `_Spare3` | the rockets that are strapped to it. They go one after the other as the last three are used up, `Spare1` last |

**The same goes for the gun that lies in a loot room** (the Flamethrower in Clinton, the Tesla
Rifle in Zombieville, the FlintLock in the Backrooms). That one is a model of yours that stands in
the map. Once the new one is in **Assets → Weapons**, the new one lies there when a round starts: in
the same spot, pointing the same way, the same side up, as long as yours is, and on the same
floor or table. A lamp you hung on yours stays (`Level/Puzzles/RoomWeapon`). Your map is not
changed. Leave yours where it is: it is what says where the new one goes.

`modelRotation` and `worldLength` in `WeaponConfig` are about your own model of a gun. One out
of these files is the right way round and the right size as it is, and is never turned by them.

What moves by itself does so in first person (`Weapon/GunMotion`): slides and bolts run with
every shot and stand open when nothing is left, hammers fall, magazines come out and new
ones go in, a pump is pumped and a shell pushed in after the other. On the guns with small
lights in the metal those say what is left: they go dark one after the other as you shoot, and
the reload lights them again.

A `Lever` swings down and home after every shot and takes the `Bolt` with it, the hammer ahead of the bolt so that the two never
meet; a round is pushed in at the gate, one after the other (`Weapon/Guns/Levered`). A crossbow has two of what bends: `String`
and `Limbs` are seen while it is drawn, `StringShot` and `LimbsShot` once it is shot, and the `Arrow` is laid in at the end of the
reload (`Weapon/Guns/Plays`). Both are also seen in other people's hands (`Effects/WorkedGuns`). A magazine that lies along the top of
the gun, under its sight, as the P90's does, is lifted at its hind end, slides back toward the eye and is carried off over the left
side (`Weapon/Guns/Magazine`): it is one whose way out points up.

A rifle that is empty stands open, and is shut in one of two ways. Where its handle is on the side
or in front (`Charge`, or a `handle` on the `Bolt`), the left hand draws it. Where the handle is at
the very back, as on the M4A1 and all its relatives, the left hand slaps the catch beside the
magazine instead: an arm on that handle lay across the whole gun. Nothing has to be said about it
in a gun's files. The game goes by where the handle is (`Weapon/Guns/Magazine`).

**The Sawn-Off, the UMP-45 and the M1911A1 are designs of this project. All the others are your own
guns, with better details:** each is made after the one in your folder, and looks like it. The
shape of a gun gets out of Studio like this, once for all of them:

1. Do not press Play. Paste `studio-scripts/GunShapes.lua` into the command bar and press
   Enter. Copies of all your guns stand in rows, and `GunShapes` is selected.
2. Right-click it in the Explorer, **Export Selection...** (in a newer Studio it can be under
   Save / Export), and save it into a new folder.
3. Copy the `[GunShapes]` lines out of the Output: they say which gun stands where.
4. Paste the script a second time. The rows are gone, and your folder was never touched.

The colors do not always come along in that file. Pictures of `studio-scripts/GunPhotos.lua`
have them. Do not press Play for it: paste it into the command bar, take a picture of the six
guns the camera stands before, and paste it again for the next six. After the last ones it takes
everything away and puts the light back.

The server's Output answers in one line for each gun:

| it says | that means |
|---|---|
| `the UMP-45 is the one out of Guns-1.glb.` | it works |
| `... is yours and stays there, unused: take the new one out, and it is back.` | it works, and your own model waits |
| `the new UMP-45 ("Guns-1") lies in the Workspace. ...` | it works, but step 3 is still to do |
| `... came without its textures, so the game draws ...` | import it again: the gun would be plain gray |
| `... has 3 of its 5 meshes ...`, `... in other places than the file has ...` | somebody changed it: import it again |

If the meshes come in and the textures do not, `models/textures/` has the pictures of the guns in the
first three files as well: upload them in the Asset Manager, put a `SurfaceAppearance` in each mesh,
and give it the four (`ColorMap`, `NormalMap`, `MetalnessMap`, `RoughnessMap`). Those of `Guns-3.glb`,
`Guns-4.glb`, `Guns-5.glb` and `Guns-6.glb` are only inside those files, to keep the download small: say so if you ever need them.

## Two copies of one gun

What each place reads:

| | What it draws |
|---|---|
| **The hotbar picture** | your model in `ReplicatedStorage.Assets.Weapons`, just as you built it; with none there, the server's prepared copy |
| **Your own hands** | your model in `ReplicatedStorage.Assets.Viewmodels`, just as you built it; with none there, the server's prepared copy |
| **Everybody else's view of you** | always the server's prepared copy |

The server reads your model before it adds anything to it and writes the answer on
its copy, so the copies of **one** model cannot disagree. What still can is two
**different** models under one name: a gun in `Assets.Viewmodels` that was built, or
had its pivot turned, another way than the one in `Assets.Weapons`. One
`modelRotation` cannot suit both. Make the two match, or delete the one in
`Viewmodels` and first person will use the other.

`studio-scripts/GunFacingProbe.lua` (command bar, view set to **Server**) prints all
three for every gun and says `DIFFER` for one like that, and `NAME` for a model that
should be renamed. `IconSheet` with
`HANDS = true` draws every gun from the copy first person uses.

## The hotbar picture

Your model is also the weapon's picture on the hotbar: a copy of it seen from the side,
**muzzle to the right**, in its own colours and textures, on a lighter patch so a black
gun does not vanish into a black tile. There is nothing extra to supply for it. How it
is lit, and how its tint says in your hands, in your kit or enchanted, is in
`docs/LOOK.md`.

It is turned by the same answer the hands are, `modelRotation` included. **So a
picture that is wrong means the gun is wrong in the hands too**, and there is nothing
to fix for the picture on its own: see "If a gun is upside down, backwards or on its
side" above.

**The four Classic Brickbattle Tools** (Classic Sword, Paintball Gun, Slingshot, Rocket
Launcher) are the exception. The engine holds those itself, by the Tool's own `Grip`
property, so nothing the game works out moves them in the hand, and nothing about the
hand says how their picture should lie. The tile poses a Tool like any other model,
from its pivot, and then turns it by that weapon's **`iconRotation`**, which only
pictures read: this one, and the shop's and the loadout's. It is written the same way as
`modelRotation`, and `IconSheet` with `WEAPON` set to one of the four gives its numbers
for `iconRotation`.

| Field in `WeaponConfig` | What it turns | For |
|---|---|---|
| `modelRotation` | its pictures, your hands and everybody else's view, together | every weapon with a model of yours |
| `iconRotation` | its pictures only | the four Classic Tools |

**A pair** (`dualWield`) is laid out for its picture instead of drawn the way you spaced
it: the first gun side-on, the second parallel to it, a little behind and ahead, so both
grips and both muzzles show.

**A tile that shows the weapon's name instead of a picture** means this client
has no model for it at all. Today that is any LMG, launcher or special
(Flamethrower, Tesla Rifle, FlintLock) you have not supplied a model for: those
classes have no grey-box shape to fall back on, so they have nothing to show
until you put one in the folder.

## Things Studio leaves in a model

`ThumbnailCamera` — a `Camera` left behind by whoever rendered the marketplace
icon — is stripped now, along with scripts, sounds, prompts and click detectors.
It is in more supplied models than not, and it was riding the clone into the
world, getting welded to the character with everything else, and sitting inside
the bounding box that the scale fit, the muzzle and the grip are all measured
from. You do not need to delete it yourself.
