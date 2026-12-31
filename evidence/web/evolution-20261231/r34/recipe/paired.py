"""Require camera, time and vehicle identity across the two C1 photo runs."""
from hashlib import sha256
import json
from pathlib import Path
import sys


def digest(p):
    return sha256(p.read_bytes()).hexdigest()


def match(a,b):
    paths=sorted(p.name for p in a.glob('TRK-18-*.json'))
    assert len(paths)==47 and paths==sorted(p.name for p in b.glob('TRK-18-*.json'))
    rows={}
    for name in paths:
        left,right=[json.loads((path/name).read_bytes()) for path in (a,b)]
        assert left.keys()==right.keys()
        assert all(left[k]==right[k] for k in left if k not in ('hash','scene','cover'))
        assert left['scale']==1 and left['msaa']==2
        assert left['scene']['commit'].startswith('5f1cae89')
        key=Path(name).stem
        assert all(d['hash']==digest(path/(key+'.png')) for d,path in ((left,a),(right,b)))
        rows[key] = {k:left[k] for k in ('camera','car','size','fov','msaa','scale','weather','time','road_m','reverse')}
        for k,r in (('before',left),('after',right)):
            rows[key][k] = {'sha256':r['hash'],'sun_cover':r['cover']}
    return rows


def run(base, work, old, new, folder):
    baseline=json.loads((old/'TRK-18-day-clear-fwd-9020.json').read_bytes())['scene']
    assert not folder.exists()
    rows=match(old,new)
    changes={}
    for p in sorted((base/'game/assets/models').glob('trk18*')):
        rel=p.relative_to(base)
        a,b=digest(p),digest(work/rel)
        if a!=b:
            changes[str(rel)]={'before':a,'after':b}
    assert digest(base/'game/resources/trk18.json')==digest(work/'game/resources/trk18.json')
    data={'original':baseline['commit'],'artwork':changes,'matched':rows}
    folder.mkdir(parents=True)
    (folder/'samples.json').write_text(json.dumps(data,indent=2)+'\n')
    print(len(rows),'matched C1 viewpoints. Updated',len(changes),'Tokyo assets.')


if __name__=='__main__':
    run(*map(Path,sys.argv[1:]))
