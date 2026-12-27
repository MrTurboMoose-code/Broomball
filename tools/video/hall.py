"""One wide picture of the whole hall, made from pictures whose place is known; then every picture is matched against it. -> hall.npz, camera.npz
hall.py <folder> [rounds=2]"""
import sys, json, pickle, os, numpy as np, cv2
from multiprocessing import Pool
from ptz import *
import locate as L                                    # reads the folder from the same argument
D = L.D; C = L.C; ST = 12.5                             # parts of the wide picture per degree
P0, P1, T0, T1 = -88., 96., -14., 40.; PW, PH = int((P1-P0)*ST), int((T1-T0)*ST)
SW, SH = 480, 270

def small(n):
    p = f"{D}/small/{n:05d}.png"
    if os.path.exists(p): return cv2.imread(p)
    im = cv2.imread(f"{D}/frames/{n:05d}.jpg")
    if im is None: return None
    s = cv2.GaussianBlur(cv2.resize(im, (SW, SH), interpolation=cv2.INTER_AREA), (0, 0), 1.6); os.makedirs(D+"/small", exist_ok=True); cv2.imwrite(p, s); return s

def dirs(v, uv):                                       # which way each place in the picture looks: degrees round, degrees up
    f = np.exp(v[3]); d = np.c_[(uv[:, 0]-W/2)/f, (uv[:, 1]-H/2)/f, np.ones(len(uv))] @ rot(*v[:3])
    return np.degrees(np.arctan2(d[:, 0], d[:, 1])), np.degrees(np.arctan2(d[:, 2], np.hypot(d[:, 0], d[:, 1])))

gu, gv = np.meshgrid(np.arange(6, SW-4, 7), np.arange(4, SH-4, 6)); UV = np.c_[gu.ravel(), gv.ravel()]; UV = UV[~((UV[:, 0] < 222) & (UV[:, 1] < 44))]
def places(n):                                         # places in the picture worth comparing: from the boards up
    m = L.MK.get(n)
    if m is None or len(m[0]) < 12: return UV[UV[:, 1] < SH*.55]
    k = np.polyfit(m[0][:, 0]/4, m[0][:, 1]/4, 1 if len(m[0]) < 40 else 2); return UV[UV[:, 1] < np.clip(np.polyval(k, UV[:, 0]), 20, SH)]

def build(good, V):
    """Middle value of many pictures: players and netting go away."""
    acc = [[] for _ in range(1)]; stack = []
    gy, gx = np.mgrid[0:PH, 0:PW]; pan = np.radians(P0+(gx+.5)/ST); el = np.radians(T1-(gy+.5)/ST); R3 = np.stack([np.sin(pan)*np.cos(el), np.cos(pan)*np.cos(el), np.sin(el)], -1).reshape(-1, 3)
    layers = [np.full((PH, PW, 3), np.nan, np.float32) for _ in range(31)]; cnt = np.zeros((PH, PW), int)
    for n in good:
        s = small(n); q = R3 @ rot(*V[n][:3]).T; z = np.where(q[:, 2] > .2, q[:, 2], np.nan); f = np.exp(V[n][3])
        mx = ((W/2+f*q[:, 0]/z)/4-.375).reshape(PH, PW).astype(np.float32); my = ((H/2+f*q[:, 1]/z)/4-.375).reshape(PH, PW).astype(np.float32)
        ok = (mx > 2) & (mx < SW-3) & (my > 2) & (my < SH-3) & ~((mx < 224) & (my < 46)); a = cv2.remap(s, np.nan_to_num(mx, nan=-9), np.nan_to_num(my, nan=-9), cv2.INTER_LINEAR).astype(np.float32)
        g = a[ok].mean() if ok.any() else 1
        for k in range(31):
            put = ok & (cnt % 31 == k)
            if put.any(): layers[k][put] = a[put]
        cnt[ok] += 1
    with np.errstate(all="ignore"):
        import warnings; warnings.simplefilter("ignore"); hall = np.nanmedian(np.stack(layers), 0)
    return hall, cnt

HALL = None
def compare(v, uv, I):
    a, e = dirs(v, np.c_[(uv[:, 0]+.5)*4, (uv[:, 1]+.5)*4]); mx = ((a-P0)*ST-.5).astype(np.float32); my = ((T1-e)*ST-.5).astype(np.float32)
    P = cv2.remap(HALL, mx[None], my[None], cv2.INTER_LINEAR, borderValue=(np.nan,)*3)[0]; ok = ~np.isnan(P).any(1)
    if ok.sum() < .45*len(uv) or ok.sum() < 150: return None, 9.
    p, i = P[ok], I[ok]; ms, ip = p.mean(0), i.mean(0); sp, si = p.std()+4, i.std()+4; r = np.zeros((len(uv), 3)); r[ok] = (i-ip)/si-(p-ms)/sp
    return r, float(np.minimum(np.abs(r[ok]), 1.2).mean() + .12*np.abs(ip-ms).mean()/20 + .15*(1-ok.mean()))
def polish(v, uv, I, m, it=10):
    """A little better each time: the hall and the marks on the boards together."""
    w = v.copy()
    for _ in range(it):
        r, s = compare(w, uv, I)
        if r is None: return v, 9.
        r = r.ravel(); g = 1/(1+(r/.5)**2); st = [2e-3, 2e-3, 2e-3, 4e-3]; J = np.zeros((len(r), 4)); bad = False
        for k in range(4):
            d = np.zeros(4); d[k] = st[k]; a, b = compare(w+d, uv, I)[0], compare(w-d, uv, I)[0]
            if a is None or b is None: return v, 9.
            J[:, k] = (a-b).ravel()/(2*st[k])
        A = J.T @ (J*g[:, None])*.35; B = J.T @ (r*g)*.35
        if m is not None and len(m[0]) >= 12:
            e = L.errs(w, m); h = L.rob(e); K = np.clip(np.nan_to_num(np.stack([(L.errs(w+d, m)-e)/1e-4 for d in np.eye(4)*1e-4], 1)), -1e6, 1e6); A += K.T @ (K*h[:, None]); B += K.T @ (e*h)
        d = np.linalg.solve(A+np.diag([1, 1, 2e3, 20.]), B + np.array([0, 0, 2e3*w[2]*.2, 0])); w = w - np.clip(d, -.03, .03)
        if np.abs(d).max() < 1e-5: break
    return w, compare(w, uv, I)[1]
def place(a):
    n, v0 = a; cv2.setNumThreads(1); s = small(n)
    if s is None: return n, None, 9.
    uv = places(n); I = s[uv[:, 1], uv[:, 0]].astype(float); m = L.MK.get(n); c = []
    if v0 is not None and not np.isnan(v0).any(): c.append((compare(v0, uv, I)[1]-.02, v0))
    t = None if m is None or len(m[0]) < 12 else (np.median(m[0][:, 0]), np.median(m[0][:, 1]))
    thin = uv[::3]; It = I[::3]
    for z in np.log([1500, 1800, 2150, 2600, 3200, 4000, 5000]):
        for pan in np.radians(np.arange(-76, 84, 1.25)):
            if t:
                b = pan + np.arctan((t[0]-W/2)/np.exp(z)); d = np.array([np.sin(b), np.cos(b)]); q = FAR[np.argmax(FARD @ d)]; ts = [np.arctan2(C[2]*np.cos(b-pan), np.hypot(*(q[:2]-C[:2]))) - np.arctan2(t[1]-H/2, np.exp(z))]
            else: ts = np.radians([-2, 1, 4])
            for tt in ts: v = np.r_[pan, tt, 0, z]; c.append((compare(v, thin, It)[1], v))
    c.sort(key=lambda x: x[0]); best = (9., None); used = []
    for sc, v in c:
        if sc > 8 or len(used) >= 6: break
        if any(abs(v[0]-u[0]) < .03 and abs(v[3]-u[3]) < .1 for u in used): continue
        used.append(v); w, s2 = polish(v, uv, I, m)
        if s2 < best[0]: best = (s2, w)
    return n, best[1], best[0]
FAR = L.far; FARD = (FAR[:, :2]-C[:2])/np.hypot(*(FAR[:, :2]-C[:2]).T)[:, None]
def init(h): global HALL; HALL = h
def picture(h, f): cv2.imwrite(f, np.nan_to_num(h).astype(np.uint8))

def seeds():
    """Pictures that can be trusted from the start: near the four marked by hand, and those with two bands on the boards."""
    z = np.load(D+"/camera.npz") if not os.path.exists(D+"/camera0.npz") else np.load(D+"/camera0.npz"); V = z["V"].copy(); R = z["R"]
    if not os.path.exists(D+"/camera0.npz"): np.savez(D+"/camera0.npz", V=V, R=R, C=C)
    good = []; cal = json.load(open(D+"/camera.json"))["v"]
    for n, v in cal.items():
        n = int(n); V[n] = v; good.append(n)
        for back in (False, True):
            w = np.array(v); P = np.diag([.004, .003, .003, .01])**2
            for k in range(1, 25):
                i = n-k if back else n+k
                if (L.low[i+1] if back else L.low[i]) < 25: break
                w, P = L.step(w, P, i, back); w, P, r = L.fix(w, P, L.MK.get(i))
                if r > 4 or r != r: break
                V[i] = w; good.append(i)
    for n, m in L.MK.items():
        if m is None or np.isnan(V[n, 0]) or R[n] > 2 or n in good: continue
        s = see(C, V[n], np.array([[x, HW, 0] for x in (-BLUE, BLUE, 0)])); near = lambda l, q: any(abs(b[0]-q[0]) < 7 and abs(b[1]-q[1]) < 12 for b in l)
        if near(m[1], s[0]) + near(m[1], s[1]) + near(m[2], s[2]) >= 2: good.append(n)
    return sorted(set(good)), V
def main():
    global HALL
    O = D+"/hall_%d.jpg"; good, V = seeds(); print(len(good), "to start with", flush=True); every = sorted(L.MK); rounds = list(range(5))
    pick = good
    for r in rounds:
        if len(pick) > 700: pick = [pick[k] for k in np.random.default_rng(1).choice(len(pick), 700, replace=False)]
        h, cnt = build(pick, V); picture(h, O % r); print("round", r, "hall from", len(pick), "covers %.0f%%" % (100*(cnt > 0).mean()), flush=True)
        do = every if r == rounds[-1] else every[r::11]
        with Pool(9, init, (h,)) as p: res = p.map(place, [(n, V[n]) for n in do], 8)
        S = np.full(len(V), 9.); 
        for n, v, s in res:
            if v is not None: V[n], S[n] = v, s
        s = S[do]; print("scores", np.round(np.percentile(s[s < 9], [10, 25, 50, 75, 90, 97]), 2), "none", int((s >= 9).sum()), flush=True)
        ok = [n for n in do if S[n] < np.percentile(s[s < 9], 80)]
        b = {}                                          # spread over all directions
        for n in ok: b.setdefault((round(np.degrees(V[n][0])/6), round(V[n][3]*3)), []).append(n)
        pick = sorted(n for l in b.values() for n in sorted(l, key=lambda n: S[n])[:max(len(l)*2//3, 1)][:14])
    np.savez(D+"/placed.npz", V=V, S=S, C=C, hall=h)
if __name__ == "__main__": main()
