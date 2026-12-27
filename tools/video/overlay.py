"""Draws the rink over pictures to see whether the camera is placed right. overlay.py <folder> out.jpg n n n ... (or random=12 seed=1)"""
import sys, cv2, numpy as np
from ptz import *
def draw(im, C, v, t=2):
    def path(P, col):
        s = see(C, v, P)
        for a, b in zip(s[:-1], s[1:]):
            if not np.isnan(a).any() and not np.isnan(b).any() and np.abs([a, b]).max() < 6000: cv2.line(im, tuple(map(int, a)), tuple(map(int, b)), col, t)
    L = lambda x, h=HW: np.c_[np.full(80, x), np.linspace(-h, h, 80), np.zeros(80)]
    path(boards(), (255, 0, 255)); path(L(0), (0, 0, 255)); path(L(BLUE), (255, 80, 0)); path(L(-BLUE), (255, 80, 0)); a = np.linspace(0, 2*np.pi, 60)
    for s in (-1, 1):
        path(L(s*GOAL, 11.3), (0, 0, 255)); path(np.array([[s*GOAL, -1.05, 0], [s*GOAL, -1.05, 1.5], [s*GOAL, 1.05, 1.5], [s*GOAL, 1.05, 0]]), (0, 255, 255))
        for y in (-6.7, 6.7): path(np.c_[s*(GOAL-6.1)+4.57*np.cos(a), y+4.57*np.sin(a), 0*a], (0, 200, 0))
    path(np.c_[4.57*np.cos(a), 4.57*np.sin(a), 0*a], (255, 80, 0)); return im
if __name__ == "__main__":
    D = sys.argv[1]; z = np.load(D+"/placed.npz"); V, C = z["V"], z["C"]; ns = [int(a) for a in sys.argv[3:] if a.isdigit()]
    for a in sys.argv[3:]:
        if a.startswith("random="): ns = sorted(np.random.default_rng(int(sys.argv[-1].split("=")[1])).choice(np.flatnonzero(z["S"] < .5), int(a[7:]), replace=False))
    out = []
    for n in ns:
        im = cv2.imread(f"{D}/frames/{n:05d}.jpg")
        if not np.isnan(V[n, 0]): draw(im, C, V[n], 3)
        cv2.putText(im, f"{n} pan {np.degrees(V[n,0]):.0f} zoom {np.exp(V[n,3]):.0f}", (900, 60), 0, 1.6, (0, 0, 255), 4); out.append(cv2.resize(im, (800, 450)))
    while len(out) % 3: out.append(np.zeros_like(out[0]))
    cv2.imwrite(sys.argv[2], np.vstack([np.hstack(out[k:k+3]) for k in range(0, len(out), 3)]))
