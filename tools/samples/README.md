# Sounds to pick from
**What was picked:** `picks.json`. `python tools/samples/use.py` (from the project folder, normal Python) puts those in `assets/sounds` as loud as the old ones were. `gen_sounds.py` leaves them alone.

Run from the StableAudio project (its `.venv`). `W` = a work folder.
1. `make.py <this folder> W/gen2`: takes of every sound in `prompts.py`. Never ask small-sfx for less than 3 seconds: 1.5 gives distorted noise. `prompts.py` run by itself is that old way.
2. Real recordings (BigSoundBank, CC0) go in `W/web/wav/<number>.wav`. Freesound, OpenGameArt and Kenney don't let Claude fetch anything.
3. `pick.py W <sound_samples> <assets/sounds> 0` (and 1, 2, 3, side by side): trims, ranks with CLAP, keeps the best. `whistles.py` cuts the real whistles (run in W).
4. `page.py <sound_samples> W`: makes `listen.html` and `SOURCES.txt`.
5. playtest's recordings (`myassets/ball_sounds`): turn them into 48 kHz wav named air, bounce, handle, wall, post, kick, glass and hard, then `cut_ball.py <wavs> W/cuts`, `ball_sounds.py W/cuts W/gen <sound_samples>`, `from_recording.py W/cuts W/gen`, `mixed.py W/cuts W/gen <sound_samples>`, and `page.py` again.
