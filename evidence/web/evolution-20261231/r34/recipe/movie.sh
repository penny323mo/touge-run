#!/bin/bash
# Use original frames captured with the R32 motion.gd physics harness.
set -euo pipefail
/sbin/mount | /usr/bin/grep -Fq ' on /Volumes/Ext (' || exit 1
[[ "$TMPDIR" == /Volumes/Ext/agent-tmp/TougeRun/* ]] || exit 1
src=$1 dest=$2
test ! -e "$dest"
for mode in clear rain; do
    python3 -B - "$src" "$mode" <<'PY'
from hashlib import sha256
import json,sys
from pathlib import Path
src, mode = Path(sys.argv[1]), sys.argv[2]
first, count = {'clear':('8510',600),'rain':('8942',300)}[mode]


def check(version):
    folder = src/(version+'-'+mode)
    run = json.loads((folder/'run.json').read_bytes())
    assert (run['msaa'],run['render_scale'],run['size'])==(2,1,'(1280, 592)')
    assert (run['fps'], run['physics_hz'])==(30,60)
    assert run['track']=='TRK-18' and run['car']=='gt' and run['weather']==mode
    assert not run['hits'] and not run['resets'] and not run['scene']['dirty']
    assert len(run['samples'])==count
    for i,row in enumerate(run['samples']):
        assert row[0]==i and row[2]==first and row[4]>35
        if i:
            prev = run['samples'][i-1]
            assert row[1]==prev[1]+2 and prev[3]<=row[3]<prev[3]+6.1
        assert sha256((folder/('%04d.png'%i)).read_bytes()).hexdigest()==row[-1]
    return run


a,b = map(check,['before','after'])
assert a['scene']['commit'].startswith('5f1cae89') and b['scene']['commit'].startswith('073ae1ed')
assert (a['fields'],a['time'])==(b['fields'],b['time'])
for x,y in zip(a['samples'],b['samples']):
    assert x[:-1]==y[:-1],(x[0],[(j,p,q) for j,(p,q) in enumerate(zip(x,y)) if p!=q][:2])
print(mode,count,'matched pairs',a['samples'][0][3],a['samples'][-1][3])
PY
    ffmpeg -v error -n -framerate 30 -i "$src/before-$mode/%04d.png" -framerate 30 -i "$src/after-$mode/%04d.png" \
        -filter_complex '[0:v][1:v]vstack=inputs=2:shortest=1,format=yuv420p[out]' \
        -map '[out]' -an -c:v libx264 -threads 4 -preset slow -crf "${C1_CRF:-21}" -movflags +faststart "$TMPDIR/$mode.mp4"
done
printf "file 'clear.mp4'\nfile 'rain.mp4'\n" > "$TMPDIR/list.txt"
ffmpeg -v error -n -f concat -safe 1 -i "$TMPDIR/list.txt" -c copy -movflags +faststart "$dest"
ffmpeg -xerror -v error -i "$dest" -f null -
probe=$(ffprobe -v error -show_entries stream=codec_name,nb_frames,duration,r_frame_rate,width,height -of csv=p=0 "$dest")
echo "$probe"
test "$probe" = 'h264,1280,1184,30/1,30.000000,900'
