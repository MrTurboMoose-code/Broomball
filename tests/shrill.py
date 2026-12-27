"""Finds shrill notes in shots/heard.wav (made by tests/play.gd listen): when, how high, how loud."""
import wave,numpy as np
from collections import Counter
w=wave.open('shots/heard.wav'); a=np.frombuffer(w.readframes(w.getnframes()),np.int16).astype(float)/32768; a=a.reshape(-1,w.getnchannels())[:,0]; sr=w.getframerate()
n=2048; out=[]
for i in range(0,len(a)-n,n):
    S=np.abs(np.fft.rfft(a[i:i+n]*np.hanning(n)))/(n/4); f=np.fft.rfftfreq(n,1/sr); b=(f>1200)&(f<5000); s=S[b]
    if s.max()>12*np.median(s) and s.max()>.004: out.append((i/sr,f[b][s.argmax()],s.max()))
print(len(out),"moments"); c=Counter(int(t) for t,_,_ in out); print("by second:",dict(c))
print("by pitch:",sorted(Counter(int(round(f,-2)) for _,f,_ in out).items(),key=lambda x:-x[1])[:12])
print("loudest:",[(round(t,1),int(f),round(m,4)) for t,f,m in sorted(out,key=lambda x:-x[2])[:12]])
