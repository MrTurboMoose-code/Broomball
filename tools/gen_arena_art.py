"""Ice, board signs, banners and wall patterns. All names are made up. Run: python tools/gen_arena_art.py"""
from pathlib import Path
import json, math, random
import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont
from gen_look import IMPORT, normal
R = Path(__file__).resolve().parent.parent; O = R / "assets/arena"; F = R / "assets/fonts"; O.mkdir(exist_ok=True); random.seed(5); rng = np.random.default_rng(5)
def save(im, name, n=False):
    im.save(O / name, **({"quality": 93} if name.endswith("jpg") else {})); f = O / (name + ".import")
    if not f.exists(): f.write_text((IMPORT % (name, 2, 1 if n else 0)).replace("assets/look", "assets/arena"))
font = lambda k, s: ImageFont.truetype(str(F / {"b": "BarlowCondensed-Bold.ttf", "i": "BarlowCondensed-ExtraBoldItalic.ttf", "g": "Graduate-Regular.ttf", "l": "Lobster-Regular.ttf"}[k]), s)
def fit(d, box, text, k, fill, stroke=0, sf=None):
    x0, y0, x1, y1 = box; s = 400
    while s > 8:
        f = font(k, s); b = d.textbbox((0, 0), text, font=f, stroke_width=stroke)
        if b[2] - b[0] <= x1 - x0 and b[3] - b[1] <= y1 - y0: break
        s = int(s * .95)
    d.text(((x0 + x1) / 2 - (b[0] + b[2]) / 2, (y0 + y1) / 2 - (b[1] + b[3]) / 2), text, font=f, fill=fill, stroke_width=stroke, stroke_fill=sf)
# --- the ice: painted lines from the rulebook sizes, under a thin sheet
S = 76; W, H = 60 * S, 25 * S; SS = 2
im = Image.new("RGB", (W * SS, H * SS), (236, 241, 246)); d = ImageDraw.Draw(im); K = S * SS; RED, BLUE = (186, 22, 34), (18, 62, 160)
X = lambda x: (x + 30) * K; Z = lambda z: (z + 12.5) * K
def vline(x, w, c): d.rectangle([X(x - w/2), 0, X(x + w/2), H * SS], fill=c)
def ring(x, z, r, w, c): d.ellipse([X(x-r), Z(z-r), X(x+r), Z(z+r)], outline=c, width=max(1, int(w*K)))
def spot(x, z, r, c): d.ellipse([X(x-r), Z(z-r), X(x+r), Z(z+r)], fill=c)
# centre crest
ring(0, 0, 3.55, .05, (150, 170, 205)); spot(0, 0, 3.1, (18, 44, 104)); ring(0, 0, 2.95, .07, (232, 236, 242))
for s in (1, -1):                                                        # crossed brooms
    a = math.radians(38 * s); R2 = lambda x, z: (X(x * math.cos(a) - z * math.sin(a)), Z(x * math.sin(a) + z * math.cos(a)))
    d.polygon([R2(-.07, -2.1), R2(.07, -2.1), R2(.07, 1.2), R2(-.07, 1.2)], fill=(222, 226, 232)); d.polygon([R2(-.1, 1.0), R2(.1, 1.0), R2(.42, 1.75), R2(.34, 2.1), R2(-.34, 2.1), R2(-.42, 1.75)], fill=(214, 74, 20))
spot(0, -1.35, .42, (236, 104, 24))
b = Image.new("RGBA", (int(4.6 * K), int(1.05 * K)), (0, 0, 0, 0)); bd = ImageDraw.Draw(b); bd.rounded_rectangle([0, 0, b.width - 1, b.height - 1], int(.2 * K), fill=(196, 28, 38), outline=(240, 242, 246), width=int(.07 * K)); fit(bd, (.25 * K, .16 * K, 4.35 * K, .9 * K), "WHEATLAND", "g", (250, 250, 250)); im.paste(b, (int(X(-2.3)), int(Z(.05))), b)
vline(0, .3, RED)
for k in range(50): d.rectangle([X(-.08), Z(-12.5 + k * .5 + .14), X(.08), Z(-12.5 + k * .5 + .36)], fill=(240, 243, 247))          # the dashes in the centre line
im.paste(b, (int(X(-2.3)), int(Z(.05))), b)
for s in (-1, 1):
    d.pieslice([X(s*27-1.8), Z(-1.8), X(s*27+1.8), Z(1.8)], 90 if s > 0 else 270, 270 if s > 0 else 450, fill=(112, 176, 224), outline=RED, width=int(.05*K))
    vline(s*27, .05, RED); vline(s*9, .3, BLUE)
    for z in (-6.6, 6.6):
        ring(s*21, z, 4.5, .05, RED); spot(s*21, z, .3, RED); d.rectangle([X(s*21-.3), Z(z-.09), X(s*21+.3), Z(z+.09)], fill=(236, 241, 246)); ring(s*21, z, .3, .05, RED); spot(s*7.35, z, .3, RED)
        for a in (-1, 1):
            for c in (-1, 1): d.rectangle([X(s*21 + a*.42 + (0 if a > 0 else -.9)), Z(z + c*.28 - .025), X(s*21 + a*.42 + (.9 if a > 0 else 0)), Z(z + c*.28 + .025)], fill=RED); 
            for c in (-1, 1): d.rectangle([X(s*21 + c*.75 - .025), Z(z + a*4.5 + (0 if a > 0 else -.55)), X(s*21 + c*.75 + .025), Z(z + a*4.5 + (.55 if a > 0 else 0))], fill=RED)
ring(0, 0, 4.5, .05, BLUE)
im = im.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(.7))
def cloud(cells, amp): return np.asarray(Image.fromarray((rng.random((cells, cells * W // H)) * 255).astype("uint8")).resize((W, H), Image.BICUBIC), "f4") / 255 * amp
haze = 1 - cloud(6, .035) - cloud(22, .03) - cloud(90, .02)
wear = Image.new("L", (W, H), 0); w = ImageDraw.Draw(wear)
for _ in range(9000):                                                     # shoe scuffs, mostly where people play
    x, y = random.gauss(W/2, W*.3), random.gauss(H/2, H*.27); a = random.uniform(0, math.pi); n = random.uniform(5, 40); w.line([x, y, x + n*math.cos(a), y + n*math.sin(a)], fill=random.randint(10, 60), width=random.choice((1, 1, 2, 3)))
wr = np.asarray(wear.filter(ImageFilter.GaussianBlur(.9)), "f4")[..., None] / 255
a = np.asarray(im, "f4") * haze[..., None]; a = a * (1 - wr * .8) + 246 * wr * .8                    # scuffs are frosty white, so they dull the paint
save(Image.fromarray(a.clip(0, 255).astype("uint8")), "ice.jpg")
# scratches, tiling: r, g = slope, b = frost
N = 1024; m = Image.new("L", (N * 3, N * 3), 0); d = ImageDraw.Draw(m)
for _ in range(620):
    x, y = random.uniform(0, N), random.uniform(0, N); a = random.uniform(0, 6.28); c = random.gauss(0, .012); n = int(random.uniform(20, 260)); v = random.randint(40, 230); pts = []
    for i in range(0, n, 6): pts.append((x, y)); x += math.cos(a) * 6; y += math.sin(a) * 6; a += c
    for ox in range(3):
        for oy in range(3):
            if len(pts) > 1: d.line([(px + ox * N, py + oy * N) for px, py in pts], fill=v, width=random.choice((1, 1, 1, 2)))
m = m.filter(ImageFilter.GaussianBlur(.6)).crop((N, N, 2 * N, 2 * N)); h = np.asarray(m, "f4") / 255
g = rng.standard_normal((N, N)); fx = np.fft.fftfreq(N)[:, None] * N; fy = np.fft.fftfreq(N)[None] * N; k = np.hypot(fx, fy); k[0, 0] = 1; u = np.fft.ifft2(np.fft.fft2(g) * k ** -1.4 * np.exp(-(k / 60) ** 2)).real; u /= u.std()
nm = np.asarray(normal(-h * 1.0 + u * .10, 1.6)).copy(); nm[..., 2] = ((h * .75 + (u * .12 + .25)).clip(0, 1) * 255).astype("uint8"); save(Image.fromarray(nm), "ice_detail.png")
# --- signs along the boards
names = json.loads((R / "data/text.json").read_text(encoding="utf8"))["signs"]; AW, AH = 2048, 284
styles = [("#7b1f16", "#f7e8c8", "l"), ("#f3f1e6", "#1c5b2c", "g"), ("#0f4c86", "#ffffff", "i"), ("#111417", "#e6a21b", "g"), ("#f2c417", "#14161a", "i"), ("#f6f3ea", "#5a2d14", "l"), ("#1f6b34", "#f6e27a", "b"), ("#c3252b", "#ffffff", "i"), ("#eef3f7", "#0e3f7a", "l"), ("#0b2d4f", "#8fd0ff", "b"), ("#ffffff", "#c02020", "g"), ("#2b2e33", "#ffffff", "i")]
sheet = Image.new("RGB", (AW, AH * 12))
def icon(d, k, x, y, r, c, bg):
    if k == 0: d.ellipse([x-r, y-r*.55, x+r, y+r*.75], fill=c); d.ellipse([x-r*.5, y-r*.95, x+r*.5, y], fill=c); d.ellipse([x-r*.28, y-r*.6, x-r*.08, y-r*.4], fill=bg)
    elif k == 1:
        for i in range(-3, 4): d.ellipse([x + i*r*.02 + (r*.22 if i % 2 else -r*.42), y + i*r*.24 - r*.18, x + i*r*.02 + (r*.42 if i % 2 else -r*.22) , y + i*r*.24 + r*.18], fill=c)
        d.line([x, y-r, x, y+r], fill=c, width=int(r*.12))
    elif k == 2:
        d.polygon([(x-r*.06, y), (x+r*.06, y), (x+r*.1, y+r), (x-r*.1, y+r)], fill=c)
        for i in range(3): a = math.tau*i/3 - .5; d.polygon([(x, y-r*.1), (x+math.cos(a)*r, y-r*.1+math.sin(a)*r), (x+math.cos(a+.22)*r*.45, y-r*.1+math.sin(a+.22)*r*.45)], fill=c)
    elif k == 3: d.rounded_rectangle([x-r*.55, y-r*.7, x+r*.3, y+r*.8], 14, fill=c); d.arc([x, y-r*.4, x+r*.75, y+r*.45], -90, 90, fill=c, width=int(r*.16)); d.ellipse([x-r*.7, y-r, x+r*.45, y-r*.45], fill="#fff")
    elif k in (4, 7): d.ellipse([x-r, y-r, x+r, y+r], fill=c); d.ellipse([x-r*.55, y-r*.55, x+r*.55, y+r*.55], fill=bg); d.ellipse([x-r*.2, y-r*.2, x+r*.2, y+r*.2], fill=c)
    elif k == 5: d.rounded_rectangle([x-r*.6, y-r*.1, x+r*.4, y+r*.8], 20, fill=c); d.arc([x+r*.15, y, x+r*.8, y+r*.55], -90, 90, fill=c, width=int(r*.13)); [d.arc([x-r*.45+i*r*.3, y-r*.95, x-r*.2+i*r*.3, y-r*.2], 60, 300, fill=c, width=8) for i in range(3)]
    elif k == 6:
        for i in range(3): d.polygon([(x-r+i*r*.7, y-r*.3), (x-r*.7+i*r*.7, y-r*.75), (x-r*.4+i*r*.7, y-r*.3)], fill=c); d.rectangle([x-r+i*r*.7, y-r*.25, x-r*.4+i*r*.7, y+r*.8], fill=c)
    else: d.polygon([(x, y-r), (x+r*.75, y+r*.1), (x+r*.3, y+r*.95), (x-r*.3, y+r*.95), (x-r*.75, y+r*.1)], fill=c); d.polygon([(x, y-r*.15), (x+r*.32, y+r*.4), (x, y+r*.75), (x-r*.32, y+r*.4)], fill=bg)
extra = ["TWO SEASONS TRUCK & AUTO", "KITCHEN PARTY RADIO 98.1", "SNOWBIRD CREDIT UNION"]
for k, n in enumerate((names + extra)[:12]):
    bg, fg, ft = styles[k]; a = Image.new("RGB", (AW, AH), bg); d = ImageDraw.Draw(a)
    if k % 3 == 0: d.rectangle([0, AH-34, AW, AH], fill=fg); d.rectangle([0, AH-44, AW, AH-39], fill=fg)
    elif k % 3 == 1: d.rectangle([14, 14, AW-15, AH-15], outline=fg, width=7)
    else: d.polygon([(AW-420, 0), (AW, 0), (AW, AH), (AW-560, AH)], fill=tuple(int(c*.82) for c in a.getpixel((5, 5)))); 
    icon(d, k, 165, AH/2 - 6, 92, fg, bg); fit(d, (310, 46, AW-90, AH-62), n, ft, fg); sheet.paste(a, (0, k * AH))
sheet = sheet.resize((2048, 3072), Image.LANCZOS); g = Image.effect_noise(sheet.size, 9).convert("RGB"); sheet = Image.blend(sheet, ImageChops.multiply(sheet, g.point(lambda v: min(255, v + 118))), .5); save(sheet, "signs.jpg")
# --- banners at the ends
teams = json.loads((R / "data/teams.json").read_text(encoding="utf8"))["teams"]; bn = Image.new("RGB", (12 * 256, 412)); yrs = [1979, 1984, 1991, 1996, 2003, 2008, 2011, 2014, 2017, 2019, 2023, 2025]
for k in range(12):
    t = teams[(k * 3) % 8]; a = Image.new("RGB", (256, 412), t["shirt"]); d = ImageDraw.Draw(a); d.rectangle([10, 10, 245, 401], outline=t["trim"], width=6); fit(d, (26, 28, 230, 84), ["PROVINCIAL", "LEAGUE", "TOURNAMENT"][k % 3], "b", t["trim"]); fit(d, (26, 90, 230, 140), "CHAMPIONS", "b", t["trim"])
    d.ellipse([58, 160, 198, 300], fill=t["trim"]); fit(d, (78, 200, 178, 260), t["short"], "g", t["shirt"]); fit(d, (36, 318, 220, 382), str(yrs[k]), "g", t["trim"]); sh = np.asarray(a, "f4") * (1 + .10 * np.sin(np.arange(256) / 256 * 6.28 * 3 + k))[None, :, None]; bn.paste(Image.fromarray(sh.clip(0, 255).astype("uint8")), (k * 256, 0))
save(bn, "banners.jpg")
fl = Image.new("RGB", (1024, 512), "#d80621"); d = ImageDraw.Draw(fl); d.rectangle([256, 0, 768, 512], fill="white")          # the Canadian flag, maple leaf from its public-domain outline
L = [(0, -.92), (.13, -.67), (.29, -.75), (.21, -.29), (.27, -.27), (.47, -.49), (.52, -.37), (.77, -.42), (.69, -.17), (.80, -.09), (.41, .23), (.46, .37), (.05, .32), (.06, .78), (-.06, .78), (-.05, .32), (-.46, .37), (-.41, .23), (-.80, -.09), (-.69, -.17), (-.77, -.42), (-.52, -.37), (-.47, -.49), (-.27, -.27), (-.21, -.29), (-.29, -.75), (-.13, -.67)]
d.polygon([(512 + x * 215, 262 + y * 235) for x, y in L], fill="#d80621"); save(fl, "flag.jpg")
c = Image.new("RGB", (2048, 340), "#8c1f16"); d = ImageDraw.Draw(c); d.rectangle([16, 16, 2031, 323], outline="#f4dcae", width=8); fit(d, (90, 40, 1960, 220), "THE CANTEEN", "l", "#fbeccb"); fit(d, (300, 236, 1750, 302), "COFFEE  -  FRIES  -  PEROGIES  -  HOT CHOCOLATE", "b", "#f4dcae"); save(c, "canteen.jpg")
# --- what shows through the lobby windows: a warm room, a bit out of focus
lb = Image.new("RGB", (1536, 640), (214, 168, 112)); d = ImageDraw.Draw(lb); d.rectangle([0, 0, 1536, 70], fill=(120, 88, 58)); d.rectangle([0, 470, 1536, 640], fill=(96, 62, 38)); d.rectangle([0, 440, 1536, 474], fill=(130, 84, 48))
for i in range(9): d.ellipse([60 + i * 170, 78, 130 + i * 170, 104], fill=(255, 246, 220))
for i in range(5): d.rectangle([70 + i * 310, 150, 210 + i * 310, 270], fill=random.choice([(70, 92, 130), (150, 60, 48), (60, 110, 80), (235, 225, 200)]), outline=(80, 56, 36), width=8)
d.rectangle([1130, 170, 1330, 470], fill=(74, 50, 34)); d.rectangle([1150, 190, 1310, 470], fill=(178, 132, 84))
for i in range(15):
    x = random.randint(20, 1500); h = random.randint(210, 280); y = 560; c = random.choice([(60, 40, 40), (44, 56, 84), (120, 44, 40), (50, 70, 56), (36, 34, 38), (140, 120, 90)]); d.rounded_rectangle([x-36, y-h, x+36, y-20], 26, fill=c); d.ellipse([x-20, y-h-46, x+20, y-h+4], fill=(196, 146, 112)); d.pieslice([x-22, y-h-52, x+22, y-h-4], 180, 360, fill=random.choice([(50, 34, 24), (150, 40, 40), (40, 60, 110)]))
save(lb.filter(ImageFilter.GaussianBlur(3.2)), "lobby.jpg")
# --- painted block wall, 3.2 m square, and the roof's ribs, 2 m square
def blocks():
    n = 1024; y, x = np.mgrid[0:n, 0:n] / n * 3.2; r = np.floor(y / .2); xx = x + (r % 2) * .2; fx_, fy_ = (xx % .4), (y % .2); e = np.minimum(np.minimum(fx_, .4 - fx_), np.minimum(fy_, .2 - fy_)); tone = rng.random((16, 9))[(r % 16).astype(int), (np.floor(xx / .4) % 8).astype(int)]
    v = 1 - .22 * np.exp(-(e / .007) ** 2) - .05 * tone - .03 * rng.random((n, n)); return Image.fromarray((np.stack([v] * 3, -1) * 255).clip(0, 255).astype("uint8"))
save(blocks(), "blocks.jpg")
n = 512; x = np.arange(n) / n * 2.0; v = .93 + .07 * np.cos(x / .25 * math.tau) - .16 * np.exp(-(((x + .125) % .25 - .125) / .012) ** 2); save(Image.fromarray((np.repeat(np.tile(v, (n, 1))[..., None], 3, 2) * 255).clip(0, 255).astype("uint8")), "ribs.jpg")
sp = rng.random((512, 512)); q = np.full((512, 512, 3), 30.); q[sp > .985] = (110, 120, 140); q[sp < .008] = (150, 60, 50); save(Image.fromarray(q.astype("uint8")).filter(ImageFilter.GaussianBlur(.8)), "rubber_floor.jpg")
hd = O / "around.hdr.import"
if not hd.exists(): hd.write_text((IMPORT % ("around.hdr", 2, 2)).replace("assets/look", "assets/arena").replace("roughness/mode", "roughness/mode"))
for g in ("hall", "stands", "rink", "ice"):          # the light pictures must stay exact: no smaller copies, and only the two big ones are squeezed, the good way (D322)
    f = O / ("light_%s.png.import" % g)
    if not f.exists(): f.write_text((IMPORT % (f.name[:-7], 2 if g in ("hall", "stands") else 0, 2)).replace("assets/look", "assets/arena").replace("generate=true", "generate=false").replace("compress_to=1", "compress_to=0").replace(*(("compress/high_quality=false", "compress/high_quality=true") if g in ("hall", "stands") else ("", ""))))
print("art done")
