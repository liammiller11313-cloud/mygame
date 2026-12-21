# Where your weapon models go

Every weapon in the game draws a **grey-box stand-in** until it finds a model of
yours. This is the contract for handing it one.

## The short version

Put the model in **`ServerStorage` → `Assets` → `Weapons`** and name it exactly
one of the names in the tables below. That is the whole thing. A `Model` or a
`Tool` both work — a Tool is what the toolbox gives you and what a free model
usually is, and it is accepted as-is.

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
> recursively. Only the name of the OUTER entry has to match the table.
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

Press Play and read the output. Two lines answer it:

```
[PlaceholderFactory] weapons 32 supplied / 5 grey-boxed · viewmodels 32 / 5 · ...
[PlaceholderFactory] 5 weapon(s) are drawn as grey-box stand-ins because no model
was found for them ... Machete (searched: Machete) · Knife (searched: Knife, Combat Knife) ...
```

The second line names every weapon still on a stand-in **and the exact spellings
it looked for**. If your machete is in the folder and still listed there, the name
does not match — that is almost always what has gone wrong. The match ignores
case, spaces, hyphens, underscores and dots, so `fire_axe` and `Fire Axe` are the
same name, but `Axe` on its own is not.

## Melee

```
ServerStorage → Assets → Weapons
```

| Weapon | Name the model one of these | Length it is fitted to |
|---|---|---|
| Machete | `Machete` | 1.6 studs |
| Fire Axe | `Fire Axe` · `FireAxe` | 2.0 studs |
| Baseball Bat | `Baseball Bat` · `BaseballBat` | 2.1 studs |
| Lead Pipe | `Pipe` · `LeadPipe` · `Lead Pipe` | 1.5 studs |
| Combat Knife | `Knife` · `Combat Knife` | 0.9 studs |

**About that length column.** A supplied model is measured along its longest axis
and scaled to the number shown, so it frames the same way whatever scale it was
built at. Anything already within about 45% of it is left exactly as you made it.
This is also why a knife is not a machete: they used to share one number, and a
combat knife was being blown up to a machete's size and drawn as a slab across
the bottom of the screen.

If your model comes out too big or too small, it is not this table you want —
build it near the right size and it will be left alone.

## Guns

Same folder, same rules.

| Slot | Weapon | Name the model one of these |
|---|---|---|
| Secondary | M1911A1 | `M1911` · `M1911A1` |
| Secondary | M9 | `M9` |
| Secondary | .357 Magnum | `.357 Magnum` · `Magnum357` |
| Secondary | Dual Pistols | `Dual Pistol` · `DualBerettas` |
| Secondary | Glock 18 | `Glock 18` · `Glock18` |
| Secondary | Sawn-Off | `Sawn-Off` · `SawnOff` |
| Secondary | RPG-7 | `RPG-7` · `RPG7` |
| Secondary | Flare Gun | `Flare Gun` · `FlareGun` |
| Primary | Shotgun | `Shotgun` |
| Primary | Tactical Shotty | `Tactical Shotty` · `TacticalShotty` |
| Primary | M1014 | `M1014` |
| Primary | DAO-12 | `DAO-12` · `DAO12` |
| Primary | PPSh-41 | `(71 Mag) PPSh-41` · `PPSh41` · `PPSh-41` |
| Primary | Kriss Vector .45 | `Kriss Vector .45` · `KrissVector` |
| Primary | MP7A1 | `MP7A1` |
| Primary | UMP-45 | `UMP-45` · `UMP45` |
| Primary | AKS-74U | `AKS-74U` · `AKS74U` |
| Primary | M4A1 | `M4A1` |
| Primary | HK416A5 | `HK416A5` |
| Primary | Mk 18 CQBR | `Mk 18 CQBR` · `Mk18CQBR` |
| Primary | AK-12 | `AK-12` · `AK12` |
| Primary | AKM | `AKM` |
| Primary | M16A4 | `M16A4` |
| Primary | HK416D | `HK416D` |
| Primary | HK417 | `HK417` |
| Primary | M249 | `M249` |
| Primary | M60E4 | `M60E4` |
| Primary | Scoped Mk-18 | `Scoped Mk-18` · `ScopedMk18` |
| Primary | M1A EBR | `M1A EBR` · `M1AEBR` |
| Primary | MK11 Mod 0 | `MK11 Mod 0` · `MK11` |
| Primary | M24 Sniper | `M24 Sniper` · `M24` |
| Primary | Flamethrower | `Flamethrower` |

## What happens to your model

It is never cloned into the world raw. A copy is prepared once at boot, and the
copy is what the game uses:

- **Scripts are stripped.** Nothing that ships inside a model gets to run.
- **Every part is anchored and made unqueryable**, so a weapon in your hands is
  not something bullets can hit or a zombie can walk into.
- **A `Muzzle` attachment is invented** at the front of the bounding box if the
  model does not carry one. Add your own named `Muzzle` and tracers and the flash
  come out of exactly where you put it — **and it is also what tells the game
  which way your gun points**, so it is the fix for the problem below.
- **A `Grip` attachment is invented** if the model has neither one nor a part
  named `Handle`. This is **where the hand holds the gun**, and it is the one
  worth adding: see below.
- **A `Sight` or `AimPoint` attachment**, if present, is what gets put on the
  screen's centre line when you aim — so a scope's glass lines up with the
  crosshair instead of merely near it.
- **The pivot** is your `PrimaryPart` if you set one, then a part named `Handle`,
  then the biggest part in the model.

None of this is required. A bare model with no attachments and no PrimaryPart
works; the five bullets above are what you get for free and what to add if you
want it exact.

### Where the hand goes, and why yours might be wrong

If the model carries a part named `Handle`, that part's own box says where the
hand is and the answer is the author's. If it does not, one is invented at the
centre of the model and the hold point is worked out from the model's
proportions and its **class** in `WeaponConfig`:

| Class | Hand sits |
|---|---|
| Shotgun, Rifle, SMG, LMG, Marksman, Launcher | about **64% back** from the muzzle, below the bore |
| Pistol, Melee | about **78% back**, because the model is mostly grip |

That is a decent guess for a rifle-shaped thing and a poor one for anything
unusual — **a dual-wield pair worst of all**, because where the two halves sit
relative to each other is not measurable from outside.

The boot log names every supplied model that had to be guessed at:

```
[PlaceholderFactory] 3 supplied weapon model(s) carry no Handle part and no Grip
attachment, so where the hand holds them was guessed from their proportions ...
```

**The fix is one attachment.** Put an `Attachment` called `Grip` on your model
where the hand should close around it, and none of the above runs — the gun is
held exactly where you said. Add `Muzzle` at the barrel too and the facing, the
tracers and the flash all become exact as well.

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

## The boot log tells you what it decided about every gun

Read this before changing anything, because the pipeline has three verdicts and
only one of them means it actually looked:

```
[PlaceholderFactory] which way each supplied weapon was taken to point —
  M4A1: -Z from its own Muzzle attachment          ← measured. exact.
  AKM: +Y guessed from its longest axis, STRAIGHTENED   ← changed, on a guess
  TacticalShotty: -Z ASSUMED, nothing measured     ← never looked
```

**`ASSUMED` is the one that costs a day.** It means the model's longest axis was
already its Z, or no axis was long enough to argue with, so the pipeline decided
the gun was built the right way round and left it alone. If a weapon looks wrong
in the hand and its line says `ASSUMED`, the assumption is what is wrong — not
the grip, not the scale.

## If a gun is pointing right but lying on its side

Pointing a gun forward and rolling it upright are two different questions, and
the pipeline can only answer the first. It measures the barrel and straightens
the model onto it — but for a gun modelled **barrel-up** there is no meaningful
"up" left to read, so the roll it lands on is an arbitrary perpendicular. Fine
for a cylinder, wrong for anything with a sight rail.

`WeaponConfig.modelRotation` is the correction — **degrees about the model's own
X, Y and Z**, applied on top of whatever the pipeline concluded:

```lua
[Enums.Weapon.TacticalShotty] = {
    …
    modelRotation = Vector3.new(0, 0, 90),
```

Three axes rather than one, because a single roll about Z is enough for a gun
that is upright but face-on and no use at all for one pointing the wrong way
entirely. Rotating about an axis that is itself wrong just produces a differently
wrong answer.

It applies in **both** hands — first person and the world model everyone else
sees — because a gun that is upright in your hands and on its side in your
teammate's is worse than one that is wrong in both. It also applies whether or
not the model needed straightening, and whether or not you shipped your own
`Grip`: a roll that stopped working the moment somebody improved their model
would be worse than no setting at all.

A `Muzzle` attachment does **not** fix this — that settles which way the barrel
points, which is the other question.

## If a gun comes out sideways, or standing on end

The first-person pose assumes a weapon's barrel runs down its own **-Z**. A gun
modelled along X or Y — perfectly ordinary ways to build one — used to be drawn
lying across the bottom of the screen or standing upright in it, and looked
enormous doing it, because you were seeing its whole length side-on instead of
foreshortened down the barrel.

> **This was broken until now, and silently.** The straightening below existed
> and could never run. Every weapon is guaranteed a `Muzzle` — one is invented at
> the model's -Z end when the art ships none — and the facing check looked for a
> muzzle *first*, found that invented one, and concluded the barrel ran down -Z.
> It was reading back the assumption that placed it. So no supplied model without
> a hand-placed `Muzzle` was ever straightened, and the warning that would have
> told you never fired either. An invented muzzle is now marked and ignored by
> the facing check, and is placed along the real barrel rather than along -Z.
> If a gun of yours has been standing on end, sync this build and look again.

The **world** model had the same problem from the other side: the grip that gets
invented for a weapon with no `Grip` attachment was a position and nothing else,
so the angle a survivor held it at was whatever rotation the `Handle` part
happened to have. A gun modelled along X came out of the fist at ninety degrees.

Both are now corrected automatically, by the same measurement: a model whose
barrel is more than 35° off forward is straightened. In first person that is the
pivot — which moves nothing and fixes the pose, the scale fit, the muzzle, the
sight and the arms in one go. In third person it is the grip's orientation. A
model that is already close to forward is left exactly as you made it, byte for
byte — a deliberate cant is yours to keep.

The barrel is found in one of two ways:

1. **A `Muzzle` attachment**, if the model has one. Exact, and the answer if you
   want to be certain.
2. Otherwise the **longest axis, pointed away from the grip** — the `Handle`, the
   `PrimaryPart`, or the biggest part, whichever it finds first.

So if a weapon still comes out pointing the wrong way, **put an Attachment called
`Muzzle` at the end of its barrel.** That settles it, and it improves where the
flash and the tracers come from at the same time.

**Boot tells you when it guessed.** Any model straightened on the longest-axis
reading is named in the output, with the same advice:

```
[PlaceholderFactory] the "Dual Pistol" model is not built barrel-down-Z, so it was
straightened from its longest axis — which is a guess. If it comes out of the hand
pointing the wrong way, add an Attachment called Muzzle...
```

A model already facing forward, or one carrying a `Muzzle`, says nothing.

**Dual-wield models are the shape most worth checking.** The longest axis is the
barrel for one gun and not necessarily for two: a pair of pistols is longest along
whichever way you arranged them, and nothing measurable from outside can tell
"end to end" from "side by side". One `Muzzle` on one of the two barrels is the
whole fix.

## The hotbar picture

Your model is also the weapon's picture on the hotbar. The tile shows a copy of
it side-on, **muzzle to the right**, repainted in one light grey so every gun on
the bar reads as one set. There is nothing extra to supply for it, and your
textures and colours do not show there by design: the picture is a shape, and its
tint says whether the gun is in your hands, in your kit or enchanted (see
`docs/LOOK.md`).

It is turned by **the rule the pipeline holds the gun by**: a hold point if the
copy it reads has one (a `Grip` attachment, or failing that a `GripAttachment`,
`RightGripAttachment` or `HandGrip`, in that order, or a Tool's posed `Grip`
property), otherwise the barrel measured the way described above (your `Muzzle`,
or the longest axis pointed away from the grip), then `WeaponConfig.modelRotation`
on top. Which copy it reads depends on where your model is kept:

- **In ServerStorage, or not supplied at all (a grey-box).** The tile reads the
  prepared copy the server publishes, which carries the pipeline's own `Grip`, the
  one both hands hold the gun by.
- **In `ReplicatedStorage.Assets.Weapons`.** The tile finds your model by name
  before any copy the server prepared, so it reads it as you built it and applies
  the same rule the pipeline applied when it prepared the copies both hands use.
- **The four Classic Brickbattle Tools** (Classic Sword, Paintball Gun, Slingshot,
  Rocket Launcher) have no first-person copy and no carried model: the engine welds
  the Tool to the hand by its own `Grip` property, posed or not, and the tile takes
  that same property. A sword whose `Grip` holds it upright, as the classic one is
  held, stands upright on its tile.

So the tile and the hands agree, and **a gun that points the wrong way on its tile
points the wrong way in your hands too.** One honest exception: a model with no
hold point at all is measured on both sides by the same rule but from a slightly
different reference part, so for that one it is the same guess, not always the
same answer. The fix is the same one either way: a `Muzzle` attachment at the end
of the barrel makes the answer exact, or `modelRotation` turns it. For the four
Classic Tools, `modelRotation` turns only the tile, since the engine never reads
it; their hands follow the Tool's own `Grip`. A separate first-person model you put
in `Assets.Viewmodels` is not what the tile shows.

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
