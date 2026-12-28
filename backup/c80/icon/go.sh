#!/bin/bash
# go.sh <folder> <size> <samples> <glb> <names…> : draws the views <folder><name>.json and puts each into the ring; glow stands where the flame is
cd /tmp/claude-0/s/685061719814/scratchpad/c80/icon; F=$1; Z=$2; Q=$3; G=$4; shift 4; mkdir -p $F
for n in "$@"; do (timeout 580 nice -n 6 ../../blender/venv311/bin/python -I lit.py $G $F $Z $Q $F$n.json 2>&1 | grep -E 'FLAME|rror' | cut -c1-200 > $F/f$n.txt; set -- $(cat $F/f$n.txt); python3 -I icon.py $F/$n.png $F/i$n glow=$3,$4,.15 lit=.20) & done; wait; cat $F/f*.txt
python3 -I - $F "$@" <<'P'
import sys
from PIL import Image
D='/tmp/claude-0/s/685061719814/scratchpad/c80/icon/'+sys.argv[1]+'/'; N=sys.argv[2:]; g=Image.new('RGB',(20+len(N)*560+360,760),(28,28,34)); old='/tmp/claude-0/s/685061719814/scratchpad/icons/2134233526.png'
for i,n in enumerate(N): g.paste(Image.open(D+f'i{n}/Lamplighter_pass_icon_512.png'),(20+i*560,20)); g.paste(Image.open(D+f'i{n}/Lamplighter_pass_icon_150.png'),(200+i*560,560))
x=20+len(N)*560; o=Image.open(old).convert('RGB'); g.paste(o.resize((340,340),Image.LANCZOS),(x,20)); g.paste(o.resize((150,150)),(x+95,560)); g.save(D+'all.png')
P
