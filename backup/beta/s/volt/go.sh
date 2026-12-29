#!/bin/bash
/tmp/claude-0/s/685061719814/scratchpad/b80/guns/slot.sh /tmp/claude-0/s/685061719814/scratchpad/blender/venv311/bin/python -I build.py -- "$@" 2>&1 | grep -iE "error|Traceback|line [0-9]+|Saved|Time:" | tail -8
