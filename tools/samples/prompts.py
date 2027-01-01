"""python gen.py <out> : takes of every sound with Stable Audio 3 small-sfx, on this PC. Raw, sorted later."""
import os,sys,time; os.environ["HF_HUB_OFFLINE"]="1"
import numpy as np, soundfile as sf, torch
from stable_audio_3 import StableAudioModel
SR=44100; T=" TrackType: SFX"
P={ # name: (seconds, [descriptions])
"strike":(1.5,["A hard plastic paddle smacking a hollow rubber ball, one single hit, dull hollow thwack, close microphone, dry","Street hockey slap shot with a hard hollow rubber ball, single hit, foley","A single hard whack of a stick on a hollow rubber playground ball, deep pop with a fast decay, indoor ice rink"]),
"tap":(1.0,["A plastic paddle gently tapping a hollow rubber ball, one single soft knock, close, dry","Hockey stick lightly touching a rubber ball, single soft click thud, foley","Soft hollow plastic tap, single, very short, foley"]),
"bounce":(1.2,["A hard hollow rubber ball bouncing once on solid ice, single dull knock, close, dry","Small rubber ball bouncing once on concrete, single hit, foley","Rubber lacrosse ball single bounce on a hard floor"]),
"board":(1.8,["A rubber ball slamming into plastic hockey rink boards, single deep hollow boom, indoor ice arena reverb","Hockey puck hitting the boards, single loud bang, ice rink","A ball hitting a hollow wooden and plastic wall panel, single heavy thump, large hall"]),
"glass":(1.8,["Hockey player hitting the plexiglass at an ice rink, single rattling bang, arena reverb","A ball hitting a thick acrylic glass panel, single dull thud with a rattle","Heavy plexiglass panel being struck once and shaking in its metal frame"]),
"post":(2.0,["Hockey puck hitting the goal post, single metallic ping, ice rink","A rubber ball hitting a hollow steel pipe, single clang, short ring, indoor arena","Metal goal crossbar being hit once, clear ringing clank"]),
"net":(1.2,["A ball hitting a goal net, soft swish of nylon netting, single","Soccer ball hitting the back of the net, single swish and thump, foley","A ball caught in heavy string netting, soft rustle"]),
"save":(1.2,["A ball hitting a goalie's thick foam leg pad, single deep dull thud, close, dry","Hockey puck hitting goalie leather pads, single thump","Punching a heavy foam pad once, dull slap"]),
"step":(0.8,["One footstep in soft rubber sole shoes on ice, short dull crunch, close, dry","Single running step in sneakers on packed snow and ice, foley","Rubber boot step on a frozen surface, single, foley"]),
"slide":(1.5,["Rubber shoe sole sliding across ice, short smooth scrape, single, close","A person in padded clothing sliding on ice, soft hiss and scrape","Hockey stop, ice scraping, single short spray"]),
"hit":(1.2,["Two hockey players colliding hard, single heavy body check, pads thudding, grunt free, foley","Football tackle, shoulder pads crashing, single impact","Heavy body impact on padded armour, single deep thud, foley"]),
"slam":(1.8,["Hockey body check into the boards, single huge crash, boards rattling, ice arena","A person slammed into a hollow plastic wall, heavy boom and rattle, large hall"]),
"fall":(1.5,["A person in hockey pads falling on hard ice, body thud and clatter, single","Body fall on hard floor, heavy thump with gear rattle, foley","Person falling down on concrete, single thud, foley"]),
"whiff":(1.0,["A broom swung fast through the air and missing, single whoosh, close, dry","Golf club swing whoosh, single, no hit","Baseball bat swinging through the air, single fast swish"]),
"crack":(1.5,["A frozen rubber ball splitting open, single sharp crack, pieces clattering on ice","Hard plastic ball cracking and breaking, single snap, debris","Thick plastic snapping, single loud crack, foley"]),
"rap":(2.5,["Hockey players banging sticks on the boards from the bench, many knocks, ice arena","Wooden sticks tapping on ice many times, applause by hockey players, rink"]),
"whistle":(1.5,["Referee whistle, single short sharp blow, indoor sports arena","Hockey referee blowing a metal pea whistle once, loud, ice rink reverb","Coach whistle, one blast, gymnasium"]),
"horn":(5.0,["Hockey goal horn, one long loud deep air horn blast, large arena reverb","Ship horn blast inside a stadium, powerful brass air horn, single long note","Train air horn, one long chord, indoor arena echo"]),
"buzzer":(2.5,["Hockey arena scoreboard buzzer, end of period, loud harsh single buzz, reverb","Basketball game buzzer, one long blast, gymnasium"]),
"crowd":(22,["Small crowd murmuring in an indoor ice rink, spectators talking before a hockey game, ambience","Indoor hockey arena crowd ambience, distant chatter and echo, no music, no whistle","A few hundred people chatting in a sports hall, walla, ambience"]),
"cheer":(6,["Small hockey crowd erupting in cheers after a goal, indoor arena, clapping and shouting","Two hundred people cheering and applauding in a sports hall, sudden joyful roar","Hockey fans celebrating a goal, whooping and clapping, ice rink"]),
"ooh":(3,["Crowd gasping ooh at a near miss, indoor sports arena","Stadium crowd disappointed ohh, near miss, single reaction"]),
"groan":(3.5,["Crowd groaning in disappointment, awww, indoor sports arena","Small crowd booing and groaning after the other team scores, ice rink"]),
"clap":(5,["Audience of one hundred people clapping, indoor sports hall, applause fading out","Polite applause in an ice rink, small crowd"]),
"arena":(15,["Empty indoor ice rink room tone, low hum of refrigeration compressors and ventilation, ambience","Large empty hall ventilation hum, deep steady drone, no voices"])}
if __name__=="__main__":
    out=sys.argv[1]; m=StableAudioModel.from_pretrained("small-sfx"); t=time.time(); n=0
    for name,(d,ps) in P.items():
        for pi,p in enumerate(ps):
            for tag,q in (("s",p+T),("p",p)):
                for k in range(4 if d<5 else 2):
                    a=m.generate(prompt=q,duration=d if d>=2 else max(d,1.5),seed=300+k).detach().float().cpu().numpy(); x=np.nan_to_num((a[0] if a.ndim==3 else a).T)
                    sf.write(f"{out}/{name}_{pi}{tag}{k}.wav",x,SR,subtype="FLOAT"); n+=1
        print(name,n,f"{time.time()-t:.0f}s",flush=True)
