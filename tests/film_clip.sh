#!/bin/bash
# A highlight as a video file. A=0 to 6 is the angle, several can run side by side. Uses its own settings folder, not the real one. The video goes to shots/clip$A.mp4.
cd "$(dirname "$0")/.."; A=${A:-0}; D=shots/film_try$A; O=shots/film_clip$A; mkdir -p $D; export LOCALAPPDATA_WAS="$LOCALAPPDATA"
G="$LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe/Godot_v4.7.2-stable_win64_console.exe"
LOCALAPPDATA="$(cygpath -w "$PWD/$D")" timeout "${T:-110}" "$G" --fixed-fps 60 --disable-vsync --path . --windowed --resolution 1280x720 -s tests/film_clip.gd -- angle=$A > $O.txt 2>&1; c=$?
grep -E "^ok|FAIL|SCRIPT|clips|FILM|^ERROR: [^BP0-9]|gd:" $O.txt | head -30; f=$(sed -n 's/^FILE //p' $O.txt | tr -d '\r')
[ -n "$f" ] && [ -f "$f" ] && mv "$f" shots/clip$A.mp4 && /c/ffmpeg/bin/ffprobe -v error -show_entries stream=codec_name,width,height,duration -of csv shots/clip$A.mp4 && /c/ffmpeg/bin/ffmpeg -hide_banner -i shots/clip$A.mp4 -af volumedetect -vn -f null - 2>&1 | grep -o '[a-z]*_volume.*'; exit $c
