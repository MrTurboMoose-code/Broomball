"""The whistle playtest picked, as low and as long as a real one (measured in a filmed game, R48: 2500 Hz, about a second, 21 flutters a second; the picked one was 2900 Hz and 0.4 s).
python tools/samples/long_whistle.py    then picks.json says "low_1" and use.py puts it in. Needs sound_samples (not in git)."""
import glob, wave
import numpy as np
HZ, SECS = 2500.0, 1.0
D = glob.glob("sound_samples/*_whistle")[0]
w = wave.open(D + "/made_1.wav"); sr = w.getframerate(); x = np.frombuffer(w.readframes(w.getnframes()), "<i2").astype(float).reshape(-1, w.getnchannels()).mean(1) / 32768
def top(x):                                                    # the note: it wobbles with the flutter, so the middle of it and not the strongest line in it
    s = np.abs(np.fft.rfft(x * np.hanning(len(x)), 2**19)) ** 2; f = np.fft.rfftfreq(2**19, 1 / sr); s[(f < 1500) | (f > 4000)] = 0; c = np.cumsum(s); return f[np.searchsorted(c, c[-1] / 2)]
def env(x, ms=6): n = int(sr * ms / 1000); return np.sqrt(np.convolve(x * x, np.ones(n) / n, "same"))
was = top(x); k = HZ / was
y = np.interp(np.arange(0, len(x) - 1, k), np.arange(len(x)), x)        # played slower: lower and longer, the flutter too
e = env(y); on = np.flatnonzero(e > e.max() * 0.35); a, b = on[0], on[-1]
s0, s1 = a + int(sr * 0.10), b - int(sr * 0.05)                # the steady part, gone through again until it's long enough
fade = int(sr * 0.03)
def seam(tail, start):                                         # the place near the start of it that fits the end best, so there's no click or beat in it
    best = max(range(start, min(start + int(sr * 0.06), s1 - 4 * fade)), key=lambda q: float(np.dot(y[q:q + fade], tail)) / (np.linalg.norm(y[q:q + fade]) + 1e-9)); return best
out = y[:s1].copy(); need = int(sr * SECS) + a - (b - s1)
c = np.linspace(0, 1, fade)
while len(out) < need:
    q = seam(out[-fade:], s0); piece = y[q:s1].copy()
    out[-fade:] = out[-fade:] * (1 - c) + piece[:fade] * c; out = np.r_[out, piece[fade:]]
out = out[:max(need, s1)]; rest = y[s1 - fade:]
out[-fade:] = out[-fade:] * (1 - c) + rest[:fade] * c; out = np.r_[out, rest[fade:]]
out = out / np.abs(out).max() * 0.9
o = wave.open(D + "/low_1.wav", "wb"); o.setnchannels(1); o.setsampwidth(2); o.setframerate(sr); o.writeframes((out * 32767).astype("<i2").tobytes()); o.close()
e = env(out); on = np.flatnonzero(e > e.max() * 0.2); z = e[on[0]:on[-1]] - e[on[0]:on[-1]].mean(); f = np.abs(np.fft.rfft(z * np.hanning(len(z)), 2**20)); g = np.fft.rfftfreq(2**20, 1 / sr); f[(g < 8) | (g > 60)] = 0
print(f"was {was:.0f} Hz {len(x)/sr:.2f} s   now {top(out):.0f} Hz, {(on[-1]-on[0])/sr:.2f} s, flutter {g[f.argmax()]:.0f} a second")
