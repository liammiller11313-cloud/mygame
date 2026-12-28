"""names.py <tree>: every Roblox name written in src: enums, classes, services, and the properties given to a constructor, against the list of real ones"""
import json,re,glob,os,sys,collections
A=sys.argv[1].rstrip('/')+'/'
api=json.load(open('/home/user/mygame/.claude/worktrees/alpha80/tests/rig/core/api.json'))
en,cl=api['enums'],api['classes']
def props(c):
    out={}
    while c in cl:
        for k,v in (cl[c].get('p') or {}).items(): out.setdefault(k,v)
        c=cl[c].get('s')
    return out
def isa(c,b):
    while c in cl:
        if c==b: return True
        c=cl[c].get('s')
    return False
def strip(s):
    # comments out, line numbers kept
    s=re.sub(r'--\[(=*)\[.*?\]\1\]',lambda m:'\n'*m.group(0).count('\n'),s,flags=re.S)
    return re.sub(r'--[^\n]*','',s)
bad=collections.OrderedDict(); n=collections.Counter()
def say(f,i,s,t): bad.setdefault((t,),[]).append(f"{f[len(A):]}:{s.count(chr(10),0,i)+1}")
STD={'Parent','Name'}
for f in sorted(glob.glob(A+'src/**/*.lua',recursive=True)+glob.glob(A+'src/**/*.luau',recursive=True)+glob.glob(A+'studio-scripts/*.lua')):
    s=strip(open(f).read())
    for m in re.finditer(r'\bEnum\.(\w+)(?:\.(\w+))?',s):
        n['enum']+=1; e,it=m.group(1),m.group(2)
        if e not in en: say(f,m.start(),s,f'Enum.{e}')
        elif it and it not in en[e] and it not in('GetEnumItems','FromName','FromValue'): say(f,m.start(),s,f'Enum.{e}.{it}')
    for m in re.finditer(r'Instance\.new\(\s*"(\w+)"',s):
        n['new']+=1
        if m.group(1) not in cl: say(f,m.start(),s,f'Instance.new {m.group(1)}')
    for m in re.finditer(r'GetService\(\s*"(\w+)"',s):
        n['service']+=1
        if m.group(1) not in cl: say(f,m.start(),s,f'service {m.group(1)}')
    for m in re.finditer(r':(IsA|FindFirstChildOfClass|FindFirstChildWhichIsA|FindFirstAncestorOfClass|FindFirstAncestorWhichIsA)\(\s*"(\w+)"',s):
        n['class']+=1
        if m.group(2) not in cl: say(f,m.start(),s,f'{m.group(1)} {m.group(2)}')
    for m in re.finditer(r'\b(\w+)\(\s*"(\w+)"\s*,\s*\{',s):
        c=m.group(2)
        if c not in cl or m.group(1) in('GetAttribute',): continue
        n['made']+=1
        i=m.end(); d=1; key=True; p=props(c); j=i
        # top level keys only
        depth=1; k=i; start=i
        while k<len(s) and depth>0:
            ch=s[k]
            if ch in '"\'`':
                q=ch; k+=1
                while k<len(s) and s[k]!=q:
                    if s[k]=='\\': k+=1
                    k+=1
            elif ch in '{([': depth+=1
            elif ch in '})]': depth-=1
            elif depth==1:
                mm=re.match(r'(\w+)\s*=(?!=)',s[k:])
                if mm and (k==0 or not (s[k-1].isalnum() or s[k-1] in '_.')):
                    w=mm.group(1); n['prop']+=1
                    if w not in p and w not in STD and not (w[0].islower()): say(f,k,s,f'{c}.{w}')
                    k+=len(w); continue
                mm=re.match(r'\w+',s[k:])
                if mm: k+=mm.end(); continue
            k+=1
print(dict(n))
for (t,),w in bad.items(): print(t,len(w),w[:4])
