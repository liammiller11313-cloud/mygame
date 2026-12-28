"""solve.py <file in work> <choice for clash 1> <choice for clash 2> ... : m = mine, t = theirs, mt = mine then theirs, tm; "mt:<text>" puts a line of text between. With no choice it shows the clashes."""
import re,sys
W='/tmp/claude-0/s/685061719814/scratchpad/a80/joinrepo/work/'
f=W+sys.argv[1]; s=open(f).read(); want=sys.argv[2:]
R=re.compile(r'^<<<<<<< [^\n]*\n(.*?)^\|\|\|\|\|\|\| [^\n]*\n(.*?)^=======\n(.*?)^>>>>>>> [^\n]*\n',re.S|re.M)
ms=list(R.finditer(s)); 
if not want:
    for i,m in enumerate(ms,1):
        print(f'--- {i} line {s[:m.start()].count(chr(10))+1}: MINE'); print(m[1],end=''); print('--- BASE'); print(m[2],end=''); print('--- THEIRS'); print(m[3],end='')
    sys.exit()
assert len(want)==len(ms),(len(want),len(ms))
it=iter(want)
def pick(m):
    w=next(it); w,_,g=w.partition(':')
    a={'m':m[1],'t':m[3],'mt':m[1]+(g.replace('\\n','\n').replace('\\t','\t')+'\n' if g else '')+m[3],'tm':m[3]+(g.replace('\\n','\n').replace('\\t','\t')+'\n' if g else '')+m[1],'b':m[2]}
    return a[w]
s=R.sub(pick,s); open(f,'w').write(s); print('solved',len(ms),'in',sys.argv[1])
