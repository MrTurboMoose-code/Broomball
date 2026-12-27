#!/bin/bash
# Makes shots/on_air.mp4: the running game with its sound. Usage: tests/on_air.sh secs=60 how=all seed=1
cd "$(dirname "$0")/.."; mkdir -p shots; o=shots/${NAME:-on_air}; rm -f $o.avi
X="--write-movie $o.avi --fixed-fps 60 --disable-vsync" R=${R:-1280x720} T=${T:-280} N=300 tests/g.sh on_air.gd "$@"
/c/ffmpeg/bin/ffmpeg -v error -y -i $o.avi -c:v libx264 -crf 24 -preset veryfast -pix_fmt yuv420p -c:a aac -b:a 160k $o.mp4 && rm $o.avi; ls -la $o.mp4
