"""The ice for Mini: a third of the size, with the face-off dots where data/silly.json has them. Run: python tools/gen_silly_art.py"""
from pathlib import Path
import json, math, random
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont
from gen_look import IMPORT
R = Path(__file__).resolve().parent.parent; O = R / "assets/arena"; random.seed(9); rng = np.random.default_rng(9)
m = next(m for m in json.loads((R / "data/silly.json").read_text(encoding="utf8"))["modes"] if m["id"] == "mini")["rink"]
L, Wd, G = m["half_len"], m["half_wid"], m["goal_x"]; S = 76; W, H = int(L * 2 * S) // 4 * 4, int(Wd * 2 * S) // 4 * 4; SS = 2; K = S * SS
RED, BLUE = (186, 22, 34), (18, 62, 160); im = Image.new("RGB", (W * SS, H * SS), (236, 241, 246)); d = ImageDraw.Draw(im)
X = lambda x: (x + L) * K; Z = lambda z: (z + Wd) * K
def ring(x, z, r, w, c): d.ellipse([X(x-r), Z(z-r), X(x+r), Z(z+r)], outline=c, width=max(1, int(w*K)))
def spot(x, z, r, c): d.ellipse([X(x-r), Z(z-r), X(x+r), Z(z+r)], fill=c)
def vline(x, w, c): d.rectangle([X(x - w/2), 0, X(x + w/2), H * SS], fill=c)
spot(0, 0, 2.1, (18, 44, 104)); ring(0, 0, 1.98, .05, (232, 236, 242))
for s in (1, -1):                                                        # crossed brooms, as on the big one
    a = math.radians(38 * s); P = lambda x, z: (X((x * math.cos(a) - z * math.sin(a)) * .68), Z((x * math.sin(a) + z * math.cos(a)) * .68))
    d.polygon([P(-.07, -2.1), P(.07, -2.1), P(.07, 1.2), P(-.07, 1.2)], fill=(222, 226, 232)); d.polygon([P(-.1, 1.0), P(.1, 1.0), P(.42, 1.75), P(.34, 2.1), P(-.34, 2.1), P(-.42, 1.75)], fill=(214, 74, 20))
vline(0, .2, RED); f = ImageFont.truetype(str(R / "assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf"), int(.9 * K))
b = d.textbbox((0, 0), "MINI", font=f); d.rounded_rectangle([X(-1.25), Z(-.5), X(1.25), Z(.5)], int(.15 * K), fill=(196, 28, 38), outline=(240, 242, 246), width=int(.05 * K)); d.text((X(0) - (b[0] + b[2]) / 2, Z(0) - (b[1] + b[3]) / 2), "MINI", font=f, fill=(255, 255, 255))
for s in (-1, 1):
    d.pieslice([X(s*G-1.8), Z(-1.8), X(s*G+1.8), Z(1.8)], 90 if s > 0 else 270, 270 if s > 0 else 450, fill=(112, 176, 224), outline=RED, width=int(.05*K)); vline(s*G, .05, RED)
    for z in (-m["spot_z"], m["spot_z"]): ring(s*m["spot_x"], z, 2.4, .05, RED); spot(s*m["spot_x"], z, .28, RED); spot(s*m["neutral_x"], z, .2, RED)
im = im.resize((W, H), Image.LANCZOS).filter(ImageFilter.GaussianBlur(.7))
cloud = lambda n, amp: np.asarray(Image.fromarray((rng.random((n, n * W // H)) * 255).astype("uint8")).resize((W, H), Image.BICUBIC), "f4") / 255 * amp
wear = Image.new("L", (W, H), 0); w = ImageDraw.Draw(wear)
for _ in range(5000): x, y, a, n = random.uniform(0, W), random.uniform(0, H), random.uniform(0, math.pi), random.uniform(5, 40); w.line([x, y, x + n*math.cos(a), y + n*math.sin(a)], fill=random.randint(10, 60), width=random.choice((1, 1, 2, 3)))
wr = np.asarray(wear.filter(ImageFilter.GaussianBlur(.9)), "f4")[..., None] / 255; a = np.asarray(im, "f4") * (1 - cloud(6, .035) - cloud(22, .03) - cloud(90, .02))[..., None]; a = a * (1 - wr * .8) + 246 * wr * .8
Image.fromarray(a.clip(0, 255).astype("uint8")).save(O / "ice_mini.jpg", quality=93); t = O / "ice_mini.jpg.import"
if not t.exists(): t.write_text((IMPORT % ("ice_mini.jpg", 2, 0)).replace("assets/look", "assets/arena"))
print("mini ice done", W, H)
