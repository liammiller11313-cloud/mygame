#!/bin/bash
cd "$(dirname "$0")"; rm -f work/bdone; nice -n 10 ../../blender/venv/bin/python build.py "$@" > work/bake.txt 2>&1; echo "exit $?" >> work/bake.txt; touch work/bdone
