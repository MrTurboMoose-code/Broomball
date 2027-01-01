"""Writes listen.html and SOURCES.txt. python page.py <folder of the samples> <folder with info0.json to info3.json>"""
import sys,json,glob,os,re
D,I=sys.argv[1:3]; info={}
for f in glob.glob(f"{I}/info?.json"): info.update(json.load(open(f)))
was={l.split()[0]:l for l in open(f"{D}/SOURCES.txt",encoding="utf8").read().splitlines() if re.match(r"\d\d_\w+/real_",l)} if os.path.exists(f"{D}/SOURCES.txt") else {}      # without the info files the old list is used
WHAT={"strike":"Hard shot: broom on ball","tap":"Soft touch or pass","bounce":"Ball bouncing on ice","board":"Ball against the boards","glass":"Something hitting the glass","post":"Ball off the goal post","net":"Ball in the back of the net","kick":"Ball off a shoe","save":"Ball hitting the goalie","step":"One running step","slide":"Shoes or a body sliding","squeak":"A shoe stopping hard","hit":"A hard hit","slam":"A hit into the boards (new, the game has no own sound for it)","fall":"Someone falling on the ice","whiff":"A big swing that misses","crack":"The ball breaking","rap":"Brooms knocking on the boards","whistle":"Referee's whistle","horn":"Goal horn","buzzer":"End of a half","crowd":"People talking in the rink","cheer":"Home team scores","ooh":"A near miss","groan":"Other team scores","clap":"Clapping","arena":"Hum of the empty building","hand":"Ball caught in the hands (your catches)"}
KIND={"n":"Now","y":"Yours","k":"Rink","x":"Mixed","m":"Made","r":"Real"}      # yours = playtest's recording, rink = the same in a hall, mixed = Stable Audio's version of it
kind=lambda f:{"now":"n","yours":"y","rink":"k","mixed":"x","made":"m","real":"r"}[f[:-4].split("_")[0]]
rows=""; src=["Where the real recordings come from: BigSoundBank.com (Joseph Sardin), CC0, free for any use, also in a sold game.","Yours, rink and mixed: playtest's own recordings of a real ball, 2026-12-30.","The made ones: Stable Audio 3 small-sfx on this PC (Stability AI Community License).",""]
ds=sorted(os.listdir(D)); has=lambda d:os.path.isdir(f"{D}/{d}") and any(f.startswith("yours") for f in os.listdir(f"{D}/{d}"))
for d in [d for d in ds if has(d)]+[d for d in ds if not has(d)]:          # the ones with his recordings first
    if not os.path.isdir(f"{D}/{d}"): continue
    n=d[3:]; b=""
    for f in sorted(os.listdir(f"{D}/{d}"),key=lambda f:("nykxmr".index(kind(f)),f)):
        w=f[:-4]; k=kind(f); lab=KIND[k]+("" if k=="n" else " "+w[-1]); id=f"{n} {lab.lower()}"
        b+=f'<div class="c {k}" data-id="{id}"><button class="p" data-src="{d}/{f}">&#9654; {lab}</button>'+('' if k=="n" else '<button class="v">Good</button><button class="v">Close</button><button class="v">No</button>')+'</div>'
        if k=="r":
            s=next((x[1] for x in info.get(n,[]) if x[0]==f),"")
            src.append(f"{d}/{f}  BigSoundBank.com (sound number {int(s)})" if s else was[f"{d}/{f}"])
    rows+=f'<section><h2>{int(d[:2])}. {n} <span>{WHAT[n]}</span></h2><div class="row">{b}</div></section>\n'
open(f"{D}/SOURCES.txt","w",encoding="utf8").write("\n".join(src))
open(f"{D}/listen.html","w",encoding="utf8").write('''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Broomball sounds</title><style>
body{font:17px/1.4 "Segoe UI",sans-serif;background:#f3f6f8;color:#16232d;margin:0 auto;max-width:1100px;padding:20px 20px 190px}h1{margin:0 0 4px}h2{font-size:20px;margin:22px 0 8px}h2 span{font-weight:400;color:#51636f;font-size:16px;margin-left:8px}
.row{display:flex;flex-wrap:wrap;gap:10px}.c{background:#fff;border:1px solid #cdd8df;border-radius:8px;padding:8px;display:flex;gap:4px}.c.n{background:#e4ebef}.c.r{border-color:#7fae8c}.c.y{border:2px solid #d9682b}.c.k{border:2px solid #2f7fb5}.c.x{border-color:#a07cc0}h3{margin:26px 0 0}
button{font:inherit;font-size:15px;border:1px solid #b5c4cd;background:#fff;border-radius:6px;padding:6px 9px;cursor:pointer;color:inherit}.p{font-weight:600;min-width:92px}.p.on{background:#1d5d86;color:#fff}.v.on{background:#1f7a3f;color:#fff}.v.on.x{background:#a83232}
footer{position:fixed;left:0;right:0;bottom:0;background:#fff;border-top:1px solid #cdd8df;padding:12px 20px}textarea{width:100%;box-sizing:border-box;height:74px;font:15px Consolas,monospace}</style>
<h1>Broomball sounds</h1><p><b>Now</b> = in the game today. <b>Yours</b> = your recording, cut to one hit. <b>Rink</b> = the same hit in a big empty hall. <b>Mixed</b> = Stable Audio starting from your hit. <b>Made</b> = Stable Audio alone. <b>Real</b> = recordings from the internet.</p>
'''+rows+'''<footer><textarea id="o" placeholder="Your picks show up here. You can type here too."></textarea><button id="k">Copy</button></footer><script>
let a=new Audio(),on=null,o=document.getElementById("o"),was="",pick={};try{pick=JSON.parse(localStorage.broomsounds||"{}")}catch(e){}
function write(){let g={Good:[],Close:[],No:[]};document.querySelectorAll(".c").forEach(c=>{let v=pick[c.dataset.id];if(v)g[v].push(c.dataset.id)});
let t=Object.entries(g).filter(x=>x[1].length).map(x=>x[0]+": "+x[1].join(", ")).join("\\n");let mine=o.value.startsWith(was)?o.value.slice(was.length):"";was=t;o.value=t+mine;try{localStorage.broomsounds=JSON.stringify(pick)}catch(e){}}
function show(c){c.querySelectorAll(".v").forEach(b=>{b.className="v"+(pick[c.dataset.id]==b.textContent?" on"+(b.textContent=="No"?" x":""):"")})}
document.querySelectorAll(".c").forEach(c=>{show(c);c.addEventListener("click",e=>{let b=e.target;if(b.className.startsWith("p")){let same=on==b&&!a.paused;if(on)on.classList.remove("on");a.pause();if(!same){on=b;b.classList.add("on");a.src=b.dataset.src;a.play()}}
else if(b.className.startsWith("v")){let i=c.dataset.id;if(pick[i]==b.textContent)delete pick[i];else pick[i]=b.textContent;show(c);write()}})});
a.onended=()=>on&&on.classList.remove("on");document.getElementById("k").onclick=e=>{o.select();document.execCommand("copy");e.target.textContent="Copied";setTimeout(()=>e.target.textContent="Copy",1500)};write()</script></html>''')
print(rows.count('class="c '),"clips")
