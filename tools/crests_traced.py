"""Three crests where the photo is too coarse to cut out (playtest: they looked off): traced over the photo, in the photo's own dots, and the letters set again.
Run: python tools/crests_traced.py [EST ODE MCC]     Writes assets/crests/<club>.png. "over" as a last word also saves a check picture beside the photo (shots/trace_<club>.png)"""
import cv2, numpy as np, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
from crests import ROOT, OUT, SIZE, SRC, rimmed, lab
PHOTO = ROOT/"research/downloads/local_teams"; Z = 2          # drawn twice as big, for smooth edges
def curve(p, n=10):                                          # a smooth closed line through these dots
    p = np.array(p, float); a, b, c = np.roll(p, 1, 0), np.roll(p, -1, 0), np.roll(p, -2, 0); out = []
    for t in np.linspace(0, 1, n, endpoint=False): out.append(.5 * (2*p + (b-a)*t + (2*a-5*p+4*b-c)*t*t + (3*p-a-3*b+c)*t**3))
    return np.stack(out, 1).reshape(-1, 2)
class Sheet:
    def __init__(s, w, h): s.im = Image.new("RGBA", (w * Z, h * Z)); s.d = ImageDraw.Draw(s.im)
    def shape(s, p, col, line=None, wide=0, soft=True):
        q = [tuple(v * Z) for v in (curve(p) if soft else np.array(p, float))]
        if line: s.d.line(q + q[:2], fill=line, width=round(wide * 2 * Z), joint="curve"); [s.d.ellipse((x - wide*Z, y - wide*Z, x + wide*Z, y + wide*Z), fill=line) for x, y in q]
        s.d.polygon(q, fill=col)
    def line(s, p, col, wide):
        q = np.array(p, float); m = len(q)
        if m > 2: k = np.vstack([2*q[0]-q[1], q, 2*q[-1]-q[-2]]); q = np.vstack([[.5*(2*k[i]+(k[i+1]-k[i-1])*t+(2*k[i-1]-5*k[i]+4*k[i+1]-k[i+2])*t*t+(3*k[i]-k[i-1]-3*k[i+1]+k[i+2])*t**3) for t in np.linspace(0, 1, 12)] for i in range(1, m)])
        q = [tuple(v * Z) for v in q]; s.d.line(q, fill=col, width=round(wide * Z), joint="curve"); [s.d.ellipse((x - wide*Z/2, y - wide*Z/2, x + wide*Z/2, y + wide*Z/2), fill=col) for x, y in (q[0], q[-1])]
    def dot(s, x, y, rx, ry, col): s.d.ellipse(((x-rx)*Z, (y-ry)*Z, (x+rx)*Z, (y+ry)*Z), fill=col)
def glyph(ch, font, axes=None):
    f = ImageFont.truetype(font, 400); im = Image.new("L", (900, 700)); ImageDraw.Draw(im).text((200, 100), ch, font=f, fill=255); return im.crop(im.getbbox())
def letters(sheet, text, font, quads, layers, thick=0):       # every letter stretched into its own four corners: top left, top right, bottom right, bottom left. layers: [(colour, how much wider)]
    W, H = sheet.im.size; m = np.zeros((H, W), np.float32)
    for ch, q in zip(text, quads):
        g = np.array(glyph(ch, font)); h, w = g.shape; M = cv2.getPerspectiveTransform(np.float32([(0, 0), (w, 0), (w, h), (0, h)]), np.float32(q) * Z); m = np.maximum(m, cv2.warpPerspective(g, M, (W, H), flags=cv2.INTER_AREA).astype(np.float32))
    for col, fat in layers:
        r = round((fat + thick) * Z); k = m if r <= 0 else cv2.dilate(m, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (2*r+1, 2*r+1))); k = cv2.GaussianBlur(k, (0, 0), 1.2 * Z)
        lay = Image.new("RGBA", (W, H), col); lay.putalpha(Image.fromarray(np.clip((k - 90) * 3.5, 0, 255).astype(np.uint8))); sheet.im.alpha_composite(lay)
    sheet.d = ImageDraw.Draw(sheet.im)
def flat(rgb, colours, soft):                                 # only these colours, with smooth edges
    L = cv2.cvtColor(rgb, cv2.COLOR_RGB2LAB).astype(np.float32); near = np.argmin([((L - lab([int(c[i:i+2], 16) for i in (1, 3, 5)])) ** 2 * (1, 1.6, 1.6)).sum(2) for c, _ in colours], axis=0)
    votes = np.array([cv2.GaussianBlur((near == i).astype(np.float32), (0, 0), soft) for i in range(len(colours))]); pal = np.array([[int(o[i:i+2], 16) for i in (1, 3, 5)] for _, o in colours], np.uint8); return pal[votes.argmax(0)]
def photo(name, box, w): im = Image.open(next(PHOTO.glob("*" + name + ".jpg"))).convert("RGB").crop(box); return im.resize((w, round(w * im.height / im.width)), Image.BICUBIC)
def finish(im, turn, id, rim, room=SIZE - 14):
    im = im.rotate(turn, Image.BICUBIC, expand=True); im = im.crop(im.getchannel("A").point(lambda v: 255 * (v > 60)).getbbox()); z = min(room / im.width, room / im.height); im = im.resize((round(im.width * z), round(im.height * z)), Image.LANCZOS)
    s = Image.new("RGBA", (SIZE, SIZE)); s.alpha_composite(im, ((SIZE - im.width) // 2, (SIZE - im.height) // 2)); rimmed(s, rim, 3).save(OUT/(id + ".png"), optimize=True)

BOLD = "C:/Windows/Fonts/arialbd.ttf"
def est():
    s = Sheet(1200, 1282); K, NAVY, SILVER, BONE, SHADE = "#19151a", "#232c78", "#dcdde8", "#efe2cf", "#c3ab95"
    # the sword, behind: guard, handle, blade
    s.shape([(138,238),(158,290),(205,335),(262,352),(300,338),(322,372),(300,404),(276,436),(222,460),(172,432),(150,360),(186,410),(222,424),(250,396),(212,372),(160,322)], BONE, K, 7)
    s.shape([(268,372),(300,350),(420,440),(440,500),(400,500)], BONE, K, 7); s.line([(300,385),(400,462)], SHADE, 10)
    s.shape([(640,760),(720,800),(800,862),(900,915),(1030,955),(1104,992),(1030,1012),(900,985),(780,920),(660,840)], BONE, K, 7); s.line([(690,815),(790,890),(900,948),(1040,985)], SHADE, 10)
    # the bone
    s.shape([(330,772),(470,690),(780,520),(900,430),(902,360),(942,322),(980,346),(984,372),(1022,384),(1020,436),(975,452),(935,440),(800,565),(520,745),(390,815),(330,830)], BONE, K, 7); s.line([(400,790),(560,700),(790,548),(925,425)], SHADE, 12)
    # the tails of the bandana
    s.shape([(205,532),(248,497),(330,497),(392,520),(420,560),(396,600),(372,668),(352,735),(334,752),(312,730),(296,655),(304,602),(290,578),(238,568)], NAVY, SILVER, 9); s.line([(318,575),(345,640),(338,715)], "#151b52", 7)
    # skull
    s.shape([(425,520),(560,540),(740,590),(772,625),(764,690),(790,732),(780,778),(742,798),(712,790),(704,820),(706,880),(690,908),(640,908),(585,890),(548,850),(530,800),(512,752),(470,722),(432,694),(420,640),(438,590)], BONE, K, 8)
    s.shape([(425,560),(450,600),(442,650),(470,700),(520,735),(548,800),(575,850),(560,860),(530,800),(505,748),(455,712),(428,670)], SHADE)
    s.shape([(385,440),(402,376),(462,352),(562,364),(664,398),(736,462),(778,545),(786,620),(766,640),(738,606),(690,612),(642,580),(590,556),(520,566),(452,548),(406,508)], NAVY, SILVER, 9)
    s.shape([(470,585),(512,612),(556,652),(566,684),(530,676),(494,650),(474,618)], K); s.shape([(618,694),(660,668),(742,634),(744,672),(716,712),(676,726),(638,716)], K)
    s.line([(452,572),(510,600),(570,646)], K, 6); s.line([(612,676),(670,648),(748,618)], K, 6)
    s.shape([(574,742),(580,700),(594,682),(612,702),(638,742),(634,754),(612,732),(600,718),(590,738)], K)
    s.line([(500,722),(530,742),(548,782),(584,838),(640,862),(684,852)], K, 7); s.line([(690,780),(696,820),(690,880)], K, 8); s.line([(668,800),(664,856)], K, 6); s.line([(560,790),(578,824)], K, 6); s.line([(604,830),(600,868)], K, 5); s.line([(634,840),(634,886)], K, 5); s.line([(760,716),(742,752),(706,772)], K, 6)
    # letters
    top = lambda t: (np.interp(t, [0, .25, .5, .75, 1], [206, 352, 500, 672, 822]), np.interp(t, [0, .25, .5, .75, 1], [158, 132, 140, 178, 236])); low = lambda t: (np.interp(t, [0, .25, .5, .75, 1], [240, 372, 512, 672, 838]), np.interp(t, [0, .25, .5, .75, 1], [324, 300, 298, 338, 424]))
    e = [(0, .13), (.15, .28), (.285, .415), (.44, .56), (.555, .715), (.70, .845), (.865, 1)]
    letters(s, "ESTEVAN", BOLD, [(top(a), top(b), low(b), low(a)) for a, b in e], [(K, 21), (SILVER, 15), (NAVY, 2)])
    r = [[(318,828),(432,842),(446,1052),(362,1010)], [(446,926),(520,934),(528,1050),(440,1044)], [(552,936),(578,938),(584,1058),(558,1056)], [(596,940),(682,952),(684,1066),(600,1060)], [(700,962),(752,970),(754,1074),(702,1068)], [(766,976),(822,984),(832,1086),(770,1078)], [(832,884),(972,878),(984,1080),(846,1082)]]
    letters(s, "RAIDERS", BOLD, r, [(K, 28), (SILVER, 22), (NAVY, 3)]); return s.im, 5.5, "#19151a", photo("estevan_a", (262,168,350,262), 1200)
def ode():
    big = Image.open(SRC/"ODE_big.png").convert("RGB"); f = 1200 / 640; im = big.crop((60, 60, 700, 700)).resize((1200 * Z, 1200 * Z), Image.BICUBIC); a = cv2.bilateralFilter(np.array(im), 9, 30, 6)
    out = Image.fromarray(flat(a, [("#2a2a2c", "#19191c"), ("#8b8f92", "#8f9498"), ("#d9dad8", "#f4f3f0"), ("#f3efe9", "#f4f3f0"), ("#cfae9f", "#f4f3f0"), ("#dc3040", "#dd2532"), ("#b02a35", "#dd2532")], 2.4))
    m = Image.new("L", out.size); d = ImageDraw.Draw(m)          # what belongs to him: everything else is shirt
    man = [(262,440),(272,350),(330,290),(420,270),(500,290),(580,350),(650,410),(700,405),(735,368),(768,385),(772,450),(745,510),(710,540),(782,540),(840,480),(905,355),(975,375),(972,420),(905,560),(895,630),(868,668),(950,680),(940,705),(870,722),(890,760),(870,800),(810,836),(770,805),(690,880),(690,930),(630,960),(592,935),(600,860),(590,800),(585,900),(550,970),(492,1008),(520,920),(515,900),(490,925),(420,935),(345,935),(230,940),(195,880),(400,860),(425,810),(430,735),(350,765),(285,725),(290,690),(330,640),(320,580)]
    words = [[(20,440),(90,370),(240,190),(420,95),(560,70),(650,70),(645,222),(540,225),(440,240),(330,295),(262,362),(170,470),(130,515),(40,500)], [(490,1040),(600,965),(700,925),(810,850),(880,815),(960,700),(1040,650),(1100,680),(1090,760),(960,870),(800,980),(560,1125)]]
    g = cv2.GaussianBlur(cv2.cvtColor(a, cv2.COLOR_RGB2GRAY), (0, 0), 2.2).astype(np.float32); w = Image.new("L", out.size); [ImageDraw.Draw(w).polygon([(x * Z, y * Z) for x, y in q], fill=255) for q in words]
    [ImageDraw.Draw(w).ellipse((x * Z - 30, y * Z - 30, x * Z + 30, y * Z + 30), fill=0) for x, y in ((536,1118),)]
    ink = Image.fromarray((np.clip((118 - g) / 22, 0, 1) * (np.array(w) > 0) * 255).astype(np.uint8)); black = Image.new("RGBA", out.size, "#19191c"); black.putalpha(ink)
    d.polygon([(x * Z, y * Z) for x, y in man], fill=255); m = m.filter(ImageFilter.GaussianBlur(2)); out.putalpha(m); s = Sheet(1200, 1200); s.im.alpha_composite(black); s.im.alpha_composite(out); return s.im, -35.5, "#f4f4f2", photo("odessa_white", (830,1115,990,1275), 1200)
def mcc():
    s = Sheet(1200, 1450); K, RED, CREAM, GREY = "#1b191c", "#c62f47", "#d6d2c8", "#b3aea5"
    p = photo("missing_link", (180,850,420,1140), 1200); H1, H2, F, DK, HAIR = "#8f8b91", "#dad6d5", "#b7b2b5", "#565157", "#29262a"
    # the man: hair, face, mouth, body
    s.line([(664,400),(640,450),(618,540),(612,640)], K, 20); s.line([(636,600),(628,680),(640,770)], K, 26)
    s.shape([(730,905),(770,900),(890,930),(900,985),(880,1090),(842,1190),(806,1300),(788,1392),(758,1394),(750,1340),(676,1336),(708,1286),(716,1190),(722,1010)], HAIR, soft=False)
    s.line([(676,905),(745,915)], K, 22)
    s.shape([(812,336),(872,366),(968,386),(1064,430),(1100,556),(1112,650),(1084,716),(1096,800),(1070,872),(1052,968),(1012,974),(976,930),(920,962),(872,940),(792,930),(722,900),(672,870),(644,780),(642,650),(650,560),(676,470),(740,398)], HAIR)
    for q in ([(1040,420),(1082,404),(1072,450)], [(1080,500),(1118,520),(1098,560)], [(1090,620),(1128,650),(1092,690)], [(1080,740),(1118,790),(1080,820)], [(1070,850),(1086,908),(1050,900)], [(1044,930),(1056,990),(1016,960)], [(1000,950),(990,990),(966,930)], [(700,410),(686,380),(730,402)], [(650,500),(616,500),(660,540)], [(646,720),(604,700),(650,760)], [(650,800),(630,850),(676,850)]): s.shape(q, HAIR, soft=False)
    for q, w, c in (([(664,560),(690,470),(752,402)], 9, H2), ([(706,560),(740,480),(800,420)], 8, DK), ([(840,440),(858,428),(884,446)], 7, H1), ([(1050,470),(1078,560),(1086,660)], 8, H1), ([(1040,850),(1034,910),(1026,955)], 13, H1), ([(1068,780),(1062,830)], 9, H1), ([(1010,860),(1000,920)], 9, DK), ([(960,410),(1020,450),(1050,520)], 7, DK), ([(674,700),(684,800),(706,850)], 9, DK)): s.line(q, c, w)
    s.shape([(776,582),(806,520),(836,480),(850,520),(872,560),(884,586),(906,530),(900,480),(926,512),(944,560),(962,500),(990,540),(1012,574),(960,594),(912,612),(900,650),(884,740),(862,744),(856,650),(836,606)], H2, soft=False)
    s.line([(858,500),(880,560),(884,600)], K, 9); s.line([(940,500),(950,570)], K, 7)
    s.shape([(694,738),(730,770),(800,784),(870,766),(950,780),(1002,756),(998,836),(958,900),(900,938),(826,922),(750,880),(706,826)], F); s.shape([(846,740),(870,716),(898,742),(890,772),(858,772)], H2)
    s.shape([(728,790),(790,800),(870,790),(976,788),(960,834),(916,878),(872,890),(812,856),(764,820)], K); s.shape([(850,850),(896,822),(940,822),(916,862),(874,874)], H1)
    for q in ([(772,802),(802,804),(796,832),(778,824)], [(826,802),(852,800),(850,828),(832,826)], [(880,798),(902,796),(896,816)], [(930,796),(950,794),(940,814)]): s.shape(q, "#f6f3ee", soft=False)
    s.shape([(764,922),(830,930),(890,924),(888,990),(866,1076),(832,1118),(796,1112),(768,1060),(758,990)], F); s.shape([(776,930),(810,936),(800,1020),(774,1010)], H2); s.dot(804, 1072, 17, 18, K)
    s.shape([(928,960),(964,950),(984,1040),(1000,1130),(1022,1200),(944,1186),(962,1130),(944,1050)], CREAM, K, 7, soft=False); s.line([(962,1136),(998,1140)], K, 6)
    # the dog, a bulldog with his fists up (clearest on the second jersey in the photo): legs, waist, fists, chest, head, mouth
    s.shape([(192,1262),(246,1262),(250,1340),(244,1370),(196,1370),(188,1340)], F, K, 9, soft=False); s.shape([(272,1262),(326,1256),(324,1340),(330,1362),(280,1366),(274,1340)], F, K, 9, soft=False)
    s.shape([(140,1170),(360,1170),(336,1262),(306,1300),(250,1290),(196,1300),(166,1258)], K); s.shape([(214,1206),(262,1188),(314,1206),(306,1262),(258,1290),(222,1266)], H2)
    s.shape([(96,1090),(140,1070),(170,1110),(150,1190),(116,1222),(92,1190)], H2, K, 9); s.shape([(16,1112),(34,1070),(70,1054),(112,1072),(124,1110),(104,1146),(62,1158),(26,1144)], F, K, 9)
    s.shape([(340,1090),(372,1040),(420,1080),(436,1130),(396,1172),(350,1170)], H2, K, 9); s.shape([(392,1040),(440,1030),(480,1064),(486,1110),(450,1142),(402,1130),(384,1084)], "#5f6660", K, 9)
    for q in ([(40,1096),(60,1084),(76,1096)], [(58,1124),(80,1112),(98,1120)], [(412,1066),(436,1058),(452,1074)], [(420,1100),(444,1090),(462,1104)]): s.line(q, K, 8)
    s.shape([(138,1096),(176,1060),(330,1060),(366,1100),(360,1168),(306,1204),(250,1186),(196,1204),(142,1168)], H2, K, 9); s.line([(252,1110),(250,1176)], F, 10); s.line([(170,1160),(210,1176),(240,1160)], F, 10); s.line([(266,1160),(296,1176),(334,1158)], F, 10)
    s.shape([(132,880),(160,836),(204,816),(250,824),(300,816),(334,836),(352,880),(350,940),(368,1000),(364,1060),(334,1096),(250,1080),(170,1096),(136,1062),(130,1000),(148,940)], F, K, 10)
    s.shape([(140,880),(104,914),(100,872),(134,832),(178,820),(168,850)], F, K, 9); s.shape([(318,826),(326,794),(358,786),(376,812),(364,846),(342,862)], DK, K, 9)
    s.shape([(166,1000),(200,966),(250,980),(300,966),(338,1000),(330,1024),(250,1010),(174,1026)], H2)                       # the upper lip, over the mouth
    s.shape([(160,1046),(196,1022),(250,1014),(306,1022),(344,1046),(336,1088),(300,1072),(250,1066),(200,1072),(168,1088)], "#a32235", K, 9); s.line([(200,1052),(250,1044),(302,1052)], "#d4485a", 12)
    s.shape([(186,1066),(198,1066),(196,1038)], "#f6f3ee", soft=False); s.shape([(304,1066),(316,1066),(308,1038)], "#f6f3ee", soft=False)
    s.line([(168,896),(200,884),(238,914)], K, 15); s.line([(264,914),(300,884),(334,896)], K, 15); s.shape([(180,906),(214,902),(228,922),(196,926)], "#f6f3ee"); s.shape([(276,922),(290,902),(324,906),(308,926)], "#f6f3ee"); s.dot(210, 914, 8, 9, K); s.dot(294, 914, 8, 9, K)
    s.shape([(218,944),(250,932),(284,944),(274,970),(250,978),(228,970)], K); s.line([(196,850),(222,862)], K, 8); s.line([(280,862),(306,850)], K, 8); s.line([(250,840),(250,872)], K, 8)
    s.line([(196,946),(176,976),(152,1006)], K, 9); s.line([(306,946),(326,976),(350,1006)], K, 9)
    s.line([(362,1000),(386,950),(414,914)], K, 15)
    # eyes: two white rings in black
    for x, y in ((768,680),(960,690)): s.dot(x, y, 82, 78, K); s.dot(x, y, 47, 46, "#f6f3ee"); s.dot(x + (2 if x > 900 else -4), y, 21, 23, K)
    s.shape([(852,610),(890,610),(884,740),(858,740)], F, soft=False)
    # the cross
    s.shape([(284,104),(330,84),(536,74),(534,226),(748,186),(757,326),(548,372),(562,480),(640,800),(704,1080),(668,1156),(578,1158),(548,960),(486,740),(412,424),(300,452),(196,532),(126,344),(374,280),(332,122)], RED, soft=False)
    s.shape([(362,128),(492,118),(494,262),(704,222),(712,292),(500,340),(516,480),(596,800),(652,1066),(622,1096),(588,1060),(560,900),(512,700),(446,396),(306,408),(212,462),(178,364),(400,312)], CREAM, soft=False); s.shape([(388,136),(470,132),(466,250),(424,280)], GREY, soft=False); s.shape([(560,930),(612,930),(646,1062),(620,1090),(594,1052)], GREY, soft=False)
    s.line([(436,436),(502,712),(552,905)], "#6d2530", 5)
    n = [(212 + k * 78, 350 - k * 20) for k in range(6)]; letters(s, "HUNTER", str(ROOT/"assets/fonts/BarlowCondensed-Bold.ttf"), [((x, y), (x + 60, y - 15), (x + 70, y + 60), (x + 10, y + 75)) for x, y in n], [("#2a2628", 1)])
    # his hand on it, and the bits that fall off
    s.shape([(508,880),(532,860),(558,885),(556,925),(530,945),(508,920)], "#f3efe6", K, 6); s.line([(505,905),(500,950),(470,975),(448,955)], K, 14); s.line([(410,850),(440,838)], K, 12); s.line([(462,880),(478,890)], K, 13)
    return s.im, 0, "#f2efe6", p
if __name__ == "__main__":
    todo = [a for a in sys.argv[1:] if a != "over"] or ["EST", "ODE", "MCC"]
    for i in todo:
        im, turn, rim, ph = globals()[i.lower()]()
        finish(im, turn, i.lower(), rim)
        if "over" in sys.argv:
            b = Image.new("RGBA", (1000, 1000), {"EST": "#c22020", "ODE": "#efefec", "MCC": "#efede0"}[i]); b.alpha_composite(Image.open(OUT/(i.lower() + ".png")).resize((1000, 1000), Image.LANCZOS)); W = Image.new("RGB", (2000, 1210)); ph = ph.rotate(-35.5 if i == "ODE" else 5.5 if i == "EST" else 0, Image.BICUBIC); W.paste(ph, (0, 0)); W.paste(b.convert("RGB"), (1000, 0)); W.save(ROOT/f"shots/trace_{i.lower()}.png")
