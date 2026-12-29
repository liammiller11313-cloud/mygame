# The owner's maps as small 3D models for the FLY ON picture

1. Put the owner's files into `in/` (any names; `.rbxm`, `.rbxmx`, one file a map, or one file or place with all of them in it).
2. `P=$N/blender/venv311/bin/python; cd $N/maps3d` (if `reader/target/release/mapread` is gone: `cargo build --release --manifest-path reader/Cargo.toml`).
3. `$P -I run.py read` finds the four maps in the files, writes `out/<Map>.json` and the measuring tour `out/<Map>_tour.md` (houses with size, floors, doors, windows, stairs; kinds of parts; what is not in the file).
4. `$P -I run.py look` draws each map alone: `out/<Map>_top.png` (from above, a grid in studs, the chosen piece framed in red) and `out/<Map>_look.png` (that piece from four sides). `only=Clinton` for one.
5. In `maps.json` set what the pictures tell: `center`, `width` (studs across; smaller = larger houses), `yaw` (the best of the four sides), `off`/`cut` for a roof or ceiling (a ceiling over most of a map goes by itself), `textures` and `meshes` for what the file only has numbers of. Every word is explained in the file's first lines.
6. `$P -I run.py try` is the whole scene, small, in about a minute of computing; back to 5 until each map is known at first sight.
7. `$P -I run.py final` makes `out/map.png` (2232 x 840) and the finished sketch `out/sketch12.png`. A map whose file has not come keeps its made-up model.
8. The files are only read: nothing in them is run and nothing is fetched; a broken one says in one line what is wrong with it.
9. Tried with `test/make.py` (maps of our own, broken files), `test/check.sh`; pictures of that in `test/look/`.
10. `read`, `look` and `try` take other folders too: `run.py read <folder> out=<folder>/ cfg=<file>`.
