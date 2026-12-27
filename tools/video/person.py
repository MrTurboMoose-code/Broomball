"""One person followed through the film, picture by picture.   person.py <folder> <yolo model> <out.jpg> <step seconds> t:x:y ...   (x, y = somewhere on them at time t, in the 1920 x 1080 picture; no x:y = whoever is nearest the ball or the middle)"""
import sys, subprocess, numpy as np, cv2, pickle
from ultralytics import YOLO
D, model, out, step = sys.argv[1:5]; step = float(step); y = YOLO(model); R = pickle.load(open(D+"/people.pkl", "rb")); rows = []; n = 12
for a in sys.argv[5:]:
    a = [float(v) for v in a.split(":")]; t = a[0]; r = R[round(t*2)]
    if len(a) < 3:
        big = [b for b in r["people"] if b[4] > .6 and b[3]-b[1] > 130]; o = [q for q in r["orange"] if 5 < q[2] < 60]
        big.sort(key=lambda b: min([np.hypot((b[0]+b[2])/2-q[0], b[3]-q[1])/(b[3]-b[1]) for q in o] or [9])); b = big[0]; a = [t, (b[0]+b[2])/2, (b[1]+b[3])/2]
    t0 = t-step*7; raw = subprocess.run(["C:/ffmpeg/bin/ffmpeg", "-v", "error", "-ss", f"{t0:.3f}", "-i", D+"/game.mp4", "-t", f"{step*n+.05:.3f}", "-r", "30", "-f", "rawvideo", "-pix_fmt", "bgr24", "-"], capture_output=True).stdout
    im = np.frombuffer(raw, np.uint8).reshape(-1, 1080, 1920, 3); B = [None]*len(im); m = min(int(round(step*7*30)), len(im)-1); P = [r.boxes.xyxy.cpu().numpy() for r in y.predict(list(im[::2]), imgsz=1280, conf=.3, classes=[0], verbose=False, half=True, device=0, batch=4)] if 0 else []
    for k in range(0, len(im), 2): P.append(y.predict(im[k], imgsz=1280, conf=.3, classes=[0], verbose=False, half=True, device=0)[0].boxes.xyxy.cpu().numpy())
    c = np.array(a[1:3]); h = None
    def go(ks, c, h):
        v = np.zeros(2)
        for k in ks:
            q = P[k]
            if len(q):
                cc = np.c_[(q[:, 0]+q[:, 2])/2, (q[:, 1]+q[:, 3])/2]; hh = q[:, 3]-q[:, 1]; d = np.hypot(*(cc-c-v).T) + (abs(hh-h)*.5 if h else 0); j = d.argmin()
                if d[j] < (h or hh[j])*.5: v = (cc[j]-c)*.6+v*.4 if h else v; c = cc[j]; h = hh[j] if h is None else .7*h+.3*hh[j]
                else: c = c+v*.8
            B[k] = (*c, h or 200)
        return c, h
    mk = min(m//2, len(P)-1); c0, h0 = go([mk], c, h); go(range(mk+1, len(P)), c0, h0); go(range(mk-1, -1, -1), c0, h0); H = np.median([b[2] for b in B[:len(P)]]); z = 300/(1.75*H); row = []
    for i in range(n):
        k = min(int(round(i*step*30)), len(im)-1); b = B[min(k//2, len(P)-1)]; q = cv2.warpAffine(im[k], np.float32([[z, 0, 160-b[0]*z], [0, z, 150-b[1]*z]]), (320, 300), flags=cv2.INTER_AREA if z < 1 else cv2.INTER_CUBIC); cv2.putText(q, f"{t0+i*step:.2f}", (5, 16), 0, .5, (0, 0, 255), 1); row.append(q)
    rows.append(np.vstack([np.hstack(row[:6]), np.hstack(row[6:]), np.full((8, 1920, 3), 128, np.uint8)]))
cv2.imwrite(out, np.vstack(rows))
