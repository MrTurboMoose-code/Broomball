# Building the models

Needs Blender 5.2 and the free MPFB add-on (MakeHuman), kept in `home/` here so your own Blender isn't touched. `home/`, `downloads/` and `out/` are not in git.

If `home/` is missing: in a Blender started with `BLENDER_USER_RESOURCES` set to that folder, install MPFB from Blender's extensions page, then its "MakeHuman system assets" pack.
`downloads/` holds the ambientCG textures named in `CREDITS.md`.

- `bash run.sh player.py m nopic` (also `f` and `g`): bodies and clothes, about 30 seconds each, can run together
- `bash bodies.sh`: all three bodies at once and into Godot, about 2 minutes. Says so if one fails
- `bash run.sh faces.py m` (or `f`): a sheet of every expression and face shape, 10 seconds
- `bash run.sh gear.py`: helmets, brooms, ball, nets
- `bash run.sh crowd.py`: fans, 20 seconds
- `bash run.sh hats.py`: the hats after a hat trick, 5 seconds
- `bash places.sh home`, `old`, `lake` (or several): a rink and its light, into the game, about 2 minutes each. `bash run.sh arena.py old quick` = a rough one that stays in `out/`
  - `arena.py` has what they share (boards, benches, the light); `hall_home.py`, `hall_old.py` and `hall_lake.py` are what stands around them
  - `bash run.sh lake_view.py`: the hills round the lake as one long picture. Then `python tools/gen_places_art.py` for that and the walls, roof, snow and wood of the two new rinks
- `bash run.sh icon.py`, then `python tools/gen_icon.py`: the icon

Afterwards run `godot --headless --path . --import`, or after `player.py` `bash tools/after_models.sh` (import, then `tools/smooth_backs.gd`).

The folds and knit of the jerseys are pictures made by `python tools/gen_folds.py`; `view/shaders/jersey.gdshader` puts them on.
