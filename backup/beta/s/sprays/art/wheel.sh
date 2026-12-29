#!/bin/bash
D=/tmp/claude-0/s/685061719814/scratchpad/beta/s/sprays; R=/home/user/mygame
P=$(python3 -I -c "
import json,glob
o=['01','02','03','04','05','06','07','10'];print(json.dumps({'rbxassetid://9900%d'%(i+1):glob.glob('$D/%s-*.png'%n)[0] for i,n in enumerate(o)}))")
python3 -I $R/tests/rig/screens.py $D/tree $D/art/wheel.luau pc1080 name=new out=$D/out 2>&1 | tail -4; PICTURES="$P" BACK=transparent NOBUTTONS=1 node $D/art/render2.js $D/out/wheel_pc1080__new.json
