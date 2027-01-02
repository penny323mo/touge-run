#!/usr/bin/env bash
# Use full PNGs and put all labels in gutters. The last leg is driven in reverse.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
test -n "$TMPDIR" && test "$TMPDIR" != "${TMPDIR#/Volumes/Ext/agent-tmp/TougeRun/}"
source_dir=$1
dest=$2
test ! -e "$dest"
work=$(mktemp -d "$TMPDIR/stack.XXXXXXXX")
export TMPDIR="$work" CFFIXED_USER_HOME="$work"
node "$(dirname "$0")/captions.cjs" "$work" "${3:-}"
read -r cuts frames < <(python3 -B -c 'import json,sys; plan=json.load(open(sys.argv[1])); n=len(plan["motion"]); count=plan["framesPerCut"]; assert (n,count) in ((5,150),(3,270)); print(n,count)' "$3")
for ((n=0;n<cuts;n++));do
  read -r section first < <(python3 -B -c 'import json,re,sys; entry=json.load(open(sys.argv[1]))["motion"][int(sys.argv[2])]; s=entry["folder"]; assert re.fullmatch("[a-z]+",s); print(s,entry["start"]*int(sys.argv[3]))' "$3" "$n" "$frames")
  ffmpeg -nostdin -v error -n \
    -framerate 30 -loop 1 -i "$work/a$n.png" \
    -framerate 30 -start_number "$first" -i "$source_dir/$section-a/%04d.png" \
    -framerate 30 -loop 1 -i "$work/b$n.png" \
    -framerate 30 -start_number "$first" -i "$source_dir/$section-b/%04d.png" \
    -filter_complex '[0:v]format=rgb24[l];[1:v]format=rgb24[a];[2:v]format=rgb24[m];[3:v]format=rgb24[b];[l][a][m][b]vstack=inputs=4:shortest=1,scale=out_color_matrix=bt709:out_range=tv,format=yuv420p[out]' \
    -map '[out]' -map_metadata -1 -c:v libx264 -preset medium -threads 4 -crf 19 -maxrate 10300k -bufsize 8400k \
    -colorspace bt709 -color_primaries bt709 -color_trc bt709 -frames:v "$frames" -an "$work/$n.mp4"
  printf "file '%d.mp4'\n" "$n" >>"$work/list.txt"
done
ffmpeg -nostdin -v error -n -f concat -safe 1 -i "$work/list.txt" -c copy -movflags +faststart "$dest"
ffmpeg -nostdin -v error -xerror -i "$dest" -f null -
ffprobe -v error -show_entries stream=codec_name,width,height,nb_frames,duration,r_frame_rate -of json "$dest"
