"""Check both full-lap intervals around the original shader hitch.
This is a time window on the same input, not a reconstruction of car positions.
"""
import json
from pathlib import Path
import itertools
import math

R=Path(__file__).resolve().parents[1]
measures=json.loads((R/'test/laps.json').read_text())
latest=json.loads((R/'release/manifest.json').read_bytes())['commit']
output={}
for condition,case in [('dry','macau'),('wet','guiaWet')]:
    before=condition+'30'
    after=next(k for k in sorted(measures) if k.startswith(condition) and
               measures[k]['commit']==latest and measures[k]['usable_for_comparison'])
    times={}
    for name in [before,after]:
        row=measures[name]
        d=json.loads((R/name/(case+'.json')).read_text())
        assert d['track']=='TRK-15' and d['car']=='gt' and d['race']['phase']=='FINISHED'
        assert row['game']==d['build'] and d['first']==d['final'] and row['quality_held']
        assert d['query']==measures[before]['query']
        links=d['trace']['linkProgram']
        compiled=d['trace']['compileShader']
        if name==before:
            assert links and 41000<links[0]<42500
        else:
            assert not links and not compiled and row['passes']
        a=[delta for t,delta in zip(itertools.accumulate(d['dt']), d['dt']) if 40000<=t<54000]
        assert len(a)>650
        times[name]=dict(commit=row['commit'],frames_in_window=len(a),max_ms=max(a),
                         p99_ms=sorted(a)[math.ceil(.99*len(a))-1],over50=sum(v>50 for v in a),
                         full_lap_links=len(links),full_lap_compilations=len(compiled),
                         full_lap_over50=row['over50'],full_lap_max_ms=row['max'])
    output[condition]=times
    print(before,times[before]['max_ms'],after,times[after]['max_ms'])
(R/'test/approach.json').write_text(json.dumps(dict(window_ms=[40000,54000],rows=output),indent=2)+'\n')
