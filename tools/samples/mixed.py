"""Picks the best of Stable Audio's versions of the recorded hits. python mixed.py <cuts> <takes> <sound_samples>   (in the StableAudio folder)"""
import sys,os,glob,numpy as np,soundfile as sf
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from cut_ball import loud,SR;
C,G,D=sys.argv[1:4]
B=np.geomspace(100,16000,19)
def spec(x): q=abs(np.fft.rfft(x[:int(.25*SR)],16384))**2; f=np.fft.rfftfreq(16384,1/SR); s=np.array([q[(f>=a)&(f<b)].sum() for a,b in zip(B,B[1:])]); return 10*np.log10(s/s.sum()+1e-5)
def env(x): m=len(x)//220; return np.sqrt((x[:m*220].reshape(m,220)**2).mean(1))+1e-9
for d,name,most,to in(("01_strike","strike",.7,-14),("02_tap","tap",.4,-17),("03_bounce","bounce",.6,-15),("04_board","board",1.,-14),("05_glass","glass",1.,-14),("06_post","post",1.4,-14),("08_kick","kick",.5,-15)):
    rows=[]
    for f in glob.glob(f"{G}/{name}-*.wav"):
        _,src,lv,k=os.path.basename(f)[:-4].split("-"); x=sf.read(f,always_2d=True)[0].mean(1); e=env(x); b=int(e[:80].argmax())
        if e[b]<.01: continue
        st=b
        while st>0 and b-st<10 and e[st-1]>.12*e[b]: st-=1
        c=x[max(0,st*220-90):][:int(most*SR)].copy(); w=env(c); w=w/w.max(); hits=1+sum(1 for i in range(10,len(w)-1) if w[i]>.3 and w[i]>1.8*w[i-5:i].min() and w[i]>=w[i-3:i+3].max())
        ref=sf.read(f"{C}/{src}.wav")[0]; diff=np.sqrt(((spec(c)-spec(ref))**2).mean()); hiss=w[-20:].mean()
        last=np.where(w>.01)[0][-1]; c=c[:min(len(c),(last+3)*220)]; c[:40]*=np.linspace(0,1,40); n=min(len(c)//3,int(.15*SR)); c[-n:]*=np.linspace(1,0,n)**1.5
        rows.append((diff+6*(hits-1)+100*max(0,hiss-.01),src,lv,k,c,diff,hits))
    rows.sort(key=lambda r:r[0]); got=[]
    for want in("35","55","75","55","75"):      # a little changed, more changed, a lot changed
        for r in rows:
            if r[2]==want and all(r is not g for g in got) and sum(g[1]==r[1] for g in got)<2 and r[6]==1: got.append(r); break
    for f in glob.glob(f"{D}/{d}/mixed_*.wav"): os.remove(f)
    for i,r in enumerate(got,1): c=r[4]; c=c*10**((to-loud(c))/20); p=abs(c).max(); c=c*min(1,.95/p); sf.write(f"{D}/{d}/mixed_{i}.wav",c,SR,subtype="PCM_16")
    print(d,len(rows)," ".join(f"{r[1]}@{r[2]} off{r[5]:.1f}dB {len(r[4])/SR:.2f}s" for r in got))
