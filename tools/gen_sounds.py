"""Makes every sound from scratch that nobody has picked a better one for. Run: python tools/gen_sounds.py
Sounds that come often are made three times, a little different each time (tap.wav, tap_2.wav, tap_3.wav): the game never plays the same one twice running."""
import json, wave
from pathlib import Path
import numpy as np
from scipy.signal import butter, lfilter
R = 44100; OUT = Path(__file__).resolve().parent.parent / "assets" / "sounds"; OUT.mkdir(parents=True, exist_ok=True)
rng = np.random.default_rng(5)
T = lambda s: np.arange(int(R*s))/R
noise = lambda s: rng.uniform(-1, 1, int(R*s))
def band(x, lo, hi): b, a = butter(2, [lo/(R/2), hi/(R/2)], "band"); return lfilter(b, a, x)
def dec(s, k): return np.exp(-T(s)*k)
P = 1.0                                              # pitch of the version being made
def tone(f, s, k, bend=0): t = T(s); f, bend = f*P, bend*P; return np.sin(2*np.pi*(f*t + bend*(np.exp(-t*40)-1)/-40))*np.exp(-t*k)
PICKED = {k for k in json.loads((Path(__file__).parent/"samples"/"picks.json").read_text(encoding="utf8")) if k[0] != "_"}      # playtest picked better ones: tools/samples/use.py makes those
def save(n, x, peak=.9):
    if n.split("_")[0] in PICKED: return
    x = x/np.max(np.abs(x))*peak; f = int(R*.004); x[-f:] *= np.linspace(1, 0, f); x[:20] *= np.linspace(0, 1, 20)
    with wave.open(str(OUT/f"{n}.wav"), "wb") as w: w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x*32767).astype("<i2").tobytes())
def many(n, make):
    global P
    for k, P in enumerate((1.0, .94, 1.055)): save(n if k == 0 else f"{n}_{k+1}", make())
    P = 1.0
hollow = lambda f, s, k: tone(f, s, k, f*.6) + .45*tone(f*2.3, s, k*1.6) + .2*tone(f*3.7, s, k*2.4)
many("tap", lambda: hollow(300, .10, 45) + .35*band(noise(.10), 800, 4000)*dec(.10, 120))
many("strike", lambda: hollow(190, .22, 22) + .9*band(noise(.22), 500, 5000)*dec(.22, 60))
many("kick", lambda: hollow(140, .18, 28) + .4*band(noise(.18), 200, 1500)*dec(.18, 50))
many("bounce", lambda: hollow(240, .16, 32) + .15*band(noise(.16), 1500, 6000)*dec(.16, 90))
many("board", lambda: tone(95, .35, 13, 60) + .8*band(noise(.35), 120, 1400)*dec(.35, 24) + .3*hollow(230, .35, 28))
many("glass", lambda: .7*band(noise(.4), 400, 2600)*dec(.4, 16) + tone(170, .4, 12) + .3*tone(610, .4, 14))
save("post", sum(a*tone(f, 1.0, k) for f, a, k in [(1180, 1, 5), (2710, .6, 7), (4350, .35, 9), (690, .4, 6)]))
many("net", lambda: band(noise(.28), 900, 6000)*dec(.28, 15)*np.clip(T(.28)*60, 0, 1))
t = T(.75); save("whistle", (np.sin(2*np.pi*2350*t + 6*np.sin(2*np.pi*34*t)) + .25*band(noise(.75), 2000, 5000))*np.minimum(1, np.minimum(t*40, (0.75-t)*14)))
t = T(1.5); save("buzzer", sum(np.sign(np.sin(2*np.pi*f*t))/3 for f in (185, 233, 277))*np.minimum(1, (1.5-t)*8))
many("step", lambda: .66*(lambda x: x/np.max(np.abs(x)))(tone(95, .09, 55) + .5*band(noise(.09), 250, 1100)*dec(.09, 65)))
# a rubber sole scuffing on ice: soft, low and no note to it (round 4: the old one was a shrill chirp)
s = .22; save("squeak", band(noise(s), 250, 1100)*np.sin(np.pi*np.clip(T(s)/s, 0, 1))**1.5*(1 + .5*np.sin(2*np.pi*38*T(s))), .5)
many("fall", lambda: tone(75, .4, 14) + .7*band(noise(.4), 300, 3500)*dec(.4, 12))
many("whiff", lambda: band(noise(.2), 500, 2600)*np.sin(np.pi*T(.2)/.2)**2)
many("save", lambda: hollow(130, .24, 24) + .8*band(noise(.24), 300, 2200)*dec(.24, 36))
many("hand", lambda: hollow(210, .1, 45) + .9*band(noise(.1), 700, 3500)*dec(.1, 80))
many("body", lambda: hollow(120, .15, 32) + .5*band(noise(.15), 200, 1200)*dec(.15, 45))
n = band(noise(4.5), 60, 500); f = int(R*.5); n[:f] = n[:f]*np.linspace(0, 1, f) + n[-f:]*np.linspace(1, 0, f); save("arena", n[:-f] + .3*np.sin(2*np.pi*60*T(4.5))[:-f], .6)
many("hit", lambda: tone(70, .3, 16, 50) + .9*band(noise(.3), 150, 1100)*dec(.3, 26) + .35*band(noise(.3), 1200, 4500)*dec(.3, 60))
save("tip", hollow(420, .09, 50) + .4*band(noise(.09), 900, 3500)*dec(.09, 110), .8)
# the crowd: many overlapping soft voices (noise shaped like vowels, each drifting on its own). "crowd" loops, "cheer" swells and dies away
def voices(s, n, lift=0):
    out = np.zeros(int(R*s)); tt = T(s)
    for k in range(n):
        f = rng.uniform(280, 620)*(1+lift); v = band(noise(s), f, f*1.5) + .5*band(noise(s), f*2.1, f*2.7)
        rate = rng.uniform(.5, 2.2); out += v*(.35 + .65*np.sin(np.pi*rate*tt + rng.uniform(0, 6))**2)
    return out
n = voices(8.5, 14); f = int(R*.5); w = np.linspace(0, 1, f); n[:f] = n[:f]*np.sqrt(w) + n[-f:]*np.sqrt(1-w); save("crowd", n[:-f], .5)
# people really using their voices: many throats, each a buzz at its own pitch, shaped by an open mouth
def throats(s, n, low, high, glide, mouth, start=.25):
    out = np.zeros(int(R*s)); tt = T(s)
    for k in range(n):
        f = np.exp(rng.uniform(np.log(low), np.log(high)))*glide(np.clip(tt - rng.uniform(0, start), 0, s))*(1 + .012*np.sin(2*np.pi*rng.uniform(4, 6.5)*tt + rng.uniform(0, 6)))
        ph = np.cumsum(f)/R + rng.uniform(); v = 2*(ph % 1) - 1 + .25*rng.uniform(-1, 1, len(tt)); a = np.clip((tt - rng.uniform(0, start))*8, 0, 1)
        out += v*a*rng.uniform(.4, 1)
    return sum(g*band(out, lo, hi) for lo, hi, g in mouth)
def claps(s, rate, env):
    out = np.zeros(int(R*s) + 4000)
    for k in range(int(rate*s)):
        at = rng.uniform(0, s); e = np.interp(at, *env)
        if rng.uniform() < e: c = band(noise(.05), rng.uniform(500, 900), rng.uniform(1500, 2600))*dec(.05, rng.uniform(70, 130)); i = int(at*R); out[i:i+len(c)] += c*rng.uniform(.3, 1)
    return out[:int(R*s)]
unit = lambda x: x/np.max(np.abs(x))
s = 1.9; tt = T(s); save("ooh", unit(throats(s, 34, 105, 260, lambda t: 1.10 - .22*np.clip(t/1.3, 0, 1), [(280, 480, 1), (720, 980, .35)]))*np.minimum(1, tt*7)*np.exp(-np.clip(tt - .55, 0, 9)*2.6), .7)
s = 2.2; tt = T(s); save("groan", unit(throats(s, 30, 95, 210, lambda t: 1.05 - .33*np.clip(t/1.5, 0, 1), [(420, 640, 1), (850, 1150, .35)]))*np.minimum(1, tt*5)*np.exp(-np.clip(tt - .7, 0, 9)*2.2), .65)
s = 3.2; save("clap", claps(s, 340, ([0, .25, 1.6, s], [.2, 1, .8, 0])), .7)
# a goal: two big air horns up in the rafters, a deep one and one above it, a little out of tune with each other, that sag as the air runs out, with the hall ringing after
s = 4.6; tt = T(s); on = 2.9; h = 0
sag = 1 - .05*np.exp(-tt*22) - .03*np.clip((tt - on + .25)/.4, 0, 1)
for f, a in ((116.5, 1), (117.6, .7), (146.8, .8), (147.9, .5), (174.6, .75), (233.1, .35)):
    ph = 2*np.pi*f*np.cumsum(sag)/R; h = h + a*np.tanh(2.6*(np.sin(ph) + .45*np.sin(2*ph + .6) + .25*np.sin(3*ph + 1.1)))
h = h*np.minimum(1, tt*22)*np.clip((on - tt)*9, 0, 1)*(1 + .05*np.sin(2*np.pi*27*tt)); h = .75*band(h, 80, 1500) + .35*band(h, 1200, 3600); wet = np.zeros_like(h)
for at, g in ((.031, .34), (.047, .30), (.071, .27), (.103, .24), (.149, .20), (.211, .17), (.307, .13), (.433, .10), (.601, .07), (.83, .045), (1.13, .025)): i = int(R*at); wet[i:] += g*h[:-i]      # the walls
x = h + band(wet, 80, 1800); save("horn", np.tanh(2.1*x/np.max(np.abs(x))), .95)      # pressed together, so it is louder without being higher
# the bench knocks their brooms on the boards; a glove on a glove; a sole sliding sideways over the ice
s = 1.5; c = np.zeros(int(R*s))
for k in range(16): i = int(R*(k*.085 + rng.uniform(0, .03))); n = (hollow(rng.uniform(170, 260), .12, 42) + .5*band(noise(.12), 400, 2500)*dec(.12, 80))*rng.uniform(.4, 1); n = n[:len(c) - i]; c[i:i+len(n)] += n
save("rap", c, .8)
many("pat", lambda: .7*unit(tone(150, .08, 60) + .9*band(noise(.08), 400, 1900)*dec(.08, 75)))
s = .45; many("slide", lambda: .6*unit(band(noise(s), 260, 1700)*np.sin(np.pi*T(s)/s)**1.3*(1 + .35*np.sin(2*np.pi*27*T(s)))))
s = 4.0; tt = T(s); save("cheer", (unit(voices(s, 22, .35)) + .55*unit(throats(s, 30, 150, 380, lambda t: .92 + .16*np.clip(t/.5, 0, 1), [(620, 900, 1), (1050, 1400, .5)], .5)) + .5*unit(claps(s, 120, ([0, .5, 2.4, s], [0, 1, .8, .1]))))*np.minimum(1, tt*4)*np.where(tt < 1.4, 1, np.exp(-(tt-1.4)*1.3)), .8)
# a frozen ball splitting: a sharp dry snap with a lower thump under it, then the halves clattering
s = .5; c = 1.2*band(noise(s), 900, 7000)*dec(s, 85) + .8*hollow(165, s, 26) + .5*hollow(620, s, 60)
for at, k in ((.13, .30), (.21, .18), (.30, .10)): i = int(R*at); n = band(noise(s), 500, 3500)*dec(s, 95); c[i:] += k*n[:len(c)-i]
save("crack", c)
