"""An uninterrupted MP4 for web review and a 60 fps local master. No retiming or mixed-in sound."""
import hashlib, json, math, os, statistics, subprocess, sys
from pathlib import Path
src, folder, scratch = map(Path,sys.argv[1:])
batch = Path(os.environ["TMPDIR"]).resolve()
assert "/agent-tmp/TougeRun/" in str(batch) and scratch.resolve().is_relative_to(batch)
meta=json.loads((folder/'telemetry.json').read_bytes())
def run(*a):
    return subprocess.check_output([str(x) for x in a],text=True)
def digest(p):
    h=hashlib.sha256()
    with p.open('rb') as f:
        for b in iter(lambda:f.read(2**20),b''):
            h.update(b)
    return h.hexdigest()
def media(p):
    out=json.loads(run('ffprobe','-v','error','-show_entries','stream=codec_name,r_frame_rate,channels,width,height,duration,start_time:format=duration','-of','json',p))
    v=next(s for s in out['streams'] if 'width' in s)
    a=next(s for s in out['streams'] if 'channels' in s)
    assert [v['width'],v['height'],a['channels']]==[1920,1080,2]
    ts=[float(n) for n in run('ffprobe','-v','error','-select_streams','v','-show_entries','packet=pts_time','-of','csv=p=0',p).splitlines()]
    ts.sort()
    steps=sorted(round((b-a)*1000,2) for a,b in zip(ts,ts[1:]))
    out.update({'n':len(ts),'first':ts[0],'last':ts[-1],'over50':sum(x>50 for x in steps),'p99':steps[int(len(steps)*.99)],'max':max(steps),'sha256':digest(p),'bytes':p.stat().st_size})
    assert abs(ts[-1]-meta['duration']/1000)<.5
    if p.suffix=='.mp4':
        assert v['codec_name']=='h264' and a['codec_name']=='aac'
        assert abs(float(v['duration'])-float(a['duration']))<.18
    return out
info={'source':media(src)}
print('SOURCE',info['source'],flush=True)
assert info['source']['n']>=meta['duration']*.052 and meta['race']['progress']==1
kbps=math.floor(94800000*8/meta['duration']-178)
def encode(name,fps,rate):
    out=folder/name
    assert not out.exists()
    base=['ffmpeg','-nostdin','-loglevel','error','-y','-i',str(src),'-map','0:v:0','-vf','fps='+str(fps)+',format=yuv420p','-c:v','libx264','-threads','6','-preset','medium','-profile:v','high','-level:v','4.2','-g',str(2*fps),'-pix_fmt','yuv420p']
    if not rate and src.suffix=='.mp4':
        run('ffmpeg','-nostdin','-v','error','-i',src,'-map','0:v:0','-map','0:a:0','-c','copy','-movflags','+faststart',out)
        info[name]=media(out)
        assert info[name]['n']==info['source']['n']
        (folder/'media.json').write_text(json.dumps(info,indent=2)+'\n')
        return
    if rate:
        base+=['-b:v',str(rate)+'k','-passlogfile',str(scratch/'analysis')]
        run(*base,'-pass','1','-an','-f','null','/dev/null')
        base+=['-pass','2']
    else:
        base+=['-crf','17']
    run(*base,'-map','0:a:0','-c:a','aac','-b:a','160k','-movflags','+faststart','-metadata','title=東望洋 • 晴天黃昏一圈 | Touge Run',out)
    info[name]=media(out)
    if rate:
        assert 80000000 < out.stat().st_size < 99000000
    print(name,info[name],flush=True)
    (folder/'media.json').write_text(json.dumps(info,indent=2)+'\n')
encode('guia.mp4',30,kbps)
encode('Macau-GT-60.mp4',60,None)
