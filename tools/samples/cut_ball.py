"""Cuts playtest's recordings of the real ball into single hits. python cut_ball.py <folder with the recordings as wav> <out folder>"""
import sys,os,numpy as np,soundfile as sf
from scipy.signal import butter,sosfiltfilt,sosfilt,resample_poly
SR=44100
# sound: (recording, hits: (about when, longest seconds)), low cut in Hz
CUT={"strike":("hard",[(2.31,.11),(6.80,.35),(11.91,.11),(17.00,.13),(21.46,.10),(25.84,.085),(30.21,.12)],60),
"air":("air",[(1.25,.4),(3.75,.4),(6.26,.4),(8.79,.4),(11.04,.4)],60),
"tap":("handle",[(t,.3) for t in(.32,.78,1.83,4.97,5.47,5.97,6.49,6.99,10.85,11.36,11.85,12.37,12.94,16.14,16.64,17.18,17.70,18.38)],60),
"bounce":("bounce",[(1.03,.32),(5.62,.33),(9.70,.32),(13.97,.33),(17.91,.33),(5.99,.15),(14.34,.15),(18.27,.16),(1.38,.13)],60),
"board":("wall",[(1.40,.36),(5.67,.45),(9.03,.5),(12.61,.45),(15.80,.46)],45),
"glass":("glass",[(1.18,.12),(5.20,.13),(8.32,.30),(11.46,.08),(14.38,.10),(16.95,.5),(19.64,.5)],60),
"post":("post",[(1.14,.44),(3.67,.46),(5.73,.49),(7.80,.47),(10.15,.52),(12.22,.46)],60),
"kick":("kick",[(.52,.15),(3.83,.11),(8.34,.15),(12.02,.17),(15.67,.09)],60),
"hand":("post",[(1.60,.3),(4.15,.3),(6.24,.3),(8.29,.3),(10.69,.3)],60),
"hand_b":("wall",[(1.79,.25),(6.15,.3),(9.57,.3),(13.08,.3),(16.29,.3)],60)}
def loud(x):          # loudest 50 ms the way an ear or a phone hears it: little below 150 Hz counts
    y=sosfilt(butter(2,150,"high",fs=SR,output="sos"),x); n=int(.05*SR); y=np.r_[y,np.zeros(n)]
    return 10*np.log10(np.convolve(y**2,np.ones(n)/n,"valid").max()+1e-12)
def cut(x,at,longest,low):
    x=sosfiltfilt(butter(2,low,"high",fs=SR,output="sos"),x)
    a=int((at-.03)*SR); w=x[a:a+int(.07*SR)]; pk=abs(w).max(); on=a+int(np.argmax(abs(w)>.12*pk)); st=on-int(.0015*SR)
    c=x[st:st+int(longest*SR)].copy(); n=int(.001*SR); c[:n]*=np.linspace(0,1,n)
    e=np.sqrt(np.convolve(c**2,np.ones(441)/441,"same")); floor=max(1.6*np.sqrt(np.median(x[max(0,st-int(.25*SR)):st-int(.03*SR)]**2))*1.48,.003*e.max())
    last=np.where(e>floor)[0][-1]; c=c[:min(len(c),last+int(.02*SR))]
    f=min(int(.05*SR),len(c)//3); c[-f:]*=np.cos(np.linspace(0,np.pi/2,f))**2
    return c
if __name__=="__main__":
    S,O=sys.argv[1:3]; os.makedirs(O,exist_ok=True)
    for name,(rec,hits,low) in CUT.items():
        x,sr=sf.read(f"{S}/{rec}.wav"); x=resample_poly(x,147,160)
        for i,(at,l) in enumerate(hits,1):
            c=cut(x,at,l,low); q=abs(np.fft.rfft(c,65536))**2; fr=np.fft.rfftfreq(65536,1/SR); s=q.sum()
            e=np.array([np.sqrt((c[k:k+220]**2).mean()) for k in range(0,len(c)-220,220)]); rise=int(e.argmax())*5
            print(f"{name:7}{i} {len(c)/SR:.2f}s pk {abs(c).max():.2f} loud {loud(c):6.1f} | <120Hz {q[fr<120].sum()/s:4.0%} 120-400 {q[(fr>=120)&(fr<400)].sum()/s:4.0%} 400-1500 {q[(fr>=400)&(fr<1500)].sum()/s:4.0%} 1.5-5k {q[(fr>=1500)&(fr<5000)].sum()/s:4.0%} >5k {q[fr>=5000].sum()/s:4.0%}  loudest at {rise} ms")
            sf.write(f"{O}/{name}_{i}.wav",c,SR,subtype="FLOAT")
