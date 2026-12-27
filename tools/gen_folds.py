"""Folds, knit and stitching for the jerseys. Drawn from how a loose jersey hangs on somebody bent over a broom: pulled from the armpits,
creased across the belly, stacked at the elbows and cuffs, falling in soft pleats to the hem. Run: python tools/gen_folds.py

folds.png, four squares: [front of the body | back] over [front of the sleeve | back]. Red and green: which way the cloth leans. Blue: how deep in a fold (0.5 = flat).
Body: 0.64 m across, 0.74 m up from 4 cm under the hem. Sleeve: shoulder to cuff across (0 to 2.1), 0.24 m up. knit.png: one patch of the cloth itself, 24 mm."""
from pathlib import Path
import numpy as np
from PIL import Image
from gen_look import IMPORT, O
N = 512; rng = np.random.default_rng(11)

def cloud(seed, p, top):
    r = np.random.default_rng(seed); f = np.fft.fftfreq(N) * N; k = np.hypot(f[:, None], f[None]); k[0, 0] = 1
    n = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * k ** -p * np.exp(-(k / top) ** 2)).real; return n / n.std()
def grid(w, h, seed=0):                                # metres, up is up. A little warped, so no two folds run quite alike
    y, x = np.mgrid[0:N, 0:N]; return (x + .5) / N * w + cloud(seed + 40, 1.6, 9) * .0065, (1 - (y + .5) / N) * h + cloud(seed + 41, 1.6, 9) * .0065

def stroke(H, X, Y, pts, width, high, skew=.35, ends=(.35, .35)):
    """One fold: a rounded ridge along a curve, steeper on one side, thinning out at both ends. Folds that meet melt together."""
    p = np.array(pts, float); t = np.linspace(0, 1, len(p)); tt = np.linspace(0, 1, 26)
    c = np.stack([np.interp(tt, t, p[:, k]) for k in (0, 1)], 1)
    for _ in range(5): c[1:-1] = (c[:-2] + 2 * c[1:-1] + c[2:]) / 4
    best = np.full(X.shape, 1e9); side = np.zeros(X.shape); at = np.zeros(X.shape)
    for k in range(len(c) - 1):
        a, d = c[k], c[k + 1] - c[k]; q = np.clip(((X - a[0]) * d[0] + (Y - a[1]) * d[1]) / (d @ d + 1e-12), 0, 1)
        dx, dy = X - a[0] - d[0] * q, Y - a[1] - d[1] * q; r = np.hypot(dx, dy); n = r < best
        best = np.where(n, r, best); side = np.where(n, np.sign(d[0] * dy - d[1] * dx), side); at = np.where(n, (k + q) / (len(c) - 1), at)
    s = lambda x: np.clip(x, 0, 1) ** 2 * (3 - 2 * np.clip(x, 0, 1))
    taper = s(at / max(ends[0], 1e-3)) * s((1 - at) / max(ends[1], 1e-3))
    w = width * (.45 + .55 * taper) * (1 + skew * side)
    ridge = np.exp(-(best / w) ** 2 * 1.4) - .42 * np.exp(-((best - w * 1.55) / (w * .8)) ** 2)            # a ridge, with a valley on either side
    high *= rng.uniform(.65, 1.15); new = high * taper * ridge; m = np.maximum(H, new); return np.where((H > 0) & (new > 0), m + .25 * np.minimum(H, new), H + new)

def wob(p, k): p = np.array(p, float); return p + rng.normal(0, k, p.shape)

def body(back):
    X, Y = grid(.64, .74, 2 * back); X = X - .32; H = np.zeros((N, N)); pit = .485; top = .655      # armpits and shoulders, metres above the picture's bottom edge
    for s in (-1, 1):
        for k, (ax, ay, ln, wd, hi) in enumerate(((-.62, -.9, .20, .013, .0060), (-.35, -1, .30, .015, .0062), (-.95, -.55, .15, .011, .0052), (-1, -.12, .13, .010, .0040), (-.10, -1, .33, .014, .0056))):      # pulled from the armpit
            n = np.hypot(ax, ay); st = np.array([.185 - .006 * k, pit + .018 - .012 * k]); e = st + np.array([ax, ay]) / n * ln * rng.uniform(.85, 1.15)
            m = (st + e) / 2 + rng.normal(0, .010, 2) + np.array([.012, -.012]); H = stroke(H, X, Y, [(s * st[0], st[1]), (s * m[0], m[1]), (s * e[0], e[1])], wd, hi * (.75 if back else 1), ends=(.28, .7))
        for k in range(2):                                                             # from the point of the shoulder toward the neck and chest
            y = top - .035 - .035 * k; H = stroke(H, X, Y, wob([(s * .19, y), (s * .13, y - .022 - .012 * k), (s * .06, y - .03 - .02 * k)], .005), .012, .0034, ends=(.2, .6))
        for k in range(4):                                                             # the side, bunched above the hip
            y = .37 - .058 * k + rng.uniform(-.02, .02); L = rng.uniform(.05, .17); H = stroke(H, X, Y, wob([(s * .235, y + .03), (s * (.225 - L * .5), y - .004), (s * (.225 - L), y - .012)], .009), rng.uniform(.009, .015), .0050, ends=(.35, .7))
    for x in ((-.150, -.092, -.036, .022, .081, .139) if not back else (-.165, -.115, -.05, .035, .10, .158)):      # falling to the hem in pleats
        x += rng.uniform(-.012, .012); y1 = rng.uniform(.20, .32); H = stroke(H, X, Y, wob([(x * .86, y1), (x * .95, y1 * .66), (x * 1.04, .07), (x * 1.08, -.02)], .006), rng.uniform(.013, .020), rng.uniform(.0050, .0078), skew=rng.choice([-.4, .4]), ends=(.55, .01))
    if not back:
        for y, L, cx in ((.352, .16, -.045), (.300, .27, .03), (.238, .19, -.03), (.402, .11, .055)):      # bent forward: the belly creases across
            L *= rng.uniform(.9, 1.1); H = stroke(H, X, Y, wob([(cx - L / 2, y + .026), (cx - L * .2, y + .002), (cx + L * .2, y - .010), (cx + L / 2, y + .010)], .008), rng.uniform(.010, .016), .0056, ends=(.45, .45))
    else:
        for y, L, cx in ((.215, .28, .01), (.165, .17, .06), (.262, .13, -.09)): H = stroke(H, X, Y, wob([(cx - L / 2, y - .012), (cx, y + .010), (cx + L / 2, y - .010)], .004), .015, .0050, ends=(.45, .45))
        H *= 1 - .62 * np.exp(-np.clip(np.abs(X) - .13, 0, 1) ** 2 / .0012) * np.clip((Y - .27) / .06, 0, 1)      # calm where the number goes
    else_ = np.clip((Y - .045) / .03, 0, 1); H = H * (.55 + .45 * else_)
    return H, .64 / N, .74 / N

def sleeve(back):
    S, W = grid(2.1, .24, 5 + back); S = S; W = W - .12; X = S * .27; H = np.zeros((N, N)); L = lambda s: s * .27      # 27 cm to each length of arm
    for k in range(4): x = L(.10 + .09 * k); H = stroke(H, X, W, wob([(x - .01, -.10), (x + .03, -.03), (x + .08 + .03 * k, .03 - .02 * (k % 2))], .008), rng.uniform(.009, .015), .0048, ends=(.3, .7))      # out of the armpit
    for x, x2, top, wd, hi in ((.72, .80, .015, .010, .0050), (.84, .83, .055, .012, .0068), (.93, 1.04, .000, .008, .0060), (1.05, .97, .045, .011, .0070), (1.16, 1.20, -.010, .009, .0052), (1.26, 1.15, .035, .012, .0046)):      # the elbow: stacked on the inside, forking and fading out over the top
        H = stroke(H, X, W, wob([(L(x), -.115), (L(x * .6 + x2 * .4) + .004, -.05), (L(x2), top)], .006), wd, hi, skew=rng.choice([-.4, .4]), ends=(.25, .7))
    for k in range(3): x = L(.55 + .22 * k); H = stroke(H, X, W, wob([(x, .09), (x + .04, .06), (x + .09, .02)], .009), .014, .0030, ends=(.4, .6))
    for x, turn, a, b, hi in ((1.40, .05, .10, -.03, .0046), (1.52, -.04, -.11, .02, .0052), (1.66, .035, .08, -.07, .0050), (1.76, -.02, -.10, .06, .0056), (1.86, .02, .10, -.09, .0050), (1.94, -.012, -.10, .03, .0044)):      # twisting down to the glove, closer together toward the cuff
        H = stroke(H, X, W, wob([(L(x), a), (L(x) + turn * .5, (a + b) / 2), (L(x) + turn, b)], .005), rng.uniform(.008, .012), hi, ends=(.3, .6))
    if back: H = H[:, ::1] * .85
    return H * np.clip((2.02 - S) / .08, 0, 1), 2.1 * .27 / N, .24 / N

def pack(H, dx, dy):
    r = np.random.default_rng(3); f = np.fft.fftfreq(N) * N; k = np.hypot(f[:, None], f[None]); k[0, 0] = 1
    n = np.fft.ifft2(np.fft.fft2(r.standard_normal((N, N))) * k ** -1.5 * np.exp(-(k / 34) ** 2)).real; H = H + n / n.std() * .00070      # never perfectly smooth
    gx = np.gradient(H, axis=1) / dx; gy = -np.gradient(H, axis=0) / dy
    blur = H.copy()
    for _ in range(3):                                                                 # how much lower than everything round it
        for ax in (0, 1): c = np.cumsum(np.pad(blur, [(13, 12) if a == ax else (0, 0) for a in (0, 1)], mode="edge"), ax); blur = (np.take(c, range(25, N + 25 - 0), ax, mode="clip") - np.take(c, range(0, N), ax)) / 25
    cav = np.clip(.5 + (H - blur) / .0075, 0, 1)
    return np.stack([np.clip(.5 - gx * .62, 0, 1), np.clip(.5 - gy * .62, 0, 1), cav], -1)

if __name__ == "__main__":
    im = np.concatenate([np.concatenate([pack(*body(False)), pack(*body(True))], 1), np.concatenate([pack(*sleeve(False)), pack(*sleeve(True))], 1)], 0)
    Image.fromarray((im * 255).astype(np.uint8)).save(O / "folds.png")
    # the knit: rows of little loops with a hole between them, every other row shifted half a step
    M = 512; n = 12; y, x = np.mgrid[0:M, 0:M] / M * n; row = np.floor(y); u = (x + .5 * (row % 2)) % 1 - .5; v = y % 1 - .5
    hole = np.exp(-((u / .20) ** 2 + (v / .23) ** 2) ** 1.5); rib = .5 + .5 * np.cos(u * 2 * np.pi * 2) * np.cos(v * np.pi)
    h = rib * .35 - hole * 1.0; g = np.random.default_rng(1).normal(0, 1, (M, M)); g = (g + np.roll(g, 1, 0) + np.roll(g, 2, 0)) / 3; h = h + g * .03
    gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * M / n / 2 * .16; gy = -(np.roll(h, -1, 0) - np.roll(h, 1, 0)) * M / n / 2 * .16; l = np.sqrt(1 + gx ** 2 + gy ** 2)
    k = np.stack([.5 - gx / l * .5, .5 - gy / l * .5, np.clip(.82 + rib * .18 - hole * .62 + g * .03, 0, 1)], -1)
    Image.fromarray((np.clip(k, 0, 1) * 255).astype(np.uint8)).save(O / "knit.png")
    for f in ("folds.png", "knit.png"):
        (O / (f + ".import")).unlink(missing_ok=True); (O / (f + ".import")).write_text((IMPORT % (f, 2, 2)).replace("high_quality=false", "high_quality=true"))
    print("folds.png, knit.png")
