#!/bin/bash
# the pictures in pics/ (needs ../CABIN/final): one after the other
cd "$(dirname "$0")"
./run.sh see.py day cabin samples=24 size=1280x720 "pics/heli_day.png|-21,8,-25|0.5,6.6,1.5|38" "pics/heli_door.png|-13.6,5.8,7.2|-3.6,5.6,-.6|46" "pics/heli_tail.png|-15,13,32|0,9,12|42"
./run.sh see.py night cabin people samples=24 size=1280x720 exposure=.6 "pics/night_boarding.png|-15.5,4.2,8.5|-4,5.2,-1|46" "pics/night_ride.png|-11.05,10.5,6.15|-7.05,3.5,-6.35|60" "pics/night_landing.png|-27,3,-34|0,8,2|34"
./run.sh see.py day cabin samples=24 size=1280x720 fly "pics/from_below.png|-14,-11,-22|0,6,2|46"
./run.sh see.py day samples=24 size=960x540 fly bare "pics/right_side.png|40,7,5|0,7,5|34" "pics/hub.png|-3.5,15.8,-4|0,13.2,.4|45" "pics/front.png|0,6,-34|0,8,0|30"
echo done >> see2.txt
P=../../blender/venv/bin/python; for i in Hull:-40 Cowling:-140 DoorSlid:-80 Glass:-40 Boom:-60 Skids:-40 MainRotor:30 TailRotor:30 Searchlight:150; do n=${i%:*}; nice -n 10 $P -B ../../film71/blend/tool/look.py final studio only=HC_$n turn=${i#*:} up=24 samples=16 size=720x405 out=pics/piece_$n.png > /dev/null 2>&1; done; echo pieces >> see2.txt
