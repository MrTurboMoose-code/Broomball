#!/bin/bash
# All three bodies at once, then into Godot. About two minutes. tools/blender/bodies.sh
cd "$(dirname "$0")"; mkdir -p out; for b in m f g; do bash run.sh player.py $b nopic > out/build_$b.log 2>&1 & done; wait; ok=1
for b in m f g; do grep -q "exported" out/build_$b.log && ! grep -q "Traceback" out/build_$b.log || { echo "== BODY $b FAILED"; tail -8 out/build_$b.log; ok=0; }; done
[ $ok = 1 ] && bash ../after_models.sh && echo "== BODIES BUILT"
