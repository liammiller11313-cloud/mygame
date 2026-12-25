"""reel.py [who]: every part in one file, each with silence round it, and where each of them is. Writes FilmVoices-1.ogg and times.json."""
import sys,json; from lab import *; import soundfile as sf
ORDER=['advert','news Zombieville','news Clinton','news Crossroads','news','inside','sick','back','dana','danaAgain','outside','newsWayOut','insideWayOut','sickWayOut','backWayOut','outsideWayOut']
GAP=.62; LEAD=.4; src=sys.argv[1] if len(sys.argv)>1 else 'parts'; out=sys.argv[2] if len(sys.argv)>2 else 'FilmVoices-1'
r=np.random.default_rng(3); tape=[np.zeros(int(LEAD*SR))]; at=LEAD; times={}
for k in ORDER:
    a,sr=sf.read('%s/%s.wav'%(src,k.replace(' ','_'))); assert sr==SR
    on=np.where(rms(a,.02,.005)>10**(-55/20))[0]; a=a[:min(int((on[-1]*.005+.05)*SR),len(a))]
    n=len(a)/SR; times[k]=[round(at-.02,2),round(at+n+.03,2)]; tape+=[a,np.zeros(int(GAP*SR))]; at+=n+GAP
x=np.concatenate(tape)
# loud enough for a phone, nothing clipped: a gentle limiter that looks ahead, then the highest peak just under -1 dB
from scipy.ndimage import minimum_filter1d,uniform_filter1d
x=x*db(3.5); lim=db(-1.2); g=np.minimum(1,lim/np.maximum(np.abs(x),1e-6)); w=int(.004*SR); g=uniform_filter1d(minimum_filter1d(g,2*w+1),w); x=x*g
from scipy.signal import resample_poly
y=resample_poly(x,2,1); y=np.clip(y,-.98,.98)          # 48 kHz: what Roblox keeps
with sf.SoundFile(out+'.ogg','w',48000,1,format='OGG',subtype='VORBIS') as f:      # (in pieces: all at once, the encoder falls over)
    for i in range(0,len(y),4096): f.write(y[i:i+4096])
json.dump(times,open(out+'.json','w'),indent=1); import os
print(out+'.ogg','%.2f s'%(len(y)/48000),os.path.getsize(out+'.ogg')//1000,'KB, peak %.2f'%np.abs(y).max())
z,sr=sf.read(out+'.ogg'); z=resample_poly(z,1,2)
for k,(a,b) in times.items():
    p=z[int(a*SR):int(b*SR)]; e=rms(p,.05,.01); on=e[e>e.max()*.1]; before=z[max(int((a-.3)*SR),0):int(a*SR)]; after=z[int(b*SR):int((b+.3)*SR)]
    print('%-17s %6.2f %6.2f  %.2f s  %5.1f dB  silence round it %4.0f %4.0f dB'%(k,a,b,b-a,20*np.log10(np.sqrt(np.mean(on**2))),20*np.log10(np.abs(before).max()+1e-6),20*np.log10(np.abs(after).max()+1e-6)))
