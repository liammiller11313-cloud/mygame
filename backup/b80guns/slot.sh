#!/bin/bash
# slot.sh <command ...> : waits for one of the free places (their number is in slots/n) and runs the command nicely in it
S=/tmp/claude-0/s/685061719814/scratchpad/b80/guns/slots
while true; do for i in $(seq 1 "$(cat $S/n)"); do exec 9>"$S/$i.lock"; if flock -n 9; then nice -n 14 "$@"; exit $?; fi; done; sleep 1; done
