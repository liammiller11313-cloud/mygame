N=/tmp/claude-0/s/685061719814/scratchpad
cd $N/rigb
nice -n 5 python3 -I $N/a80/t7/tests/rig/worlds/watts_worlds.py --rig $N/rigb/tests/rig z79=$N/a80/z79 b76=$N/a80/old/b76 a75=$N/a80/old/a75 c74=$N/a80/old/c74 > $N/a80/w_watts.txt 2>&1
tail -3 $N/a80/w_watts.txt | cut -c1-240
