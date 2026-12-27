"""Puts it together: who is where on the ice, twice a second -> film.json, in the same shape as tests/film_like.gd. gather.py <folder>"""
import sys, json, pickle, colorsys, cv2, numpy as np
from multiprocessing import Pool
from ptz import *
D = sys.argv[1]
def clock(n):                                                # the clock on the screen, to see whether it runs
    im = cv2.imread(f"{D}/frames/{n:05d}.jpg", 0)
    return None if im is None else (im[40:72, 498:622] > 140).astype(np.uint8)
def main():
    Z = np.load(D+"/placed.npz"); V, S, C = Z["V"], Z["S"], Z["C"]; P = pickle.load(open(D+"/people.pkl", "rb")); N = len(V)
    with Pool(8) as p: K = p.map(clock, range(N), 100)
    ran = np.array([False]+[a is not None and b is not None and .02 < (a != b).mean() < .30 for a, b in zip(K[:-1], K[1:])])
    live = np.array([ran[max(i-2, 0):i+3].sum() >= 2 for i in range(N)])                                 # it changes every second picture
    live[:750] = False; live[6665:] = False                                                                # warming up, and after the last whistle
    # a place is trusted if it fits and moves smoothly from the one before to the one after
    ok = (S < .5) & ~np.isnan(V[:, 0]); d = np.abs(np.diff(V[:, 0], prepend=V[0, 0])) + np.abs(np.diff(V[:, 3], prepend=V[0, 3]))*.3
    for i in range(1, N-1):
        if d[i] > .3 and d[i+1] > .3: ok[i] = False
    F = []; half = 1
    for i in range(N):
        if i > 3950: half = 2
        if not ok[i] or i not in P: continue
        v = V[i]; W_, B = [], []
        for x0, y0, x1, y1, cf, gr, wh, dk, gx, gy, val in P[i]["people"]:
            if cf < .3 or y1 > H-4 and y1-y0 < 200: continue
            u = (x0+x1)/2; h = y1-y0; p = ice(C, v, np.array([u, y1-.075*h]))      # the boxes go a bit below the feet: goalies stand in the middle on average with this
            if np.isnan(p).any(): continue
            far = np.hypot(*(p-C[:2])); tall = h/np.exp(v[3])*far                                          # how tall that makes them
            hidden = p[1] < -9.8
            if tall < .95 or tall > 2.35 or y1 > H-4:                                                       # feet not seen: from the top of the helmet
                q = np.array([u, y0]); a = ice(C, v, np.stack([q, q]), z=1.8)[0]
                if np.isnan(a).any() or abs(np.hypot(*(a-C[:2]))) > 60: continue
                if tall > 2.35 or y1 > H-4: p = a; hidden = True
                else: continue
            if abs(p[0]) > HL+.4 or p[1] > HW+.4 or p[1] < -HW-.8: continue
            cx, cy = max(abs(p[0])-(HL-R), 0), max(abs(p[1])-(HW-R), 0)
            if cx > 0 and cy > 0 and np.hypot(cx, cy) > R+.5: continue
            k = "r" if (gx > 28 and dk > .15 and gr < .15) or (gx > 20 and dk > .3 and wh > .35 and gr < .1) else "g" if gr > .16 else "w" if wh > .3 else "?"
            W_.append([k, round(float(p[0]), 2), round(float(p[1]), 2), round(float(cf), 2), round(float(tall), 2), int(hidden)])
        for x, y, w, h, a, b, g, r in P[i]["orange"]:
            q = ice(C, v, np.array([x, y+h*.4]), z=.02); hue = colorsys.rgb_to_hsv(r/255, g/255, b/255)[0]*180; hue = hue-180 if hue > 90 else hue
            if np.isnan(q).any() or abs(q[0]) > HL or abs(q[1]) > HW: continue
            size = max(w, h)/np.exp(v[3])*np.hypot(*(q-C[:2])); 
            if .09 < size < .34 and .6 < w/h < 1.7: B.append([round(float(q[0]), 2), round(float(q[1]), 2), round(float(size), 3), round(float(hue), 1), round(float(a/(w*h)), 2)])
        for x0, y0, x1, y1, cf in P[i]["ball"]:
            q = ice(C, v, np.array([(x0+x1)/2, y1]), z=0.); size = (x1-x0)/np.exp(v[3])*np.hypot(*(q-C[:2])) if not np.isnan(q).any() else 9
            if .1 < size < .4 and abs(q[0]) < HL and abs(q[1]) < HW: B.append([round(float(q[0]), 2), round(float(q[1]), 2), round(float(size), 3), 5., round(float(cf)+1, 2)])
        F.append(dict(n=i, t=i/2, half=half, live=bool(live[i]), pan=round(float(v[0]), 4), f=round(float(np.exp(v[3])), 1), who=W_, ball=B))
    json.dump(F, open(D+"/film.json", "w")); L = [f for f in F if f["live"]]
    print(len(F), "placed,", len(L), "with the clock running; people a picture: green %.1f white %.1f refs %.1f unsure %.1f; a ball spot in %.0f%%" % (*[np.mean([sum(p[0] == k for p in f["who"]) for f in L]) for k in "gwr?"], 100*np.mean([len(f["ball"]) > 0 for f in L])))
    hr = np.flatnonzero(live); print("clock ran", len(hr)/2/60, "minutes, first", hr[0], "last", hr[-1])
if __name__ == "__main__": main()
