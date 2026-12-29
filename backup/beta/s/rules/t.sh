P=/tmp/claude-0/s/685061719814/scratchpad/blender/venv311/bin/python
$P -I cards.py k=.5 s=12 x=_t > cards.log 2>&1; $P -I map.py w=1100 h=414 s=14 o=map2.png > map.log 2>&1; touch t.done
