"""Check full GT telemetry, not just the frame with the lowest floor probe."""
from pathlib import Path
import hashlib
import json
import sys

root = Path(sys.argv[1])
totals = {}
courses = {}
names = ['TRK-15-fwd','TRK-15-rev','TRK-16-fwd','TRK-17-fwd','TRK-18-fwd']
for side in ('before','after'):
    totals[side] = {'samples':0,'minimum_mm':[float('inf')]*2,'checks':[0,0]}
for name in names:
    runs = {}
    samples = {}
    for side in totals:
        source = root / side / (name+'.json')
        raw = source.read_bytes()
        d = json.loads(raw)
        rows = samples[side] = d.pop('rows')
        assert d['track']==name[:6] and d['reverse']==name.endswith('rev')
        assert d['assistance']==[5,5] and d['clock']==60 and d['stride']==6 and d['cell_m']==.18
        assert d['finished'] and d['valid'] and not d['hits'] and not d['resets']
        assert d['travel']==(1. if side=='before' else .65)
        assert d['misses']==d['below']==[0,0] and len(rows)==d['samples']>1000
        assert d['parts']==['BodyMerged','RearTrim'] and d['sizes'][0]==120
        assert d['fields']==['tick','road_m','time_ms','kmh','braking','transform','body_mm','trim_mm']
        assert all(b[0]-a[0]==6 for a,b in zip(rows,rows[1:]))
        totals[side]['samples']+=len(rows)
        for i,k in enumerate(('body_mm','trim_mm')):
            assert d['checks'][i]==len(rows)*d['sizes'][i]
            observed=min(row[6+i] for row in rows)
            assert abs(d['minimum_mm'][i]-observed)<=.0051 and observed>0
            assert any(row[0]==d['worst'][i]['tick'] and row[6+i]==observed for row in rows)
            totals[side]['minimum_mm'][i] = min(totals[side]['minimum_mm'][i],d['minimum_mm'][i])
            totals[side]['checks'][i]+=d['checks'][i]
        d['sha256']=hashlib.sha256(raw).hexdigest()
        runs[side]=d
    a,b=runs.values()
    for key in ('ms','splits','hits','samples','track','reverse','peak_kmh','assistance','pilot','fields'):
        assert a[key]==b[key],(name,key)
    assert all(x[:6]==y[:6] for x,y in zip(*samples.values())),name
    courses[name]=runs
    print(name,a['ms'],a['samples'],'samples, body mm',round(a['minimum_mm'][0],2),'to',round(b['minimum_mm'][0],2))
report = dict(
    caveat='Fixed 60 Hz, paced driver, not web timing. Every sixth tick. Underbody lattice, not every vertex or swept contact.',
    totals=totals,courses=courses)
print(totals)
if len(sys.argv)>2:
    Path(sys.argv[2]).write_text(json.dumps(report,indent=2)+'\n')
