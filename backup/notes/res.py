"""res.py <wf id> [names or numbers...] [-k key,key] : the results of a workflow's agents, readable"""
import json,sys
W='/root/.claude/projects/-home-user-mygame/385d5d39-ccd8-5af1-b7ea-089d4d63fc8b/subagents/workflows/'
a=sys.argv[1:]; keys=None
if '-k' in a: i=a.index('-k'); keys=a[i+1].split(','); a=a[:i]+a[i+2:]
rs=[json.loads(l) for l in open(W+a[0]+'/journal.jsonl',errors='replace') if '"type":"result"' in l]
for n,r in enumerate(rs,1):
    x=r.get('result')
    if isinstance(x,str):
        try: x=json.loads(x)
        except Exception: pass
    name=(x.get('name') if isinstance(x,dict) else None) or ''
    if len(a)>1 and str(n) not in a[1:] and name not in a[1:]: continue
    print('=====',n,name,r.get('agentId'))
    if isinstance(x,dict):
        for k,v in x.items():
            if keys and k not in keys: continue
            print('--',k,':',v if isinstance(v,str) else json.dumps(v,ensure_ascii=False,indent=1))
    else: print(x)
