"""Describe variation within full laps. No window is removed from any performance gate.
The host log records totals across applications on the same machine. Overlap is
not proof of cause, and callbacks are not measurements of display scanout.
"""
import bisect
import csv
import json
import math
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
REFERENCE = ROOT.parent/'r24'
TARGETS = [REFERENCE/'final-dry', REFERENCE/'qualified-wet-b'] + [ROOT/n for n in (
    'dry','dry-b','dry-c','wet-loaded','wet','wet-c','wet-d','wet-e','wet-f','wet-g',
    'wet-ref','wet-ref-b','wet-h','dry-ref')]


def measure(row):
    if not row:
        return dict(n=0)
    values=sorted(row)
    n=len(values)
    return dict(n=n,mean=round(statistics.mean(values),3),
        low1=round(1000/statistics.mean(values[-math.ceil(.01*n):]),2),
        p99=values[math.ceil(.99*n)-1],maximum=values[-1],long=sum(t>50 for t in values))


def compare(folder):
    scene='macau' if 'dry' in folder.name else 'guiaWet'
    d=json.loads((folder/(scene+'.json')).read_text())
    q=json.loads((folder/'summary.json').read_text())
    assert d['race']['phase']=='FINISHED' and len(d['dt'])==q['frames']
    assert q['low1']==measure(d['dt'])['low1'] and q['max']==max(d['dt'])
    counters=list(csv.DictReader((folder/'system.csv').open()))
    times=[int(row['utc_ms']) for row in counters]
    pressure=[float(r['idle_pct'])<10 or int(r['swapouts'])>=1024 for r in counters]
    groups={'host_load':[],'other':[],'unobserved':[]}
    # dt starts at the first callback, but the stall clock starts at GO.
    # Recover the actual offset from the same trace wherever one is present.
    elapsed=0
    long_ends=[]
    for interval in d['dt']:
        elapsed+=interval
        if interval>50:
            long_ends.append(elapsed)
    offsets={event[0]-t for t,event in zip(long_ends,d['stalls'])}
    assert len(offsets)<=1 and len(long_ends)==len(d['stalls'])
    lag=next(iter(offsets),None)
    now=d['startedUtcMs']+(lag or 0)
    for interval in d['dt']:
        end=now+interval
        i=bisect.bisect_left(times,now)
        j=bisect.bisect_right(times,end+1015)
        if any(pressure[i:j]):
            kind='host_load'
        elif j==i or i==0 or times[i]-times[i-1]>1500:
            kind='unobserved'
        else:
            kind='other'
        groups[kind].append(interval)
        now=end
    intervals={k:measure(v) for k,v in groups.items()}
    assert sum(x['n'] for x in intervals.values())==len(d['dt'])
    assert sum(x.get('long',0) for x in intervals.values())==q['over50']
    assert intervals['host_load'].get('long',0)==q['stalls_during_busy_or_swapout']
    return dict(build=d['build'],scene=d['query'],quality_held=q['quality_held'],first_callback_offset_ms=lag,
        complete=measure(d['dt']),gate=q['pacing_gate'],intervals=intervals)


if __name__=='__main__':
    output={}
    for p in TARGETS:
        if not (p/'summary.json').exists():continue
        key=p.parent.name+'/'+p.name
        row=compare(p)
        output[key]=row
        print(key,row['gate'],row['complete']['low1'],
              [(k,v['n'],v.get('long')) for k,v in row['intervals'].items()])
    (ROOT/'test/frame-windows.json').write_text(json.dumps(output,indent=2)+'\n')
