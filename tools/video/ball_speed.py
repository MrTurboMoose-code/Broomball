"""How fast the ball goes in the filmed game, and in ours. ball_speed.py <folder> fl1.txt ..."""
import sys, json, glob, numpy as np
from ptz import *
D = sys.argv[1]; Z = np.load(D+"/placed.npz"); V, S, C = Z["V"], Z["S"], Z["C"]; T = [t for f in glob.glob(D+"/ball_*.json") for t in json.load(open(f))]; half = lambda t: 1 if t*2 <= 3950 else 2
got = []; peaks = []
for tr in T:
    a = np.array(tr); n = (a[:, 0]*2).astype(int); k = (a[:, 0]*2-n)[:, None]
    if n.max()+1 >= len(V) or (S[n] > .5).any() or (S[n+1] > .5).any() or np.isnan(V[n]).any() or np.isnan(V[n+1]).any(): continue
    v = V[n]*(1-k) + V[n+1]*k; p = np.array([ice(C, w, q[1:3]*1.5, z=.09) for w, q in zip(v, a)]); size = a[:, 3]*1.5/np.exp(v[:, 3])*np.hypot(*(p-C[:2]).T)
    if np.isnan(p).any() or not .1 < np.median(size) < .3 or (np.abs(p[:, 0]) > HL+1).any() or (np.abs(p[:, 1]) > HW+1).any(): continue
    m = 4; d = np.hypot(*(p[m:]-p[:-m]).T)/(a[m:, 0]-a[:-m, 0]); got += list(d); i = int(np.argmax(d)); u = p[i+m]-p[i]
    s = 1 if half(a[0, 0]) == 1 else -1                              # green's own end is plus in the first half
    peaks.append((d[i], p[i][0], p[i][1], u[0], u[1], np.hypot(*(p[-1]-p[0])), a[i, 0], a[-1, 0]-a[0, 0]))
got = np.array(got); P = np.array(peaks); print(len(T), "tracks,", len(P), "usable, %.0f s of ball" % (len(got)/30))
print("film, ball speed while seen: middle %.1f, 75%% %.1f, 90%% %.1f, 97%% %.1f m/s" % tuple(np.percentile(got, [50, 75, 90, 97])))
h = P[(P[:, 0] > 9) & (P[:, 0] < 45) & (P[:, 5] > 3)]; print("film, hard ones (over 9 m/s, over 3 m):", len(h), "middle %.0f km/h, 90%% %.0f, top %.0f" % (*np.percentile(h[:, 0], [50, 90])*3.6, h[:, 0].max()*3.6))
toward = [r for r in h if np.sign(r[3])*r[1] > 5 and abs(r[2]+r[4]/max(abs(r[3]), .1)*(GOAL-abs(r[1]))) < 3]; t = np.array(toward)
print("  of those toward a net:", len(t), "middle %.0f km/h, 90%% %.0f; from %.0f m (25-75%%: %.0f-%.0f)" % (*np.percentile(t[:, 0], [50, 90])*3.6, *np.percentile(np.hypot(GOAL-np.abs(t[:, 1]), t[:, 2]), [50, 25, 75])) if len(t) else "")
for r in sorted(t.tolist(), key=lambda r: -r[0])[:14]: print("   %.0f:%02d  %.0f km/h from x %.0f y %.0f" % (r[6]//60, r[6] % 60, r[0]*3.6, r[1], r[2]))
o = []; sh = []; pos = []
for f in sys.argv[2:]:
    L = [json.loads(l[3:]) for l in open(f) if l.startswith("FL ")]
    for x, y in zip(L[:-1], L[1:]):
        if x["live"] and y["live"]: o.append(np.hypot(x["b"][0]-y["b"][0], x["b"][1]-y["b"][1])*2)
        sh += x["s"]
sh = np.array(sh); print("ours, ball speed (over half a second): middle %.1f, 75%% %.1f, 90%% %.1f, 97%% %.1f m/s" % tuple(np.percentile(o, [50, 75, 90, 97]))); print("ours, shots:", len(sh)/len(sys.argv[2:]), "a game, middle %.0f km/h, 90%% %.0f, top %.0f; from %.0f m (%.0f-%.0f)" % (*np.percentile(sh[:, 0], [50, 90, 100]), *np.percentile(sh[:, 1], [50, 25, 75])))
