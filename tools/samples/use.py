"""Puts playtest's picks (picks.json) in the game: python tools/samples/use.py    from the project folder. Needs sound_samples (not in git).
Each one gets as loud, to the ear, as the sound it takes the place of. Peaks that would clip are pressed together. crowd and arena are made to go round without a seam."""
import json,glob,os,wave
import numpy as np
D,A="sound_samples","assets/sounds"
P={k:v for k,v in json.load(open("tools/samples/picks.json",encoding="utf8")).items() if k[0]!="_"}
folder={d[3:]:f"{D}/{d}" for d in os.listdir(D) if d[2:3]=="_"}
def rd(f):
    w=wave.open(f); a=np.frombuffer(w.readframes(w.getnframes()),"<i2").astype(float)/32768; return a.reshape(-1,w.getnchannels()),w.getframerate()
def ear(x,sr):                                                              # A-weighting: what the ear makes of it
    n=2**int(np.ceil(np.log2(len(x)))); f=np.fft.rfftfreq(n,1/sr); f2=f*f; w=12194**2*f2*f2/((f2+20.6**2)*np.sqrt((f2+107.7**2)*(f2+737.9**2))*(f2+12194**2))*1.2589
    return np.fft.irfft(np.fft.rfft(x.mean(1),n)*w,n)[:len(x)]
def loud(x,sr,bed):
    y=ear(x,sr)**2; k=min(int(sr*.02),len(y)); c=np.cumsum(np.r_[0,y]); return 10*np.log10((y.mean() if bed else (c[k:]-c[:-k]).max()/k)+1e-12)
def press(x,top=.97,knee=.7):                                               # only what's over the knee is bent
    a=np.abs(x); return np.where(a>knee,np.sign(x)*(knee+(top-knee)*np.tanh((a-knee)/(top-knee))),x)
for name,takes in P.items():
    beds=name in ("crowd","arena"); was,sr0=rd(f"{folder[name]}/now.wav"); aim=loud(was,sr0,beds)-(5 if name=="arena" else 0)      # the hum is played louder instead (view/sounds.gd), or it would be crushed
    for f in glob.glob(f"{A}/{name}.wav*")+glob.glob(f"{A}/{name}_[2-9].wav*"): os.remove(f)
    for k,t in enumerate(takes):
        x,sr=rd(f"{folder[name]}/{t}.wav"); had=loud(x,sr,beds)
        if beds:                                                            # the end runs over into the start
            n=int(sr*1.0); w=np.linspace(0,1,n)[:,None]; x[:n]=x[:n]*np.sqrt(w)+x[-n:]*np.sqrt(1-w); x=x[:-n]
        elif x.shape[1]==2 and name not in ("cheer","ooh","groan","clap"): x=x.mean(1,keepdims=True)      # hits: one channel is enough
        if name=="cheer": x=x[int(sr*.22):]; n=int(sr*.04); x[:n]*=np.linspace(0,1,n)[:,None]      # it swells slowly: not after a goal
        raw=x; at=aim
        while True:                                                         # as loud as that, or as loud as goes without pressing it much
            x=raw
            for _ in range(4): x=press(x*10**(np.clip(at-loud(x,sr,beds),-20,8)/20))
            if (np.abs(x)>.7).mean()<.025: break
            at-=.5
        if not beds: n=int(sr*.008); x[-n:]*=np.linspace(1,0,n)[:,None]
        out=f"{A}/{name}{'' if k==0 else f'_{k+1}'}.wav"
        with wave.open(out,"wb") as o: o.setnchannels(x.shape[1]); o.setsampwidth(2); o.setframerate(sr); o.writeframes((np.clip(x,-1,1)*32767).astype("<i2").tobytes())
        y=np.abs(x).max(1); print(f"{out:30} {name} {t:8} {len(x)/sr:5.2f} s  {'stereo' if x.shape[1]==2 else 'mono  '}  aim {aim:6.1f}  was {had:6.1f}  is {loud(x,sr,beds):6.1f}  peak {y.max():.2f}  starts after {np.argmax(y>.1*y.max())/sr*1000:3.0f} ms, loudest at {y.argmax()/sr*1000:3.0f} ms  pressed {100*(y>.7).mean():.2f}%  seam {np.abs(x[0]-x[-1]).max():.3f}")
