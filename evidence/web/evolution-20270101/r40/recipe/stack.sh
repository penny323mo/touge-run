#!/usr/bin/env bash
# Input is the four original 30 Hz PNG sequences, already matched by
# check_captures.py. Labels go OUTSIDE the images. Never scale a game frame.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
test -n "$TMPDIR" && test "$TMPDIR" != "${TMPDIR#/Volumes/Ext/agent-tmp/TougeRun/}"
source_dir=$1
dest=$2
test ! -e "$dest"
work=$(mktemp -d "$TMPDIR/stack.XXXXXXXX")
export TMPDIR="$work" CFFIXED_USER_HOME="$work"
node "$(dirname "$0")/captions.cjs" "$work" "${3:-}"
for n in 0 1 2 3 4 5 6; do
  weather=clear
  first=$((135*n))
  if (( n >= 4 )); then weather=rain; first=$((135*(n-4))); fi
  ffmpeg -nostdin -v error -n \
    -framerate 30 -loop 1 -i "$work/a$n.png" \
    -framerate 30 -start_number "$first" -i "$source_dir/$weather-a/%04d.png" \
    -framerate 30 -loop 1 -i "$work/b$n.png" \
    -framerate 30 -start_number "$first" -i "$source_dir/$weather-b/%04d.png" \
    -filter_complex '[0:v]format=rgb24[l];[1:v]format=rgb24[a];[2:v]format=rgb24[m];[3:v]format=rgb24[b];[l][a][m][b]vstack=inputs=4:shortest=1,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[out]' \
    -map '[out]' -map_metadata -1 -c:v libx264 -preset medium -threads 4 -crf 19 -maxrate 10300k -bufsize 8400k \
    -colorspace bt709 -color_primaries bt709 -color_trc bt709 -frames:v 135 -an "$work/$n.mp4"
  printf "file '%d.mp4'\n" "$n" >>"$work/list.txt"
done
ffmpeg -nostdin -v error -n -f concat -safe 1 -i "$work/list.txt" -c copy -movflags +faststart "$dest"
ffmpeg -nostdin -v error -xerror -i "$dest" -f null -
ffprobe -v error -show_entries stream=codec_name,width,height,nb_frames,duration,r_frame_rate -of json "$dest"
