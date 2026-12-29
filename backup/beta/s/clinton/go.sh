B=/tmp/claude-0/s/685061719814/scratchpad/blender/venv311/bin/python; S=/tmp/claude-0/s/685061719814/scratchpad/b80/guns/slot.sh
cd /tmp/claude-0/s/685061719814/scratchpad/beta/s/clinton
# go.sh res samples tag rooms...
res=$1;smp=$2;tag=$3;shift 3
for r in "$@"; do timeout 6600 $S $B -I rooms.py $r $res $smp $tag >log_$r.txt 2>&1 & done; wait
for r in "$@"; do grep -E "^done|Error|error" log_$r.txt | cut -c1-400; python3 -I prev.py $r$tag; done
