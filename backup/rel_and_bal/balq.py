"""balq.py : plays whole rounds with the bots of rigb, cell by cell, one seed after the other; writes bal/q.jsonl.
How many at once stands in bal/at_once (read before every start); bal/stop ends it. Cells are in bal/cells.txt:
  <weight> <label> <tree> name=value ...      (weight = how many seeds)"""
import subprocess,json,os,time,threading,sys
N='/tmp/claude-0/s/685061719814/scratchpad'; B=N+'/bal/'; R=N+'/rigb/tests/rig/'
Q=B+(sys.argv[1] if len(sys.argv)>1 else 'q')+'.jsonl'; C=B+(sys.argv[2] if len(sys.argv)>2 else 'cells')+'.txt'
def cells():
    r=[]
    for l in open(C):
        l=l.split('#')[0].split()
        if len(l)>3: r.append((int(l[0]),l[1],l[2].replace('$N',N),l[3:]))
    return r
def done(): return {(json.loads(l)['label'],json.loads(l)['seed']) for l in open(Q)} if os.path.exists(Q) else set()
lock=threading.Lock(); busy=set()
def play(label,tree,opt,seed):
    t=time.time()
    p=subprocess.run(['nice','-n','6','python3','-I',R+'server.py',tree,R+'bench.luau',*opt,f'seed={seed}','-q'],capture_output=True,text=True,errors='replace')
    row=next((json.loads(l[7:]) for l in p.stdout.split('\n') if l.startswith('RESULT ')),{})
    s=next((l for l in p.stdout.split('\n') if l.startswith('SUMMARY')),''); bad=[l[:200] for l in p.stdout.split('\n') if l.startswith(('FAIL','ERROR'))][:4]
    row.update(label=label,seed=seed,took=round(time.time()-t),summary=s,bad=bad)
    with lock:
        open(Q,'a').write(json.dumps(row)+'\n'); busy.discard((label,seed))
while not os.path.exists(B+'stop'):
    have=done(); todo=None
    for k in range(1,60):
        for w,label,tree,opt in cells():
            if k<=w and (label,k) not in have and (label,k) not in busy: todo=(label,tree,opt,k); break
        if todo: break
    with lock: n=len(busy)
    if not todo:
        if n==0: break
        time.sleep(3); continue
    if n>=int(open(B+'at_once').read()): time.sleep(3); continue
    with lock: busy.add((todo[0],todo[3]))
    threading.Thread(target=play,args=todo).start(); time.sleep(0.5)
while busy: time.sleep(2)
print('the queue is empty')
