#!/bin/sh
# every picture of the finished set into pics/ (about ten minutes on a busy machine)
cd "$(dirname "$0")"; j() { ./job.sh p final.py "$@" samples=20; }
for v in door board bulk rear; do j view=$v real day out=$PWD/pics/$v.png; done
j view=ride sit=0,1,2,4 real out=$PWD/pics/ride_film.png; j view=board sit=1,2,4 real out=$PWD/pics/board_film.png; j view=cockpit real cock out=$PWD/pics/cockpit.png
j view=kit real day out=$PWD/pics/kit_wall.png; j view=pilot real day cock out=$PWD/pics/pilots_seats.png exposure=.5
j studio only=HC_Seats turn=-55 up=28 out=$PWD/pics/HC_Seats.png; j studio only=HC_Kit eye=-3.4,8.4,5.5 look=.3,6.1,-2.8 fov=38 out=$PWD/pics/HC_Kit.png; j studio only=HC_Cockpit,HC_Panel turn=20 up=38 far=.9 out=$PWD/pics/HC_Cockpit.png; j studio only=HC_Panel turn=8 up=8 out=$PWD/pics/HC_Panel.png; j studio only=HC_Cabin eye=-14,9,-1 look=0,6,.4 fov=40 out=$PWD/pics/HC_Cabin.png
echo done > work/pics.done
