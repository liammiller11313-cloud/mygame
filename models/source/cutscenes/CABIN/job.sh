#!/bin/sh
# job.sh name args...: one at a time, two threads, quiet; the log lies in work/name.log
cd "$(dirname "$0")"; n=$1; shift; ( flock 9; nice -n 10 ../../blender/venv/bin/python "$@" > work/$n.log 2>&1; echo "ended $?" >> work/$n.log ) 9>work/lock
