"""WebKit full laps. Keep all attempts, and name external pressure separately.
The high-load flag cannot establish the cause of any particular long frame.
"""
import csv
from itertools import groupby
import json
from pathlib import Path
import statistics
import sys

ROOT=Path(__file__).resolve().parents[1]
OLD=ROOT.parent.parent/'evolution-20261230/r28'
sys.path.insert(0,str(ROOT.parent.parent/'evolution-20261230/r24/recipe'))
from pace import measure


def read(path):
    return json.loads(path.read_bytes())


def compare(folder, day, release):
    name='macau' if day else 'guiaWet'
    source=folder/(name+'.json')
    data=read(source)
    m=measure(source)
    saved=read(folder/'summary.json')
    assert all(m[k]==v for k,v in saved.items()),folder
    source_version = ROOT/'warm' if folder.name in ('dry30','wet30') else ROOT
    expected=read((source_version if release else OLD)/'release/manifest.json')
    assert m['game']==expected['built_utc']
    assert m['engine']=='webkit' and m['version']=='27.2' and m['canvas']==[2532,1170]
    assert data['race']['phase']=='FINISHED' and data['car']=='gt' and data['track']=='TRK-15'
    assert m['first']['render_scale']==1 and m['first']['msaa']==2
    t0=data['startedUtcMs']
    t1=t0+sum(data['dt'])
    counters=list(csv.DictReader((folder/'system.csv').open()))
    counters=[s for s in counters if t0<=int(s['utc_ms'])<=t1]
    high=[float(s['idle_pct'])<10 for s in counters]
    runs=[sum(1 for _ in seq) for busy,seq in groupby(high) if busy]
    maximum=max([0]+runs)
    pressure=maximum>=2 or m['swap_out_pages']*16>1024**2
    assert m['host_samples']==len(counters)>195
    stats=[sample[4] for sample in data['stats']]
    counts=sorted(row['draw_calls'] for row in stats)
    stable=not m['errors'] and not m['shader_links'] and not m['wall_hits'] and m['quality_held']
    return dict(m,case=name,commit=expected['commit'],host_peak_run=maximum,pressure=pressure,
        draw_samples=len(counts),median_draw_calls=statistics.median(counts),max_draw_calls=max(counts),
        passes=stable and m['pacing_gate'],usable_for_comparison=stable and not pressure)


if __name__=='__main__':
    rows={}
    for day in (True,False):
        ref=['dry28'] if day else ['wet28b']
        folders=[OLD/f for f in ref if (OLD/f/'summary.json').is_file()]
        folders+=sorted(d.parent for d in ROOT.glob(('dry30*' if day else 'wet30*')+'/summary.json'))
        baseline=compare(folders[0],day,False)
        repeats=sorted(d.parent for d in ROOT.glob(('dryRef*' if day else 'wetRef*')+'/summary.json'))
        for f in folders+repeats:
            r=compare(f,day,f.parent==ROOT and f not in repeats)
            assert all(r[k]==baseline[k] for k in ['engine','version','canvas','first','query'])
            rows[f.name]=r
            print(f.name,*[r[k] for k in ('avg','low1','p95','p99','max','over50','swapout_mib',
                'host_peak_run','median_draw_calls','max_draw_calls','passes','usable_for_comparison')])
    (ROOT/'test/laps.json').write_text(json.dumps(rows,indent=2)+'\n')
