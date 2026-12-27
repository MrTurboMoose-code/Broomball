"""Finds the marks on the far boards in a picture: the yellow strip at their foot, and the blue and red bands."""
import cv2, numpy as np
def marks(im):
    """yellow: places along the foot of the strip, with how thick it is. blue, red: middle of the band at its foot."""
    hsv = cv2.cvtColor(im, cv2.COLOR_BGR2HSV); h, s, v = cv2.split(hsv)
    y = ((h >= 18) & (h <= 34) & (s > 95) & (v > 110)).astype(np.uint8); y[:170, :880] = 0
    y = cv2.morphologyEx(y, cv2.MORPH_CLOSE, np.ones((3, 9), np.uint8))
    n, lab, st, _ = cv2.connectedComponentsWithStats(y); keep = np.zeros(n, bool)
    for k in range(1, n):
        x0, y0, w, hh, a = st[k]; keep[k] = w >= 26 and w > 1.6*hh and a > 90          # flat and long: not a sleeve
    m = keep[lab]; out = []
    white = (s < 60) & (v > 120)
    for x in range(8, im.shape[1]-8, 12):
        r = np.flatnonzero(m[:, x])
        if len(r) < 3: continue
        run = np.split(r, np.flatnonzero(np.diff(r) > 3)+1); run = max(run, key=len)
        a, b = run[0], run[-1]
        if b-a < 3 or b-a > 60 or a < 22 or b > im.shape[0]-14: continue
        if white[a-16:a-4, x].mean() < .5 or white[b+4:b+12, x].mean() < .5: continue  # boards above it, ice under it
        out.append((x, b+1., b-a+1.))
    def bands(mask):
        mask = cv2.morphologyEx(mask.astype(np.uint8), cv2.MORPH_CLOSE, np.ones((9, 3), np.uint8)); n, _, st, _ = cv2.connectedComponentsWithStats(mask); got = []
        for k in range(1, n):
            x0, y0, w, hh, a = st[k]
            if hh > 30 and 1.6*w < hh and w > 5 and a > .55*w*hh: got.append((x0+w/2, y0+hh, w, hh))
        return got
    hd = np.zeros(h.shape, bool); hd[:170, :880] = True
    return np.array(out, float).reshape(-1, 3), bands((h > 98) & (h < 125) & (s > 120) & (v > 70) & ~hd), bands(((h < 9) | (h > 172)) & (s > 110) & (v > 90) & ~hd)
if __name__ == "__main__":
    import sys
    rows = []
    for f in sys.argv[2:]:
        im = cv2.imread(f); y, b, r = marks(im); print(f[-9:], len(y), "blue", [tuple(map(int, q)) for q in b], "red", [tuple(map(int, q)) for q in r])
        for x, yy, t in y: cv2.circle(im, (int(x), int(yy)), 5, (255, 0, 255), -1)
        for (l, c) in ((b, (0, 255, 255)), (r, (255, 255, 0))):
            for x, yy, w, hh in l: cv2.rectangle(im, (int(x-w/2), int(yy-hh)), (int(x+w/2), int(yy)), c, 4)
        rows.append(cv2.resize(im, (960, 540)))
    cv2.imwrite(sys.argv[1], np.vstack([np.hstack(rows[k:k+2]) for k in range(0, len(rows)-1, 2)]))
