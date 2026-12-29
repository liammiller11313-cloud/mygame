P=/tmp/claude-0/s/685061719814/scratchpad/blender/venv311/bin/python
$P -I map.py w=2232 h=840 s=64 o=map.png > map.log 2>&1; $P -I cards.py k=1 s=80 only=acid,gold,lead,heads > cardsf.log 2>&1; touch f1.done
