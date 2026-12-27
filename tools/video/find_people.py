"""Everybody in every picture, with the colour of their clothes, and orange spots that may be the ball -> people.pkl"""
import sys, glob, pickle, queue, threading, cv2, numpy as np
from ultralytics import YOLO
D, model = sys.argv[1:3]; fs = sorted(glob.glob(D+"/frames/*.jpg")); fs = fs[int(sys.argv[3]) if len(sys.argv) > 3 else 0::int(sys.argv[4]) if len(sys.argv) > 4 else 1]; BS = 4
q = queue.Queue(12); cv2.setNumThreads(3)
def load():
    for k in range(0, len(fs), BS): q.put([(int(f[-9:-4]), cv2.imread(f)) for f in fs[k:k+BS]])
    q.put(None)
threading.Thread(target=load, daemon=True).start(); y = YOLO(model); R = {}
def look(im, b):
    x0, y0, x1, y1 = b; w, h = x1-x0, y1-y0; p = im[int(y0+.18*h):int(y0+.45*h)+1, int(x0+.25*w):int(x0+.75*w)+1]
    if p.size < 30: return [0]*6
    H, S, V = [c.astype(int) for c in cv2.split(cv2.cvtColor(p, cv2.COLOR_BGR2HSV))]
    g = cv2.cvtColor(p, cv2.COLOR_BGR2GRAY); g = cv2.resize(g, (24, 24), interpolation=cv2.INTER_AREA).astype(float)
    return [float(((H > 32) & (H < 90) & (S > 60)).mean()), float(((S < 55) & (V > 125)).mean()), float((V < 70).mean()), float(np.abs(np.diff(g, axis=1)).mean()), float(np.abs(np.diff(g, axis=0)).mean()), float(V.mean())]
while (b := q.get()) is not None:
    for (n, im), r in zip(b, y.predict([i for _, i in b], imgsz=1920, conf=.15, iou=.6, classes=[0, 32], verbose=False, half=True, device=0)):
        X = r.boxes.xyxy.cpu().numpy(); cf = r.boxes.conf.cpu().numpy(); cl = r.boxes.cls.cpu().numpy()
        hsv = cv2.cvtColor(im, cv2.COLOR_BGR2HSV); o = (((hsv[..., 0] < 15) | (hsv[..., 0] > 174)) & (hsv[..., 1] > 130) & (hsv[..., 2] > 150)).astype(np.uint8); o[:170, :880] = 0
        c, _, st, ce = cv2.connectedComponentsWithStats(o); ball = [(*ce[k], *st[k][2:5], *[float(v) for v in cv2.mean(im[st[k][1]:st[k][1]+st[k][3], st[k][0]:st[k][0]+st[k][2]])[:3]]) for k in range(1, c) if 12 < st[k][4] < 4000 and .5 < st[k][2]/st[k][3] < 2.2 and st[k][4] > .5*st[k][2]*st[k][3]]
        R[n] = dict(people=[(*b_, c_, *look(im, b_)) for b_, c_, k_ in zip(X, cf, cl) if k_ == 0], ball=[(*b_, c_) for b_, c_, k_ in zip(X, cf, cl) if k_ == 32], orange=ball)
pickle.dump(R, open(D+"/people.pkl" if len(sys.argv) < 5 else f"{D}/people_{sys.argv[3]}.pkl", "wb")); print(len(R), "pictures", sum(len(r["people"]) for r in R.values()), "people")
