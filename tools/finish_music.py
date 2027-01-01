"""Turns the chosen takes from gen_music.py into the game's music: starts on a loud beat, all equally loud, short fade out.
Run: python tools/finish_music.py <folder with the takes>      Needs ffmpeg."""
import subprocess, sys, tempfile
from pathlib import Path
import numpy as np
from scipy.io import wavfile

PICK = {"stop_1": "c", "stop_2": "c", "stop_3": "a", "stop_4": "a", "stop_5": "b", "stop_6": "b", "stop_7": "a", "break_1": "c", "break_2": "c", "goal_1": "c",
        "menu_1": "a", "menu_2": "a", "menu_3": "b"}
LOUD = -17.0        # average level in dB
OUT = Path(__file__).resolve().parent.parent / "assets" / "music"
OUT.mkdir(parents=True, exist_ok=True)

for name, take in PICK.items():
    if not (Path(sys.argv[1]) / f"{name}_{take}.wav").exists():      # only the ones in that folder
        continue
    raw = tempfile.mktemp(suffix=".wav")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", str(Path(sys.argv[1]) / f"{name}_{take}.wav"), "-c:a", "pcm_s16le", raw], check=True)
    sr, x = wavfile.read(raw)
    x = x.astype(float) / 32768
    m = np.abs(x).mean(1)
    h = sr // 100
    e = np.array([np.sqrt((m[i:i + h] ** 2).mean()) for i in range(0, len(m) - h, h)])
    sec = np.convolve(e, np.ones(100) / 100, "valid")                     # how loud the second after each point is
    good = np.where(sec > sec.mean() * 0.9)[0]
    first = int(good[0]) if len(good) else 0
    jump = np.diff(e, prepend=0)[first:first + 100]
    first += int(jump.argmax())                                          # the strongest beat within that second
    x = x[max(first * h - sr // 100, 0):]
    x *= 10 ** (LOUD / 20) / np.sqrt((x ** 2).mean())
    x = np.tanh(x * 1.05) / 1.05                                         # rounds off the few peaks that stick out
    f = sr // 100
    x[:f] *= np.linspace(0, 1, f)[:, None]
    f = int(sr * 1.5)
    x[-f:] *= np.linspace(1, 0, f)[:, None]
    wavfile.write(raw, sr, (np.clip(x, -1, 1) * 32767).astype(np.int16))
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", raw, "-c:a", "libvorbis", "-q:a", "3", "-map_metadata", "-1", str(OUT / f"{name}.ogg")], check=True)
    Path(raw).unlink()
    print(f"{name}  take {take}  from {first / 100:.1f} s, {len(x) / sr:.0f} s long, peak {np.abs(x).max():.2f}, {(OUT / f'{name}.ogg').stat().st_size // 1024} KB")
