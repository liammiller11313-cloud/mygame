# Models made for this game

Guns, the gunsmith's workbench, and what the Campaign's two films are made of, modeled in Blender. Rojo does
not bring these in: Roblox only draws a mesh that was uploaded, and Studio's **Import 3D** is what uploads one.
The steps are in [`docs/WEAPON_MODELS.md`](../docs/WEAPON_MODELS.md#the-guns-out-of-blender), and for the films in
[`docs/CAMPAIGN.md`](../docs/CAMPAIGN.md#the-film-before-it-the-last-quiet-night).

| file | what it is |
|---|---|
| `Sawn-Off.glb` | the Sawn-Off: five meshes, one set of 1024 textures, all of it in this one file |
| `Guns-1.glb` | the UMP-45 and the M1911A1, each with textures of its own |
| `Guns-2.glb` | the AKM, the AKS-74U, the M4A1, the HK416D, the Shotgun and the M9: the owner's guns, with better details |
| `Guns-3.glb` | the Kriss Vector, the MP7A1, the M249, the M60E4, the DAO-12, the Flamethrower, the Tesla Rifle and the FlintLock: the owner's guns too |
| `Guns-4.glb` | the Glock-18, the Dual Pistols, the .357 Magnum, the Flare Gun, the AK-12, the PPSh-41, the M24 and the M1A EBR: the owner's guns too. The Dual Pistols are two guns in it, one for each hand |
| `Guns-5.glb` | the RPG-7, the M1014, the Tactical Shotty, the M16A4, the Mk 18, the HK416A5, the HK417, the MK11 and the Scoped Mk-18: the last of the owner's guns |
| `Guns-6.glb` | five new guns: the MAC-10, the P90, the Desert Eagle, the Lever-Action and the Crossbow. Without this file they are not in the game at all |
| `Guns-7.glb` | the Lamplighter and the Fourth of July, which are game passes. Without this file neither they nor their passes are in the game at all, and no coat of paint goes with them |
| `Gunsmith-1.glb` | the gunsmith's workbench with everything on it, 20 parts for guns, 8 charms and a painted sample of each paint: 76 meshes and five sets of textures ([`docs/GUNSMITH.md`](../docs/GUNSMITH.md)) |
| `Paint-1.glb`, `Paint-2.glb` | the coats of paint: a small square for every gun and pattern, whose picture is that gun painted |
| `Paint-3.glb` | the same for the six paints of THE LONG NIGHT. Without it they wear patterns out of the first two |
| `Paint-4.glb` | the paint, the six paints of THE LONG NIGHT and the gold for the five guns of `Guns-6.glb`. Not needed without that one |
| `Gold-1.glb` | the gold: a square for every gun with that gun in polished gold, and what the gold mirrors is in the picture |
| `LivingRoom-1.glb` | the living room THE LAST QUIET NIGHT happens in: 58 meshes and six sets of 1024 textures |
| `Puzzle-1.glb` | what the light towers' puzzles ask for: the gas can, the key, the fuse, its case and the junction box: 21 meshes and five sets of 1024 textures. Without it the game lays them out of parts, as before |
| `Cutscenes-2.glb` | what the films have besides the room: the house's front and the street of THE LAST QUIET NIGHT (25 meshes), and beside them the helicopter of the escape (16 meshes), with six sets of 1024 textures. `Cutscenes-1.glb` was the same with a red cross on the helicopter, which is a protected emblem and may not be in a game: this one has a life ring there, and a green first-aid box in the cabin |
| `textures/` | the pictures of the first three files one by one, for the day an import comes in without them |
| `pack.py` | how guns out of Blender become such a file, and numbers for the game |
| `pack_room.py` | the same for the living room |
| `pack_film.py` | the same for the street and the helicopter |
| `pack_puzzle.py` | the same for the things of the towers' puzzles |
| `pack_smith.py` | the same for the workbench, its parts and its charms |
| `pack_coats.py` | the same for the paint |
| `pack_gold.py` | the same for the gold |
| `squeeze.py` | the same `.glb` with its pictures packed tighter: a fifth less to upload, and not one texel changes |
| `source/room/` | what the room is made of, a folder a set, and in `tool/` what bakes and draws it |
| `source/cutscenes/` | what the street, the house and the helicopter are made of, a folder a set. They are baked with the room's `tool/` |
| `source/puzzle/` | what the can, the key, the fuse, its case and the junction box are made of, a folder each |
| `source/smith/` | what the workbench, the parts, the charms and the samples are made of, a folder a set |
| `source/coats/` | the painter: every pattern into every gun's own unwrap. Its README says how |
| `source/seats/` | where each part sits on each gun, measured on the guns: writes `src/shared/Config/GunSeats.lua` |
| `source/` | what the guns are made of: Python for Blender. `python build.py` in a gun's folder makes its files, its textures and its pictures from nothing |
| `source/kit/` | what all the guns after the Sawn-Off are made with: shapes, materials, engraving, and a picture of it in first person. Its README is the way in |

## A gun for this game

- One unit is one stud. In the file the barrel is -Z, the top +Y, and (0, 0, 0) is the middle
  of the closed hand. That is what Blender's glTF export makes of a gun built along +Y with
  its top at +Z.
- Several meshes, each a whole thing that could be unscrewed: `Body`, `Barrel`, `Muzzle`,
  `Stock`, `Grip`, `Guard`, `Sight`, and what moves: `Slide`, `Bolt`, `Charge`, `Hammer`,
  `Trigger`, `Mag`, `Rounds`, `Charm`. One that moves has its origin where it turns or starts.
- What a piece uncovers when it moves is modeled too: a chamber, a barrel, an empty well.
- One material for all of them: color, metalness, roughness and normal (OpenGL), 1024 at the
  most. About 9,000 triangles for the whole gun.
- Sockets with dead vials in them for the lights. The game sets the glow over them.

## gun.json

Beside each gun's `.glb`, in Blender's axes (muzzle +Y, top +Z) and in studs:

```json
{ "points": { "Muzzle": [0, 1.1, 0.3], "Sight": [0, -0.1, 0.44], "Support": [0, 0.9, 0] },
  "pieces": { "Body": {}, "Slide": { "slides": [0, -1, 0], "far": 0.31 },
              "Hammer": { "turns": [1, 0, 0], "degrees": 52 }, "Sight": { "on": "Slide" } },
  "lights": [ { "at": [0, -0.1, 0.4], "along": [0, 0, 1], "size": [0.05, 0.02],
                "color": "green", "on": "Slide" } ] }
```

`lights` are in the order in which they go dark; one without a color is amber. `always` is a
list like it, for the ones that never do, such as the bead of a front sight. The colors are
`green`, `amber`, `red`, `yellow`, `white`, `violet` and `blue`. A light is a small rod or a bead;
a flat one says so, with how thick it is and which way its wide side looks: `"shape": "plate",
"size": [0.3, 0.06, 0.01], "along": [0, 1, 0], "faces": [1, 0, 0]`.

What else a piece can say:

- `"on": "Cylinder"`: it goes along with that piece, and its own motion comes on top.
- `"handle": [x, y, z]`: where the middle of the hand is that holds or pushes it. On a `Bolt` it
  means that the handle is one with it: such a bolt runs with every shot, handle and all.
- `"spins": { "at": [x, y, z], "about": [x, y, z], "degrees": 60 }`: a second motion. A cylinder
  or a drum comes round by that much with every shot, and the handle of a bolt is lifted by it
  before the bolt can be drawn.

And more points, for the guns that need them: `Eject`, where a casing comes out; `Breech`, the
middle of the open chambers of a gun that is opened; and at the top level `"port"`, where a hand
brings a shell.

### Guns that are loaded like no other

The game knows how by the pieces a gun has (`Weapon/Guns/Plays`):

| a gun with | is |
|---|---|
| `Pump`, `Bolt`, `Shell`, `port` | a pump gun: shell after shell, then the fore-end is worked |
| `Bolt`, `Shell`, `port`, and no `Pump` | one that loads itself: its bolt stays back when it is empty |
| `Cylinder` (`turns` out, `spins`), `Cartridges`, `Rod` and `Loader` on it | a revolver |
| `Barrels` (`turns`) and `Flare` on it | a flare gun |
| `Rocket` | a launcher |
| `Cover`, `Mag` for its box, `Belt` on that, `Charge` | a machine gun with a belt |
| `Bolt` that `spins`, `Shell`, `port` | a rifle with a bolt: the right hand works it after every shot |
| `Hammer` and `Frizzen` | a flintlock |
| `Mag` whose way out points up | one with the magazine along its top, under the sight: it comes out toward the eye |
| `Lever`, `Bolt`, `Shell`, `port` | a lever rifle: the lever after every shot, and round after round pushed in at the gate |
| `String` and `Limbs`, `StringShot` and `LimbsShot`, `Arrow` | a crossbow: two of each that bends, one seen while it is drawn and one once it is shot |
| `Lantern`, `Glass` and `Flame` on it, `Mag`, `Valve` | the Lamplighter: the lantern swings where it hangs, the flame burns lower with every shot, the bottle is screwed out and in |
| `Mag` whose way out points ahead, `Crackers`, `Spare1`, `Spare2`, `Spare3` | the Fourth of July: the rocket goes in from the front, the firecrackers swing, the spare rockets go one by one |

Two pistols, one for each hand, are two guns in two folders, `DualBerettasL` and `DualBerettasR`.

Then

    python3 models/pack.py models/Guns-1.glb UMP45=<folder> M1911A1=<folder>

puts the guns into one file, gives every mesh a name nobody else's has, keeps each `gun.json`
under `source/guns/`, and writes `src/server/Assets/ImportedGuns.lua` out of all of them. `python3 models/squeeze.py models/Guns-6.glb`
after it makes the file smaller.

## The living room

Three sets, CLOTH, TABLE and WALLS, each with one or two files. Every piece is one mesh of its own, `LR_<Piece>`,
and stands in the file where it stands in the room: one unit is one stud, the origin on the floor in the middle,
+Y up, and the TV toward -Z (`IntroConfig.Room`). At most 10,000 triangles a piece, one material a file.

`pieces.json` beside a set's files says of each piece where the middle of its box is and how big that is. More, where
there is more to say:

- `"hinge": [x, y, z], "axis": [0, 1, 0]`: what it turns about. The front door, the sash, the curtains.
- `"frame": "own"`: it is held in a hand, and modeled round where the hand has it (`Effects/Intro/CastProps`). Then
  `"rest": [x, y, z, turn, tip]` is where it lies when nobody holds it, with its turn about +Y and its tip about its own
  +X in degrees, and `"grip"` the middle of the hand in its own frame.

    python3 models/pack_room.py <the folder with CLOTH, TABLE and WALLS in it>

puts them into one file, writes `src/server/Assets/ImportedRoomPieces.lua`, and copies the scripts to `source/room/`.
What the names mean to the film is in `Effects/Intro/RoomFurniture`, `RoomShell` and `RoomThings`: a piece of a name
that one of them builds takes the place of what would have been built. A new name does nothing until one of them asks
for it (`kit:stand`). What glows by itself is `WallyBelly`, `LampShade` and `KitchenGlow`.

## The street and the helicopter

Four sets: HOUSE and STREET (`ST_<Piece>`) for the first film, HELI and CABIN (`HC_<Piece>`) for the escape, with six
files between them. The house stands in the room's frame, like the living room. What can stand anywhere (a car, a home
across the road, the lamp) is modeled round 0, 0, 0 with the ground at 0, and says `"frame": "own"` and where it belongs:
`"rest": [x, y, z, turn, tip]`. What sits on a car (its glass, its lamps) has the car's frame, and `"of"` says whose. The
helicopter has the frame of `src/shared/Models/HelicopterModel.lua`: the ground under the main rotor, the nose toward -Z;
its rotors and its searchlight have frames of their own.

    python3 models/pack_film.py <the folder with HOUSE, STREET, HELI and CABIN in it>

puts all of it into `Cutscenes-2.glb`, cuts the rotors' blades off their hubs (the escape makes blades that turn half
clear), writes `src/server/Assets/ImportedCutscenePieces.lua`, and copies the scripts to `source/cutscenes/`. What the
names mean to the films is in `Effects/Intro/Street.lua` and `Effects/CutsceneHelicopter.lua`. The street's pieces stand in
for the built ones one by one; the helicopter's only all together.

**When a picture has changed and the shapes have not**, as from `Cutscenes-1` to `Cutscenes-2`: the file gets the next
number, and each piece with another picture gets letters behind its name in it (`NAMES` in `pack_film.py`: `HC_HullRing`
is still `HC_Hull` to the game, which goes by how a name begins). The table says so (`called`), and by that the game takes
the newer file where both are in the place, and knows an older one when it is there alone.
No bake comes out like the last one to the last dot, so of the helicopter's new picture only the two plates were taken
into the old one: nothing else on it has changed.
