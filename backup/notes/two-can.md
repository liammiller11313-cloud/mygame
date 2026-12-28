# The gas can and the key out of Blender: notes for the documents

What is new: `models/Puzzle-1.glb` (made by `models/pack_puzzle.py`), `src/server/Assets/ImportedPuzzle.lua`,
`src/server/Assets/ImportedPuzzlePieces.lua` (written by the pack), `src/server/Round/Campaign/TowerPuzzleMeshes.lua`,
`models/source/puzzle/`. Changed: `TowerPuzzleThings.lua` (asks for the meshes first), `ImportedSet.lua` (knows the file's
name), `init.server.lua` (one more `settle`), `scripts/imports.py` (one more file), `.gitignore`.

## docs/CAMPAIGN.md

Under "You build nothing else: the junction box, the fuse and its case, the cans, the key ...":

> The gas can and the key can look much better than what the game lays out of parts: they are modeled in
> `models/Puzzle-1.glb`. Import that file once, as the living room of the film (Import 3D, change nothing, drag `Puzzle-1`
> out of the Workspace into **ReplicatedStorage > Assets**, save). The Output says
> `[Fading Light] what the light towers' puzzles ask for is the one out of Puzzle-1.glb: all 7 pieces.`
> Without it everything looks as before. When a piece is missing the thing it belongs to is laid out of parts,
> and the other one is not. The orange band and the tag glow in both.

(Take the line from the Output of the finished build: the number grows with every group that is added.)

## docs/ARCHITECTURE.md

- In the list of `Round/Campaign/`: after `TowerPuzzleThings`: "`TowerPuzzleMeshes` (the can and the key as meshes, where the
  place has `Puzzle-1.glb`; `TowerPuzzleThings` asks it first and lays its rows when it answers nil)".
- In the table of `Assets/`, after ImportedSmith:
  `| Assets/ImportedPuzzle.lua, ImportedPuzzlePieces.lua | (none, helpers) | what the owner imported for the towers' puzzles, laid out in ReplicatedStorage (FL_TowerPuzzles); the second is written by models/pack_puzzle.py |`

## The tester's list

- [ ] Import `Puzzle-1.glb`, press Play, read the line above in the Output.
- [ ] Campaign, a tower that wants FUEL: the can on the ground, its orange band glowing in the dark; pick it up, carry it, drop it.
- [ ] Campaign, a tower that wants the KEY: the key on the ground with its glowing tag, at the hip, and in the lock of the box.

## One more group in the same file (the fuse, its case, the junction box)

1. `models/source/puzzle/<GROUP>/build.py`: NAME, MOST, FLOOR, GLOW, HANDS, CLAY, CAMS and `shape()`; `looks.py` with LOOKS. See
   CAN and KEY; `group.py` says which words `build.py` takes. Names of pieces: `PZ_...`. `coat.py` has rust, chips, mud, stencils,
   raised letters, scratches; `letters.py` the block letters, flat and as outlines.
2. One line in GROUPS of `models/pack_puzzle.py`: folder, most triangles, where its 0, 0, 0 lies in the file (beside the
   others: the can at x 0, the key at x 2.6).
3. `python3 models/pack_puzzle.py` writes `Puzzle-1.glb` and `ImportedPuzzlePieces.lua`.
4. One entry in THINGS of `Round/Campaign/TowerPuzzleMeshes.lua`: piece, the name its part has in the game, `glow` for what shines.
   What the thing's function in TowerPuzzleModels or TowerPuzzleThings answers has to be there under the same name.
5. Do not call the file Puzzle-2 before Puzzle-1 has been given to the owner.

## For whoever joins this

- `puzzle_meshes.luau` (beside this file) is a scenario for `tests/rig/server.py`: `import=good` (the default), `none`, `short`. It
  reads the pieces out of the tree's `ImportedPuzzlePieces.lua`. It can go into `tests/rig/scenarios/` as it is.
- The tag hangs on a real ring now: its middle lies 0.17 studs farther from the bow than the block's did. Nothing in the game
  asks for its place; the light on it moves along.
- `models/source/puzzle/before_after.py <folder>` makes the pictures out of the packed file and the rows CAN and KEY.
- In `models/source/puzzle/*/final/` the .glb and the pictures are not for the repository (`.gitignore`), `pieces.json` is.
  `pack_puzzle.py` needs the .glb there, so bring those folders along until the last group is packed.
- The file is 5.3 MB with these two groups; 12 MB is the limit the pack holds it to.
