#!/usr/bin/env python3
"""difficulty.py <tree> [go] : puts the measured rounds of bal/q.jsonl into docs/DIFFICULTY.md in place of the second table (the test engine's own players) and the words under it."""
import json,sys,collections
N='/tmp/claude-0/s/685061719814/scratchpad'
p=sys.argv[1]+'/docs/DIFFICULTY.md'; go='go' in sys.argv[2:]
rows=collections.defaultdict(list)
for l in open(N+'/bal/q.jsonl'):
    r=json.loads(l)
    if r.get('outcome'): rows[r['label']].append(r)
NAMES=[('Classic',[('C1_new','one player who has never played, EASY'),('C1_79z','one player, alpha 79z'),('C1_Easy','one player, EASY'),('C1_Medium','one player, MEDIUM'),('C1_Hard','one player, HARD'),
  ('C3_new','three who have never played, EASY'),('C4_79z','four, alpha 79z'),('C4_Easy','four, EASY'),('C4_Medium','four, MEDIUM'),('C4_Hard','four, HARD'),('C4_Devil','four, DEVIL'),
  ('C4_Medium_good','four good ones, MEDIUM'),('C4_Hard_good','four good ones, HARD'),('C4_Devil_good','four good ones, DEVIL')]),
 ('Campaign',[('M1_79z','one player, alpha 79z'),('M1_Easy','one player, EASY'),('M1_Medium','one player, MEDIUM'),('M1_Hard','one player, HARD'),
  ('M4_new','four who have never played, EASY'),('M4_79z','four, alpha 79z'),('M4_Easy','four, EASY'),('M4_Medium','four, MEDIUM'),('M4_Hard','four, HARD'),('M4_Devil','four, DEVIL'),('M4_Hard_good','four good ones, HARD'),('M4_Devil_good','four good ones, DEVIL')])]
out=[]
out.append("The same with the test engine's own players (`tests/rig/bench.py`, Zombieville, skill 0.5; those who have never played")
out.append("0.2 and with what the game does for newcomers, good ones 1). They aim about as well, are slower to understand what is going")
out.append("on, step out of acid and fire, put work down to fight, and are given the light towers' puzzles for nothing. They nail no")
out.append("boards and do none of the radio's jobs:")
out.append('')
out.append('| | rounds | won | the wave they got to | went down, each |')
out.append('|---|---|---|---|---|')
for mode,cells in NAMES:
    for key,name in cells:
        rs=rows.get(key) or []
        if not rs: continue
        won=sum(1 for r in rs if r['won']); wave=sum(r['wave'] for r in rs)/len(rs)
        downs=[x['downs'] for r in rs for x in r['players']]
        out.append(f"| {mode}, {name} | {len(rs)} | {won} | {wave:.1f} | {sum(downs)/len(downs):.1f} |")
out.append('')
text='\n'.join(out)
s=open(p).read()
a=s.index("The same with the test engine's own players"); b=s.index("What was aimed at, for average players"); c=s.index("## To change something")
print(text); print('---- what stands under it now:'); print(s[b:c])
if go:
    words=open(N+'/rel/difficulty_words.md').read().strip()+'\n\n'
    open(p,'w').write(s[:a]+text+'\n'+words+s[c:]); print('written')
