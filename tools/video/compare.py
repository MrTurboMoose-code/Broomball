"""The filmed game next to ours, measured the same way. compare.py film.json fl1.txt fl2.txt ...   Ours is seen through the same camera first."""
import sys, json, numpy as np
from ptz import *
film = json.load(open(sys.argv[1])); CAM = np.array([-5.96, -17.51, 2.58]); rng = np.random.default_rng(1)
FL = [f for f in film if f["live"]]
def f_of():                                              # how far they zoom in, by which way they look
    p = np.array([f["pan"] for f in FL]); z = np.log([f["f"] for f in FL]); e = np.radians(np.arange(-70, 80, 10)); return lambda a: np.exp(rng.choice(z[np.abs(p-np.clip(a, e[0], e[-1])) < .15]))
def one(frames):                                         # same shape for both: att = which way green (0) attacks
    return frames
real = []
for f in FL:
    B = sorted([b for b in f["ball"] if 3 < b[3] < 14 and .11 < b[2] < .27], key=lambda b: -b[4])
    real.append(dict(t=f["n"]/2, att=-1 if f["half"] == 1 else 1, who=[(0 if p[0] == "g" else 1, p[1], p[2]) for p in f["who"] if p[0] in "gw"], ball=B[0][:2] if len(B) == 1 or (B and B[0][4] > 1) else None))
def ours(path):
    zoom = f_of(); pan = None; out = []; z = None
    for l in open(path):
        if not l.startswith("FL "): continue
        d = json.loads(l[3:]); 
        if not d["live"]: continue
        b = np.array(d["b"][:2]); a = np.arctan2(b[0]-CAM[0], b[1]-CAM[1]); pan = a if pan is None else pan + (a-pan)*.7
        if z is None or rng.random() < .05: z = zoom(pan)
        v = np.r_[pan, .035, 0, np.log(z)]; P = [(p[0], p[1], p[2]) for p in d["p"] if not p[4]] + [(g[0], g[1], g[2]) for g in d["g"]]
        lo, hi = see(CAM, v, np.array([[p[1], p[2], 0] for p in P])), see(CAM, v, np.array([[p[1], p[2], 1.75] for p in P])); tall = lo[:, 1]-hi[:, 1]; X = np.c_[lo[:, 0]-.19*tall, hi[:, 1], lo[:, 0]+.19*tall, lo[:, 1]]
        order = np.argsort(-lo[:, 1]); inn = []; shown = []                                        # the ones in front hide the ones behind, and one in ten is missed
        for i in order:
            x = X[i]
            if np.isnan(x).any() or not 0 < lo[i, 0] < W or not 0 < hi[i, 1] < H*.8: continue
            hid = max([max(min(x[2], y[2])-max(x[0], y[0]), 0)*max(min(x[3], y[3])-max(x[1], y[1]), 0)/((x[2]-x[0])*(x[3]-x[1])) for y in shown] or [0]); shown.append(x)
            if hid < .55 and rng.random() < .9: inn.append(P[i])
        bs = see(CAM, v, np.array([[b[0], b[1], .1]]))[0]; hidden = any(y[0] < bs[0] < y[2] and y[1] < bs[1] < y[3] for y in shown)
        seen = [float(b[0]), float(b[1])] if not hidden and rng.random() < .4 and d["b"][2] < 1 else None
        out.append(dict(t=d["t"], att=d["att"][0], who=inn, ball=seen))
    return out
GX = 27.
def measure(fr):
    M = {}; add = lambda k, v: M.setdefault(k, []).append(v)
    for i, f in enumerate(fr):
        W_ = f["who"]; T = [np.array([p[1:] for p in W_ if p[0] == t]).reshape(-1, 2) for t in (0, 1)]; att = (f["att"], -f["att"]); keep = [None, None]
        for t in (0, 1):                                  # the goalie: closest to the middle of their own net, within 4.5 m
            own = np.array([-att[t]*GX, 0]); d = np.hypot(*(T[t]-own).T) if len(T[t]) else []
            if len(d) and min(d) < 4.5: k = int(np.argmin(d)); keep[t] = T[t][k]; T[t] = np.delete(T[t], k, 0); add("goalie: metres in front of the goal line", -att[t]*0 + GX - abs(keep[t][0])); add("goalie: metres to the side of the middle", abs(keep[t][1]))
        for t in (0, 1):
            if len(T[t]) >= 3:
                d = np.hypot(T[t][:, None, 0]-T[t][None, :, 0], T[t][:, None, 1]-T[t][None, :, 1]); np.fill_diagonal(d, 99); [add("closest teammate, m", x) for x in d.min(1)]
        if len(T[0]) and len(T[1]):
            d = np.hypot(T[0][:, None, 0]-T[1][None, :, 0], T[0][:, None, 1]-T[1][None, :, 1]); [add("closest opponent, m", x) for x in [*d.min(1), *d.min(0)]]
        for t in (0, 1):
            for x, y in T[t]: add("players this close to the boards (2 m), %", 100*(HW-abs(y) < 2 or HL-abs(x) < 2))
        if f["ball"]:
            b = np.array(f["ball"]); A = np.concatenate(T); d = [np.hypot(*(q-b).T) if len(q) else np.array([99.]) for q in T]; add("ball within 2 m of the boards, %", 100*(HW-abs(b[1]) < 2 or HL-abs(b[0]) < 2))
            add("players within 3 m of the ball", sum((q < 3).sum() for q in d)); add("players within 6 m of the ball", sum((q < 6).sum() for q in d)); add("ball: metres from the middle, along", abs(b[0])); add("ball: metres from the middle, across", abs(b[1]))
            m = [x.min() for x in d]
            if min(m) < 1.7:
                t = int(np.argmin(m)); add("closest opponent to whoever has the ball, m", min(m[1-t], 20)) if m[1-t] < 90 else None
            else: add("nobody at the ball (1.7 m), %", 100)
            if min(m) < 1.7: add("nobody at the ball (1.7 m), %", 0)
            # who's behind the ball when it's in one end
            for t in (0, 1):
                deep = b[0]*-att[t]                        # plus: in team t's own end
                if deep > 10 and len(T[t]) >= 2 and len(T[1-t]) >= 2:
                    own = np.array([-att[t]*GX, 0]); q = T[t]; r = T[1-t]; add("own end: defenders within 7 m of the net", (np.hypot(*(q-own).T) < 7).sum()); add("own end: attackers within 7 m of the net", (np.hypot(*(r-own).T) < 7).sum())
                    dd = np.hypot(q[:, None, 0]-r[None, :, 0], q[:, None, 1]-r[None, :, 1]).min(0); [add("own end: attacker's closest defender, m", x) for x in dd]; add("own end: defenders between ball and net, or level", (np.hypot(*(q-own).T) < np.hypot(*(b-own))+.5).sum())
        g = fr[i+1] if i+1 < len(fr) else None
        if g and abs(g["t"]-f["t"]-.5) < .02:
            for t in (0, 1):
                a = np.array([p[1:] for p in W_ if p[0] == t]).reshape(-1, 2); b = np.array([p[1:] for p in g["who"] if p[0] == t]).reshape(-1, 2)
                if not len(a) or not len(b): continue
                d = np.hypot(a[:, None, 0]-b[None, :, 0], a[:, None, 1]-b[None, :, 1])
                for j in range(len(a)):
                    k = int(d[j].argmin())
                    if d[:, k].argmin() == j and d[j, k] < 4.5 and a[j, 1] > -9 and np.hypot(*(a[j]-CAM[:2])) < 32 and (np.sort(d[j])[1] if len(b) > 1 else 9) > d[j, k]*2: add("speed, m/s", d[j, k]*2)
            if f["ball"] and g["ball"]: add("ball speed, m/s", np.hypot(*(np.array(f["ball"])-g["ball"]))*2)
    return M
A = measure(real); games = [measure(ours(p)) for p in sys.argv[2:]]
for n, x in (("film", real), ("ours", ours(sys.argv[2]))): print(n, "%.1f players seen, ball seen %.0f%%" % (np.mean([len(f['who']) for f in x]), 100*np.mean([f['ball'] is not None for f in x])))
print("%-52s %22s   %22s" % ("", "FILM middle (25-75%) n", "OURS middle (25-75%), games from-to"))
for k in A:
    a = np.array(A[k], float); o = np.concatenate([g[k] for g in games if k in g]) if any(k in g for g in games) else np.array([np.nan]); pc = "%" in k or "within" in k or "between" in k; f = np.mean if pc else np.median; e = [f(g[k]) for g in games if k in g]
    if pc: print("%-52s %7.2f          %6d   %7.2f                (%.2f to %.2f)" % (k, a.mean(), len(a), o.mean(), min(e), max(e)))
    else: print("%-52s %7.2f (%4.1f-%4.1f) %6d   %7.2f (%4.1f-%4.1f)     (%.2f to %.2f)" % (k, np.median(a), *np.percentile(a, [25, 75]), len(a), np.median(o), *np.percentile(o, [25, 75]), min(e), max(e)))
direct = np.array([p[3] for q in sys.argv[2:] for l in open(q) if l.startswith("FL ") for d in [json.loads(l[3:])] if d["live"] for p in d["p"] if not p[4]])
print("ours, straight from the game: standing %.0f%% walking %.0f%% running %.0f%% flat out %.0f%%" % tuple(100*((direct >= l) & (direct < h)).mean() for l, h in ((0, 1), (1, 2.5), (2.5, 5), (5, 99))))
for n, a in (("film", A), ("ours", {"speed, m/s": np.concatenate([g["speed, m/s"] for g in games]), "ball speed, m/s": np.concatenate([g["ball speed, m/s"] for g in games])})):
    s = np.array(a["speed, m/s"]); print(n, "standing (<1) %.0f%%  walking (1-2.5) %.0f%%  running (2.5-5) %.0f%%  flat out (>5) %.0f%%, 98%%: %.1f m/s | ball 90%%: %.1f" % (*[100*((s >= l) & (s < h)).mean() for l, h in ((0, 1), (1, 2.5), (2.5, 5), (5, 99))], np.percentile(s, 98), np.percentile(a["ball speed, m/s"], 90)))
