"""New takes that start from a recording. python from_recording.py <folder with the cut hits> <out>   (run in the StableAudio folder)"""
import sys,os,time,numpy as np,soundfile as sf,torch; sys.path.insert(0,os.getcwd()); os.environ["HF_HUB_OFFLINE"]="1"
from stable_audio_3 import StableAudioModel
C,O=sys.argv[1:3]; SR=44100
P={"strike":("Hard rubber broomball struck by a plastic broom, sharp hollow crack, single hit, inside an ice arena",["strike_2","air_2","air_4","strike_1"]),
"tap":("Plastic broom tapping a hard rubber ball on ice, single short knock, close",["tap_10","tap_12","tap_16","tap_4"]),
"bounce":("Hard rubber ball bouncing once on ice, single sharp hollow knock, ice rink",["bounce_1","bounce_3","bounce_4","bounce_2"]),
"board":("Hard rubber ball hitting hockey rink boards, single loud hollow plastic thud, ice arena",["board_1","board_4","board_3","board_2"]),
"glass":("Hard rubber ball hitting plexiglass at a hockey rink, single hit, glass panel rattles",["glass_3","glass_6","glass_7","glass_2"]),
"post":("Ball hitting a steel hockey goal post, single metallic ping ringing out, ice arena",["post_2","post_5","post_6","post_3"]),
"kick":("Shoe kicking a hard rubber ball, single dull thump, close",["kick_2","kick_4","kick_5","kick_3"])}
m=StableAudioModel.from_pretrained("small-sfx"); t=time.time(); n=0
for name,(p,src) in P.items():
    for s in src:
        c,_=sf.read(f"{C}/{s}.wav"); x=np.zeros(3*SR,np.float32); x[2205:2205+len(c)]=c/abs(c).max()*.8
        a0=torch.tensor(np.stack([x,x]))
        for lv in (.35,.55,.75):
            a=m.generate(prompt=[p]*3,duration=[3]*3,batch_size=3,seed=41,init_audio=(SR,a0),init_noise_level=lv).detach().float().cpu().numpy()
            for k,y in enumerate(a): sf.write(f"{O}/{name}-{s}-{int(lv*100)}-{k}.wav",np.nan_to_num(y.T)[:3*SR],SR,subtype="FLOAT"); n+=1
print(n,"takes %.0f s"%(time.time()-t))
