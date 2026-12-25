#!/bin/bash
# both files, one after the other: both.sh [samples]
cd "$(dirname "$0")"; for i in ${2:-1 2}; do ./run.sh build.py $i ${1:-4} > log$i.txt; done; echo done >> log2.txt
