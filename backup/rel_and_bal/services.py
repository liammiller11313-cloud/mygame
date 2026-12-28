import json,re,glob,sys,collections
A=sys.argv[1].rstrip('/')+'/'
cl=json.load(open('/home/user/mygame/.claude/worktrees/alpha80/tests/rig/core/api.json'))['classes']
def every(c):
    out=set(); 
    while c in cl:
        for k in 'pdema':
            v=cl[c].get(k) or {}; v=v if isinstance(v,(dict,list)) else {}
            out|=set(v.keys() if isinstance(v,dict) else v)
            if isinstance(v,dict) and k=='a': out|=set(v.values())
        c=cl[c].get('s')
    return out
def strip(s):
    s=re.sub(r'--\[(=*)\[.*?\]\1\]',lambda m:'\n'*m.group(0).count('\n'),s,flags=re.S)
    return re.sub(r'--[^\n]*','',s)
n=collections.Counter(); bad=collections.OrderedDict(); used=collections.defaultdict(set)
for f in sorted(glob.glob(A+'src/**/*.lua',recursive=True)+glob.glob(A+'studio-scripts/*.lua')):
    s=strip(open(f).read())
    s2=re.sub(r'"(?:[^"\\\n]|\\.)*"','""',s)
    for m in re.finditer(r'local (\w+)(?:\s*:\s*[\w.]+)?\s*=\s*game:GetService\(\s*"(\w+)"\s*\)',s):
        var,c=m.group(1),m.group(2); E=every(c)
        for k in re.finditer(r'(?<![.\w:])%s\s*([.:])\s*(\w+)'%re.escape(var),s2):
            w=k.group(2); n[c]+=1; used[c].add(w)
            if w not in E: bad.setdefault(f'{c}{k.group(1)}{w}',[]).append(f"{f[len(A):]}:{s2.count(chr(10),0,k.start())+1}")
print(sum(n.values()),'uses of',len(n),'services')
for k,v in bad.items(): print(k,len(v),v[:4])
print('AnalyticsService:',used.get('AnalyticsService'),' BadgeService:',used.get('BadgeService'),' TextService:',used.get('TextService'),' MarketplaceService:',used.get('MarketplaceService'),' DataStoreService:',used.get('DataStoreService'),' TeleportService:',used.get('TeleportService'),' MessagingService:',used.get('MessagingService'))
