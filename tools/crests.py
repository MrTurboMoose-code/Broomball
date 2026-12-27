"""The local clubs' crests, from photos of their jerseys: cuts them out, straightens them and cleans the colours. The photos (enlarged) are in research/downloads/crests, not in git.
Run: python tools/crests.py [STC ...]     Writes assets/crests/<club>.png. Estevan, Odessa and Missing Link: crests_traced.py"""
import cv2, numpy as np, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT = Path(__file__).resolve().parent.parent; SRC = ROOT/"research/downloads/crests"; OUT = ROOT/"assets/crests"; OUT.mkdir(parents=True, exist_ok=True)
SIZE = 512
# shape: roughly round the crest, in the photo's dots. shirt: colours that are shirt, how: how close to them still is. black, white: how dark and light those are in the photo.
# u, v: what is level and what is upright in the photo. keep: never cut anything out of here. rim: a thin edge, so it also shows on the other jersey
CREST = {
 "STC": dict(shape=[(55,330),(70,250),(110,160),(200,90),(330,55),(480,20),(640,0),(700,40),(760,30),(878,55),(878,235),(790,255),(735,290),(722,330),(703,420),(655,540),(585,645),(480,714),(370,720),(240,692),(140,622),(92,540),(75,400)], shirt=[(224,67,61),(205,45,45),(184,44,42),(160,36,36),(139,33,32),(110,30,30)], how=15, black=34, white=226, gain=1.15, hue=[(-14,9,"#cc2020")]),
 "TEN": dict(shape=[(45,20),(552,20),(552,250),(480,330),(480,470),(552,520),(552,655),(48,655),(48,500),(110,440),(110,180)], shirt=[(26,26,29),(42,43,44),(53,56,57),(61,65,72)], how=26, black=44, white=205, gain=1.35, hue=[(30,62,"#f7cf12")], rim="#131316"),
 "NGT": dict(shape=[(50,260),(165,220),(160,140),(205,60),(250,40),(335,70),(330,112),(390,118),(470,140),(560,165),(625,260),(625,420),(560,525),(470,605),(330,628),(190,575),(130,505),(58,525),(58,400)], shirt=[(230,121,60),(210,101,51),(180,85,48),(192,121,85)], how=26, black=60, white=222, gain=1.15, u=(300,-26), v=(26,300), hue=[(5,32,"#f0641e")], rim="#131318",
   paint=[([(232,300),(340,276),(450,257),(453,291),(350,316),(236,340)], (48,30,36))], write=[("NORGATE", "C:/Windows/Fonts/timesbd.ttf", 44, (232,222,208), (350,297), 11.0, 1.0)]),
 "RMR": dict(shape=[(42,250),(75,150),(180,92),(236,85),(246,40),(292,40),(300,100),(360,108),(372,60),(420,85),(445,110),(562,200),(568,300),(480,392),(380,444),(220,447),(108,385),(50,335)], shirt=[(239,173,9),(209,149,16),(188,132,10),(225,160,10)], how=24, black=30, white=232, gain=1.05, rim="#131316"),
 "GLD": dict(src="GLD2", shape=[(50,566),(38,460),(110,435),(135,330),(145,220),(200,145),(290,130),(395,185),(475,270),(525,305),(525,375),(645,395),(745,500),(745,615),(625,612),(645,672),(560,652),(400,606),(330,592)], keep=[(52,564),(45,470),(130,440),(190,440),(190,200),(390,200),(390,330),(400,440),(480,540),(630,660),(430,613),(340,590)], shirt=[(226,203,94),(230,190,80),(214,176,68),(195,174,103),(179,151,63),(151,116,45)], how=20, black=50, white=240, gain=1.1, words=("GOLD", "DIGGERS")),
 "MAN": dict(src="MAN2", shape=[(88,118),(116,62),(170,62),(205,40),(262,5),(330,5),(500,55),(620,110),(650,85),(692,85),(692,180),(640,240),(652,412),(590,412),(580,335),(490,415),(430,415),(515,310),(320,325),(270,300),(262,415),(205,415),(235,305),(170,310)], ink=True, rim="#f7f7f4",
   paint=[([(275,100),(322,15),(331,150),(329,285),(315,314),(300,302),(275,235)], (20,20,22))]),
 "GLN": dict(src="GLN2", shape=[(40,300),(58,150),(128,130),(128,60),(200,20),(262,20),(350,75),(375,92),(412,98),(418,165),(365,168),(335,145),(382,200),(388,300),(388,352),(338,352),(325,305),(290,305),(348,386),(290,424),(100,424),(58,386),(125,325),(110,265)], shirt=[(41,79,194),(42,89,219),(23,50,156),(28,42,120)], how=24, black=36, white=240, gain=1.12, hue=[(-10,14,"#d8262c"),(38,62,"#ffd21a")], rim="#16171b",
   draw=[[(335,92),(352,100),(364,114)],[(352,280),(360,292),(360,308)]]),
 "HAY": dict(src="HAY3", rim="#2a93a6", shape=[(92,480),(118,290),(128,268),(168,178),(212,182),(270,160),(325,182),(404,188),(414,270),(436,350),(474,436),(545,420),(545,540),(440,530),(400,542),(345,502),(322,522),(292,582),(250,630),(212,622),(128,502)], shirt=[(80,123,144),(88,139,161),(69,100,119),(110,140,150)], how=24, black=30, white=235, gain=1.0, flat=["#17181c","#b7a899","#8f8175","#efe9df"],
   keep=[(180,200),(400,200),(422,330),(470,440),(440,515),(395,535),(345,490),(300,560),(250,600),(200,560),(140,480),(135,330)],
   draw=[[(452,462),(488,448),(522,434)],[(452,470),(496,478),(530,470)],[(446,480),(480,502),(504,518)]]),
}
lab = lambda rgb: cv2.cvtColor(np.uint8([[rgb]]), cv2.COLOR_RGB2LAB)[0, 0].astype(np.float32)
def touched(im, c):                                      # small lettering the photo is too coarse for: written again in the same place
    p = Image.fromarray(im); d = ImageDraw.Draw(p)
    for at, col in c.get("paint", []): d.polygon(at, fill=col)
    for at in c.get("draw", []): d.line(at, fill=(18, 18, 22), width=6, joint="curve")
    for text, font, px, col, at, turn, stretch in c.get("write", []):
        f = ImageFont.truetype(font, px * 4); t = Image.new("L", (int(f.getlength(text)) + 40, px * 8)); ImageDraw.Draw(t).text((20, px * 4), text, font=f, fill=255, anchor="lm"); t = t.crop(t.getbbox())
        t = t.resize((round(t.width * stretch / 4), t.height // 4), Image.LANCZOS).rotate(turn, Image.BICUBIC, expand=True); p.paste(col, (at[0] - t.width // 2, at[1] - t.height // 2), t)
    return np.array(p)
def cut(id, c):
    im = cv2.cvtColor(cv2.imread(str(SRC/(c.get("src", id) + "_big.png"))), cv2.COLOR_BGR2RGB); k = 2
    im = touched(im, c)
    im = cv2.bilateralFilter(im, 7, 18, 4); im = cv2.resize(im, None, fx=k, fy=k, interpolation=cv2.INTER_CUBIC); h, w = im.shape[:2]
    inside = np.zeros((h, w), np.uint8); cv2.fillPoly(inside, [np.int32(c["shape"]) * k], 255)
    if c.get("ink"):                                     # one colour: dark = there
        g = cv2.GaussianBlur(cv2.cvtColor(im, cv2.COLOR_RGB2GRAY), (0, 0), 1.6).astype(np.float32)
        a = np.clip((118 - g) / 30, 0, 1) * (inside > 0); rgb = np.zeros_like(im); rgb[:] = (19, 19, 22); return rgb, a
    L = cv2.cvtColor(im, cv2.COLOR_RGB2LAB).astype(np.float32); far = np.min([np.sqrt(((L - lab(s)) ** 2 * (.45, 1, 1)).sum(2)) for s in c["shirt"]], axis=0)
    shirt = ((far < c["how"]) & (inside > 0)).astype(np.uint8)
    if "keep" in c: m = np.zeros((h, w), np.uint8); cv2.fillPoly(m, [np.int32(c["keep"]) * k], 1); shirt[m > 0] = 0
    shirt[inside == 0] = 1; n, lb = cv2.connectedComponents(shirt, connectivity=4)      # shirt = joined to the outside. Closed in = part of the crest
    a = (lb != lb[0, 0]).astype(np.uint8); n, lb, st, _ = cv2.connectedComponentsWithStats(a, connectivity=8)
    for i in range(1, n):
        if st[i, 4] < 90 * k: a[lb == i] = 0                                             # crumbs
    a = cv2.GaussianBlur(cv2.erode(a, np.ones((3, 3), np.uint8)).astype(np.float32), (0, 0), 1.3); a = np.clip((a - .35) / .4, 0, 1)
    x = np.clip((im.astype(np.float32) - c["black"]) / (c["white"] - c["black"]), 0, 1); x = x * x * (3 - 2 * x) * .35 + x * .65
    g = x.mean(2, keepdims=True); x = np.clip(g + (x - g) * c["gain"] * (1 if "dim" in c else np.clip((g - .06) / .16, 0, 1)), 0, 1)
    hsv = cv2.cvtColor(x.astype(np.float32), cv2.COLOR_RGB2HSV); hue = (hsv[..., 0] + 180) % 360 - 180          # one colour in uneven light: made the same all over
    for lo, hi, col in c.get("hue", []):
        t = np.array([int(col[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255; w = ((hue > lo) & (hue < hi)).astype(np.float32) * np.clip((hsv[..., 1] - .34) / .2, 0, 1) * np.clip((hsv[..., 2] - (.12 if "dim" in c else .30)) / .25, 0, 1)
        w = cv2.GaussianBlur(w, (0, 0), .8)[..., None] * .88; x = x * (1 - w) + (t - 18 / 255) / (229 / 255) * w
    x = np.clip(x, 0, 1)
    if "flat" in c:
        pal = np.array([[int(q[i:i + 2], 16) for i in (1, 3, 5)] for q in c["flat"]], np.uint8); y = cv2.medianBlur((x * 255).astype(np.uint8), 7); y = cv2.cvtColor(y, cv2.COLOR_RGB2LAB).astype(np.float32); near = np.argmin([((y - lab(q)) ** 2).sum(2) for q in pal], axis=0).astype(np.uint8)
        return cv2.GaussianBlur(pal[cv2.medianBlur(near, 9)], (0, 0), 1.2), a
    return (18 + x * 229).astype(np.uint8), a
def straight(rgb, a, c):
    u = np.float32(c.get("u", (1, 0))); v = np.float32(c.get("v", (0, 1))); u /= np.linalg.norm(u); v /= np.linalg.norm(v)
    M = np.linalg.inv(np.array([u, v]).T); h, w = a.shape; p = (M @ np.float32([(0, 0), (w, 0), (w, h), (0, h)]).T).T; lo = p.min(0); s = np.ceil(p.max(0) - lo).astype(int)
    A = np.hstack([M, -lo[:, None]]).astype(np.float32); f = lambda m: cv2.warpAffine(m, A, tuple(int(q) for q in s), flags=cv2.INTER_CUBIC)
    rgb, a = f(rgb), np.clip(f(a), 0, 1); ys, xs = np.where(a > .3); b = slice(ys.min(), ys.max() + 1), slice(xs.min(), xs.max() + 1); return rgb[b], a[b]
def fit(rgb, a, room):
    im = Image.fromarray(np.dstack([rgb, (a * 255).astype(np.uint8)])); z = min(room[0] / im.width, room[1] / im.height); return im.resize((round(im.width * z), round(im.height * z)), Image.LANCZOS)
def rimmed(im, colour, wide=4):
    a = im.getchannel("A"); m = a.filter(ImageFilter.MaxFilter(wide * 2 + 1)).filter(ImageFilter.GaussianBlur(1.2)); under = Image.new("RGBA", im.size, colour); under.putalpha(m); under.alpha_composite(im); return under
def word(text, font, px, layers, stretch=1.0, turn=0.0):      # layers: [(colour, how much wider)], widest first
    f = ImageFont.truetype(font if ":" in font else str(ROOT/"assets/fonts"/font), px); W = int(f.getlength(text)) + 80; t = Image.new("RGBA", (W, px * 2)); d = ImageDraw.Draw(t)
    for col, fat in layers: d.text((40, px), text, font=f, fill=col, stroke_width=fat, stroke_fill=col, anchor="lm")
    t = t.crop(t.getbbox()); t = t.resize((round(t.width * stretch), t.height), Image.LANCZOS); return t.rotate(turn, Image.BICUBIC, expand=True)
def make(id):
    c = CREST[id]; sheet = Image.new("RGBA", (SIZE, SIZE)); rgb, a = straight(*cut(id, c), c)
    if id == "GLD":
        im = fit(rgb, a, (430, 312)); sheet.alpha_composite(im, (256 - im.width // 2 + 14, 104))
        inks = [("#131316", 13), ("#e9d9a0", 9), ("#131316", 4)]
        for t, y, wide in ((c["words"][0], 12, 330), (c["words"][1], 414, 470)): p = word(t, "Graduate-Regular.ttf", 100, inks, 1.25); z = wide / p.width; p = p.resize((wide, round(p.height * min(z * 1.06, 1)))); sheet.alpha_composite(p, (256 - wide // 2, y))
    elif id == "HAY":
        im = fit(rgb, a, (330, 350)); sheet.alpha_composite(im, (256 - im.width // 2 + 4, 262 - im.height // 2))
        for t, top in (("HAYWOOD", True), ("NOMADS", False)):
            step = .335 if top else .345
            for i, ch in enumerate(t):
                w = (i - (len(t) - 1) / 2) * step; p = word(ch, "BarlowCondensed-Bold.ttf", 84, [("#17181c", 2)], 1.4, -np.degrees(w) if top else np.degrees(w)); r = 212
                sheet.alpha_composite(p, (round(256 + np.sin(w) * r - p.width / 2), round(256 + (-np.cos(w) if top else np.cos(w)) * r - p.height / 2)))
    else: im = fit(rgb, a, (SIZE - 14, SIZE - 14)); sheet.alpha_composite(im, ((SIZE - im.width) // 2, (SIZE - im.height) // 2))
    if "rim" in c: sheet = rimmed(sheet, c["rim"])
    sheet.save(OUT/(id.lower() + ".png"), optimize=True)
def hem():                                               # the band with the name on it, low on Missing Link's jersey: the first letters are bigger
    s = Image.new("RGBA", (1024, 128)); d = ImageDraw.Draw(s); F = [ImageFont.truetype("C:/Windows/Fonts/georgia.ttf", q) for q in (112, 84)]; t = "MISSING LINK"; size = lambda i: F[0 if i in (0, 8) else 1]
    wide = [size(i).getlength(ch) * .92 + 5 for i, ch in enumerate(t)]; x = (1024 - sum(wide)) / 2
    for i, ch in enumerate(t): d.text((x, 104), ch, font=size(i), fill="#efe6d2", stroke_width=1, stroke_fill="#efe6d2", anchor="ls"); x += wide[i]
    s.save(OUT/"mcc_hem.png", optimize=True)
if __name__ == "__main__":
    hem()
    for i in sys.argv[1:] or CREST: make(i)
