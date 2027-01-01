"""playtest's recordings of the real ball, made ready for the game. python ball_sounds.py <cut hits> <takes made from them> <sound_samples>
yours = the recording itself. rink = the same with an empty hall round it. mixed = Stable Audio's version of it."""
import sys,os,glob,numpy as np,soundfile as sf
from scipy.signal import butter,sosfilt,fftconvolve
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); from cut_ball import loud,SR
C,G,D=sys.argv[1:4]
#        which hits, the loudest 50 ms it should reach, hall
USE={"01_strike":("strike 1 2 3 4 6,air 1 2 4",-14,.8),"02_tap":("tap 2 5 9 10 12 14 15 17",-17,.35),"03_bounce":("bounce 1 2 3 4 5",-15,.6),"04_board":("board 1 2 3 4 5",-14,.9),
"05_glass":("glass 1 2 3 5 6 7",-14,.9),"06_post":("post 2 3 5 6",-14,.9),"08_kick":("kick 2 3 4 5",-15,.5),"28_hand":("hand 3 4,hand_b 1 4 5",-17,.4)}
rng=np.random.default_rng(3)
def hall():
    n=int(1.1*SR); t=np.arange(n)/SR; out=np.zeros(n)
    for lo,hi,rt in((150,600,1.0),(600,2500,.85),(2500,7000,.5)):          # high notes die first
        out+=sosfilt(butter(2,(lo,hi),"band",fs=SR,output="sos"),rng.standard_normal(n))*10**(-3*t/rt)
    out[:int(.018*SR)]=0; out/=np.sqrt((out**2).sum())
    for ms,g in((19,.35),(27,-.28),(38,.22),(53,-.16)): out[int(ms/1000*SR)]+=g
    return out
H=hall()
def limit(x,top=.95):          # lets the hit be loud without cutting its top off flat
    a=abs(x); k=int(.0015*SR); from scipy.ndimage import maximum_filter1d,uniform_filter1d
    g=np.minimum(1,top/np.maximum(maximum_filter1d(a,2*k+1),1e-9)); g=uniform_filter1d(g,k); return np.clip(x*g,-top,top)
def level(x,to):
    for _ in range(4): x=limit(x*10**(min(12,to-loud(x))/20)) if loud(x)<to-.3 else x*10**((to-loud(x))/20)
    return x
def ready(c,to,wet,low):
    if low: c=sosfilt(butter(2,low,"high",fs=SR,output="sos"),c)
    if wet:
        t=fftconvolve(np.r_[c,np.zeros(int(.9*SR))],H)[:len(c)+int(.9*SR)]; t*=wet*.22*np.sqrt((c**2).sum()/(t**2).sum()); c=np.r_[c,np.zeros(len(t)-len(c))]+t
        e=np.sqrt(np.convolve(c**2,np.ones(441)/441,"same")); c=c[:np.where(e>.0025*e.max())[0][-1]+1]; f=min(len(c)//3,int(.12*SR)); c[-f:]*=np.linspace(1,0,f)**1.5
    return level(c,to)
for d,(which,to,wet) in USE.items():
    os.makedirs(f"{D}/{d}",exist_ok=True); [os.remove(f) for k in("yours","rink","mixed") for f in glob.glob(f"{D}/{d}/{k}_*.wav")]
    hits=[f"{p.split()[0]}_{n}" for p in which.split(",") for n in p.split()[1:]]; print(d,end=": ")
    for i,h in enumerate(hits,1):
        c,_=sf.read(f"{C}/{h}.wav"); a=ready(c,to,0,0); b=ready(c,to,wet,110 if d=="04_board" else 0)
        sf.write(f"{D}/{d}/yours_{i}.wav",a,SR,subtype="PCM_16"); sf.write(f"{D}/{d}/rink_{i}.wav",b,SR,subtype="PCM_16"); print(f"{h} {loud(a):.1f}/{loud(b):.1f} {len(b)/SR:.2f}s pk{abs(b).max():.2f}",end=" | ")
    print()
