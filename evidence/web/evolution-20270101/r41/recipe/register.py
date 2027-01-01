"""Find the two camera anchors in each phone run; trim by the first, check the last."""
from pathlib import Path
import sys, json, subprocess as sp
import numpy as np

root=Path(sys.argv[1])
audit={}
for tag in ['before','after']:
    d=json.loads((root/(tag+'.json')).read_text())
    assert d['tag']==tag and len(d['anchors'])==2 and not d['errors']
    video=root/(tag+'.webm')
    fps=sp.check_output(['ffprobe','-v','error','-select_streams','v:0','-show_entries','stream=r_frame_rate','-of','csv=p=0',video]).decode().strip()
    assert fps=='25/1'
    def small(file):
        # Retain scenery and wheel positions. Exclude black side margins.
        raw=sp.check_output(['ffmpeg','-v','error','-threads','3','-i',file,'-vf',
            'crop=760:322:42:32,scale=95:40:flags=area','-f','rawvideo','-pix_fmt','gray','-'])
        return np.frombuffer(raw,np.uint8).reshape(-1,40,95).astype(np.int16)
    frames=small(video)
    hits=[]
    for anchor in d['anchors']:
        error=np.abs(frames-small(root/anchor['file'])).mean(axis=(1,2))
        i=int(np.argmin(error))
        tm=(anchor['min']+anchor['max'])/2000
        hits.append({'at_frame':i,'mean_absolute_luma_error':round(float(error[i]),2),
             'race_time_interval_ms':[anchor['min'],anchor['max']],'zero':round(i/25-tm,4)})
    print(tag,len(frames),hits)
    a,b=hits
    assert b['at_frame']>a['at_frame']+300
    assert all(v['mean_absolute_luma_error']<13 for v in hits)
    assert abs(b['zero']-a['zero'])<.40
    assert all(k['max']-k['min']<300 for k in d['anchors'])
    start=round((a['zero']+1.6)*25)/25
    assert start>0 and (start+15)*25<=len(frames)
    with (root/(tag+'.off')).open('x') as f:f.write(f'{start:.3f}\n')
    audit[tag]={'webm_frames':len(frames),'offset_s':start,'anchors':hits}
with (root/'alignment.json').open('x') as f:f.write(json.dumps(audit,indent=2)+'\n')
