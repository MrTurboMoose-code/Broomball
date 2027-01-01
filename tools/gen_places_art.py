"""Pictures for the old rink and the lake rink: worn walls, boards, ice, wire and netting, and the far shore. Run: python tools/gen_places_art.py
The far shore needs tools/blender/out/lake_band.png (lake_view.py)."""
from pathlib import Path
import math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from gen_look import IMPORT, normal
R = Path(__file__).resolve().parent.parent; A = R / "assets"; random.seed(9); rng = np.random.default_rng(9)
def save(im, place, name, kind=0, mode=2, mips=True):
    o = A / ("arena_" + place); o.mkdir(exist_ok=True); im.save(o / name, **({"quality": 91} if name.endswith("jpg") else {})); f = o / (name + ".import")
    if not f.exists():
        t = (IMPORT % (name, mode, kind)).replace("assets/look", "assets/arena_" + place)
        f.write_text(t if mips else t.replace("generate=true", "generate=false"))
def pic(a): return Image.fromarray(a.clip(0, 255).astype("uint8"))
def soft(n, cells, m=None): m = m or n; g = rng.random((cells, cells * m // n + 1)); g[-1] = g[0]; return np.asarray(pic(g * 255).resize((m, n), Image.BICUBIC), "f4") / 255
def tile_noise(n, p, cut):                                             # goes on without a seam
    g = rng.standard_normal((n, n)); fx = np.fft.fftfreq(n)[:, None] * n; fy = np.fft.fftfreq(n)[None] * n; k = np.hypot(fx, fy); k[0, 0] = 1; u = np.fft.ifft2(np.fft.fft2(g) * k ** -p * np.exp(-(k / cut) ** 2)).real; return u / u.std()
n = 1024; Y, X = np.mgrid[0:n, 0:n] / n
# painted upright boards, 2.4 m square: 16 boards, paint coming off in places, a few brown water stains
b = X * 16; k = b.astype(int); f = b % 1; tone = rng.random(16)[k]; grain = tile_noise(n, 1.1, 300); grain = np.asarray(pic((grain * 40 + 128)).resize((n, n * 7), Image.BICUBIC), "f4")[:n] / 255 - .5; big = tile_noise(n, 1.8, 40)
v = 1 - .55 * np.exp(-(np.minimum(f, 1 - f) / .035) ** 2) - .09 * tone + .10 * grain; c = np.stack([v, v * .985, v * .95], -1); bare = np.clip((big + .55 * grain * 6 + .8 * tone - 1.9) * 3, 0, 1)[..., None]
c = c * (1 - bare) + np.stack([v * .60, v * .50, v * .40], -1) * bare; save(pic(c * 255), "old", "planks.jpg")
# tin, 5 m square: ribs, seams, rust that has run down (noise squeezed sideways makes streaks)
run = lambda a, k: a[:, (np.arange(n) * k) % n]
v = .80 + .11 * np.cos(X * 40 * math.tau) - .22 * np.exp(-(((X * 5) % 1 - .5) / .02) ** 2); rust = np.clip(run(tile_noise(n, 1.6, 40), 6) * .32 + tile_noise(n, 1.9, 12) * .30 + tile_noise(n, 1.0, 260) * .12 - .34, 0, 1)[..., None] * .5
c = np.stack([v, v * .99, v * .97], -1) * (.93 + .05 * tile_noise(n, 1.6, 30)[..., None].clip(-1.5, 1.5)); save(pic((c * (1 - rust) + np.array([.46, .27, .15]) * v[..., None] * rust) * 255), "old", "tin.jpg")
# wood, 1.2 m square, along x
g = tile_noise(n, 1.2, 380); g = np.asarray(pic(g * 42 + 128).resize((n * 8, n), Image.BICUBIC).crop((0, 0, n, n)), "f4") / 255 - .5; r = (Y * 8).astype(int); v = .84 + .55 * g + .12 * (rng.random(8)[r] - .5) - .35 * np.exp(-(np.minimum(Y * 8 % 1, 1 - Y * 8 % 1) / .03) ** 2)
save(pic(np.stack([v, v * .97, v * .93], -1) * 255), "old", "wood.jpg")
# concrete with cracks, 3 m square
m = Image.new("L", (n * 3, n * 3), 0); d = ImageDraw.Draw(m)
for _ in range(7):
    x, y, a = random.uniform(0, n), random.uniform(0, n), random.uniform(0, 6.28); pts = []
    for i in range(random.randint(30, 90)): pts.append((x, y)); x += math.cos(a) * 9; y += math.sin(a) * 9; a += random.gauss(0, .35)
    for ox in range(-1, 4):
        for oy in range(-1, 4): d.line([(p + ox * n, q + oy * n) for p, q in pts], fill=170, width=2)
cr = np.asarray(m.crop((n, n, 2 * n, 2 * n)).filter(ImageFilter.GaussianBlur(.8)), "f4") / 255; v = (.80 + .035 * tile_noise(n, 1.2, 90) + .03 * tile_noise(n, .4, 500)) * (1 - .6 * cr); wet = np.clip(tile_noise(n, 2.1, 18) - .8, 0, 1); v *= 1 - .10 * wet
save(pic(np.stack([v, v * .99, v * .96], -1) * 255), "old", "concrete.jpg")
# boards with years of broom and ball marks, 4 m along and as high as the boards
def boards(place, base, marks, ply):
    w, h = 2048, 512; im = Image.new("RGB", (w, h), base); d = ImageDraw.Draw(im); a = np.asarray(im, "f4")
    if ply:
        y, x = np.mgrid[0:h, 0:w]; g = np.asarray(pic(rng.standard_normal((h // 4, w // 40)) * 40 + 128).resize((w, h), Image.BICUBIC), "f4")[..., None] / 255 - .5; a = a * (1 + .22 * g); a[:, np.minimum(x[0] % 1024, 1024 - x[0] % 1024) < 3] *= .45
        for x0 in (40, 512, 984, 1064, 1536, 2008):
            for y0 in (50, 250, 450): a[y0 - 3:y0 + 4, x0 - 3:x0 + 4] *= .45
    im = pic(a); d = ImageDraw.Draw(im, "RGBA")
    for _ in range(marks):
        x, y = random.uniform(0, w), h - abs(random.gauss(0, h * .38)); t = random.random(); col = (30, 30, 34, random.randint(30, 130)) if t < .72 else ((214, 90, 30, random.randint(40, 110)) if t < .86 else (60, 90, 160, 70)); l = random.uniform(6, 90); an = random.gauss(0, .35)
        for ox in (-w, 0, w): d.line([x + ox, y, x + ox + l * math.cos(an), y + l * math.sin(an)], fill=col, width=random.choice((1, 2, 2, 3, 5)))
        if random.random() < .10: r_ = random.uniform(7, 15); d.ellipse([x - r_, y - r_ * .9, x + r_, y + r_ * .9], fill=(25, 25, 30, 60))
    grime = (np.linspace(0, 1, h) ** 3)[:, None, None] * .22; save(pic(np.asarray(im.filter(ImageFilter.GaussianBlur(.6)), "f4") * (1 - grime * np.array([.8, .9, 1.1]))), place, "boards.jpg")
boards("old", (226, 224, 214), 900, False); boards("lake", (214, 186, 142), 260, True)
# wire and netting: white with holes. 25 cm square
def wire(place, name, cells, thick, slant):
    s = 512; im = Image.new("L", (s * 2, s * 2), 0); d = ImageDraw.Draw(im); q = s * 2 / cells
    for i in range(-cells, cells * 2 + 1):
        if slant: d.line([i * q, 0, i * q + s * 2, s * 2], fill=255, width=thick); d.line([i * q, 0, i * q - s * 2, s * 2], fill=255, width=thick)
        else: d.line([i * q + q / 2, 0, i * q + q / 2, s * 2], fill=255, width=thick); d.line([0, i * q + q / 2, s * 2, i * q + q / 2], fill=255, width=thick)
    a = im.resize((s, s), Image.LANCZOS); save(Image.merge("RGBA", (Image.new("L", (s, s), 255),) * 3 + (a,)), place, name)
wire("old", "wire.png", 5, 26, True); wire("lake", "wire.png", 6, 20, False)
# --- the ice
S = 50; W, H = 60 * S, 25 * S; SS = 2; K = S * SS
def ice(place, base, red, blue, crest, fade, crease=(128, 178, 214)):
    im = Image.new("RGB", (W * SS, H * SS), base); d = ImageDraw.Draw(im); PX = lambda x: (x + 30) * K; PZ = lambda z: (z + 12.5) * K
    vl = lambda x, w, c: d.rectangle([PX(x - w / 2), 0, PX(x + w / 2), H * SS], fill=c); ring = lambda x, z, r, w, c: d.ellipse([PX(x - r), PZ(z - r), PX(x + r), PZ(z + r)], outline=c, width=max(1, int(w * K))); spot = lambda x, z, r, c: d.ellipse([PX(x - r), PZ(z - r), PX(x + r), PZ(z + r)], fill=c)
    vl(0, .3, red)
    if crest: spot(0, 0, .3, red)
    for s in (-1, 1):
        d.pieslice([PX(s * 27 - 1.8), PZ(-1.8), PX(s * 27 + 1.8), PZ(1.8)], 90 if s > 0 else 270, 270 if s > 0 else 450, fill=crease if crest else None, outline=red, width=int(.06 * K)); vl(s * 27, .06, red); vl(s * 9, .3, blue)
        for z in (-6.6, 6.6):
            spot(s * 21, z, .3, red); spot(s * 7.35, z, .3, red)
            if crest: ring(s * 21, z, 4.5, .05, red)
    ring(0, 0, 4.5, .05, blue); im = im.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(1.0 if crest else 1.6)); a = np.asarray(im, "f4"); w1 = soft(H, 14, W)[..., None]; w2 = soft(H, 60, W)[..., None]; w3 = soft(H, 240, W)[..., None]
    if crest:                                                          # old: yellowish, patched, grooves where the scraper went, paint nearly gone in places
        gone = np.clip(w1 * 1.2 + w2 * .7 - .85, 0, 1) * fade; a = a * (1 - gone) + np.array(base) * gone; a *= .965 + .05 * w2 + .03 * w3; a[..., 2] *= .985; y = np.arange(H)[:, None, None] / S; a *= 1 - .025 * (np.abs(y % 1.9 - .95) < .02) - .012 * np.sin(y * math.tau / 1.9); mk = Image.new("L", (W, H), 0); d = ImageDraw.Draw(mk)
        for _ in range(9): x, y = random.uniform(200, W - 200), random.uniform(100, H - 100); r = random.uniform(8, 26); d.ellipse([x - r, y - r * .7, x + r, y + r * .7], fill=random.randint(60, 130))
        for _ in range(7000): x, y = random.gauss(W / 2, W * .3), random.gauss(H / 2, H * .27); an = random.uniform(0, 3.14); l = random.uniform(4, 32); d.line([x, y, x + l * math.cos(an), y + l * math.sin(an)], fill=random.randint(15, 80), width=random.choice((1, 1, 2)))
        w = np.asarray(mk.filter(ImageFilter.GaussianBlur(.8)), "f4")[..., None] / 255; a = a * (1 - w * .7) + 236 * w * .7
    else:                                                              # the lake: dark clear ice with white cracks and bubbles, blown snow in patches, lines out of a spray can
        gone = np.clip(w2 * .9 + w3 * .8 - .75, 0, 1) * fade; a = a * (1 - gone) + np.array(base) * gone; dark = np.clip(w1 * 1.5 - .45, 0, 1); a = a * (1 - dark * np.array([.22, .14, .09])); mk = Image.new("L", (W, H), 0); d = ImageDraw.Draw(mk)
        def crack(x, y, an, l, wd, v):
            pts = []
            for i in range(int(l / 8)): pts.append((x, y)); x += math.cos(an) * 8; y += math.sin(an) * 8; an += random.gauss(0, .10)
            if len(pts) > 1: d.line(pts, fill=v, width=wd)
            for p in pts[4::9]:
                if wd > 1 and random.random() < .55: crack(*p, an + random.choice((-1, 1)) * random.uniform(.4, 1.2), l * random.uniform(.15, .4), max(wd - 2, 1), int(v * .75))
        for _ in range(26): crack(random.uniform(0, W), random.uniform(0, H), random.uniform(0, 6.28), random.uniform(300, 1500), random.choice((2, 3, 4)), random.randint(110, 210))
        for _ in range(420):
            x, y = random.uniform(0, W), random.uniform(0, H)
            for _ in range(random.randint(1, 9)): r = random.uniform(1, 4); q, z = x + random.gauss(0, 16), y + random.gauss(0, 16); d.ellipse([q - r, z - r, q + r, z + r], fill=random.randint(50, 130))
        w = np.asarray(mk.filter(ImageFilter.GaussianBlur(.9)), "f4")[..., None] / 255; a = a * (1 - w * .75) + np.array([236, 243, 248]) * w * .75; sn = np.clip(w1[::-1] * .9 + w2 * .7 + w3 * .25 - .98, 0, .55) * 1.5; a = a * (1 - sn) + 244 * sn
    save(pic(a), place, "ice.jpg")
ice("old", (226, 229, 226), (168, 54, 56), (66, 88, 150), True, .75); ice("lake", (188, 208, 222), (190, 44, 48), (40, 76, 170), False, .9)
# loose snow, 4 m square
v = .955 + .022 * tile_noise(n, 1.6, 120) + .012 * tile_noise(n, .5, 500); save(pic(np.stack([v * .985, v * .992, v], -1) * 255), "lake", "snow.jpg")
# --- the far shore: how high up goes with the square of the way up the picture, so the shore gets most of it
f = R / "tools/blender/out/lake_band.png"
if f.exists():
    band = np.asarray(Image.open(f), "f4"); bh, bw = band.shape[:2]; P = 1024; t = (np.arange(P)[::-1] + .5) / P; up = -4 + np.where(t < .7, t / .7 * 28, 28 + (t - .7) / .3 * 66)
    z = np.sin(np.radians(np.clip(up, 0, 90))); stops = [0, .16, .45, 1]; rgb = np.array([(209, 222, 233), (170, 199, 226), (118, 160, 208), (78, 116, 172)], "f4"); sky = np.stack([np.interp(z, stops, rgb[:, i]) for i in range(3)], -1)[:, None, :].repeat(bw, 1)
    az = np.arange(bw) / bw * math.tau; cl = np.zeros((P, bw), "f4"); yy = 1 / np.maximum(z, .06); gx = np.sin(az)[None] * yy[:, None]; gy = np.cos(az)[None] * yy[:, None]                      # thin high cloud, flat overhead
    for k in range(7): fr = .55 * 1.9 ** k; th = k * 2.4; cl += np.sin((gx * math.cos(th) + gy * math.sin(th) * 1.9) * fr + 2 * np.sin((gy * math.cos(th) - gx * math.sin(th)) * fr * .6 + k)) * .62 ** k
    cl = np.clip((cl - .25) / 2.2, 0, 1) * np.clip((z[:, None] - .05) / .16, 0, 1) * .55; sky = sky * (1 - cl[..., None]) + np.array([240, 243, 246]) * cl[..., None]
    row = np.clip((24 - up) / 28 * bh - .5, 0, bh - 1); r0 = row.astype(int); r1 = np.minimum(r0 + 1, bh - 1); fr = (row - r0)[:, None, None]; b = band[r0] * (1 - fr) + band[r1] * fr; al = (b[..., 3:] / 255) * (up < 24)[:, None, None]; out = sky * (1 - al) + b[..., :3] * al
    save(pic(out), "lake", "view.jpg")
# --- the real ones (playtest, R41): research/LOCAL_TEAMS.md. Fresh paint, a bright blue crease, and the giant hockey stick that hangs in St. Claude
random.seed(41); rng = np.random.default_rng(41); ice("stclaude", (233, 235, 235), (150, 44, 50), (52, 78, 140), True, .45, (74, 142, 210)); ice("minnedosa", (240, 243, 246), (186, 40, 48), (40, 74, 160), True, .15, (112, 176, 224))
from PIL import ImageFont
st = Image.new("RGB", (2048, 96), (222, 212, 188)); d = ImageDraw.Draw(st); f_ = ImageFont.truetype(str(A / "fonts/Graduate-Regular.ttf"), 62); t_ = "ST-CLAUDE AND HAYWOOD ARENA   1967-1992"; d.text((1024, 46), t_, font=f_, fill=(40, 34, 30), anchor="mm"); save(st, "stclaude", "stick.jpg")
st = Image.new("RGB", (1024, 512), (238, 240, 242)); d = ImageDraw.Draw(st)
for k_, (t_, s_, fg, bg) in enumerate((("MINNEDOSA ARENA", 92, (240, 243, 247), (26, 30, 38)), ("HOME", 100, (28, 30, 36), (238, 240, 242)), ("AWAY", 100, (28, 30, 36), (238, 240, 242)), ("", 10, (0, 0, 0), (238, 240, 242)))):
    d.rectangle([0, k_ * 128, 1024, k_ * 128 + 127], fill=bg); d.text((512, k_ * 128 + 62), t_, font=ImageFont.truetype(str(A / "fonts/Graduate-Regular.ttf"), s_), fill=fg, anchor="mm")
save(st, "minnedosa", "words.jpg")
for p in ("old", "lake", "stclaude", "minnedosa"):
    o = A / ("arena_" + p); hd = o / "around.hdr.import"
    if not hd.exists(): hd.write_text((IMPORT % ("around.hdr", 2, 2)).replace("assets/look", "assets/arena_" + p))
    for g in ("hall", "stands", "rink", "ice"):
        f = o / ("light_%s.png.import" % g)
        if not f.exists(): f.write_text((IMPORT % (f.name[:-7], 2 if g in ("hall", "stands") else 0, 2)).replace("assets/look", "assets/arena_" + p).replace("generate=true", "generate=false").replace("compress_to=1", "compress_to=0").replace(*(("compress/high_quality=false", "compress/high_quality=true") if g in ("hall", "stands") else ("", ""))))
print("places done")
