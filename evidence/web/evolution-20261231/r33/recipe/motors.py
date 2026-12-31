"""Check complete browser output, not just the individual motor resources.

Run after engines.cjs with all sixteen IDs. Preserve levels and identity, not
screen recordings or disposable Chromium state. These levels cover the mix.
"""
from pathlib import Path
import sys
from hashlib import sha256
import json
import subprocess
import numpy as np

source,out=map(Path,sys.argv[1:])
redline=dict(sprint=7100,roadster=8100,apex=8200,vector=8800,kart=14500,
             formula=9200,grandprix=13200,moto=14400)
cars = "gt coupe muscle sedan tofu hyper pod liner".split()+list(redline)
rate = 48000
def db(samples):
    return round(float(20*np.log10(max(1e-7, np.mean(samples**2)**.5))), 2)


def measure(car):
    marks=json.loads((source/(car+'-drive.json')).read_bytes())
    session=json.loads((source/(car+'.json')).read_bytes())
    expected = 'original' if car in ('gt','tofu') else car
    assert session['state']=='running' and not session['errors'] and not marks['errors']
    assert session['query']==marks['query'] and all(m['car']==car for m in marks['marks'])
    assert [m for m in marks['packs'] if m.startswith('car_')]==([] if car=='gt' else ['car_'+car+'.pck'])
    assert {s['fx'].get('engine_note','original') for s in session['samples']}=={expected}
    rev=max(s['fx']['rpm'] for s in session['samples'] if s['speed']==0)
    assert rev==(round(.85*redline[car]) if car in redline else 6800),car
    file=source/(car+'.webm')
    samples=subprocess.check_output(['ffmpeg','-nostdin','-v','error','-xerror','-i',str(file),'-vn',
                                     '-ac','2','-ar',str(rate),'-f','f32le','-'])
    y=np.frombuffer(samples,dtype='<f4').reshape(-1,2)
    at=lambda sec: round(rate*sec)
    times={s['label']:s['t']/1000. for s in marks['marks']}
    assert list(times)==['idle','rev','green','lift','brake','end']
    green=times['green']
    assert 2.4<green<3.7 and len(y)>at(green+4.9) and np.isfinite(y).all()
    # Same sustained-throttle interval as engine_report.py. Sample peak is
    # a decoded amplitude, not an inter-sample true peak.
    throttle=y[at(green+.55):at(green+.55)+at(2.8)]
    level=db(throttle)
    lowest=min(db(frame) for frame in np.split(throttle,28))
    peak=float(np.abs(y).max())
    assert lowest>-51 and peak<1,(car,peak,lowest)
    assert marks['marks'][3]['speed']>marks['marks'][-1]['speed']
    return dict(note=expected,rev=rev,bytes=file.stat().st_size,webm=sha256(file.read_bytes()).hexdigest(),
                speed_at_lift=marks['marks'][3]['speed'],level_dbfs=level,
                min_100ms_dbfs=lowest,peak=round(peak,4),metadata=marks)


report={car:measure(car) for car in cars}
assert len({r['metadata']['build'] for r in report.values()})==1
out.write_text(json.dumps(report,indent=2)+'\n')
print('16 starts. Highest sampled amplitude',max(r['peak'] for r in report.values()),
      'lowest sustained 100ms',min(r['min_100ms_dbfs'] for r in report.values()))
