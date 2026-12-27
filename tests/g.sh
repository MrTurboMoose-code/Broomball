#!/bin/bash
# X="--rendering-method gl_compatibility" tests/g.sh ... tries the OpenGL fallback
# tests/g.sh script.gd args...   Runs a picture test in a window, stops at the first script error, and shows only problems and its own prints.
cd "$(dirname "$0")/.."
G="${GODOT:-$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe}"
L=$(mktemp); timeout "${T:-60}" "$G" $X --path . --windowed --resolution "${R:-1600x900}" -s tests/$1 -- --no-settings "${@:2}" > "$L" 2>&1 & p=$!
while kill -0 $p 2>/dev/null; do grep -qE "SCRIPT ERROR|SHADER ERROR" "$L" && { sleep 0.4; kill $p; break; }; sleep 0.2; done
wait $p 2>/dev/null; grep -vE "^$|Godot Eng|Vulkan|OpenGL API|leaked at exit|still in use|static string|string_name|PagedAlloc|paged_alloc" "$L" | head -${N:-40}; rm "$L"
