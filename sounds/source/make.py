"""All the lines of the first film, acted. python make.py [line ...] : parts/<line>.wav, each laid out on its own time in the film."""
import sys,json,lab; from lab import *
from scipy.signal import butter,sosfilt
# timbre | prosody: whose voice it is, and who it is that acts with it
def two(t,p):
    a,b=style(t),style(p); return np.concatenate([a[:,:,:128],b[:,:,128:]],2) if a.ndim==3 else None
def speak(ps,voice,speed,row=None):
    t,p=voice if isinstance(voice,tuple) else (voice,voice)
    boot(); st=two(t,p); ids=[lab.VOCAB[c] for c in ps]; s=st[min(row or len(ids),len(st))-1]
    return lab.SESS.run(None,{'input_ids':np.array([[0,*ids,0]],np.int64),'style':s.astype(np.float32),'speed':np.array([speed],np.float32)})[0].ravel().astype(np.float64)
def quiet(a,at,w=.05):
    """the quietest moment near `at` seconds"""
    e=rms(a,.012,.002); i,j=max(int((at-w)/.002),0),max(min(int((at+w)/.002),len(e)-1),1); return (i+int(np.argmin(e[i:j+1])))*.002
def cut(a,words,marks):
    """`marks`: how many words each piece has"""
    al=align(a,words); n=len(words.split()); assert len(al)==n,(len(al),n,al); out=[]; k=0; s=max(al[0][1]-.04,0)
    for m in marks:
        k+=m; e=quiet(a,(al[k-1][2]+(al[k][1] if k<n else al[k-1][2]+.05))/2,.06) if k<n else len(a)/SR
        out.append(trim(a[int(s*SR):int(e*SR)],-44,.008)); s=e
    return out
def eq(a,f,gain,q=.9):
    w=2*np.pi*f/SR; A=10**(gain/40); al=np.sin(w)/(2*q); b=np.array([1+al*A,-2*np.cos(w),1-al*A]); c=np.array([1+al/A,-2*np.cos(w),1-al/A])
    from scipy.signal import lfilter; return lfilter(b/c[0],c/c[0],a)
def shelf(a,f,gain):
    lo=sosfilt(butter(1,f,'low',fs=SR,output='sos'),a); return lo+(a-lo)*db(gain)
def act(p,st=0,wide=1.,curve=None,tempo=1.,gain=0.,bright=0.):
    """one piece as it is played: `st` semitones up, its melody `wide` times as large, `curve` on top of that, `gain` and `bright` (above 1.8 kHz) in dB.
    Little of it: more than a semitone or two, or any stretching, and she sounds like a machine again (measured: see the README)."""
    a=level(p)
    if st or wide!=1. or curve or tempo!=1.: a=psola(a,st,wide,curve,tempo)
    if bright: a=shelf(a,1800,bright)
    return fades(level(a,-20+gain))
MICHAEL=('am_michael','am_michael'); 
def pieces(ps,words,marks,voice,speed=1.,row=None):
    a=trim(speak(ps,voice,speed,row),-50,.03); return cut(a,words,marks)
LINES={}
def line(name,at,to,cut_=False):
    def reg(f): LINES[name]=(f,at,to,cut_); return f
    return reg
def lay(n,items):
    """[(second, sound)] on a tape `n` seconds long"""
    end=max([n]+[t+len(a)/SR for t,a in items]); out=np.zeros(int(end*SR)+1)
    for t,a in items: i=max(int(t*SR),0); out[i:i+len(a)]+=a
    return out

# ── the newsreader ─────────────────────────────────────────────────────────
def news(town,words):
    def f():
        # He has just been handed it. "Okay" is for whoever gave it to him; then twenty years of doing this take over.
        ok,rest=pieces("ˌOkˈA. ðɪs ʤˈʌst kˈAm ˈɪn fɹʌm %s."%town if town else "ˌOkˈA. ðɪs ʤˈʌst kˈAm ˈɪn.",("okay this just came in from "+words) if town else "okay this just came in",[1,5+len(words.split())] if town else [1,4],MICHAEL,1.03)
        r=act(rest,0,1.08); gap=min(max(2.62-len(r)/SR-len(ok)/SR-.02,.2),.5)
        o=act(ok,-1.2,.85,gain=-3.5); return [(.02,o),(.02+len(o)/SR+gap,r)]
    return f
line('news Zombieville',13.2,15.95)(news('zˈɑmbivˌɪl','zombieville')); line('news Clinton',13.2,15.95)(news('klˈɪntᵊn','clinton')); line('news Crossroads',13.2,15.95)(news('kɹˈɔsɹˌOdz','crossroads')); line('news',13.2,15.95)(news('',''))
LOWER=('am_michael','am_onyx')          # the same man with somebody else's calm: a third deeper, for one person only
ASKING=('am_michael','am_fenrir')       # and with somebody's who really asks
WORRIED=({'af_heart':.5,'af_jessica':.5},'af_bella'); LOUD=({'af_heart':.5,'af_jessica':.5},'af_heart'); QUIET=('af_heart','af_nicole')
def one(ps,voice,speed=1.,row=None): return trim(speak(ps,voice,speed,row),-46,.012)
def asked(most,speed=1.2): # her name, to the screen beside him: it goes up by itself
    while True:
        a=one("dˈAnə?",ASKING,speed,40)
        if len(a)/SR<=most or speed>1.7: return a
        speed+=.06
@line('inside',16.05,21.2)
def inside():
    p=pieces("pəlˈis sˈA stˈA ɪnsˈId. lˈɑk ˈɛvɹi dˈɔɹ. dˈAnəz ˈWt ðˈɛɹ. dˈAnə?","police say stay inside lock every door dana's out there dana",[4,3,3,1],MICHAEL,1.)
    # News, and an order; then it is about somebody he knows, and he is not reading any more.
    low=one("dˈAnəz ˈWt ðˈɛɹ.",LOWER,1.)
    return [(.02,act(p[0])),(1.72,act(p[1],gain=.8)),(3.16,act(low,gain=-2)),(4.42,act(asked(.57),gain=-.5))]
@line('dana',30.6,31.35)
def dana(): return [(.01,act(asked(.61,1.1),gain=.3))]
@line('danaAgain',31.9,32.55)
def danaAgain(): # not a question any more
    sp=1.05
    while True:
        a=one("dˈAnə.",LOWER,sp)
        if len(a)/SR<=.5 or sp>1.7: break
        sp+=.06
    return [(.01,act(a,gain=-6))]
def close(ps,words,marks,at):
    # To one person, and close: deep, slow, not reading.
    def f():
        p=pieces(ps,words,marks,LOWER,1.02); return [(at[0],act(p[0],gain=-3)),(at[1],act(p[1],gain=-2.5)),(at[2],act(p[2],gain=-1))]
    return f
line('outside',32.8,35.6,True)(close("lˈɪsᵊn tə mˈi. ɪf ɪt nˈɑks, dˈu nˌɑt ˈOpən ðə dˈɔɹ.","listen to me if it knocks do not open the door",[3,3,5],(.03,1.0,2.05)))
line('outsideWayOut',32.8,35.6,True)(close("lˈɪsᵊn tə mˈi. ɪf ɪt nˈɑks, dˈOnt ˈOpən ðə dˈɔɹ.","listen to me if it knocks don't open the door",[3,3,4],(.03,1.0,2.12)))
@line('newsWayOut',13.2,15.95)
def newsWayOut():
    p=pieces("ˌOkˈA. ɪts ˈɔl ˈOvəɹ ðə kˈWnti nˌW.","okay it's all over the county now",[1,6],MICHAEL,1.03); o=act(p[0],-1.2,.85,gain=-3.5); return [(.02,o),(.02+len(o)/SR+.42,act(p[1]))]
@line('insideWayOut',16.05,21.2)
def insideWayOut():
    p=pieces("pˈipᵊl ɑɹ ɡˌOɪŋ mˈɪsɪŋ ɪn ðɛɹ ˈOn hˈOmz. dˈAnəz ɪn wˈʌn nˈW. dˈAnə?","people are going missing in their own homes dana's in one now dana",[8,4,1],MICHAEL,1.06)
    return [(.02,act(p[0])),(2.8,act(one("dˈAnəz ɪn wˈʌn nˈW.",LOWER,1.02),gain=-2)),(4.42,act(asked(.57),gain=-.5))]

# ── Dana ───────────────────────────────────────────────────────────────────
_V={}
def ah(): # an open mouth of hers, for her breath
    if 'a' not in _V: _V['a']=trim(speak("hˈʌ.",LOUD,.9,60))
    return _V['a']
@line('sick',21.6,26.2)
def sick(): # she has run
    p=pieces("ˌI dˈOnt nˈO wˌʌt ðˈɪs ˈɪz. ðA lˈʊk sˈɪk. ænd ðˈA, ðA dˈOnt stˈɑp.","i don't know what this is they look sick and they they don't stop",[6,3,2,3],WORRIED,1.04)
    b=lambda s,l=.24,d=.024,i=True: breath(ah(),l,d,i,s); out=[]; t=.02
    for x,gap,air in ((act(p[0],gain=-1.),.3,b(3,.25,.026)),(act(p[1],gain=-.8),.3,b(5,.22,.024)),(act(p[2],gain=-1.),.12,None),(act(p[3],gain=.6),.0,None)):
        out.append((t,x)); t+=len(x)/SR
        if air is not None: out.append((t+.03,air))
        t+=gap
    return out+[(t+.05,b(8,.24,.026,False))]
@line('back',26.4,27.9,True)
def back(): # away from the microphone, at somebody
    p=pieces("hˈA! ɡɛt bˈæk! ɡɛt bˈæk!","hey get back get back",[1,2,2],LOUD,1.); s=dict(bright=3.)
    return [(.01,act(p[0],1.,gain=1.5,**s)),(.5,act(p[1],1.,gain=2,**s)),(1.32,act(p[2],1.6,gain=2.5,**s))]
@line('sickWayOut',21.6,26.2)
def sickWayOut(): # whispering, and looking at it
    p=pieces("ðA ˈOpənd ðˈɪs dˈɔɹ. ænd ðˌA wɜɹ ɡˈɔn. ɪt ʃˌʊd bi ə klˈɑzət.","they opened this door and they were gone it should be a closet",[4,4,5],QUIET,1.12); t=.02; out=[]; room=4.42-sum(len(x) for x in p)/SR; room=max(room,.2)
    for x,gap in zip(p,(room*.4,room*.6,0)): out.append((t,act(x,gain=-2.5))); t+=len(x)/SR+min(gap,.5)
    return out
@line('backWayOut',26.4,27.5,True)
def backWayOut():
    p=pieces("wˈAt. ðə lˈIts ɑɹ ɡˌOɪŋ ˈWt.","wait the lights are going out",[1,5],QUIET,1.25); return [(.01,act(p[0],gain=-1.5)),(.02+len(p[0])/SR+.11,act(p[1],gain=-2))]

# ── the advert ─────────────────────────────────────────────────────────────
@line('advert',8.6,11.8)
def advert(): # far too cheerful
    p=pieces("wˈɑli ðə nˈItlˌIt! wˌɛn ɪt ɡˈɛts dˈɑɹk, hi stˈAz ˈɔn!","wally the night light when it gets dark he stays on",[4,4,3],('am_puck','am_puck'),1.08)
    s=dict(wide=1.3,bright=2.5); return [(.02,act(p[0],2.6,gain=1,**s)),(1.08,act(p[1],2.2,**s)),(1.97,act(p[2],3.2,gain=1,**s))]
if __name__=='__main__':
    os.makedirs('parts',exist_ok=True); boot(2)
    for n in sys.argv[1:] or LINES:
        f,at,to,c=LINES[n]; items=f(); a=lay(0,items); a=a[:len(a)]; save('parts/%s.wav'%n.replace(' ','_'),a*.9)
        most=to-at if c else to-at-.12; end=len(a)/SR; ok=end>=most if c else end<=most
        print('%-18s %5.2f s of %4.2f %s  pieces %s'%(n,end,most,'ok ' if ok else 'BAD',' '.join('%.2f-%.2f'%(t,t+len(x)/SR) for t,x in items)))
