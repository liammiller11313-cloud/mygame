# Models made for this game

Guns modeled in Blender. Rojo does not bring these in: Roblox only draws a mesh that was
uploaded, and Studio's **Import 3D** is what uploads one. The steps are in
[`docs/WEAPON_MODELS.md`](../docs/WEAPON_MODELS.md#the-guns-out-of-blender).

| file | what it is |
|---|---|
| `Sawn-Off.glb` | the Sawn-Off: five meshes, one set of 1024 textures, all of it in this one file |
| `Guns-1.glb` | the UMP-45 and the M1911A1, each with textures of its own |
| `textures/` | the same pictures one by one, for the day an import comes in without them |
| `pack.py` | how guns out of Blender become such a file, and numbers for the game |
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
list like it, for the ones that never do, such as the bead of a front sight. Then

    python3 models/pack.py models/Guns-1.glb UMP45=<folder> M1911A1=<folder>

puts the guns into one file, gives every mesh a name nobody else's has, keeps each `gun.json`
under `source/guns/`, and writes `src/server/Assets/ImportedGuns.lua` out of all of them.
