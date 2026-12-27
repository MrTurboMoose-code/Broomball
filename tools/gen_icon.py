"""Puts the Blender picture (tools/blender/icon.py) on a badge. Run: python tools/gen_icon.py"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
R = Path(__file__).resolve().parent.parent; N = 512
y, x = np.mgrid[0:N, 0:N] / N; g = np.clip(1 - np.hypot(x - .4, y - .3), 0, 1)[..., None]
bg = Image.fromarray((np.array([8, 16, 34]) + g * np.array([26, 62, 120])).clip(0, 255).astype("uint8")).convert("RGBA"); d = ImageDraw.Draw(bg)
d.polygon([(0, N * .80), (N, N * .66), (N, N), (0, N)], fill=(226, 234, 242, 255)); d.polygon([(0, N * .80), (N, N * .66), (N, N * .69), (0, N * .83)], fill=(255, 107, 18, 255))
art = Image.open(R / "tools/blender/out/icon.png").convert("RGBA"); sh = Image.new("RGBA", (N, N), (0, 0, 0, 0)); sh.paste((4, 10, 24, 150), (14, 18), art.split()[3].crop((0, 0, N, N))); bg.alpha_composite(sh.filter(ImageFilter.GaussianBlur(12))); bg.alpha_composite(art)
m = Image.new("L", (N, N), 0); ImageDraw.Draw(m).rounded_rectangle([8, 8, N - 9, N - 9], 96, fill=255); out = Image.new("RGBA", (N, N), (0, 0, 0, 0)); out.paste(bg, (0, 0), m)
out = out.resize((256, 256), Image.LANCZOS); out.save(R / "assets/icon.png"); out.save(R / "assets/icon.ico", sizes=[(16, 16), (32, 32), (48, 48), (64, 64), (256, 256)])
