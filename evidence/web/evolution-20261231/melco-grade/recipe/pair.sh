#!/bin/bash
# Top is the original car. Bottom is the corrected car. Every frame
# comes from the live game. Pause the matched contact frame for 1 s.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
test "$TMPDIR" != "/tmp" && [[ "$TMPDIR" = /Volumes/Ext/agent-tmp/TougeRun/* ]]
before=$1 after=$2 out=$3
test ! -e "$out"
ffmpeg -v error -n -framerate 12 -i "$before/%04d.png" -framerate 12 -i "$after/%04d.png" \
 -filter_complex '[0:v][1:v]vstack=inputs=2:shortest=1,trim=end_frame=62,loop=loop=12:size=1:start=26,setpts=N/(12*TB),fps=24,format=yuv420p[out]' \
 -map '[out]' -an -c:v libx264 -threads 4 -preset medium -crf 16 -movflags +faststart "$out"
ffmpeg -v error -i "$out" -f null -
ffprobe -v error -show_entries stream=codec_name,nb_frames,duration,r_frame_rate,width,height -of csv=p=0 "$out"
