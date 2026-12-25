#!/bin/bash
# run.sh views...: one after the other in the background, log in work/scene.txt
cd "$(dirname "$0")"; rm -f work/sdone; nice -n 10 ../../blender/venv/bin/python scene.py views.json "$@" > work/scene.txt 2>&1; touch work/sdone
