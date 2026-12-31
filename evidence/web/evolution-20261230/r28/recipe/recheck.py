"""Control for animated foliage, moving screens and timers. Renders from the
last working export and the clean build have identical packed district files,
not identical timestamps. Re-run from the local full resolution evidence set.
"""
import json
from pathlib import Path
import numpy as np
from facade_compare import load,validate,ROOT,source,W,H
sites=load(ROOT/'recipe/sites.json')
proof=load(ROOT/'test/frames.json')
assert load(ROOT/'test/packs-park-e.json')==load(ROOT/'test/packs-final.json')
rows={}
for name in ['goldDay','kamDay','courtDay','turnDay','backDay','backEntry','turnNight','copperNight']:
    frames=[]
    tags=[]
    for folder in ['base','park-e','release']:
        d=ROOT/folder
        state=validate(load(d/(name+'.json')),load(d/'manifest.json'),sites[name])
        raw,digest=source(d,name)
        frames.append(np.frombuffer(raw,np.uint8).reshape(H,W,3))
        tags.append([digest,state['query'],state['a']['pos'],state['a']['q']])
    assert tags[0][1:]==tags[2][1:] and tags[1][1]==tags[0][1] and tags[1][3]==tags[0][3]
    if tags[1][2]!=tags[2][2]:
        rows[name]=dict(excluded='repeat position differs',positions=[q[2] for q in tags],
                        sha256=[q[0] for q in tags])
        print(name,'repeat excluded',rows[name]['positions'])
        continue
    row=rows[name]=dict(sha256=[q[0] for q in tags],regions={})
    for key,l in [('west',60),('east',604)]:
        area=np.s_[156:396,3*l:3*(l+180)]
        final=frames[-1][area].astype(np.int16)
        def changed(arr):return np.max(np.abs(arr[area]-final),axis=2)>=12
        def pct(arr):return round(100*float(arr.mean()),2)
        earlier=changed(frames[0])
        control=changed(frames[1])
        assert pct(earlier)==proof[name][key]['percent_12']
        row['regions'][key]=dict(earlier=pct(earlier),repeat=pct(control),earlier_only=pct(earlier & ~control))
    print(name,*[r['earlier_only'] for r in row['regions'].values()],flush=True)
keys=['goldDay','kamDay','turnDay','backDay']
assert sum(any(s['earlier_only']>10. for s in rows[k]['regions'].values()) for k in keys)>=3
(ROOT/'test/recheck.json').write_text(json.dumps(rows,indent=2)+'\n')
