import sys,soundfile as sf,numpy as np
B=sys.argv[1]
for k,n in enumerate(("1017","1105","1141","1142"),1):
    x,sr=sf.read(f"web/wav/{n}.wav",always_2d=True); m=x.mean(1); h=sr//100; e=np.sqrt((m[:len(m)//h*h].reshape(-1,h)**2).mean(1)); on=e>.08*e.max(); runs=[];s=None
    for i,v in enumerate(np.append(on,False)):
        if v and s is None: s=i
        if not v and s is not None: runs.append((i-s,s)); s=None
    L,s=max(r for r in runs if r[0]<=160); c=x[max(0,s*h-200):(s+L+8)*h].copy(); f=int(.05*sr); c[-f:]*=np.linspace(1,0,f)[:,None]; c[:60]*=np.linspace(0,1,60)[:,None]; sf.write(f"{B}/sound_samples/19_whistle/real_{k}.wav",c/abs(c).max()*.9,sr); print(n,f"{len(c)/sr:.2f}s")
