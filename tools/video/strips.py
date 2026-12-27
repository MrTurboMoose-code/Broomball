"""Swings and carries from the filmed game, laid out picture by picture, to see how brooms are held and swung.
strips.py <folder> hits|carries [how many]   -> <folder>/brooms/hit_00.jpg ...  Finds them from ball_*.json (the ball, 30 times a second) and people.pkl."""
import sys, json, pickle, glob, subprocess, os, numpy as np, cv2
from concurrent.futures import ThreadPoolExecutor
D, what = sys.argv[1:3]; N = int(sys.argv[3]) if len(sys.argv) > 3 else 24; FF = "C:/ffmpeg/bin/ffmpeg"
R = pickle.load(open(D+"/people.pkl", "rb")); F = {f["n"]: f for f in json.load(open(D+"/film.json"))}
def by(t, x, y):                                        # the person at this spot: box, or None
    r = R.get(round(t*2)); best = None
    for b in r["people"] if r else []:
        h = b[3]-b[1]; d = np.hypot((b[0]+b[2])/2-x, b[3]-y)/h
        if b[4] > .5 and d < .8 and (best is None or d < best[0]): best = (d, b, h)
    return best
T = [np.array(t) for f in sorted(glob.glob(D+"/ball_*.json")) for t in json.load(open(f)) if len(t) > 5]; C = []
for t in T:
    v = np.hypot(*np.diff(t[:, 1:3], axis=0).T)/np.diff(t[:, 0])
    if what == "hits":
        for k in range(3, len(v)-2):
            was, now = np.median(v[max(k-3, 0):k]), np.median(v[k:k+3]); p = by(t[k, 0], *t[k, 1:3])
            if p and p[2] > 130 and now/p[2] > 2.2 and now > 2.2*was: C.append((now/p[2], t[k, 0], *t[k, 1:3], p[2]))
    elif t[-1, 0]-t[0, 0] > .9:
        p = by((t[0, 0]+t[-1, 0])/2, *t[len(t)//2, 1:3]); far = np.ptp(t[:, 1])
        if p and p[2] > 130 and far > .5*p[2] and np.percentile(v, 90)/p[2] < 5: C.append((far/p[2]*min(p[2], 350), (t[0, 0]+t[-1, 0])/2, *t[len(t)//2, 1:3], p[2]))
C.sort(key=lambda c: -c[-1]); out = []
for c in C:
    if F.get(round(c[1]*2), {}).get("live") and all(abs(c[1]-o[1]) > 1.5 for o in out): out.append(c)
print(len(C), "found,", len(out), "different ones"); out = out[:N]; os.makedirs(D+"/brooms", exist_ok=True)
at = np.r_[np.arange(-.6, 0, .1), np.arange(0, .4, .067)] if what == "hits" else np.arange(-1.1, 1.1, .185)
def strip(j):
    k, (s, t, x, y, h) = j; a = t+at[0]-.02
    raw = subprocess.run([FF, "-v", "error", "-ss", f"{a:.3f}", "-i", D+"/game.mp4", "-t", f"{at[-1]-at[0]+.1:.3f}", "-r", "30", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"], capture_output=True).stdout
    im = np.frombuffer(raw, np.uint8).reshape(-1, 1080, 1920, 3); out = []; z = 320/(2.3*h); tr = min(T, key=lambda q: abs(q[:, 0]-t).min()+np.hypot(*(q[abs(q[:, 0]-t).argmin(), 1:3]-(x, y)))/99)
    for d in at[:12]:
        n = min(int(round((d-at[0]+.02)*30)), len(im)-1); bx = np.interp(t+min(d, 0.05) if what == "hits" else t+d, tr[:, 0], tr[:, 1]); q = cv2.warpAffine(im[n], np.float32([[z, 0, 160-bx*z], [0, z, 225-y*z]]), (320, 300), flags=cv2.INTER_CUBIC); cv2.putText(q, f"{t+d:.2f}", (5, 16), 0, .5, (0, 255, 255), 1); out.append(q)
    cv2.imwrite(f"{D}/brooms/{what[:-1]}_{k:02d}.jpg", np.vstack([np.hstack(out[:6]), np.hstack(out[6:12])])); return f"{k:02d} {t:.1f}s {s:.1f}"
with ThreadPoolExecutor(4) as ex: print(*ex.map(strip, enumerate(out)), sep=" | ")
