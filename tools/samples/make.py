"""All sounds again: never under 3 seconds, six at a time. python gen2.py <this folder> <out>"""
import sys,time,os,numpy as np,soundfile as sf; sys.path.insert(0,sys.argv[1]); os.environ["HF_HUB_OFFLINE"]="1"
from stable_audio_3 import StableAudioModel
from prompts import P
P=dict(P); P["squeak"]=(1,["Rubber shoe sole squeaking on a gym floor, single short squeak, foley","Sneaker stopping hard on smooth ice, short soft rubber scuff, single"])
P["kick"]=(1,["Kicking a hollow rubber ball with a soft shoe, single dull thump, close, dry","Soccer ball kicked once, short punchy thud, foley"])
m=StableAudioModel.from_pretrained("small-sfx"); t=time.time(); n=0
for name,(d,ps) in P.items():
    for pi,p in enumerate(ps):
        for L in ((3,5) if d<5 else (d,)):
            c=6 if d<10 else 3
            a=m.generate(prompt=[p]*c,duration=[L]*c,batch_size=c,seed=700+pi).detach().float().cpu().numpy()
            for k,x in enumerate(a): sf.write(f"{sys.argv[2]}/{name}_{pi}L{L}_{k}.wav",np.nan_to_num(x.T)[:int(L*44100)],44100,subtype="FLOAT"); n+=1
print(n,f"takes, {time.time()-t:.0f}s")
