"""Where the camera points in every half second: movement from follow.py, set right by the marks on the boards. -> camera.npz"""
import sys, json, pickle, glob, numpy as np
from ptz import *
D = sys.argv[1]; cal = json.load(open(D+"/camera.json")); C = np.array(cal["C"]); MK = pickle.load(open(D+"/marks.pkl", "rb"))
B = boards(120); nrm = np.roll(B, -1, 0) - np.roll(B, 1, 0); nrm = np.c_[nrm[:, 1], -nrm[:, 0]]           # outward
far = B[(nrm*(B[:, :2]-C[:2])).sum(1) > 0]; far = far[np.argsort(np.arctan2(far[:, 0]-C[0], far[:, 1]-C[1]))]
Y = .20                                                                                                    # height of the yellow strip
N = max(MK)+1; HM = np.tile(np.eye(3), (N, 1, 1)); low = np.zeros(N)
for f in glob.glob(D+"/move_*.npz"):
    z = np.load(f); n = len(z["H"]); a = int(z["first"]); e = min(a+n, N); HM[a:e] = z["H"][:e-a]; low[a:e] = z["low"][:e-a]; low[a] = 0
S = np.diag([W/640, H/360, 1.]); HM = S @ HM @ np.linalg.inv(S)
G = np.stack(np.meshgrid(np.linspace(300, 1620, 5), np.linspace(200, 880, 4)), -1).reshape(-1, 2)

def moved(v, M, back=False):
    """The camera after the picture moved by M."""
    if back: M = np.linalg.inv(M)
    q = np.c_[G, np.ones(len(G))] @ M.T; q = q[:, :2]/q[:, 2:]
    P = C + np.c_[(G-[W/2, H/2])/np.exp(v[3]), np.ones(len(G))] @ rot(*v[:3]); w = v.copy()
    for _ in range(4):
        r = see(C, w, P) - q; J = np.stack([(see(C, w+d, P)-see(C, w, P)).ravel()/1e-4 for d in np.eye(4)*1e-4], 1)
        if np.isnan(r).any() or np.isnan(J).any(): return v.copy(), 99.
        w = w - np.linalg.lstsq(J, r.ravel(), rcond=None)[0]
    return w, float(np.abs(see(C, w, P)-q).mean())

def errs(v, m):
    """How far the marks are from where they'd be, in units of what's normal. None: no strip."""
    y, blue, red = m; a = see(C, v, far); b = see(C, v, far+[0, 0, Y]); ok = ~np.isnan(a[:, 0]); a, b = a[ok], b[ok]
    if len(a) < 5: return np.full(2*len(y), 30.)
    yy = np.interp(y[:, 0], a[:, 0], a[:, 1], left=np.nan, right=np.nan); hh = np.interp(y[:, 0], a[:, 0], a[:, 1]-b[:, 1])
    e = [np.nan_to_num((y[:, 1]-yy)/2.5, nan=30.)/np.sqrt(max(len(y)/30, 1)), (y[:, 2]-hh)/2.5/np.sqrt(max(len(y)/6, 1))]
    f = [see(C, v, np.array([[x, HW, 0]]))[0] for x in (-BLUE, BLUE)]
    for l, spots in ((blue, f), (red, [see(C, v, np.array([[0, HW, 0]]))[0]])):
        for x, yb, w, hb in l:
            if len(y) < 8 or np.abs(np.interp(x, y[:, 0], y[:, 1])-yb) > 14 or w > 60: continue           # must stand on the foot of the strip
            d = min((np.nan_to_num(s[0]-x, nan=900.) for s in spots), key=abs); e.append(np.array([d/4.]))
    return np.concatenate(e)
rob = lambda e: 1/np.sqrt(1+(e/2.5)**2)
PRI = np.r_[.0, .033, .0, np.log(2000)]; PS = np.r_[9., .06, .022, .55]                                     # what's likely at all
def fix(v, P, m, it=4):
    if m is None or len(m[0]) < 12: return v, P, np.nan
    v0 = v.copy(); Pi = np.linalg.inv(P); w = v.copy()
    for _ in range(it):
        e = errs(w, m); g = rob(e); J = np.stack([(errs(w+d, m)-e)/1e-4 for d in np.eye(4)*1e-4], 1); J = np.clip(np.nan_to_num(J), -1e6, 1e6)
        A = J.T @ (J*g[:, None]) + Pi + np.diag(1/PS**2); w = w - np.clip(np.linalg.solve(A, J.T @ (e*g) + Pi @ (w-v0) + (w-PRI)/PS**2), -.3, .3)
    e = errs(w, m); k = len(m[0]); return w, np.linalg.inv(A), float(np.median(np.abs(e[:k]))*np.sqrt(max(k/30, 1))*2.5)
Q = np.diag(np.r_[.0025, .0012, .0008, .006]**2)
def step(v, P, i, back=False):
    M = HM[i+1] if back else HM[i]; l = low[i+1] if back else low[i]; w, bad = moved(v, M, back)
    k = 1 if l > 60 else (3 if l > 25 else 25)
    return w, P + Q*k*k*(1 if bad < 3 else 100)
def loglik(m, v): e = errs(v, m); return float(np.minimum(np.log1p((e/2.5)**2), 5).sum()) + 20*(~np.isfinite(e)).sum()
def search(i, ahead=24):
    """Nothing known: try everything, keep what still fits after a while."""
    m = MK.get(i)
    if m is None or len(m[0]) < 25: return None
    c = []
    for pan in np.radians(np.arange(-72, 76, 2.)):
        for z in np.log([1500, 1900, 2500, 3400, 4600]):
            d = np.array([np.sin(pan), np.cos(pan)]); q = far[np.argmax((far[:, :2]-C[:2]) @ d / np.hypot(*(far[:, :2]-C[:2]).T))]
            t = np.arctan2(C[2], np.hypot(*(q[:2]-C[:2]))) - np.arctan2(np.median(m[0][:, 1])-H/2, np.exp(z)); v = np.r_[pan, t, 0, z]; c.append((loglik(m, v), v))
    c.sort(key=lambda x: x[0]); got = []
    for l, v in c[:40]:
        w, P, r = fix(v, np.diag([.05, .02, .02, .15])**2, m, 8); l = loglik(m, w)
        if not any(abs(w[0]-g[1][0]) < .02 and abs(w[3]-g[1][3]) < .05 for g in got): got.append((l, w, P))
    best = None
    for l, w, P in sorted(got, key=lambda x: x[0])[:10]:
        tot = l; n = 1
        for k in range(i+1, min(i+ahead, N)):
            if low[k] < 12: break
            w2, P = step(w if n == 1 else w2, P, k)
            mk = MK.get(k)
            if mk is not None and len(mk[0]) >= 12: w2, P, r = fix(w2, P, mk, 2); tot += loglik(mk, w2); n += 1
        if best is None or tot/n < best[0]: best = (tot/n, w)
    return best
def main():
    V = np.full((N, 4), np.nan); Ps = np.zeros((N, 4, 4)); R = np.full(N, np.nan); pred = [None]*N; v = None; lost = 0; tries = 0; start = []
    for i in range(N):
        cut = low[i] < 8
        if v is None or cut:
            if v is not None and cut:                             # maybe only a blurred moment: does the old place still fit?
                w, P2 = step(v, P, i); w, P2, r = fix(w, P2, MK.get(i))
                if r < 5: v, P = w, P2; V[i], Ps[i], R[i] = v, P, r; continue
                v = None
            if (i-tries) < 3: continue
            tries = i; b = search(i)
            if b is None or b[0] > 60: continue
            v = b[1]; P = np.diag([.03, .01, .01, .08])**2; start.append(i); lost = 0
        else:
            v, P = step(v, P, i); pred[i] = (v.copy(), P.copy())
        v, P, r = fix(v, P, MK.get(i)); V[i], Ps[i], R[i] = v, P, r
        lost = lost+1 if r > 9 else (0 if r == r else lost + .25)
        if lost > 6 or not (1300 < np.exp(v[3]) < 16000) or abs(v[1]) > .35: V[max(i-6, 0):i+1] = np.nan; v = None
    for i in range(N-2, -1, -1):                                  # what comes later also says something about now
        if pred[i+1] is not None and not np.isnan(V[i]).any() and not np.isnan(V[i+1]).any():
            K = Ps[i] @ np.linalg.inv(pred[i+1][1]); d = V[i+1]-pred[i+1][0]
            if np.abs(d[0]) < .2: V[i] = V[i] + K @ d
    np.savez(D+"/camera.npz", V=V, R=R, C=C); ok = ~np.isnan(V[:, 0]); print("placed %d of %d, strip off by %.1f px (middle), 90%% under %.1f; started %d times" % (ok.sum(), N, np.nanmedian(R[ok]), np.nanpercentile(R[ok], 90), len(start)), start[:40])
if __name__ == "__main__": main()
