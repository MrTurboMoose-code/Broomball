"""How the picture moves from one half second to the next, and two pictures a second. follow.py <folder with game.mp4> part(0-3) [seconds]
Follows small points at 30 pictures a second. Writes frames/00000.jpg... and move_<part>.npz."""
import sys, subprocess, numpy as np, cv2
D, part = sys.argv[1], int(sys.argv[2]); LEN = 887; secs = int(sys.argv[3]) if len(sys.argv) > 3 else LEN
w, h, N0 = 640, 360, part*LEN*2; cv2.setNumThreads(2)
p = subprocess.Popen(["ffmpeg", "-v", "error", "-hwaccel", "cuda", "-ss", str(part*LEN), "-t", str(secs), "-i", D+"/game.mp4", "-filter_complex",
    f"[0:v]split[a][b];[a]select=not(mod(n\\,30))[j];[b]select=not(mod(n\\,2)),scale={w}:{h},format=gray[g]", "-map", "[j]", "-fps_mode", "passthrough", "-q:v", "4", "-start_number", str(N0), "-y", D+"/frames/%05d.jpg",
    "-map", "[g]", "-fps_mode", "passthrough", "-f", "rawvideo", "pipe:1"], stdout=subprocess.PIPE, bufsize=w*h*8)
mask = np.full((h, w), 255, np.uint8); mask[:56, :292] = 0
Hs, worst, jump = [np.eye(3)], [999], [0.]; acc = np.eye(3); low = 999; big = 0.; prev = None; k = 0
while True:
    b = p.stdout.read(w*h)
    if len(b) < w*h: break
    g = np.frombuffer(b, np.uint8).reshape(h, w)
    if prev is not None:
        a = cv2.goodFeaturesToTrack(prev, 260, .01, 9, mask=mask); H = None; n = 0
        if a is not None and len(a) > 12:
            q, ok, _ = cv2.calcOpticalFlowPyrLK(prev, g, a, None, winSize=(17, 17), maxLevel=3); ok = ok.ravel() == 1
            if ok.sum() > 12:
                H, inl = cv2.findHomography(a[ok], q[ok], cv2.RANSAC, 1.0, maxIters=300); n = int(inl.sum()) if inl is not None else 0
        if H is None or n < 12: H = np.eye(3); n = 0
        acc = H @ acc; acc /= acc[2, 2]; low = min(low, n); big = max(big, float(np.abs(g.astype(int)[::4, ::4] - prev[::4, ::4]).mean()))
        k += 1
        if k % 15 == 0: Hs.append(acc); worst.append(low); jump.append(big); acc = np.eye(3); low = 999; big = 0.
    prev = g
p.wait(); np.savez(f"{D}/move_{part}.npz", H=np.array(Hs), low=np.array(worst), jump=np.array(jump), first=N0); print(part, len(Hs), "half seconds, few points in", int((np.array(worst) < 25).sum()))
