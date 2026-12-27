"""The crowd counting down the last five seconds: assets/sounds/chant5.wav to chant1.wav. Many computer voices on top of each other, none of them a real person's.
Needs the announcer's tools (see gen_voice.py) and the Qwen3-TTS CustomVoice model, which it gets by itself.   python tools/gen_chant.py"""
import os, subprocess, sys
HOME = os.environ["LOCALAPPDATA"].replace("\\", "/") + "/BroomballVoice"; ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace("\\", "/"); T = HOME + "/takes/chant"
WORDS = ["Five!", "Four!", "Three!", "Two!", "One!"]
MAKE = r'''
import sys, torch, soundfile as sf
from qwen_tts import Qwen3TTSModel
T, words = sys.argv[1], sys.argv[2:]
m = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-CustomVoice", device_map="cuda:0", dtype=torch.bfloat16)
who = [s for s in m.get_supported_speakers()]; torch.manual_seed(3); print(who)
how = ["A sports fan in a crowd, shouting at the top of their lungs, short and loud.", "Yelling excitedly with a whole crowd, one short shout."]
for h, ins in enumerate(how):
    for i, w in enumerate(words):
        a, sr = m.generate_custom_voice(text=[w]*len(who), speaker=who, language=["English"]*len(who), instruct=[ins]*len(who), max_new_tokens=40)
        for k, x in enumerate(a): sf.write(f"{T}/{5-i}_{h}{k}.wav", x, sr)
'''
def mix():
    import glob, numpy as np, wave
    r = np.random.default_rng(4); SR = 24000
    def rd(f): import scipy.io.wavfile as W; s, a = W.read(f); a = a.astype(float); return a/(abs(a).max()+1e-9)
    for n in range(5, 0, -1):
        V = []
        for f in sorted(glob.glob(f"{T}/{n}_*.wav")):
            a = rd(f); e = np.convolve(a**2, np.ones(480)/480, "same"); on = np.flatnonzero(e > .06*e.max()); a = a[max(on[0]-240, 0):on[-1]+1200]
            if .15*SR < len(a) < 1.0*SR: V.append(a/np.sqrt((a**2).mean()))
        out = np.zeros(int(1.15*SR)); print(n, len(V), "voices")
        for k in range(90):                                   # each voice many times: a bit higher or lower, a bit early or late, near or far
            a = V[r.integers(len(V))]; p = r.uniform(.86, 1.16); a = np.interp(np.arange(0, len(a)-1, p), np.arange(len(a)), a)[:int(.8*SR)]; at = int(abs(r.normal(.05, .035))*SR); g = r.uniform(.25, 1)**1.5
            c = np.exp(-np.arange(12)/r.uniform(.6, 4)); a = np.convolve(a, c/c.sum())[:len(out)-at]; out[at:at+len(a)] += a*g
        t = np.arange(int(.55*SR))/SR; hall = r.normal(size=len(t))*np.exp(-t*8); hall = np.convolve(hall, np.ones(6)/6, "same"); wet = np.convolve(out, hall)[:len(out)]; out = out/np.sqrt((out**2).mean()) + .55*wet/np.sqrt((wet**2).mean())
        out[-2400:] *= np.linspace(1, 0, 2400); out = np.tanh(out/np.abs(out).max()*1.6); out = (out/np.abs(out).max()*.89*32767).astype(np.int16)
        with wave.open(f"{ROOT}/assets/sounds/chant{n}.wav", "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(out.tobytes())
if __name__ == "__main__":
    os.makedirs(T, exist_ok=True)
    if "mix" not in sys.argv: subprocess.run([HOME + "/make/Scripts/python.exe", "-c", MAKE, T, *WORDS], check=True)
    mix()
