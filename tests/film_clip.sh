#!/bin/bash
# A highlight as a video file. Uses its own settings folder, not the real one. The video goes to shots/clip.mp4.
cd "$(dirname "$0")/.."; mkdir -p shots/film_try; export LOCALAPPDATA_WAS="$LOCALAPPDATA"
G="$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe"
LOCALAPPDATA="$(cygpath -w "$PWD/shots/film_try")" timeout "${T:-110}" "$G" --fixed-fps 60 --disable-vsync --path . --windowed --resolution 1280x720 -s tests/film_clip.gd > shots/film_clip.txt 2>&1; c=$?
grep -E "^ok|FAIL|SCRIPT|clips|FILM|^ERROR: [^BP0-9]|gd:" shots/film_clip.txt | head -30; f=$(sed -n 's/^FILE //p' shots/film_clip.txt | tr -d '\r')
[ -n "$f" ] && [ -f "$f" ] && mv "$f" shots/clip.mp4 && /c/ffmpeg/bin/ffprobe -v error -show_entries stream=codec_name,width,height,duration -of csv shots/clip.mp4 && /c/ffmpeg/bin/ffmpeg -hide_banner -i shots/clip.mp4 -af volumedetect -vn -f null - 2>&1 | grep -o '[a-z]*_volume.*'; exit $c
