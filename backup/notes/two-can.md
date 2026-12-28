# The things of the towers' puzzles out of Blender: notes for the documents

Five groups in one file, `models/Puzzle-1.glb`: the gas can, the key, the fuse, its case, the junction box. New files:
`models/Puzzle-1.glb` (made by `models/pack_puzzle.py`), `src/server/Assets/ImportedPuzzle.lua`,
`src/server/Assets/ImportedPuzzlePieces.lua` (written by the pack), `src/server/Round/Campaign/TowerPuzzleMeshes.lua`,
`models/source/puzzle/`. Changed: `TowerPuzzleThings.lua` and `TowerPuzzleModels.lua` (ask for the meshes first),
`ImportedSet.lua` (knows the file's name, and takes the empty model round an import away with it), `init.server.lua` (one more `settle`), `scripts/imports.py` (one more file),
`scripts/campaign_puzzles.py` (measures the meshes of the box against the tower too), `.gitignore`.

## docs/CAMPAIGN.md

Under "You build nothing else: the junction box, the fuse and its case, the cans, the key ...":

> All of these can look much better than what the game lays out of parts: they are modeled in `models/Puzzle-1.glb`.
> Import that file once, as the living room of the film (Import 3D, change nothing, drag `Puzzle-1` out of the Workspace
> into **ReplicatedStorage > Assets**, save). The Output says
> `[Fading Light] what the light towers' puzzles ask for is the one out of Puzzle-1.glb: all 21 pieces.`
> Without it everything looks as before. When a piece is missing the thing it belongs to is laid out of parts, and the
> others are not. The orange band, the tag and the element of the fuse glow in both. The faces of the box (the screen, the
> keypad, the switches, the lamps ...) are the game's own in both.

## docs/ARCHITECTURE.md

- In the list of `Round/Campaign/`: after `TowerPuzzleThings`: "`TowerPuzzleMeshes` (the can, the key, the fuse, its case and
  the junction box as meshes, where the place has `Puzzle-1.glb`; `TowerPuzzleThings` and `TowerPuzzleModels` ask it first and
  lay their rows when it answers nil)".
- In the table of `Assets/`, after ImportedSmith:
  `| Assets/ImportedPuzzle.lua, ImportedPuzzlePieces.lua | (none, helpers) | what the owner imported for the towers' puzzles, laid out in ReplicatedStorage (FL_TowerPuzzles); the second is written by models/pack_puzzle.py |`

## The tester's list

- [ ] Import `Puzzle-1.glb`, press Play, read the line above in the Output.
- [ ] Campaign, a tower that wants FUEL: the can on the ground, its orange band glowing in the dark; pick it up, carry it, drop it.
- [ ] Campaign, a tower that wants the KEY: the key on the ground with its glowing tag, at the hip, and in the lock of the box.
- [ ] Campaign, the tower that wants the FUSE: the open case, the fuse in the middle bed, its element glowing through the glass;
      at the hip; in the clips of the box, dark at first and lit once the wires are joined.
- [ ] Every junction box: the screen and the words on the rail (MAIN FUSE, ENTER CODE ...) can be read, JB-1 stands on the
      number plate, the door is folded back on the side away from the tower's own panel, and WIRING DIAGRAM on it is not mirrored.

## How the box is put together

- `PZ_Box` is always there; `PZ_BoxSigns` (the two plates) on every box but the one with the torn wiring bay, whose hatch hangs
  there. `PZ_BoxDoorR` / `PZ_BoxDoorL` with `PZ_BoxPapersR` / `PZ_BoxPapersL`: one side of them. `PZ_BoxPipeL` / `PZ_BoxPipeR` on a box
  that hangs on the tower, `PZ_BoxStand` on one that stands on the ground (made for JunctionHeight 3.55: for any other height the
  stand is laid out of parts).
- Unseen parts keep what the game asks for by its place: `Body` (the box's PrimaryPart), `Base` (the case's), and the two that are
  written on, `Rail` and `Box Plate`.

## One more group in the same file

1. `models/source/puzzle/<GROUP>/build.py`: NAME, MOST, FLOOR, GLOW, HANDS, CLAY, CAMS and `shape()`; `looks.py` with LOOKS. See
   the others; `group.py` says which words `build.py` takes. Names of pieces: `PZ_...`. `coat.py` has rust, chips, mud, stencils,
   raised letters, scratches; `letters.py` the block letters, flat and as outlines.
2. One line in GROUPS of `models/pack_puzzle.py`: folder, most triangles, where its 0, 0, 0 lies in the file (beside the others).
3. `python3 models/pack_puzzle.py` writes `Puzzle-1.glb` and `ImportedPuzzlePieces.lua`.
4. One entry in THINGS of `Round/Campaign/TowerPuzzleMeshes.lua`: piece, the name its part has in the game, `glow` for what shines.
   What the thing's function in TowerPuzzleModels or TowerPuzzleThings answers has to be there under the same name.
5. Do not call the file Puzzle-2 before Puzzle-1 has been given to the owner.

## For whoever joins this

- `puzzle_meshes.luau` (beside this file) is a scenario for `tests/rig/server.py`: `import=good` (the default), `none`, `short`. It covers all five groups and
  reads the pieces out of the tree's `ImportedPuzzlePieces.lua`. It can go into `tests/rig/scenarios/` as it is.
- `puzzle_ways.luau` (beside this file) is a second one: every way the file can come into a place (`way=assets`, `twice`, `both`,
  `workspace`, `beside`, `half`, `few`, `gray`, `huge`), which things are meshes then, and that nothing is left lying about.
- The .glb, `ImportedPuzzlePieces.lua` and the `pieces.json` belong together: take all of them or none.
- The importer's meshes are seen from their outside only. Whoever changes a shape looks at it once with its backs in a loud
  color: an open ring, or a plate seen from behind, is a hole in the game and looks whole in Blender.
- The tag hangs on a real ring now: its middle lies 0.17 studs farther from the bow than the block's did. Nothing in the game
  asks for its place; the light on it moves along.
- `models/source/puzzle/before_after.py <folder>` makes the pictures out of the packed file and the rows CAN and KEY.
- In `models/source/puzzle/*/final/` the .glb and the pictures are not for the repository (`.gitignore`), `pieces.json` is.
  `pack_puzzle.py` needs the .glb there, so keep those folders somewhere for as long as a group may still be changed.
- `models/source/puzzle/before_after_box.py <folder>` makes the pictures of the fuse, the case and the box, before and after.
- The pictures inside the .glb files are kept in steps of 2 (color, normals) and 4 (metal, rough) of 255 (`lighter` in group.py):
  a third less to import, and nothing one can see. 12 MB is the limit the pack holds the file to.
