"""wfnow.py <wf id> ... : what each agent of a workflow last did (time since, last text or tool)"""
import json,sys,os,glob,time
D='/root/.claude/projects/-home-user-mygame/385d5d39-ccd8-5af1-b7ea-089d4d63fc8b/subagents/workflows/'
for w in sys.argv[1:]:
    print('==',w)
    done=set()
    for l in open(D+w+'/journal.jsonl'):
        try: d=json.loads(l)
        except Exception: continue
        if d.get('type')=='result': done.add(d.get('agentId') or d.get('agent') or d.get('id'))
    for f in sorted(glob.glob(D+w+'/agent-*.jsonl')):
        a=os.path.basename(f)[6:-6]
        L=open(f,errors='replace').read().split('\n')
        text='';tool=''
        for l in reversed(L[-60:]):
            if not l: continue
            try: d=json.loads(l)
            except Exception: continue
            m=d.get('message') or {}
            c=m.get('content')
            if m.get('role')=='assistant' and isinstance(c,list):
                for x in c:
                    if x.get('type')=='text' and not text: text=x['text'][:260].replace('\n',' ')
                    if x.get('type')=='tool_use' and not tool: tool=(x['name']+': '+str((x.get('input') or {}).get('description') or (x.get('input') or {}).get('file_path') or ''))[:160]
            if text and tool: break
        print(('done ' if a in done else 'WORK '),a[:8],'%4ds ago'%(time.time()-os.path.getmtime(f)),'lines',len(L),'|',tool,'|',text)
