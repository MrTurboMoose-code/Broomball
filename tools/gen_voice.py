"""Makes the announcer's voice from data/announcer.json: assets/voice/*.ogg. Free, and all on this PC (Qwen3-TTS, Apache 2.0).

  python tools/gen_voice.py                     everything that's new or changed
  python tools/gen_voice.py only=goal,shot      just these moments
  python tools/gen_voice.py again=goal_3_m      this one again, another try
  python tools/gen_voice.py name "Smithers" "Smitthers=how it sounds"     names for this PC only, in the announcer folder beside your settings

The voice is copied from the six clips playtest picked (voice A, D209): %LOCALAPPDATA%/BroomballVoice/refs. That folder also has the two programs:
make (qwen-tts, torch with CUDA) and check (faster-whisper, sherpa-onnx, soundfile), and speaker.onnx (wespeaker resnet34).
Every clip is listened to by a speech checker: are the words right, and is it still the same man? If not, another try, four at most.
Nothing is stretched and no pitch is changed (D209): only the quiet at the ends is cut off and the loudness set.
"""
import difflib, glob, hashlib, json, os, re, subprocess, sys, time
PICKY = .85 if any(a.startswith("again=") for a in sys.argv) else .6      # names made again have to be better
HOME = os.environ["LOCALAPPDATA"].replace("\\", "/") + "/BroomballVoice"
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__))).replace("\\", "/")
OUT, TAKES, TRIES = ROOT + "/assets/voice", HOME + "/takes", 4
REF = {"calm": ("1_faceoff", "Good evening everybody, and welcome to broomball! We're just about set for the opening face-off."),
       "quick": ("2_play", "Friesen has it on the left side, gives it to Hnatiuk, back to Friesen, he's looking for some room."),
       "big": ("3_save", "Baker winds up, he shoots! Oh, what a save! How did he get a piece of that one?"),
       "goal": ("4_goal", "Hnatiuk, in front, shoots, he scores! What a goal by Blair Hnatiuk!")}
LOUD = {"calm": .10, "quick": .115, "big": .135, "goal": .15}
SHE = {"He": "She", "he": "she", "His": "Her", "his": "her", "Him": "Her", "him": "her"}


def slug(s): return re.sub(r"[^a-z0-9]", "", s.lower())


def wanted(d):
    """Every sound there should be: name of the file -> how it's said, the spellings to try, and what should be heard."""
    w = {}
    for k, m in d["moments"].items():
        for n, t in enumerate(m["lines"]):
            if "{" in t:
                w[f"{k}_{n}_m"] = (m["mood"], [re.sub(r"\{(\w+)\}", r"\1", t)], None)
                w[f"{k}_{n}_f"] = (m["mood"], [re.sub(r"\{(\w+)\}", lambda x: SHE[x[1]], t)], None)
            else:
                w[f"{k}_{n}"] = (m["mood"], [t], None)
    for team in d["clubs"]["names"].values():
        for k, v in d["clubs"].items():
            if k not in ("names", "bare"):
                line = re.sub("the \\{", "{", v[1], flags=re.I) if team in d["clubs"].get("bare", []) else v[1]
                w[f"club_{k}_{slug(team)}"] = (v[0], [line.replace("{team}", team)], None)
    for k, t in d["scores"].items(): w["score_" + k] = ("calm", [t], None)
    for k, t in list(d["names"].items()) + [("#" + a, [b]) for a, b in d["numbers"].items()]:
        for mood in ("quick", "goal"):
            w[f"{'num_' + k[1:] if k[0] == '#' else 'name_' + slug(k)}_{mood[0]}"] = (mood, [x + ("." if mood == "quick" else "!") for x in t], k.strip("#"))
    return w


def mark(v): return hashlib.md5(json.dumps(v).encode()).hexdigest()[:10]


# ---------------------------------------------------------------- the part that talks (graphics card)
def make(jobs):
    import torch, soundfile as sf
    from qwen_tts import Qwen3TTSModel
    m = Qwen3TTSModel.from_pretrained("Qwen/Qwen3-TTS-12Hz-1.7B-Base", device_map="cuda:0", dtype=torch.bfloat16, attn_implementation="sdpa")
    says = {k: m.create_voice_clone_prompt(ref_audio=f"{HOME}/refs/design_classic_{f}.wav", ref_text=t)[0] for k, (f, t) in REF.items()}
    whole = m.model.speech_tokenizer.decode           # one at a time: a whole batch at once needs 11 GB, and then it crawls
    def one_by_one(parts):
        all = [whole([p]) for p in parts]; return [a[0][0] for a in all], all[0][1]
    m.model.speech_tokenizer.decode = one_by_one
    torch.cuda.empty_cache()
    jobs.sort(key=lambda j: len(j[2]))
    t0, done = time.time(), 0
    while jobs:
        size = 14 if len(jobs[0][2]) < 22 else 8
        part, jobs = jobs[:size], jobs[size:]
        torch.manual_seed(int(hashlib.md5((part[0][0] + str(part[0][3])).encode()).hexdigest()[:7], 16))
        w, sr = m.generate_voice_clone(text=[j[2] for j in part], language=["English"] * len(part), voice_clone_prompt=[says[j[1]] for j in part],
                                       max_new_tokens=20 + int(1.6 * max(len(j[2]) for j in part)))
        for j, a in zip(part, w):
            sf.write(f"{TAKES}/_{j[0]}.wav", a, sr); os.replace(f"{TAKES}/_{j[0]}.wav", f"{TAKES}/{j[0]}@{j[3]}@{j[4]}.wav")
        if torch.cuda.memory_reserved() > 5.2e9: torch.cuda.empty_cache()
        done += len(part); print(f"made {done}, {len(jobs)} to go, {time.time() - t0:.0f} s, {torch.cuda.max_memory_reserved() / 1e9:.1f} GB", flush=True)


# ---------------------------------------------------------------- the part that listens (processor)
NUM = "zero one two three four five six seven eight nine ten eleven twelve thirteen fourteen fifteen sixteen seventeen eighteen nineteen".split()
def words(n): return NUM[n] if n < 20 else "x x twenty thirty forty fifty sixty seventy eighty ninety".split()[n // 10] + (" " + NUM[n % 10] if n % 10 else "")
def plain(s):
    s = re.sub(r"\d+", lambda k: " " + (words(int(k[0])) if int(k[0]) < 100 else k[0]) + " ", s.lower().replace("no.", "number").replace("#", "number "))
    s = re.sub(r"[^a-z' ]", " ", s).replace("'", "").replace("face off", "faceoff")
    return " ".join("nothing" if x == "zero" else x for x in s.split() if x not in ("to", "oh", "and"))


def check(ids, maker):
    import numpy as np, soundfile as sf, sherpa_onnx as so
    from concurrent.futures import ThreadPoolExecutor
    from faster_whisper import WhisperModel
    ear = WhisperModel("small.en", device="cpu", compute_type="int8", cpu_threads=2, num_workers=4)
    who = so.SpeakerEmbeddingExtractor(so.SpeakerEmbeddingExtractorConfig(model=HOME + "/speaker.onnx", num_threads=2))
    def voice(a, sr):
        s = who.create_stream(); s.accept_waveform(sr, a.astype("float32")); s.input_finished(); v = np.array(who.compute(s)); return v / np.linalg.norm(v)
    him = sum(voice(*sf.read(f)) for f in glob.glob(HOME + "/refs/*.wav")); him /= np.linalg.norm(him)
    def judge(f):
        id, take, alt = os.path.basename(f)[:-4].split("@"); mood, texts, name = ids[id]
        a, sr = sf.read(f); r = np.sqrt(np.convolve(a ** 2, np.ones(240) / 240, "same")); on = np.nonzero(r > max(r.max() * .03, .002))[0]
        a = a[max(on[0] - 360, 0):on[-1] + 1400]; sf.write(f[:-4] + "~.wav", a, sr)
        heard = " ".join(x.text for x in ear.transcribe(f[:-4] + "~.wav", beam_size=3, condition_on_previous_text=False)[0]); os.remove(f[:-4] + "~.wav")
        alike = lambda x: difflib.SequenceMatcher(None, plain(x), plain(heard)).ratio()
        right = max(alike(x) for x in [texts[int(alt)]] + ([name] if name and not name.isdigit() else []))
        same, secs = float(voice(a, sr) @ him), len(a) / sr
        n = len(texts[int(alt)]); fine = right >= (PICKY if name and not name.isdigit() else (.75 if n < 22 else .92)) and same >= (.22 if secs < 1.1 else .38) and .12 + n / 34 < secs < 1.3 + n / 7
        fade = np.ones(len(a)); fade[:240] = np.linspace(0, 1, 240); fade[-900:] = np.linspace(1, 0, 900); loud = a[abs(a) > .02]
        a = a * fade * min(LOUD[mood] / max(np.sqrt((loud ** 2).mean()), 1e-4), .95 / abs(a).max())
        return id, dict(take=int(take), alt=int(alt), right=round(right, 2), same=round(same, 2), secs=round(secs, 2), fine=fine, heard=heard.strip(), file=f), a, sr
    best, seen = {}, set()
    with ThreadPoolExecutor(4) as ex:
        while True:
            over = maker.poll() is not None
            new = [f for f in glob.glob(TAKES + "/*@*.wav") if f not in seen and "~" not in f and os.path.basename(f).split("@")[0] in ids]; seen.update(new)
            for id, j, a, sr in ex.map(judge, new):
                key = lambda x: (x["fine"], x["right"] + .6 * x["same"])
                if id not in best or key(j) > key(best[id][0]): best[id] = (j, a, sr)
            if over and not new: break
            time.sleep(.5 if not new else 0)
    return best


def run(ids, out, book):
    import soundfile as sf
    os.makedirs(TAKES, exist_ok=True); os.makedirs(out, exist_ok=True)
    for f in filter(os.path.isfile, glob.glob(TAKES + "/*")): os.remove(f)      # folders in there are kept
    todo, kept = dict(ids), {}
    for go in range(TRIES):
        if not todo: break
        jobs = [(i, v[0], t, go + int(time.time()) % 9973, a) for i, v in todo.items() for a, t in enumerate(v[1])]
        print(f"-- try {go + 1}: {len(jobs)} clips", flush=True); json.dump(jobs, open(HOME + "/jobs.json", "w"))
        maker = subprocess.Popen([HOME + "/make/Scripts/python.exe", os.path.abspath(__file__), "_make"], stdout=open(HOME + "/make.log", "w"), stderr=subprocess.STDOUT)
        for i, b in check(todo, maker).items():
            if i not in kept or (b[0]["fine"], b[0]["right"] + .6 * b[0]["same"]) > (kept[i][0]["fine"], kept[i][0]["right"] + .6 * kept[i][0]["same"]): kept[i] = b
        if maker.returncode: print(open(HOME + "/make.log").read()[-1500:]); sys.exit("The voice program stopped.")
        for i, (j, a, sr) in kept.items():
            if j["fine"] and i in todo:
                sf.write(f"{out}/{i}.ogg", a, sr, format="OGG", subtype="VORBIS"); book[i] = {"of": mark(ids[i]), **{k: j[k] for k in ("alt", "right", "same", "secs", "heard")}}
        todo = {i: v for i, v in todo.items() if not kept.get(i, [{"fine": 0}])[0]["fine"]}
        for f in filter(os.path.isfile, glob.glob(TAKES + "/*")): os.remove(f)      # folders in there are kept
        print(f"   {len(todo)} not good enough yet", flush=True); yield
    for i in todo:                             # a name is better a bit off than not there: playtest listens to those
        j, a, sr = kept.get(i, (None, None, None))
        if j and i.startswith("name_"):
            sf.write(f"{out}/{i}.ogg", a, sr, format="OGG", subtype="VORBIS"); book[i] = {"of": mark(ids[i]), "unsure": True, **{k: j[k] for k in ("alt", "right", "same", "secs", "heard")}}
        elif os.path.exists(f"{out}/{i}.ogg"): os.remove(f"{out}/{i}.ogg")
        print("LEFT OUT" if not i.startswith("name_") else "NOT SURE", i, ids[i][1], "heard:", j and j["heard"], j and (j["right"], j["same"], j["secs"]))
    yield


def main():
    args = sys.argv[1:]
    if args[:1] == ["_make"]: return make([tuple(j) for j in json.load(open(HOME + "/jobs.json"))])
    if "check" not in sys.prefix.replace("\\", "/").split("/")[-1]:
        sys.exit(subprocess.call([HOME + "/check/Scripts/python.exe", os.path.abspath(__file__)] + args))
    if args[:1] == ["name"]:
        d = {"moments": {}, "clubs": {"names": {}}, "scores": {}, "numbers": {}, "names": {a.split("=")[0]: [a.split("=")[-1]] for a in args[1:]}}
        for _ in run(wanted(d), os.environ["LOCALAPPDATA"] + "/BroomballGame/announcer", {}): pass
        return
    w = wanted(json.load(open(ROOT + "/data/announcer.json", encoding="utf8"))); at = ROOT + "/tools/voice_made.json"
    book = json.load(open(at, encoding="utf8")) if os.path.exists(at) else {}
    opt = dict(a.split("=", 1) for a in args); again = opt.get("again", "").split(",")
    for i in [i for i in book if i not in w]:
        del book[i]
        for f in glob.glob(f"{OUT}/{i}.ogg*"): os.remove(f)
    ids = {i: v for i, v in w.items() if i in again or i not in book or book[i]["of"] != mark(v) or not os.path.exists(f"{OUT}/{i}.ogg")}
    if "only" in opt: ids = {i: v for i, v in ids.items() if any(i.startswith(o) for o in opt["only"].split(","))}
    if "again" in opt: ids = {i: v for i, v in ids.items() if i in again}
    print(f"{len(w)} sounds, {len(ids)} to make")
    for _ in run(ids, OUT, book):
        json.dump(dict(sorted(book.items())), open(at, "w", encoding="utf8", newline="\n"), ensure_ascii=False, indent=0)


main()
