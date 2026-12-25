"""The voice bench: say(phonemes, voice, speed) in the model's own sounds, and what can be measured of it."""
import os, sys, numpy as np
import onnxruntime as ort
H=os.path.dirname(os.path.abspath(__file__)); SR=24000
VOCAB=None; SESS=None; VOICES=None
def boot(threads=2):
    global VOCAB,SESS,VOICES
    if SESS: return
    import json,kokoro_onnx
    VOCAB=json.load(open(os.path.join(os.path.dirname(kokoro_onnx.__file__),'config.json')))['vocab']
    o=ort.SessionOptions(); o.intra_op_num_threads=threads; o.inter_op_num_threads=1
    SESS=ort.InferenceSession(H+'/model/kokoro.onnx',o,providers=['CPUExecutionProvider']); VOICES=np.load(H+'/model/voices.npz',allow_pickle=False)
def style(mix):
    """'am_michael' or {'am_michael': .6, 'am_fenrir': .4}"""
    if isinstance(mix,str): mix={mix:1.}
    t=sum(mix.values()); return sum(VOICES[k]*(w/t) for k,w in mix.items())
def say(ps,mix,speed=1.,row=None):
    boot(); ids=[VOCAB[c] for c in ps if c in VOCAB]; lost=[c for c in ps if c not in VOCAB]
    if lost: print('not in the vocabulary:',lost,file=sys.stderr)
    st=style(mix); s=st[min(row or len(ids),len(st))-1]
    a=SESS.run(None,{'input_ids':np.array([[0,*ids,0]],np.int64),'style':s.astype(np.float32),'speed':np.array([speed],np.float32)})[0].ravel()
    return a.astype(np.float64)
def rms(a,win=.02,hop=.005):
    n,h=int(win*SR),int(hop*SR); p=np.pad(a,(n//2,n)); k=(len(a))//h+1
    return np.sqrt(np.array([np.mean(p[i*h:i*h+n]**2) for i in range(k)])+1e-12)
def trim(a,floor=-46,keep=.012):
    e=20*np.log10(rms(a)); top=e.max(); on=np.where(e>top+floor)[0]; i=max(int((on[0]*.005-keep)*SR),0); j=min(int((on[-1]*.005+keep+.03)*SR),len(a)); return a[i:j]
def gaps(a,floor=-38,least=.06):
    """silences inside: [(from, to)] in seconds"""
    e=20*np.log10(rms(a)); q=e<e.max()+floor; out=[]; s=None
    for i,x in enumerate(q):
        if x and s is None: s=i
        if not x and s is not None:
            if (i-s)*.005>=least: out.append((s*.005,i*.005))
            s=None
    return out
def pitch(a):
    import pyworld as pw
    f,t=pw.harvest(a,SR,f0_floor=60,f0_ceil=520,frame_period=5.); f=pw.stonemask(a,f,t,SR); return f
def stats(a):
    f=pitch(a); v=f[f>0]; st=12*np.log2(v/np.median(v)) if len(v) else np.zeros(1)
    e=20*np.log10(rms(a)); 
    return dict(sec=len(a)/SR,f0=float(np.median(v)) if len(v) else 0,range=float(np.percentile(st,95)-np.percentile(st,5)),sd=float(st.std()),gaps=len(gaps(a)),still=sum(b-a_ for a_,b in gaps(a)))
def save(name,a,sr=SR):
    import soundfile as sf; sf.write(name,np.clip(a,-1,1),sr)

# ── what is done to a take ─────────────────────────────────────────────────
def psola(a,st=0.,wide=1.,curve=None,tempo=1.):
    """Turns the voice's own waveform (overlap-add, no vocoder): higher by `st` semitones, its movement `wide` times as large round its own
    middle, `curve` = [(share, semitones)] on top, and `tempo` times as long."""
    import parselmouth as pm
    from parselmouth.praat import call
    s=pm.Sound(a,SR); m=call(s,'To Manipulation',.01,60,520); t=call(m,'Extract pitch tier'); n=call(t,'Get number of points')
    if n:
        ts=[call(t,'Get time from index',i+1) for i in range(n)]; vs=np.array([call(t,'Get value at index',i+1) for i in range(n)]); mid=np.median(vs)
        new=call('Create PitchTier','p',0,s.duration)
        for x,v in zip(ts,vs):
            k=12*np.log2(v/mid)*wide+st
            if curve is not None: k+=np.interp(x/s.duration,[c[0] for c in curve],[c[1] for c in curve])
            call(new,'Add point',x,float(np.clip(mid*2**(k/12),55,600)))
        call([m,new],'Replace pitch tier')
    if tempo!=1.:
        d=call('Create DurationTier','d',0,s.duration); call(d,'Add point',0,float(tempo)); call([m,d],'Replace duration tier')
    return call(m,'Get resynthesis (overlap-add)').values[0]
def breath(vowel,long=.3,loud=.05,into=True,seed=1):
    """Air through the same mouth: the shape of a vowel this voice has said, with no tone in it. Taken in (`into`) or let out."""
    import pyworld as pw
    from scipy.signal import lfilter,butter
    a=trim(vowel); f,t=pw.harvest(a,SR,f0_floor=60,f0_ceil=520,frame_period=5.); sp=pw.cheaptrick(a,f,t,SR); e=sp.sum(1); mid=sp[max(int(np.argmax(e))-4,0):int(np.argmax(e))+4].mean(0)
    hz=np.linspace(0,SR/2,len(mid)); shape=np.sqrt(mid/mid.max()); shape=shape**.7*np.where(hz<350,(hz/350)**2,1)*(1+np.clip((hz-1500)/3000,0,1)*1.2)
    n=int(long*SR); r=np.random.default_rng(seed); w=r.standard_normal(n+4096); win=np.hanning(1024); out=np.zeros(n+4096)
    for i in range(0,n+3000,256):
        X=np.fft.rfft(w[i:i+1024]*win) if i+1024<=len(w) else None
        if X is None: break
        out[i:i+1024]+=np.fft.irfft(X*np.interp(np.linspace(0,SR/2,513),hz,shape))*win
    out=out[512:512+n]; u=np.linspace(0,1,n); env=(np.sin(np.pi*u**(1.35 if into else .5))**1.3)*(1+.15*np.sin(2*np.pi*(3.1*u+.2)))
    out*=env; return out/np.abs(out).max()*loud
def db(x): return 10**(x/20)
def fades(a,i=.004,o=.02):
    a=a.copy(); n=int(i*SR); m=int(o*SR); a[:n]*=np.linspace(0,1,n); a[-m:]*=np.linspace(1,0,m); return a
def level(a,target=-20.):
    """by the loudness of what is spoken, not of the pauses"""
    e=rms(a,.05,.01); on=e[e>e.max()*.1]; return a*db(target)/np.sqrt(np.mean(on**2))

# ── where each word is, and whether it can be understood ───────────────────
EXTRA={'zombieville':'Z AA M B IY V IH L','clinton':'K L IH N T AH N','crossroads':'K R AO S R OW D Z',"dana's":'D EY N AH Z','dana':'D EY N AH','wally':'W AA L IY','county':'K AW N T IY','closet':'K L AA Z AH T'}
_DEC=None
def decoder():
    global _DEC
    if _DEC is None:
        from pocketsphinx import Decoder
        _DEC=Decoder(samprate=16000,loglevel='FATAL')
        for w,p in EXTRA.items():
            if _DEC.lookup_word(w) is None: _DEC.add_word(w,p,True)
    return _DEC
def pcm16(a):
    from scipy.signal import resample_poly
    x=resample_poly(a,2,3); x=x/(np.abs(x).max()+1e-9)*.8; return (x*32767).astype(np.int16).tobytes()
def align(a,words):
    d=decoder(); d.set_align_text(words.lower()); d.start_utt(); d.process_raw(pcm16(np.concatenate([np.zeros(2400),a,np.zeros(2400)])),full_utt=True); d.end_utt()
    out=[(s.word,s.start_frame/100-.1,(s.end_frame+1)/100-.1) for s in d.seg() if not s.word.startswith('<') and s.word not in ('(NULL)','<sil>')]; return out
def hear(a,sentences):
    """What a listener who only knows these words hears."""
    d=decoder(); ws=sorted({w for s in sentences for w in s.lower().split()}); g='#JSGF V1.0;\ngrammar g;\npublic <s> = ( %s )+ ;\n'%' | '.join(ws); d.add_jsgf_string('words',g); d.activate_search('words'); d.start_utt(); d.process_raw(pcm16(np.concatenate([np.zeros(4800),a,np.zeros(4800)])),full_utt=True); d.end_utt(); h=d.hyp(); return h.hypstr if h else ''
