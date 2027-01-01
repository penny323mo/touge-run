#!/bin/bash
# Usage: bash stack.sh recording-folder output.mp4 (both on the external volume)
set -euo pipefail
test -n "$TMPDIR"
[[ "$1" = "$TMPDIR"/* ]] || exit 1
d=$1; target=$2
test ! -e "$target"
node "$(dirname "$0")/bars.cjs" "$d"
# Detect the end of the green leader to the nearest recorded frame.
for key in before after;do
 python3 -B - "$d/$key.webm" > "$d/$key.off" <<'PY'
import subprocess,sys
path=sys.argv[1]
fps=subprocess.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_entries','stream=r_frame_rate','-of','csv=p=0',path]).decode().strip()
assert fps=='25/1',fps
frames=subprocess.check_output(['ffmpeg','-v','error','-i',path,'-frames:v','200','-vf','scale=1:1:flags=area','-f','rawvideo','-pix_fmt','rgb24','-'])
seen=0
for i in range(len(frames)//3):
 r,g,b=frames[3*i:3*i+3]
 if g>200 and r<50 and b<50:
  seen+=1
 elif seen>2:
  print('%.3f'%(i/25))
  break
else: raise SystemExit('Missing leader')
PY
done
cat "$d/before.off" "$d/after.off"
ffmpeg -v error -n -i "$d/before-bar.png" -ss "$(cat "$d/before.off")" -i "$d/before.webm" \
  -i "$d/after-bar.png" -ss "$(cat "$d/after.off")" -i "$d/after.webm" \
  -filter_complex '[0:v][1:v][2:v][3:v]vstack=inputs=4[v]' -map '[v]' -an -t 28 -r 25 -fps_mode cfr -c:v libx264 -preset medium -crf 16 -pix_fmt yuv420p -movflags +faststart "$target"
ffprobe -v error -show_entries stream=width,height,codec_name,duration,nb_frames -of json "$target"
