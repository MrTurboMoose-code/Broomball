#!/bin/bash
# tools/blender/run.sh script.py args...   Runs one build script in Blender with the add-on that makes people.
cd "$(dirname "$0")"; export BLENDER_USER_RESOURCES="$(cygpath -m "$PWD")/home"
"${BLENDER:-/c/Program Files/Blender Foundation/Blender 5.2/blender.exe}" -b --addons bl_ext.blender_org.mpfb --python-exit-code 1 -P "$1" -- "${@:2}" 2>&1 | grep -E "BUILD|Error|File|Traceback"
