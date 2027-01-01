#!/usr/bin/env bash
# Retain both actual chase frames with their complete HUDs. Top is the
# previous game, bottom the GT change. The fixed-clock comparison is silent.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
[[ "$TMPDIR" == /Volumes/Ext/agent-tmp/TougeRun/* ]] || exit 1
src="$1";dest="$2"
test ! -e "$dest"
python3 -B "$(dirname "$0")/check.py" motion "$src/before" "$src/after"
work=$(mktemp -d "$TMPDIR/gt-chase.XXXXXXXX")
for route in macau city shuto; do
  ffmpeg -v error -n -framerate 30 -i "$src/before/$route/%04d.png" -framerate 30 -i "$src/after/$route/%04d.png" \
    -filter_complex '[0:v][1:v]vstack=inputs=2:shortest=1,format=yuv420p[out]' \
    -map '[out]' -an -c:v libx264 -threads 4 -crf 21 -preset medium -g 60 -movflags +faststart "$work/$route.mp4"
  echo "file '$route.mp4'" >>"$work/parts"
done
ffmpeg -v error -n -f concat -safe 1 -i "$work/parts" -c copy -movflags +faststart "$dest"
probe=$(ffprobe -v error -select_streams v -show_entries stream=codec_name,width,height,r_frame_rate,duration,nb_frames -of csv=p=0 "$dest")
echo "$probe"
test "$probe" = 'h264,1584,1464,30/1,12.000000,360'
ffmpeg -v error -xerror -i "$dest" -f null -
for part in macau city shuto;do rm "$work/$part.mp4";done
rm "$work/parts";rmdir "$work"
