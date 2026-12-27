"""Where the camera stands, from marks picked by hand in four pictures. Writes camera.json."""
import sys, json, numpy as np
from scipy.optimize import least_squares
from ptz import *
far = lambda x, z=0: (x, HW, z)
line = lambda x: np.c_[np.full(200, x), np.linspace(-HW, HW, 200), np.zeros(200)]
B = boards()
F = {
 240: dict(pts=[(far(-BLUE), (116, 681)), (far(0), (678, 647)), (far(BLUE), (1147, 624))], line=[(line(0), [(750, 680), (1100, 810), (1300, 890), (1560, 985)]), (line(-BLUE), [(60, 740)]), (line(BLUE), [(1500, 688), (1900, 745)])],
     kick=[(400, 668), (900, 637), (1400, 609), (1700, 596)], v=[.35, .1, 0, 7.3]),
 2850: dict(pts=[(far(-BLUE), (1756, 656)), (far(-GOAL), (708, 608))], posts=(-1, [(100, 673), (243, 660)]), line=[(line(-BLUE), [(1600, 840), (1440, 1040)])], kick=[(10, 645), (400, 612), (900, 610), (1200, 625), (1500, 642)], v=[-.7, .1, 0, 7.3]),
 5100: dict(pts=[(far(-GOAL), (1466, 614))], posts=(-1, [None, (1020, 648)]), line=[], kick=[(500, 650), (700, 638), (1250, 612), (1700, 628), (1900, 648), (230, 680)], v=[-1.1, .1, 0, 7.3]),
 3300: dict(pts=[(far(GOAL), (42, 672))], posts=(1, [(1000, 688), (1224, 690)]), line=[], kick=[(400, 662), (1400, 660), (1800, 668)], v=[1.2, .1, 0, 7.9]),
}
def near(C, v, P, q):
    s = see(C, v, P); s = s[~np.isnan(s[:, 0])]; a, b = s[:-1], s[1:]; d = b-a
    t = np.clip(((q-a)*d).sum(1)/np.maximum((d*d).sum(1), 1e-9), 0, 1); return np.nanmin(np.hypot(*(a+d*t[:, None]-q).T)) if len(a) else 500.
def resid(p, tell=False):
    C, gw = p[:3], p[3]; out = []
    for k, (n, f) in enumerate(F.items()):
        v = p[4+4*k:8+4*k]; r = []
        for P, q in f["pts"]: r += list(np.nan_to_num(see(C, v, P) - q, nan=500))
        if "posts" in f:
            s, two = f["posts"]                # seen from the near side: at the left end the near post is the left one, at the right end the far one is
            for q, y in zip(two, (-gw/2, gw/2) if s < 0 else (gw/2, -gw/2)):
                if q: r += list(np.nan_to_num(see(C, v, (s*GOAL, y, 0)) - q, nan=500))
        for L, qs in f["line"]: r += [near(C, v, L, np.array(q, float)) for q in qs]
        r += [near(C, v, B, np.array(q, float)) for q in f["kick"]]
        r.append(v[2]*300)
        if tell: print(n, "pan %.1f tilt %.1f roll %.1f zoom %.0f" % (*np.degrees(v[:3]), np.exp(v[3])), "off by", np.round(r[:-1], 1))
        out += r
    return np.clip(out, -900, 900)
best = None
for cx in (-6, -2, 2):
    for h in (2.5, 4.5):
        p0 = np.r_[cx, -HW-2.5, h, 2.1, np.concatenate([f["v"] for f in F.values()])]
        s = least_squares(resid, p0, loss="soft_l1", f_scale=6, x_scale=np.r_[1, 1, 1, .2, np.tile([.05, .05, .02, .1], len(F))], max_nfev=400)
        print(cx, h, round(s.cost, 1), np.round(s.x[:4], 2))
        if best is None or s.cost < best.cost: best = s
resid(best.x, True)
if len(sys.argv) > 1: json.dump(dict(C=list(best.x[:3]), v={n: list(best.x[4+4*k:8+4*k]) for k, n in enumerate(F)}), open(sys.argv[1], "w"))
