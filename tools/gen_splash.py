"""The picture a phone shows while the game loads: assets/splash.png. python tools/gen_splash.py"""
from PIL import Image, ImageDraw, ImageFont
im = Image.new("RGB", (1560, 720), (18, 26, 41))
f = ImageFont.truetype("assets/fonts/BarlowCondensed-ExtraBoldItalic.ttf", 170)
d = ImageDraw.Draw(im)
w = d.textlength("BROOMBALL", font=f)
d.text(((1560 - w) / 2, 235), "BROOMBALL", font=f, fill=(242, 245, 250))
d.rectangle(((1560 - 180) / 2, 450, (1560 + 180) / 2, 460), fill=(255, 107, 18))
im.save("assets/splash.png")
