"""props.py <tree>: x = Instance.new("C") ... x.Prop = / x.Event:Connect / x:Method( : is there such a thing on C?"""
import json,re,glob,sys,collections
A=sys.argv[1].rstrip('/')+'/'
api=json.load(open('/home/user/mygame/.claude/worktrees/alpha80/tests/rig/core/api.json'))
cl=api['classes']
print({k:type(v).__name__ for k,v in cl['TextButton'].items()}, list(cl['Instance'].keys()), str(cl['Instance'])[:600])
def every(c,field):
    out=set()
    while c in cl:
        v=cl[c].get(field) or {}
        out|=set(v.keys() if isinstance(v,dict) else v)
        c=cl[c].get('s')
    return out
fields=set().union(*[set(v.keys()) for v in cl.values()])
print(fields)
def strip(s):
    s=re.sub(r'--\[(=*)\[.*?\]\1\]',lambda m:'\n'*m.group(0).count('\n'),s,flags=re.S)
    return re.sub(r'--[^\n]*','',s)
n=collections.Counter(); bad=collections.OrderedDict()
cache={}
for f in sorted(glob.glob(A+'src/**/*.lua',recursive=True)):
    s=strip(open(f).read())
    new=[(m.start(),m.group(1),m.group(2)) for m in re.finditer(r'\b(\w+)(?:\s*:\s*[\w.?]+)?\s*=\s*Instance\.new\(\s*"(\w+)"',s)]
    for k,(at,var,c) in enumerate(new):
        # until the variable gets something else, or its block ends (a line with less indentation than the one it was made on)
        line=s.rfind('\n',0,at)+1; ind=len(re.match(r'\t*',s[line:]).group(0))
        end=len(s)
        m=re.compile(r'\n\t{0,%d}(?=[^\t\n])'%(ind-1) if ind else r'\nend\b').search(s,at)
        if m: end=m.start()
        m=re.compile(r'\b(?:local\s+)?%s(?:\s*:\s*[^=\n]+)?\s*=(?!=)'%re.escape(var)).search(s,at+len(var)+3,end)
        while m and s[m.start()-1:m.start()] in('.',':'): m=re.compile(r'(?<![.\w:])%s\s*=(?!=)'%re.escape(var)).search(s,m.end(),end)
        if m: end=m.start()
        P=cache.setdefault(c,every(c,'p')|every(c,'d')|{'Parent','Name'})
        for m in re.finditer(r'(?<![.\w:])%s\.(\w+)\s*(=(?!=)|\+=|-=)'%re.escape(var),s[at:end]):
            n['set']+=1
            if m.group(1) not in P: bad.setdefault(f'{c}.{m.group(1)}',[]).append(f"{f[len(A):]}:{s.count(chr(10),0,at+m.start())+1}")
print(dict(n))
for k,v in bad.items(): print(k,len(v),v[:3])
