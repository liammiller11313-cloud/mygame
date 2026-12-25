# Where a part sits on a gun

`make_seats.py` writes `src/shared/Config/GunSeats.lua`: for every gun of the workbench the place of each sight, muzzle,
grip, magazine, stock, charm and name plate. Heights of rails, faces and feet are measured on the guns' own meshes
(`models/Guns-*.glb`); what is a judgement of the eye stands in its tables `HAND`, `MAGS`, `CHARM`, `HUNG` and `PLATE`. Change it
there and run it again, never in GunSeats itself:

    python3 models/source/seats/make_seats.py        (numpy, pillow, and `cc` for ras.c; stylua on the PATH)

A gun that has changed: delete `work/` first. `head.lua` and `tail.lua` are the beginning and the end of the file it
writes, `guns_table.py` measures the guns, `geo.py` keeps their triangles, `ras.py` draws them flat to look at.
