"""Match independent game recordings at measured landmarks along the straight.
    passage_sync.py <before.json> <after.json> <receipt.json>
Each trace is the unmodified Chromium recorder output. No motion synthesis or retiming.
"""
import hashlib
import json
from pathlib import Path
import statistics
import sys

ROAD=json.loads((Path(__file__).resolve().parents[5]/'web/guia.json').read_bytes())['samples']
GATES=(1080,1130,1204,1240,1308,1340,1356,1370,1412,1424,1434,1472,1512,1558,1608,1632,1660,1700)
def time_at(trace,m):
    x=ROAD[m//2][0]
    for a,b in zip(trace,trace[1:]):
        if a['position'][0]>=x>b['position'][0]:
            t=(a['position'][0]-x)/(a['position'][0]-b['position'][0])
            out={k:round(a[k]+t*(b[k]-a[k]),3) for k in ['wall','ms','speed']}
            out['position']=[round(i+t*(j-i),3) for i,j in zip(a['position'],b['position'])]
            out['sample_interval_ms']=b['wall']-a['wall']
            return out
    raise ValueError('Gate missing '+str(m))

def analyse(file):
    doc=json.loads(file.read_bytes())
    assert doc['build'] and not doc['failed'] and not doc['errors']
    assert doc['track']=='TRK-15' and doc['car']=='gt' and doc['size']=={'width':1920,'height':1080}
    assert doc['weather']['rain']==False and doc['quality']==doc['initial']['quality']
    assert 'auto=1' in doc['query'] and 'ghost=0' in doc['query'] and 'quality=high' in doc['query'] and '&s=' not in doc['query']
    trace=[r for r in doc['trace'] if r['phase']=='RUNNING']
    assert trace[0]['s']<.02 and all(not r['hits'] and r['resets']==trace[0]['resets'] for r in trace)
    return dict(**{k:doc[k] for k in ('build','query','sha','size','fps','quality')},
                telemetry_sha256=hashlib.sha256(file.read_bytes()).hexdigest(),
                gates=[time_at(trace,m) for m in GATES])
if __name__=='__main__':
    first,last,out=map(Path,sys.argv[1:])
    a,b=map(analyse,[first,last])
    assert all(a[k]==b[k] for k in ['query','size','fps','quality']) and a['build']!=b['build']
    deltas=[y['wall']-x['wall'] for x,y in zip(a['gates'],b['gates'])]
    shift=statistics.median(deltas)
    skew=round(max(abs(d-shift) for d in deltas),2)
    speed=round(max(abs(x['speed']-y['speed']) for x,y in zip(a['gates'],b['gates'])),2)
    lateral=round(max(abs(x['position'][2]-y['position'][2]) for x,y in zip(a['gates'],b['gates'])),3)
    start=round(a['gates'][0]['wall'])
    duration=round(a['gates'][-1]['wall'])-start
    receipt=dict(metres=GATES,before=a,after=b,starts_ms=[start,round(start+shift)],
                 duration_ms=duration,max_estimated_skew_ms=skew,max_kmh_difference=speed,
                 max_lateral_difference_m=lateral)
    out.write_text(json.dumps(receipt,indent=2)+'\n')
    print('Length',duration,'ms. Matched landmarks',len(deltas),'max skew',skew,'ms / speed',speed,'kmh / lateral',lateral,'m')
    assert skew<=60 and speed<2 and lateral<.3, 'Do not present as a matched driving comparison'
