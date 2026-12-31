#!/usr/bin/env bash
# Supply the directory with gt/grandprix .avi + .json from launch.gd and a fresh output folder.
# Use Godot --fixed-fps 60 --write-movie <id>.avi --resolution 1280x720
# --script <absolute path to launch.gd> -- <id> 18.6
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
[[ "$TMPDIR" == /Volumes/Ext/agent-tmp/TougeRun/* ]] || exit 1
input=$1 output=$2
mkdir -p "$output"
movie="$output/GT-GP-Guia.mp4"
test ! -e "$movie"
python3 -B - "$input" "$output" <<'PY'
import sys,json,hashlib
from pathlib import Path
src,out=map(Path,sys.argv[1:])
record={}
for name in ("gt","grandprix"):
    raw=(src/(name+'.json')).read_bytes()
    run=json.loads(raw)
    assert run['track']=='TRK-15' and run['car']==name and run['time']=='day'
    assert run['control']==[10,10] and run['pilot']=='flat' and run['music_off']
    assert run['fps']==60 and run['hits']==0 and run['resets']==0
    assert run['size']=='(1280, 720)' and run['weather']=='clear'
    frames=run.pop('frames')
    assert len(frames)>=1110 and all(abs(ms-i*1000/60)<=1 and f==185+i
                                    for i,(f,ms,*_) in enumerate(frames))
    run['source_sha256']=hashlib.sha256(raw).hexdigest()
    run['frames']=frames[:1110:2]
    record[name]=run
assert record['gt']['build']==record['grandprix']['build']
(out/'launch.json').write_text(json.dumps(record,ensure_ascii=False)+'\n')
PY
# Movie Writer numbers frames from zero. The first racing HUD time is
# 00.000 on frame 184. Keep every other frame without interpolation.
# Audio follows the GT until 8.5 s, then fades to the GP over 300 ms.
ffmpeg -n -v error -i "$input/gt.avi" -i "$input/grandprix.avi" \
  -filter_complex_threads 2 -filter_complex \
  "[0:v]trim=start_frame=184:end_frame=1294,select='not(mod(n,2))',setpts=N/(30*TB),scale=960:540:flags=lanczos:in_range=full:out_range=tv,format=yuv420p[a];\
[1:v]trim=start_frame=184:end_frame=1294,select='not(mod(n,2))',setpts=N/(30*TB),scale=960:540:flags=lanczos:in_range=full:out_range=tv,format=yuv420p[b];\
[a][b]vstack=inputs=2:shortest=1[v];\
[0:a]atrim=start=3.066666667:duration=8.8,asetpts=PTS-STARTPTS[u];\
[1:a]atrim=start=11.566666667:duration=10,asetpts=PTS-STARTPTS[w];\
[u][w]acrossfade=d=0.3,afade=t=in:d=0.02,afade=t=out:st=18.3:d=0.2[s]" \
  -map '[v]' -map '[s]' -r 30 -c:v libx264 -profile:v high -threads 3 \
  -preset slow -crf 23 -maxrate 6600k -bufsize 8200k -c:a aac -ac 2 -ar 48000 -b:a 160k -movflags +faststart "$movie"
ffmpeg -v error -xerror -i "$movie" -f null -
ffprobe -v error -show_entries stream=codec_name,width,height,nb_frames,duration -of csv=p=0 "$movie"
(cd "$output" && shasum -a 256 GT-GP-Guia.mp4 launch.json > SHA256SUMS)
