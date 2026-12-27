"""Textures for people, cloth, ice and the building, from the CC0 downloads in tools/blender (see CREDITS.md). Run: python tools/gen_look.py"""
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter
R = Path(__file__).resolve().parent; D = R / "blender/downloads/mat"; M = R / "blender/home/extensions/.user/blender_org/mpfb/data"; O = R.parent / "assets/look"; O.mkdir(exist_ok=True)
IMPORT = '''[remap]

importer="texture"
type="CompressedTexture2D"

[deps]

source_file="res://assets/look/%s"

[params]

compress/mode=%d
compress/high_quality=false
compress/lossy_quality=0.8
compress/normal_map=%d
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=true
detect_3d/compress_to=1
'''
def save(im, name, normal=False, mode=2):
    im.save(O / name, **({"quality": 92} if name.endswith("jpg") else {})); f = O / (name + ".import")
    if not f.exists(): f.write_text(IMPORT % (name, mode, 1 if normal else 0))
def pick(folder, part, size): f = next((D / folder).glob("*_%s.jpg" % part)); return Image.open(f).convert("RGB").resize((size, size), Image.LANCZOS)
if __name__ == "__main__":
    for n, s in {"m0": "young_caucasian_male/young_lightskinned_male_diffuse.png", "m1": "middleage_caucasian_male/middleage_lightskinned_male_diffuse.png", "m2": "young_african_male/young_darkskinned_male_diffuse.png",
                 "m3": "young_asian_male/*diffuse*.png", "f0": "young_caucasian_female/young_lightskinned_female_diffuse.png", "f1": "young_african_female/*diffuse*.png", "f2": "young_asian_female/*diffuse*.png"}.items():
        save(Image.open(next((M / "skins").glob(s))).convert("RGB").resize((1024, 1024), Image.LANCZOS), "skin_%s.jpg" % n)
    for c in ("brown", "blue"): save(Image.open(M / ("eyes/materials/%s_eye.png" % c)).convert("RGB").resize((256, 256), Image.LANCZOS), "eye_%s.png" % c)
    for src, n, z in (("eyebrows/eyebrow001/eyebrow001.png", "brow", 512), ("eyelashes/eyelashes01/eyelashes01.png", "lash", 512)):      # only the shape: the game picks the colour
        im = Image.open(M / src).convert("RGBA").resize((z, z), Image.LANCZOS); w = Image.new("RGBA", im.size, (255, 255, 255, 0)); w.putalpha(im.getchannel("A").point(lambda a, k=1.7 if n == "brow" else 1.0: min(255, int(a * k)))); save(w, n + ".png")
    for n, f, z in (("cloth", "Fabric030", 512), ("nylon", "Fabric061", 512), ("rubber", "Rubber004", 512), ("concrete", "Concrete034", 1024), ("steel", "CorrugatedSteel005", 1024), ("wood", "WoodFloor043", 1024), ("plastic", "Plastic010", 512)):
        save(pick(f, "NormalGL", z), n + "_n.jpg", True)
        if n in ("concrete", "wood", "steel"): save(pick(f, "Color", z), n + "_c.jpg")
        if n in ("concrete", "wood"): save(pick(f, "Roughness", z), n + "_r.jpg")

# soft wrinkles for sleeves and pants, tiling
rng = np.random.default_rng(3); N = 512; fx = np.fft.fftfreq(N)[:, None] * N; fy = np.fft.fftfreq(N)[None] * N
def field(ax, ay, p): k = np.hypot(fx * ax, fy * ay); k[0, 0] = 1; a = np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * k ** -p * np.exp(-(k / 26) ** 2)).real; return (a - a.mean()) / a.std()
h = np.abs(field(1, 2.6, 1.6)) ** .8 * .8 + field(1.5, 1, 2.0) * .5
def normal(h, s): gx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * s; gy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * s; n = np.stack([-gx, gy, np.ones_like(h)], -1); n /= np.linalg.norm(n, axis=-1, keepdims=True); return Image.fromarray(((n * .5 + .5) * 255).astype("uint8"))
if __name__ == "__main__": save(normal(h, 2.2), "wrinkle_n.jpg", True); print(sorted(p.name for p in O.glob("*.*g")))
