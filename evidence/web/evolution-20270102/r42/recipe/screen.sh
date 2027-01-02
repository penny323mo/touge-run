#!/bin/bash
# Run with a dedicated, disposable external TMPDIR and the project Python ($HP).
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
test -n "$TMPDIR" && test "$TMPDIR" != "${TMPDIR#/Volumes/Ext/agent-tmp/TougeRun/}"
a="$1";b="$2";old="$3";new="$4"
d="$TMPDIR/rolling"
here="$(dirname "$0")"
test -d "$TMPDIR" && test ! -e "$d"
node "$here/rolling.cjs" "$a" "$b" "$d" "$old" "$new"
node "$here/bars.cjs" "$d"
"$HP" -B "$here/../../../evolution-20270101/r41/recipe/register.py" "$d"
ffmpeg -nostdin -v error -n -i "$d/before-bar.png" -ss "$(cat "$d/before.off")" -i "$d/before.webm" \
  -i "$d/after-bar.png" -ss "$(cat "$d/after.off")" -i "$d/after.webm" \
  -filter_complex '[0:v][1:v][2:v][3:v]vstack=inputs=4[v]' -map '[v]' -an -t 15 -r 25 -fps_mode cfr \
  -c:v libx264 -preset medium -crf 15 -pix_fmt yuv420p -movflags +faststart "$d/HarbourNight.mp4"
ffprobe -v error -show_entries stream=width,height,codec_name,duration,nb_frames -of json "$d/HarbourNight.mp4"
