"""Link families, flags and native WebGL wait events by gesture. No performance claims from this path."""
import json
from pathlib import Path
import sys
from collections import Counter


def groups(data):
    report = data['programs']
    body, links = report['definitions'],report['records']
    seen = {}
    rows={}
    actions = [{'id':'before','t':0}]+data['runs']
    for i,action in enumerate(actions):
        start=action['t']
        end=actions[i+1]['t'] if i+1<len(actions) else data['end']+1
        include=lambda ms:start-.5<=ms<end-.5
        current = [(t,idx) for t,idx in links if include(t)]
        cached = []
        flags=Counter()
        for t,ids in current:
            shaders=[body[j] for j in ids]
            key=tuple(s['family'] for s in shaders)
            active=set(name for s in shaders for name in s['flags'])
            if key in seen:
                before=seen[key]
                delta=tuple(sorted({('+' if name in active else '-')+name for name in active^before}))
                flags[delta]+=1
                cached.append(key)
            seen[key]=active
        waits=Counter()
        for t,name,ms in data['events']:
            if include(t) and ms>=2:
                waits[name]+=ms
        ts=Counter((key,w,h) for t,key,w,h in report['textures'] if include(t))
        rows[action['id']]=dict(links=len(current),seen=len(cached),
            changes={' '.join(delta) or 'same flags':count for delta,count in flags.items()},
            waits={name:round(ms,1) for name,ms in waits.most_common(6)},
            uploads=[list(key)+[count] for key,count in ts.most_common(6)])
    return rows


if __name__=='__main__':
    for path in map(Path,sys.argv[1:]):
        d=json.loads(path.read_bytes())
        assert d['detail'] and not d['errors']
        print(path.name,d['entry'],d['order'])
        for action,row in groups(d).items():
            if action=='before':continue
            print(' ',action,row['links'],row['seen'],row['changes'],row['waits'],row['uploads'][:3])
