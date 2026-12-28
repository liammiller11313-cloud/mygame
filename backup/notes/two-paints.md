# Notes for the documents, from the six paints

## docs/ARCHITECTURE.md

Beside the row of `GunPaint.lua` (in the table with `Shared/Util/GunParts.lua`), or as a row under it:

| `Shared/Util/GunPaint.lua` | *(none, a helper)* | `worn(weaponId, paint)` says which pattern a paint has on a gun in this place: its own, or the one its row names as `like` while its own was not imported (the six of THE LONG NIGHT, `models/Paint-3.glb`). Whoever looks for a coat asks there and never reads `paint.pattern` for it |

Under THE LONG NIGHT, "ADDING A SEASON":

- A new paint needs a pattern (a function in `models/source/coats/make_coats.py`, its name in a tuple of its own beside `NIGHT`), a `like`, and a Paint file with the next free number: `pack_coats.py <folder> first=4 patterns=...`. It never writes over a Paint file that has other patterns in it.
- No pattern's name may begin with another's (`ImportedSmith.coatOf`).

## docs/GUNSMITH.md, models/README.md, models/source/coats/README.md

Changed already (the fifth file, the line in the Output, one look at LATE EDITION, how the file is made).

## The tester's list (docs/PLAYTEST_ALPHA_80A.md)

- Without `Paint-3.glb`: the Output says "the paints of THE LONG NIGHT wear older patterns until Paint-3.glb is imported. Nothing is broken." RAIN and CRACKED are tigers then, the other four are camouflage, each in its own two colors. No gun is one flat color.
- With it: "the 6 paints of THE LONG NIGHT are in, for 31 guns." LATE EDITION on the M4A1 is dark print on light paper.
- The painted tins beside the six cans in the drawer each show their own pattern.
- In first person: is the pattern on a rifle sharp enough? It is half as fine as WOODLAND is.
