#!/bin/bash
# A copy of everything unfinished, as a commit on its own branch. Touches no working copy, no index and no other branch.
set -u
N=/tmp/claude-0/s/685061719814/scratchpad; A=/home/user/mygame/.claude/worktrees/alpha80; BR=claude/fading-light-backup
ST=$N/backup/stage; IX=$N/backup/index; rm -f "$IX"; mkdir -p $ST/backup/parts $ST/backup/notes $ST/backup/rescued
# what each builder has changed so far, as a patch against the shared base
cd $N/a80 || exit 1
for d in */; do d=${d%/}; case $d in base|base2|ground2|ground3|join|two) continue;; esac
  if [ -d $d/tree ]; then B=base; case $d in attack-*) B=joined/tree;; esac
    [ -d $B ] && nice -n 10 diff -ruN -x __pycache__ -x models -x target -x '*.orig' -x '*.rej' $B $d/tree > $ST/backup/parts/$d.patch; fi; done
[ -d ground3 ] && nice -n 10 diff -ruN -x __pycache__ -x models ground2 ground3 > $ST/backup/parts/ground3.patch
for d in two/*/; do d=${d%/}; n=${d#two/}; [ -d $d/tree ] || continue; B=ground2; [ -f $d/base ] && B=$(cat $d/base)
  nice -n 10 diff -ruN -x __pycache__ -x models -x target -x '*.orig' -x '*.rej' $B $d/tree > $ST/backup/parts/two-$n.patch; [ -f $d/NOTES.md ] && cp -f $d/NOTES.md $ST/backup/notes/two-$n.md; done
# the joined state (its own small repository) and what the testers have changed on it
[ -d joinrepo/work/.git ] && { git -C joinrepo/work diff --binary p/ground3 all > $ST/backup/parts/joined-all.patch 2>/dev/null; git -C joinrepo/work log --first-parent --format='%h %s' p/ground3~1..all > $ST/backup/notes/joined-all.txt 2>/dev/null; }
for d in att/*/; do d=${d%/}; n=${d#att/}; [ -d $d/tree ] || continue; B=t1base; [ -f $d/base ] && B=$(cat $d/base)base
  [ -d $B ] && nice -n 10 diff -ruN -x __pycache__ -x models -x target -x '*.orig' -x '*.rej' $B $d/tree > $ST/backup/parts/att-$n.patch; done
# what the four builders of the 80b polish have changed against the release
for d in fix/*/; do d=${d%/}; n=${d#fix/}; [ -d $d/tree ] || continue
  nice -n 10 diff -ruN -x __pycache__ -x models -x target -x '*.orig' -x '*.rej' rel80a $d/tree > $ST/backup/parts/fix-$n.patch; [ -f $d/NOTES.md ] && cp -f $d/NOTES.md $ST/backup/notes/fix-$n.md; done
# what the last look at 80b has changed on the joined version
for n in evening screens hands; do d=$N/b80/last/$n; [ -d $d/tree ] || continue
  nice -n 10 diff -ruN -x __pycache__ -x models -x '*.orig' -x '*.rej' $N/b80/last/base $d/tree > $ST/backup/parts/last-$n.patch; [ -f $d/NOTES.md ] && cp -f $d/NOTES.md $ST/backup/notes/last-$n.md; done
cp -f $N/a80/join/join.py $N/a80/join/solve.py $N/rigall.py $N/res.py $ST/backup/notes/ 2>/dev/null
mkdir -p $ST/backup/b80guns; for g in MAC10 P90 DesertEagle LeverAction Crossbow; do mkdir -p $ST/backup/b80guns/$g; cp -f $N/b80/guns/models/source/guns/$g/*.py $N/b80/guns/models/source/guns/$g/*.json $ST/backup/b80guns/$g/ 2>/dev/null; done; cp -f $N/b80/guns/models/*.py $N/b80/guns/workflow.js $N/b80/guns/slot.sh $ST/backup/b80guns/ 2>/dev/null
mkdir -p $ST/backup/rel_and_bal $ST/backup/puzzle_final; cp -f $N/rel/*.py $N/release.py $N/off.py $N/riglist.py $N/wfnow.py $N/bal/*.py $N/bal/*.luau $N/bal/*.txt $N/bal/q.jsonl $N/w1.sh $ST/backup/rel_and_bal/ 2>/dev/null; for g in CAN KEY FUSE CASE BOX; do cp -f $N/a80/two/can/tree/models/source/puzzle/$g/final/*.glb $ST/backup/puzzle_final/ 2>/dev/null; done
# the two weapons of the game passes: how they are made, their order and what is agreed about them
mkdir -p $ST/backup/c80; for g in Lamplighter FourthOfJuly; do mkdir -p $ST/backup/c80/$g; cp -f $N/c80/models/source/guns/$g/*.py $N/c80/models/source/guns/$g/*.json $ST/backup/c80/$g/ 2>/dev/null; done
cp -f $N/c80/SPECIALS.md $N/c80/models/pack.py $N/c80/look/july_pass_icon.png $N/a80/att/special/*.md $ST/backup/c80/ 2>/dev/null
mkdir -p $ST/backup/c80/icon; cp -f $N/c80/icon/icon.py $N/c80/icon/lit.py $N/c80/icon/go.sh $N/c80/icon/v11f.json $N/c80/for_owner/Lamplighter_pass_icon.png $ST/backup/c80/icon/ 2>/dev/null
cp -f $N/a80/CONTRACT.md $N/a80/CONTRACT2.md $ST/backup/notes/ 2>/dev/null
cp -f $N/a80/join/merge3.py $N/pcheck.sh $N/backup/backup.sh $N/backup/models.py $ST/backup/notes/ 2>/dev/null
cp -rf $N/rescued/tree/. $ST/backup/rescued/ 2>/dev/null
mkdir -p $ST/backup/ideas/lamplighter $ST/backup/ideas/july $ST/backup/ground2; cp -f $N/ideas/lamplighter/*.py $N/ideas/lamplighter/SHEET.png $ST/backup/ideas/lamplighter/ 2>/dev/null; cp -f $N/ideas/lamplighter/src/*.py $ST/backup/ideas/lamplighter/ 2>/dev/null; cp -f $N/ideas/july/*.py $N/ideas/july/SHEET.png $ST/backup/ideas/july/ 2>/dev/null
[ -d base2 ] && nice -n 10 diff -ruN -x __pycache__ -x models base base2 > $ST/backup/parts/quick-merge.patch; [ -d ground2 ] && nice -n 10 diff -ruN -x __pycache__ -x models base2 ground2 > $ST/backup/parts/ground2.patch
nice -n 10 python3 -I $N/backup/models.py $N $ST/backup/models; mkdir -p $ST/backup/plans; cp -f $N/b80/*.md $ST/backup/plans/ 2>/dev/null
# the Beta plan: ideas, the common look, how each sketch is drawn, the page, and the twelve finished sprays (no private words)
BT=$ST/backup/beta; mkdir -p $BT/kit $BT/page $BT/sprays $BT/s; cp -f $N/beta/ORDER.md $N/beta/world.txt $BT/ 2>/dev/null; cp -f $N/beta/kit/*.css $N/beta/kit/*.js $N/beta/kit/*.html $BT/kit/ 2>/dev/null
for f in ideas.txt page/index.html; do sed -E 's/[Cc]ousins/family/g; s/[Cc]ousin/relative/g; s/spacecase201/the owner/Ig' $N/beta/$f > $BT/$f; done; cp -f $N/beta/page/imgs.py $N/beta/page/look.js $N/beta/page/map.json $BT/page/ 2>/dev/null
for d in road volt clinton blocks sprays sprays/art pages friends rules; do mkdir -p $BT/s/$d; for e in py html js css sh json luau; do for f in $N/beta/s/$d/*.$e; do [ -f "$f" ] && [ $(stat -c %s "$f") -lt 300000 ] && cp -f "$f" $BT/s/$d/; done; done; done
[ -f $BT/sprays/12-alpha.webp ] || python3 -I $N/backup/sprays.py $N/beta/s/sprays $BT/sprays
# alpha 80d: the order, what each builder has changed on the common ground, and the tools for the maps (never a map itself)
mkdir -p $ST/backup/d80 $ST/backup/maps3d; cp -f $N/d80/ORDER.md $N/d80/join.py $ST/backup/d80/ 2>/dev/null
for d in $N/d80/*/ $N/d80/att/*/; do n=$(basename $d); [ -d $d/tree ] || continue; B=$N/d80/ground; [ -f $d/base ] && B=$N/d80/$(cat $d/base); [ -d $B ] || continue
  nice -n 10 diff -ruN -x __pycache__ -x models -x '*.orig' -x '*.rej' $B $d/tree > $ST/backup/parts/d80-$n.patch; [ -f $d/NOTES.md ] && cp -f $d/NOTES.md $ST/backup/notes/d80-$n.md; done
[ -d $N/maps3d ] && (cd $N/maps3d && find . -type f \( -name '*.py' -o -name '*.rs' -o -name '*.toml' -o -name '*.md' -o -name '*.sh' \) -not -path '*/target/*' -size -200k -exec cp --parents -f {} $ST/backup/maps3d/ \; 2>/dev/null)
cat > $ST/backup/README.md <<'R'
# A backup, not a version to play

This branch holds unfinished work, so that it survives a change of the machine it is made on. **Do not pull it into Studio.**
The game is on `claude/fading-light-roblox-game-flg5ig`.

`backup/parts/*.patch` are the parts that are being built (each against the commit this branch began with), `backup/notes` how they
belong together, and `src`, `docs` and `tests` the working copy they are joined in.
R
export GIT_INDEX_FILE=$IX
G="git -C $A"
$G read-tree HEAD || exit 1
$G add -A -- . 2>/dev/null
git --git-dir=$($G rev-parse --absolute-git-dir) --work-tree=$ST add -f -A -- backup || exit 1
T=$($G write-tree) || exit 1
P=$(cat $N/backup/last 2>/dev/null); [ -n "$P" ] && [ "$($G rev-parse "$P^{tree}" 2>/dev/null)" = "$T" ] && { echo "$(TZ=America/Chicago date +%H:%M) nothing new"; exit 0; }
H=$($G rev-parse HEAD); PAR="-p ${P:-$H}"; [ -n "$P" ] && ! $G merge-base --is-ancestor $H $P 2>/dev/null && PAR="$PAR -p $H"
C=$(printf 'Backup of unfinished work, %s\n\nCo-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>\nClaude-Session: https://claude.ai/code/session_01APoBAWPsfXEbr9BUmDTB3v\n' "$(TZ=America/Chicago date '+%d %b %H:%M CST')" | $G commit-tree $T $PAR) || exit 1
unset GIT_INDEX_FILE
for w in 0 5 15 40 90; do sleep $w; $G push -q ${FORCE:-} origin "${C}:refs/heads/${BR}" 2>$N/backup/push.err && { echo $C > $N/backup/last; echo "$(TZ=America/Chicago date +%H:%M) saved $C ($(du -sm $ST | cut -f1) MB of parts)"; exit 0; }; done
echo "$(TZ=America/Chicago date +%H:%M) PUSH FAILED: $(tail -2 $N/backup/push.err)"; exit 1
