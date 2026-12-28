"""riglist.py <tree> <engine folder> : a table row for every scene and scenario of the parts, out of the first sentence of its head"""
import sys,re,glob,os
T,E=sys.argv[1:3]
def rows(kind):
    r=[]
    for f in sorted(glob.glob(f'{T}/tests/rig/{kind}/*.luau')):
        n=os.path.basename(f)[:-5]
        if os.path.exists(f'{E}/{kind}/{n}.luau') and not '-a' in sys.argv: continue
        s=open(f).read(); m=re.match(r'--\[=*\[(.*?)\]=*\]',s,re.S) or re.match(r'((?:--[^\n]*\n)+)',s)
        if not m: r.append((n,'?')); continue
        t=re.sub(r'\s+',' ',m[1].replace('--',' ')).strip(); t=re.sub(r'^%s\s*(?:—|:|-)\s*'%re.escape(n),'',t)
        s1=re.match(r'(.*?[.:!?])(?= [A-Z(`]|$)',t); t=(s1[1] if s1 else t).rstrip('.:')
        t=t.replace('|','/'); r.append((n,t[:1].lower()+t[1:] if not t[:2].isupper() else t))
    return r
for k in ('scenarios','scenes'):
    print(f'== {k}')
    for n,t in rows(k): print(f'| `{n}` | {t} |')
