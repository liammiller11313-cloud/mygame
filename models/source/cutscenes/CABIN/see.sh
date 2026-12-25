#!/bin/sh
# see.sh "modules" "views" extra...: each view into work/<view>.png, unbaked
m=$1; v=$2; shift 2; exec "$(dirname "$0")"/job.sh see view.py $m view=$v "$@"
