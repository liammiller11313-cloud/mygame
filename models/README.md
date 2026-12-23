# Models made for this game

Guns modeled in Blender. Rojo does not bring these in: Roblox only draws a mesh that was
uploaded, and Studio's **Import 3D** is what uploads one. The steps are in
[`docs/WEAPON_MODELS.md`](../docs/WEAPON_MODELS.md#the-sawn-off-out-of-blender).

| file | what it is |
|---|---|
| `Sawn-Off.glb` | the Sawn-Off: five meshes, one set of 1024 textures, all of it in this one file |
| `textures/` | the same pictures one by one, for the day an import comes in without them |
| `pack.py` | how a gun out of Blender becomes such a file |
| `source/` | what the guns are made of: Python for Blender. `python build.py` in a gun's folder makes its files, its textures and its pictures from nothing |

## A gun for this game

- One unit is one stud. In the file the barrel is -Z, the top +Y, and (0, 0, 0) is the middle
  of the closed hand. That is what Blender's glTF export makes of a gun built along +Y with
  its top at +Z.
- Several meshes, each with a name that nobody else's model has (`SawnOff_Barrels`), so that
  the game knows them in whatever Studio makes of the file. What moves by itself is a mesh of
  its own, with its origin on the axle it turns about.
- A gun that opens has empty chambers. The game puts the shells in (`Weapon/GunMotion`).
- One material for all of them: color, metalness, roughness and normal (OpenGL), 1024 at the
  most. About 9,000 triangles for the whole gun.

`python3 models/pack.py gun.glb SawnOff models/Sawn-Off.glb` gives the meshes their names,
leaves out what Studio would trip over, and prints the two tables that
`src/server/Assets/ImportedModels.lua` needs: where the middle of every mesh is, and what the
moving ones turn about.
