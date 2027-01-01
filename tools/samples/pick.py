import os,sys,glob,json,shutil,numpy as np,soundfile as sf,torch
S=sys.argv[1]; OUT=sys.argv[2]; GAME=sys.argv[3]; sys.path.insert(0,os.getcwd()); os.environ["HF_HUB_OFFLINE"]="1"
import listen, torchaudio
SR=44100; PART=int(sys.argv[4]); torch.set_num_threads(2); listen.M.to('cuda')
# name: (longest seconds, what it should be, [real recordings], how many single hits)
W={"strike":(.6,"a hard hollow rubber ball being hit with a stick",["1044","1825","1826"]),"tap":(.35,"a soft knock of plastic on a rubber ball",["0584"]),
"bounce":(.5,"a rubber ball bouncing once on a hard floor",["1045","0584"]),"board":(1.1,"a ball or puck hitting hockey rink boards",["1825","1826","1841"]),
"glass":(1.0,"someone hitting a plexiglass panel",["0198","0319"]),"post":(1.6,"a ball hitting a metal goal post, metallic ping",["0234"]),"net":(.7,"a ball hitting a goal net",[]),
"kick":(.45,"a shoe kicking a rubber ball, dull thump",["1044"]),"save":(.6,"a ball hitting a thick foam pad, dull thud",["2459","1044"]),"step":(.3,"one footstep on ice",["0882","1318","0514"]),"slide":(1.0,"a shoe sliding on ice",["0024"]),
"squeak":(.6,"a rubber shoe squeaking on a floor",["3447","3449","0938"]),"hit":(.8,"two hockey players colliding, body check",["2461","2464","2467","0806"]),"slam":(1.4,"a hockey body check into the boards",[]),
"fall":(1.1,"a person falling on hard ice",["2452","2453","2454","2455","2456"]),"whiff":(.6,"a stick swinging through the air, whoosh",["1795","1799","1801","0455"]),"crack":(.9,"a hard ball cracking and breaking",["2205","2207"]),
"rap":(2.2,"hockey players banging sticks on the boards",["1488"]),"whistle":(1.2,"a referee whistle",["1017","1105","1141","1142"]),
"horn":(4.8,"a hockey goal horn, air horn",["1827","1830","1831","1048"]),"buzzer":(2.4,"a hockey scoreboard buzzer",["1583","1585","1587","0593"]),
"crowd":(20,"a small crowd of people talking in a hall",["3515","3516"]),"cheer":(6,"a small crowd cheering and clapping after a goal",["0236","0237","0021"]),"ooh":(2.6,"a crowd saying ooh at a near miss",[]),
"groan":(3,"a crowd groaning in disappointment",[]),"clap":(5,"a small audience clapping",["3517","3520","0812"]),"arena":(14,"the low hum of refrigeration and ventilation in an empty hall",["3597","2434","0032"])}
LONG={"crowd","cheer","ooh","groan","clap","arena","horn","buzzer","rap","whistle"}; SMOOTH={"slide","whiff","squeak"}
def scores(cs,labels):
    out=[]
    with torch.no_grad():
        i=listen.P(text=labels,return_tensors='pt',padding=True); T=listen.feat(listen.M.get_text_features(input_ids=i['input_ids'].cuda(),attention_mask=i['attention_mask'].cuda())); T=T/T.norm(dim=-1,keepdim=True)
        for k in range(0,len(cs),12):
            ms=[torchaudio.functional.resample(torch.tensor(c.mean(1),dtype=torch.float32),SR,48000).numpy() for c in cs[k:k+12]]
            i=listen.P(audio=ms,sampling_rate=48000,return_tensors='pt',padding=True); A=listen.feat(listen.M.get_audio_features(input_features=i['input_features'].cuda(),is_longer=i['is_longer'].cuda())); A=A/A.norm(dim=-1,keepdim=True); out+=list((A@T.T).cpu().numpy())
    return out
def load(f):
    x,sr=sf.read(f,always_2d=True); x=x[:,:2]
    if sr!=SR: x=torchaudio.functional.resample(torch.tensor(x.T,dtype=torch.float32),sr,SR).numpy().T
    return x-x.mean(0)
def env(x): m=x.mean(1); n=len(m)//220; return np.sqrt((m[:n*220].reshape(n,220)**2).mean(1))+1e-9      # 5 ms
def finish(c,long,name):
    c=c.copy(); a=60 if not long else 400; c[:a]*=np.linspace(0,1,a)[:,None]; f=min(len(c)//3,int((.6 if long else .12)*SR)); c[-f:]*=(np.linspace(1,0,f)**1.5)[:,None]
    pk=abs(c).max(); c=c/pk*.9
    if name in("crowd","arena"): c=c*min(1,.10/np.sqrt((c**2).mean()))
    return c
def tidy_end(c,e0):
    e=env(c); last=np.where(e>.012*e.max())[0]; return c[:min(len(c),(last[-1]+4)*220)] if len(last) else c
def cut_one(x,name,at=None):
    d=W[name][0]; e=env(x); b=int(e.argmax()) if at is None else at; lim=.12 if name not in SMOOTH else .05; st=b
    while st>0 and b-st<(12 if name not in SMOOTH else 80) and e[st-1]>lim*e[b]: st-=1
    return tidy_end(x[max(0,st*220-130):][:int(d*SR)],e)
def events(x,name,most=6):
    e=env(x); r=e.copy(); out=[]; gap=int(W[name][0]/.005)
    for k in range(most):
        b=int(r.argmax())
        if r[b]<.3*e.max(): break
        out.append(b); r[max(0,b-gap):b+gap]=0
    return sorted(out,key=lambda b:-e[b])
def judge(c,name):
    e=env(c); pk=abs(c).max(); flat=100*(abs(c)>.985*pk).mean(); hits=1
    if name not in LONG and name not in SMOOTH:
        w=e/e.max(); hits=1+sum(1 for i in range(8,len(w)-1) if w[i]>.35 and w[i]>1.8*w[i-4:i].min() and w[i]>=w[i-3:i+3].max())
    q=np.abs(np.fft.rfft(c.mean(1)))**2; f=np.fft.rfftfreq(len(c),1/SR); mid=float((q*f).sum()/q.sum())
    return flat,hits,mid
os.makedirs(OUT,exist_ok=True); info={}; order=list(W)
for no,name in enumerate(order,1):
    if no%4!=PART: continue
    d,what,real=W[name]; cand=[]; dr=f"{OUT}/{no:02d}_{name}"; shutil.rmtree(dr,ignore_errors=True); os.makedirs(dr); rows=[]; others=[W[o][1] for o in order if o!=name][:12]
    for f in glob.glob(f"{S}/gen2/{name}_*.wav"):
        x=load(f)
        if abs(x).max()<.02: continue
        c=x[:int(d*SR)] if name in LONG and name not in("whistle","buzzer","horn","ooh","groan") else cut_one(x,name) if name not in LONG else None
        if c is None:
            e=env(x); st=max(0,int(np.argmax(e>.1*e.max()))-2)*220; c=tidy_end(x[st:][:int(d*SR)],e)
        if len(c)<.05*SR: continue
        cand.append((os.path.basename(f)[:-4],c))
    for (nm,c),s in zip(cand,scores([c for _,c in cand],[what]+listen.BAD) if cand else []):
        flat,hits,mid=judge(c,name)
        rows.append((float(s[0])-max(0,float(s[1])-.05)-(0 if name in("crowd","cheer","ooh","groan") else max(0,float(s[2])))*.7-max(0,float(s[3]))*.5-min(flat,3)/12-.08*(hits-1),nm,c,float(s[0]),flat,hits,mid))
    rows.sort(key=lambda r:-r[0]); used={}; got=[]
    for r in rows:
        k=r[1].split('_')[1][0]
        if used.get(k,0)<2 and len(got)<4 and all(abs(np.log(r[6]/g[6]))>.04 or r[1][:-3]!=g[1][:-3] for g in got): used[k]=used.get(k,0)+1; got.append(r)
    lst=[]
    old=f"{GAME}/{name}.wav"
    if os.path.exists(old): shutil.copy(old,f"{dr}/now.wav"); lst.append(["now.wav","in the game now"])
    for i,r in enumerate(got,1): sf.write(f"{dr}/made_{i}.wav",finish(r[2],name in LONG,name),SR); lst.append([f"made_{i}.wav",r[1]])
    n=0; per=3 if len(real)<2 else (2 if len(real)==2 else 1)
    for id in real:
        x=load((glob.glob(f"{S}/web/wav/{id}.wav"))[0])
        if name in LONG:
            st=0 if name not in("crowd","arena") else int(min(5*SR,max(0,len(x)-d*SR)))
            e=env(x); st=max(st,(int(np.argmax(e>.08*e.max()))-2)*220) if name not in("crowd","arena") else st; cs=[x[max(0,st):][:int(d*SR)]]
            if name=="whistle":      # one blow: until it goes quiet
                y=cs[0]; ey=env(y); lo=ey<.06*ey.max(); q=[i for i in range(30,len(ey)-20) if lo[i:i+20].all()]; cs=[y[:(q[0]+6)*220] if q else y]
        else: cs=[cut_one(x,name,b) for b in events(x,name)][:per]
        for c in cs:
            if len(c)<.04*SR: continue
            n+=1; sf.write(f"{dr}/real_{n}.wav",finish(c,name in LONG,name),SR); s=scores([c],[what]+listen.BAD)[0]; lst.append([f"real_{n}.wav",id]); rows.append((9,f"real {id}",c,float(s[0]),*judge(c,name)))
    info[name]=lst; print(f"{no:02d} {name:8} takes {len([r for r in rows if r[0]<9])} | "+" ; ".join(f"{r[1].split('_')[-1]} m{r[3]:.2f} flat{r[4]:.1f} hits{r[5]} {r[6]:.0f}Hz {len(r[2])/SR:.2f}s" for r in got+[r for r in rows if r[0]==9]),flush=True)
json.dump(info,open(f"{S}/info{PART}.json","w"),indent=1)
