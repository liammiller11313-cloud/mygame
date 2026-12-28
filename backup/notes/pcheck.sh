#!/bin/bash
# pcheck.sh <tree> [outdir] : every check script of the project, four at a time; prints name, exit code, seconds, last line
T=$1; O=${2:-/tmp/claude-0/s/685061719814/scratchpad/pcheck_$(basename $T)}; mkdir -p $O; cd $T
one(){ s=$1; n=$(basename $s .py); t0=$(date +%s); timeout 600 python3 -I $s > $O/$n.txt 2>&1; c=$?; echo "$n exit $c $(( $(date +%s)-t0 ))s | $(tail -n 1 $O/$n.txt | cut -c1-150)"; }
export -f one; export O
ls scripts/*.py | grep -v -E "modelkit|github" | xargs -P ${P:-4} -I{} bash -c 'one {}'
