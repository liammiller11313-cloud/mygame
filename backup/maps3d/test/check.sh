#!/bin/bash
# everything that can be proved without a picture: the reader on good and broken files, the shapes, the tour
cd "$(dirname "$0")/.." || exit 1
PY=${PY:-../blender/venv311/bin/python}; bad=0
$PY -I test/make.py > /dev/null || exit 1
for n in Zombieville Clinton Crossroads Backrooms; do
  for e in rbxm rbxmx; do reader/target/release/mapread test/in/$n.$e test/tmp/$n.$e.json --map $n | grep -v "^NOTE" || bad=1; done
  cp test/tmp/$n.rbxm.json test/tmp/$n.json
  $PY -I -c "import json,sys;a,b=[json.load(open('test/tmp/$n.'+e+'.json')) for e in('rbxm','rbxmx')];ok=all(a[k]==b[k] for k in('parts','nodes','geoms','classes'));print('   the binary and the XML file say the same' if ok else 'THE TWO FILES DIFFER');sys.exit(not ok)" || bad=1
done
reader/target/release/mapread test/big/Shapes.rbxm test/tmp/Shapes.json | head -1; reader/target/release/mapread test/big/Big.rbxm test/tmp/Big.json --map Big
echo "--- broken files: each must end in one line (OK or BAD), never in a crash"
for f in test/bad/*; do o=$(timeout 60 reader/target/release/mapread "$f" test/tmp/bad.json 2>&1); c=$?; case "$c:$o" in 0:OK*|1:BAD*) ;; *) echo "CRASH $c $f"; bad=1;; esac; done; echo "$(ls test/bad | wc -l) tried"
echo "--- shapes"; $PY -I test/check_shapes.py 2>/dev/null | grep -v "^ok"; [ "${PIPESTATUS[0]}" = 0 ] || bad=1
echo "--- the measuring tour against houses whose doors and windows are known"; $PY -I test/check_tour.py
echo "--- building the maps"; $PY -I test/quick.py test/tmp/Zombieville.json,test/tmp/Clinton.json,test/tmp/Crossroads.json,test/tmp/Backrooms.json,test/tmp/Big.json 2>/dev/null || bad=1
[ $bad = 0 ] && echo "ALL GOOD" || echo "SOMETHING IS WRONG"
