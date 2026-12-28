import json,sys,collections,statistics as st
B='/tmp/claude-0/s/685061719814/scratchpad/bal/'; q=(sys.argv[1] if len(sys.argv)>1 else 'q')
r=collections.OrderedDict()
for l in open(B+q+'.jsonl'):
    x=json.loads(l); r.setdefault(x['label'],[]).append(x)
for k in sorted(r):
    v=[x for x in r[k] if x.get('minutes')]; n=len(v)
    if not n: print(k,'no result',[x['bad'] for x in r[k]][:2]); continue
    w=sum(bool(x['won']) for x in v); pl=[p for x in v for p in x['players']]
    print(f"{k:24s} {w:2d}/{n:<2d} {100*w/n:4.0f}%  wave {st.mean(x['wave'] for x in v):4.1f}  min {st.mean(x['minutes'] for x in v):4.1f}  kills/p {st.mean(p['kills'] for p in pl):4.0f}  downs/p {st.mean(p['downs'] for p in pl):4.1f} deaths/p {st.mean(p['deaths'] for p in pl):4.1f}  $/p {st.mean(p.get('dollars',0) for p in pl):5.0f} {set(x['difficulty'] for x in v)}"+(f"  towers {st.mean(x['towers'] for x in v):.1f}" if any(x['towersTotal'] for x in v) else '')+(' BAD '+str([x['bad'] for x in v if x['bad']][:2])[:300] if any(x['bad'] for x in v) else ''))
print(sum(len(v) for v in r.values()),'rounds')
