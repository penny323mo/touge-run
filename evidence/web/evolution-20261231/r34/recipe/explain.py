"""Locate long intervals relative to browser callback entry and return, without inferring GPU time."""
import json
from pathlib import Path
import sys


def breakdown(d):
    assert d['race']['phase']=='FINISHED' and d['race']['progress']==1
    assert not d['errors'] and d['engine']=='webkit'
    f=d['phaseProbe']
    assert f['callbacks']>=len(d['dt']) and f['game']>500 and f['sample']
    assert f['start']>=d['goMs'] and f['lastEnd']>f['start']+300000
    memory=sorted({z for q in f['sample'] for z in q[-1]})
    out=dict(game=d['build'], query=d['query'], telemetry_changes=f['game'], callback_count=f['callbacks'],
             observed_capacity_bytes=memory, stalls=[])
    for t,ms,progress in d['stalls']:
        end=t+d['goMs']
        windows=[]
        for when,kind,width,k,changed,visible in f['links']:
            assert visible=='visible'
            overlap=max(0,min(when,end)-max(end-ms,when-width))
            if not overlap:continue
            windows.append(dict(type=kind,ms=width,overlap_ms=round(overlap,2),state_change=changed if kind=='callback' else None))
        nearby={k:sum(abs(x-t)<=750 for x in v) for k,v in d['trace'].items() if isinstance(v,list)}
        out['stalls'].append(dict(t=t,elapsed_ms=ms,progress=progress,windows=windows,gl_within_750ms=nearby))
    return out


if __name__=='__main__':
    for name in sys.argv[1:]:
        path=Path(name)
        d=json.loads(path.read_bytes())
        result=breakdown(d)
        print(path.stem,d['measure'],result['observed_capacity_bytes'])
        for row in result['stalls'][:15]:
            print(row['elapsed_ms'],row['progress'],[(w['type'],w['ms'],w['overlap_ms']) for w in row['windows']])
        (path.parent/'phase.json').write_text(json.dumps(result,indent=2)+'\n')
