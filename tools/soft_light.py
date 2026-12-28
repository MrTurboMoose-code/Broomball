"""The baked light on the ice without its grain, small: assets/arena*/soft_ice.png. view/shaders/ice.gdshader uses it for how dim a spot is.
Run it again after a new bake:  python tools/soft_light.py"""
import glob, os
import cv2, numpy as np
for p in glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "arena*", "light_ice.png")):
    x = cv2.imread(p).astype(np.float32)
    on = (x.max(2) > 3).astype(np.float32)                      # the empty part of the picture doesn't count
    w = cv2.GaussianBlur(on, (0, 0), 9)
    soft = cv2.GaussianBlur(x * on[..., None], (0, 0), 9) / np.maximum(w, 1e-3)[..., None]
    soft[w < 1e-3] = 0
    cv2.imwrite(p.replace("light_ice", "soft_ice"), np.clip(cv2.resize(soft, (256, 256), interpolation=cv2.INTER_AREA), 0, 255).round().astype(np.uint8))
    print(os.path.normpath(p))
