#!/bin/bash
# G2 above, release below. Identical input, clock, car and camera.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
test -n "${TMPDIR:-}" && [[ "$TMPDIR" = /Volumes/Ext/agent-tmp/TougeRun/* ]]
work="$1"
output="$2"
test ! -e "$output"
for mode in rain clear; do
    python3 -B - "$work/g2-$mode" "$work/final-$mode" <<'PY'
import hashlib, json, sys
from pathlib import Path
def check(folder):
    run=json.loads((folder/'run.json').read_bytes())
    assert run['track']=='TRK-18' and run['car']=='gt' and run['fps']==30
    assert not run['hits'] and not run['resets'] and run['msaa']==2 and run['render_scale']==1
    assert run['size']=='(1280, 592)' and len(run['samples'])==300
    previous=None
    for i,row in enumerate(run['samples']):
        assert i==row[0] and row[4]>45
        if previous and previous[2]==row[2]:
            assert row[1]==previous[1]+2 and previous[3]<=row[3]<previous[3]+6.1
        assert hashlib.sha256((folder/('%04d.png'%i)).read_bytes()).hexdigest()==row[-1]
        previous=row
    return run
a,b=map(check,map(Path,sys.argv[1:]))
assert a['weather']==b['weather'] and a['time']==b['time'] and a['fields']==b['fields']
for x,y in zip(a['samples'],b['samples']):
    assert x[:-1]==y[:-1],(x[0],[(i,u,v) for i,(u,v) in enumerate(zip(x,y)) if u!=v][:2])
print(a['time'],len(a['samples']),'matched vehicle and camera transforms')
PY
    ffmpeg -v error -n -framerate 30 -i "$work/g2-$mode/%04d.png" -framerate 30 -i "$work/final-$mode/%04d.png" \
        -filter_complex '[0:v][1:v]vstack=inputs=2:shortest=1,format=yuv420p[out]' \
        -map '[out]' -an -c:v libx264 -threads 4 -preset slow -crf "${C1_CRF:-19}" -movflags +faststart "$work/$mode.mp4"
done
printf "file 'rain.mp4'\nfile 'clear.mp4'\n" > "$work/list.txt"
ffmpeg -v error -n -f concat -safe 1 -i "$work/list.txt" -c copy -movflags +faststart "$output"
ffmpeg -v error -i "$output" -f null -
ffprobe -v error -show_entries stream=codec_name,nb_frames,duration,r_frame_rate,width,height -of csv=p=0 "$output"
