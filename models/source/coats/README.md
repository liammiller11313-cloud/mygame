# Paint for the guns

`make_coats.py` paints a coat for every gun and pattern into the gun's own unwrap, `out/<gun>/<Pattern>.png`, and
`models/pack_coats.py out` makes `models/Paint-1.glb` and `Paint-2.glb` of them, which the owner imports.
`src/shared/Util/GunPaint.lua` says how a coat becomes a paint of two colors.

    python3 models/source/coats/make_coats.py M4A1            (numpy, pillow, and `cc` for ray.c; about a minute a gun)
    python3 models/source/coats/make_coats.py bench           (every gun of the workbench)
    python3 models/pack_coats.py models/source/coats/out

When a gun's unwrap changes in its Guns file, its coats have to be made again: delete `cache/<gun>_*.npz` first.
`preview.py` draws a painted gun as Roblox mixes it (Python with Blender in it). `paints.py` has the colors of
`GunsmithConfig.Paints` for it.
