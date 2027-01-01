"""Makes the arena music with Stable Audio 3 (small-music), on this PC, nothing sent anywhere.
Run from the StableAudio project:  .venv\\Scripts\\python ..\\BroomballGame\\tools\\gen_music.py <folder for the takes> [takes] [only these ids...]
Then pick takes and finish them with tools/finish_music.py. Never sounds like a real band or song on purpose: the prompts name none."""
import os, sys, time
os.environ.setdefault("HF_HUB_OFFLINE", "1")
import numpy as np, soundfile as sf, torch
from stable_audio_3 import StableAudioModel

SR = 44100
TRACKS = {  # id: (what it sounds like, seconds)
    "stop_1": ("Instrumental hard rock arena anthem, huge distorted guitar riff, pounding drums, energetic hockey game hype music, starts at full energy, 140 BPM", 30),
    "stop_2": ("Instrumental stadium stomp and clap beat, big floor toms, hand claps, crowd energy, fuzzy electric guitar stabs, 100 BPM", 30),
    "stop_3": ("Instrumental electro house festival drop, punchy kick, big synth lead, high energy sports arena hype, 128 BPM", 30),
    "stop_4": ("Hockey arena electric organ, cheerful rising vamp, Hammond organ solo with drum beat, fun live sports crowd music, 130 BPM", 30),
    "stop_5": ("Instrumental fast punk rock, driving power chords, fast drums, upbeat and fun sports music, 170 BPM", 30),
    "stop_6": ("Instrumental hip hop hype beat, heavy brass stabs, booming 808 bass, hard drums, sports arena, 95 BPM", 30),
    "stop_7": ("Instrumental country rock party stomp, banjo and electric guitar, driving drums, rowdy small town hockey rink, 125 BPM", 30),
    "break_1": ("Instrumental upbeat classic rock, groovy guitar riff, bass and drums, feel good intermission music, 118 BPM", 60),
    "break_2": ("Instrumental funky upbeat dance pop, slap bass, bright synths, claps, intermission show music, 115 BPM", 60),
    "goal_1": ("Instrumental goal celebration anthem, euphoric arena rock, soaring guitar lead, huge drums, triumphant, crowd party, 135 BPM", 30),
    # behind the menus (playtest, R48): pump-up, but nothing too heavy or loud
    "menu_1": ("Instrumental driving indie rock, palm muted electric guitar, steady punchy drums, warm bass, building excitement before the big game, confident, clean mix, 120 BPM", 100),
    "menu_2": ("Instrumental sports broadcast theme, electronic rock, pulsing synth bass, tight drums, hopeful guitar melody, anticipation and excitement, clean mix, 124 BPM", 100),
    "menu_3": ("Instrumental groovy hip hop rock beat, funky guitar riff, boom bap drums, deep bass, swagger, pre-game locker room hype, relaxed energy, 98 BPM", 100),
    "menu_4": ("Instrumental upbeat garage rock, hand claps, catchy guitar hook, driving bass, energetic and fun, video game menu music, 132 BPM", 100),
}

out, takes = sys.argv[1], int(sys.argv[2]) if len(sys.argv) > 2 else 3
only = sys.argv[3:]
model = StableAudioModel.from_pretrained("small-music")
for name, (what, secs) in TRACKS.items():
    if only and name not in only:
        continue
    for k in range(takes):
        t = time.time()
        a = model.generate(prompt=what, duration=secs, seed=200 + k).detach().float().cpu().numpy()
        x = np.nan_to_num((a[0] if a.ndim == 3 else a).T)
        sf.write(f"{out}/{name}_{'abcdef'[k]}.wav", x / max(np.abs(x).max(), 1e-6) * 0.9, SR)
        print(name, k, f"{time.time() - t:.1f}s", flush=True)
