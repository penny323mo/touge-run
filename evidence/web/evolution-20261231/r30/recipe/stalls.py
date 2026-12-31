"""Locate every >50 ms browser interval by the last reported game progress.
The telemetry cadence and browser timer are not aligned to scanout.
"""
from pathlib import Path
import csv,json
import sys
ROOT=Path(__file__).resolve().parents[1]


def positions(folder,name,length=6097.01):
    d=json.loads((folder/(name+'.json')).read_text())
    assert d['race']['phase']=='FINISHED'
    assert len(d['stalls'])==sum(v>50 for v in d['dt'])
    host=list(csv.DictReader((folder/'system.csv').open()))
    out=[]
    for elapsed,duration,progress in d['stalls']:
        when=d['startedUtcMs']+elapsed
        system=[row for row in host if when-duration<=int(row['utc_ms'])<=when+1015]
        nearby=[s for s in d['stats'] if abs(s[1]-progress)<.012]
        events={key:[t for t in data if elapsed-duration-250<=t<=elapsed+250]
                for key,data in d['trace'].items() if isinstance(data,list)}
        out.append(dict(elapsed_ms=elapsed,duration_ms=duration,last_progress=progress,
            approx_m=round(progress*length,1),counters=system,gl_events_within_250ms=events,
            nearby_draws=[[r[1],r[4]['draw_calls']] for r in nearby]))
    return out


if __name__=='__main__':
    runs=json.loads((ROOT/'test/laps.json').read_text())
    rows={}
    for tag,meta in runs.items():
        folder=(ROOT.parent.parent/'evolution-20261230/r28' if tag in ['dry28','wet28b'] else ROOT)/tag
        stalls=positions(folder,meta['case'])
        assert len(stalls)==meta['over50']
        rows[tag]=stalls
        print(tag,len(stalls),'stalls',[(s['duration_ms'],s['approx_m']) for s in stalls[:8]])
    (ROOT/'test/stalls.json').write_text(json.dumps(rows,indent=2)+'\n')
