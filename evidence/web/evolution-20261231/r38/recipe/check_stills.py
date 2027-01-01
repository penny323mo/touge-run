"""Full-size game views, identical cameras. Still frames do not measure performance."""
from pathlib import Path
from hashlib import sha256
import os, sys, shutil, json

def data(file):
    return json.loads(file.read_bytes())

def compare(older,newer,projected=None):
    seen = {}
    shots = {p.name for p in newer.glob('TRK-16-*.json')}
    assert shots == {p.name for p in older.glob('TRK-16-*.json')}
    assert len(shots) == 72, len(shots)
    for key in sorted(shots):
        old,new = [data(folder/key) for folder in (older,newer)]
        for name in ['track','time','weather','reverse','camera','car','road_m','sample','msaa','scale','size','fov']:
            assert old[name] == new[name],(key,name)
        assert old.get('shelter') == new.get('shelter')
        assert old['track']=='TRK-16' and old['msaa']==2 and old['scale']==1. and old['size']=='(1584, 732)'
        for folder,row in [(older,old),(newer,new)]:
            assert row['hash']==sha256((folder/key).with_suffix('.png').read_bytes()).hexdigest()
        if projected:
            for i,photo in enumerate([old,new]):
                assert photo['scene']['commit']==projected[i] and not photo['scene']['dirty']
                assert photo['scene']['mode']=='release'
        seen[Path(key).stem] = dict(before=old['hash'],after=new['hash'],equal=old['hash']==new['hash'],
                                    sample=old['sample'],station=old['road_m'],time=old['time'],
                                    camera=old['camera'],fov=old['fov'],car=old['car'],cover=old.get('shelter'))
    assert any(not row['equal'] for row in seen.values())
    return seen

if __name__=='__main__':
    old,new,out,*builds=sys.argv[1:]
    assert len(builds) in [0,2]
    rows=compare(Path(old),Path(new),builds)
    with Path(out).open('x') as handle:
        handle.write(json.dumps(dict(builds=builds,comparisons=rows),indent=2)+'\n')
    print(len(rows),'matched pairs',sum(not row['equal'] for row in rows.values()),'changed')
