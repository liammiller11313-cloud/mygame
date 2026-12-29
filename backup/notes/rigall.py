"""rigall.py <tree> <out folder> <jobs> [s|c|sc] [filter,...] [devices=pc1080,iphone14,ipad10] [x=y ..] : every scenario (s) and scene (c) of the tree and of the engine, a few at a time; one line each, faults last"""
import subprocess,sys,os,re,glob,time
from concurrent.futures import ThreadPoolExecutor,as_completed
R='/home/user/mygame/.claude/worktrees/alpha80/tests/rig'
T=os.path.realpath(sys.argv[1]); R=T+'/tests/rig' if os.path.exists(T+'/tests/rig/server.py') else R; O=sys.argv[2]; J=int(sys.argv[3]); a=sys.argv[4:]
kind=a.pop(0) if a and a[0] in ('s','c','sc') else 'sc'
opt=[x for x in a if ('=' in x or x=='off') and not x.startswith('devices=')]; dev=next((x[8:] for x in a if x.startswith('devices=')),'pc1080,iphone14,ipad10'); flt=[f for x in a if '=' not in x and x!='off' for f in x.split(',') if f]
os.makedirs(O,exist_ok=True); jobs=[]
def want(n): return not flt or any(re.search(f,n) for f in flt)
if 's' in kind:
    for f in sorted(glob.glob(T+'/tests/rig/scenarios/*.luau')):
        n=os.path.basename(f)[:-5]
        if want(n) and (not n.endswith('_off') or 'off' in opt): jobs.append((n,['python3','-I',R+'/server.py',T,f,'-q',*[x for x in opt if x!='off']]))
        if want(n) and (not n.endswith('_off') or 'off' in opt):
            for more in re.findall(r'^-- all also runs it with: (.+)$',open(f,encoding='utf-8').read(),re.M):
                more=more.split(); jobs.append((n+'@'+'_'.join(more).replace('=','-'),['python3','-I',R+'/server.py',T,f,'-q',*[x for x in opt if x!='off' and x.split('=')[0] not in [m.split('=')[0] for m in more]],*more]))
if 'c' in kind:
    for f in sorted(glob.glob(T+'/tests/rig/scenes/*.luau')):
        n=os.path.basename(f)[:-5]
        if want(n):
            t=open(f).read(); base=''.join(open(os.path.join(os.path.dirname(f),b+'.luau')).read() for b in re.findall(r'(\w+_base)\.luau"',t) if os.path.exists(os.path.join(os.path.dirname(f),b+'.luau')))
            if n.endswith('_base') or n.endswith('_off') and 'off' not in opt: continue
            boot=['boot=0'] if re.search(r'boot=0',t[:1500]+base[:1500]) else []
            m=re.search(r'\bhz=(\d+)',t[:1500])
            if m and not any(x.startswith('hz=') for x in opt): boot.append('hz='+m.group(1))
            for d in dev.split(','): jobs.append((n+'@'+d,['python3','-I',R+'/screens.py',T,f,d,'out='+O+'/shots',*boot,*[x for x in opt if x!='off']]))
def run(j):
    n,c=j; t=time.time()
    try: p=subprocess.run(['nice','-n','5',*c],capture_output=True,text=True,timeout=900,cwd=os.path.dirname(os.path.dirname(R))); x=p.stdout+p.stderr
    except subprocess.TimeoutExpired as e: x=(e.stdout or b'').decode(errors='replace')+'\nTIMEOUT'
    open(f'{O}/{n}.txt','w').write(x); s=re.findall(r'^SUMMARY.*$',x,re.M)
    bad=not s or any(not re.search(r'fails=0 errors=0',l) for l in s)
    fl=[l for l in x.splitlines() if re.match(r'\s*(FAIL|ERROR)',l) or 'TIMEOUT' in l][:6]
    return n,bad,round(time.time()-t),s,fl
bad=[]; k=0
with ThreadPoolExecutor(J) as ex:
    for fu in as_completed([ex.submit(run,j) for j in jobs]):
        n,b,t,s,fl=fu.result(); k+=1
        print(('BAD ' if b else 'ok  ')+n,f'{t}s',' '.join(re.sub(r'^SUMMARY \S+ ?','',l) for l in s)[:150],flush=True)
        if b: bad.append((n,fl))
print(f'\n{k} run, {len(bad)} bad')
for n,fl in bad: print('##',n); [print('   ',l[:260]) for l in fl]
