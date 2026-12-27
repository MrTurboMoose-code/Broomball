"""Follows the ball at 30 pictures a second while the clock runs -> ball_<part>.json (tracks: [[seconds, x, y in the picture, size], ...]). ball.py <folder> part(0-3)"""
import sys, subprocess, json, numpy as np, cv2
D, part = sys.argv[1], int(sys.argv[2]); cv2.setNumThreads(1); w, h = 1280, 720
live = np.array(sorted(f["n"] for f in json.load(open(D+"/film.json")) if f["live"])); runs = [r for r in np.split(live, np.flatnonzero(np.diff(live) > 4)+1) if len(r) > 5]; out = []
for r in runs[part::4]:
    t0 = r[0]/2; p = subprocess.Popen(["ffmpeg", "-v", "error", "-hwaccel", "cuda", "-ss", str(t0), "-t", str((r[-1]-r[0])/2+.5), "-i", D+"/game.mp4", "-vf", f"select=not(mod(n\\,2)),scale={w}:{h}", "-fps_mode", "passthrough", "-f", "rawvideo", "-pix_fmt", "bgr24", "pipe:1"], stdout=subprocess.PIPE, bufsize=w*h*3*2)
    open_, k = [], 0
    while len(b := p.stdout.read(w*h*3)) == w*h*3:
        im = np.frombuffer(b, np.uint8).reshape(h, w, 3); a = im.astype(np.int16); m = ((a[..., 2] > 165) & (a[..., 2]-a[..., 0] > 75) & (a[..., 2]-a[..., 1] > 55) & (a[..., 1] > a[..., 0]-12)).astype(np.uint8); m[:112, :590] = 0
        n, _, st, ce = cv2.connectedComponentsWithStats(m); t = t0+k/30; k += 1
        C = [(ce[i][0], ce[i][1], max(st[i][2], st[i][3])) for i in range(1, n) if 9 <= st[i][4] < 1500 and .45 < st[i][2]/st[i][3] < 2.4 and st[i][4] > .45*st[i][2]*st[i][3]]
        used = set()
        for tr in open_:                                     # carry on from where it was heading
            q = tr[-1]; dt = t-q[0]; vx, vy = ((q[1]-tr[-3][1])/(q[0]-tr[-3][0]), (q[2]-tr[-3][2])/(q[0]-tr[-3][0])) if len(tr) > 2 else (0, 0)
            c = [(np.hypot(x-q[1]-vx*dt, y-q[2]-vy*dt), i) for i, (x, y, s) in enumerate(C) if i not in used and .45 < s/q[3] < 2.2]
            if c and min(c)[0] < (14 if len(tr) > 2 else 45): i = min(c)[1]; used.add(i); tr.append((t, *map(float, C[i])))
        open_ += [[(t, *map(float, c))] for i, c in enumerate(C) if i not in used]
        for tr in [x for x in open_ if t-x[-1][0] > .14]:
            open_.remove(tr)
            if len(tr) >= 5: out.append(tr)
    out += [x for x in open_ if len(x) >= 5]; p.wait()
json.dump([[[round(v, 3) for v in q] for q in t] for t in out], open(f"{D}/ball_{part}.json", "w")); print(part, len(out), "tracks")
