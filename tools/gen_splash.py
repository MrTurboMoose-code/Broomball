"""The picture while the game loads: assets/splash.png. python tools/gen_splash.py
The ball on the broom (tools/splash_shot.jpg, taken in the game by tools/splash_shot.gd) in a dark rink with one light on it.
Without the name: that comes in with the ball in the start, so it mustn't be on this one already (playtest, R48)."""
import numpy as np
from PIL import Image
DARK = np.array([8, 11, 20.0])          # the colour the start begins with, and what's round the picture
im = np.asarray(Image.open("tools/splash_shot.jpg").convert("RGB")).astype(float)
h, w = im.shape[:2]
y, x = np.mgrid[0:h, 0:w]
d = np.hypot((x / w - 0.512) / 0.30, (y / h - 0.60) / 0.62)        # from the middle of the light, 1 = its edge
light = np.clip(1.0 - d, 0.0, 1.0); light = light * light * (3 - 2 * light)
light = 0.07 + 0.93 * np.clip(light * 1.25, 0.0, 1.0)
cool = np.array([0.90, 0.96, 1.08])
out = DARK + im * cool * light[..., None] * 0.92
Image.fromarray(np.clip(out, 0, 255).astype("uint8")).save("assets/splash.png", optimize=True)
