"""Chapter positions are measured on the full telemetry, without changing the video timeline."""
from pathlib import Path
import json, sys, subprocess
f=Path(sys.argv[1])
m=json.loads((f/'telemetry.json').read_bytes())
trace=m['trace']
assert all(a['wall']<b['wall'] and a['ms']<=b['ms'] and a['progress']<=b['progress'] for a,b in zip(trace,trace[1:]))
assert trace[0]['count']==3 and trace[-1]['progress']==1 and trace[-1]['phase']=='FINISHED'
points=[
    ('起步',0),('東方彎',850),('葡京彎',1640),('松山上坡',2390),
    ('山腰連彎',3420),('髮夾彎',4430),('水塘',5570),('衝線',6010)
]
chapter=[]
for i,(label,metres) in enumerate(points):
    x=next(o for o in trace if o['s']*(6097.0062+62)>=metres)
    chapter.append(dict(title=label,at=x['wall']/1000 if i else 0,lap=x['ms'],kmh=x['speed'],near=metres))
print(chapter)
print('max kmh',max(o['speed'] for o in trace),'max gap',max(b['wall']-a['wall'] for a,b in zip(trace,trace[1:])))
(f/'chapters.json').write_text(json.dumps(chapter,indent=2,ensure_ascii=False)+'\n')
for n,a in enumerate(chapter):
    moment=a['at']+(1.7 if n==1 else 0.55)
    subprocess.run(['ffmpeg','-nostdin','-v','error','-ss',str(moment),'-i',str(f/'guia.mp4'),'-frames:v','1','-vf','scale=832:468:flags=lanczos','-q:v','2','-y',str(f/f'shot-{n}.jpg')],check=True)
