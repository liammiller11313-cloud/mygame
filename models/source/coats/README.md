# Paint for the guns

`make_coats.py` paints a coat for every gun and pattern into the gun's own unwrap, `out/<gun>/<Pattern>.png`, and
`models/pack_coats.py out` makes `models/Paint-1.glb` and `Paint-2.glb` of them, which the owner imports.
`src/shared/Util/GunPaint.lua` says how a coat becomes a paint of two colors.

    python3 models/source/coats/make_coats.py M4A1            (numpy, pillow, and `cc` for ray.c; about a minute a gun)
    python3 models/source/coats/make_coats.py bench           (every gun of the workbench)
    python3 models/pack_coats.py models/source/coats/out
    python3 models/pack_gold.py models/source/coats/out

The six patterns of THE LONG NIGHT (RAIN, STATIC, CRACKED, LATE EDITION, CANDLE WAX, STREET LAMPS) go into a file of their own, at 512
and in few shades, so that all guns are one import. Only the newspaper keeps 1024 on a long gun: small print is lost otherwise.

    python3 models/source/coats/make_coats.py bench set=night                                     (into out_night, about two minutes a gun)
    python3 models/pack_coats.py models/source/coats/out_night first=3 patterns=night             (models/Paint-3.glb, and no other)

Guns that come later get a file with everything for them, their gold as well. `Paint-4.glb` was made like this, once each of the five had been
painted by day and by night:

    python3 models/pack_coats.py models/source/coats/out also=models/source/coats/out_night first=4 patterns=all guns=MAC10,P90,DesertEagle,LeverAction,Crossbow

`pack_gold.py` makes `models/Gold-1.glb` of `Gilt.png` and `Gilt_normal.png`: the gun in gold, with what the gold mirrors in the
picture. The game wears it as it is. `Gold.png` is the first try at gold, which no gun wears any more.

When a gun's unwrap changes in its Guns file, its coats have to be made again: delete `cache/<gun>_*.npz` first.
`preview.py` draws a painted gun as Roblox mixes it (Python with Blender in it; for GOLD it still draws `Gold.png`). `paints.py` has the colors of
`GunsmithConfig.Paints` for it.
