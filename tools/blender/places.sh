#!/bin/bash
# tools/blender/places.sh [home] [old] [lake] [stclaude] [minnedosa]     Builds the rinks and their light and puts them in the game (about 2 minutes each)
cd "$(dirname "$0")"
for p in "${@:-old lake}"; do for q in $p; do bash run.sh arena.py $q keep | grep -E "exported|Error:|Traceback"; done; done
