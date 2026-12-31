"""Compare two installed exports, including all auxiliary driving views."""
from hashlib import sha256
import json
from pathlib import Path
import shutil
import sys

HERE = Path(__file__).resolve().parents[1]
STATIONS = [9020, 8640, 8960, 9011, 9050, 9180, 9230]
SNAPS = {'TRK-18-'+('night-rain' if k==9180 else 'day-clear')+'-fwd-'+str(k) for k in STATIONS}


def pairs(a, b, count, versions):
    files = sorted(f.stem for f in a.glob('TRK-18-*.json'))
    assert len(files)==count and files==sorted(f.stem for f in b.glob('TRK-18-*.json'))
    rows = {}
    for stem in files:
        pair = []
        for source, build in zip((a,b), versions):
            row = json.loads((source/(stem+'.json')).read_bytes())
            assert row['scene']['commit']==build['commit'] and row['scene']['built_utc']==build['built_utc']
            assert not row['scene']['dirty'] and row['scene']['mode']=='release'
            assert row['track']=='TRK-18' and row['scale']==1 and row['msaa']==2
            assert row['size']=='(1584, 732)'
            assert sha256((source/(stem+'.png')).read_bytes()).hexdigest()==row['hash']
            pair.append(row)
        old,new=pair
        assert old.keys()==new.keys()
        assert all(old[key]==new[key] for key in old if key not in ('scene','cover','hash')),stem
        assert stem not in rows
        rows[stem] = pair
    return rows


def verify(root, previous, current):
    versions = [json.loads(p.read_bytes()) for p in (previous,current)]
    assert versions[0]['commit'].startswith('5f1cae89') and versions[1]['commit'].startswith('073ae1ed')
    assert all(not b['dirty_tracked_files'] and not b['untracked_input_files'] for b in versions)
    rows = {}
    sources = {}
    for a,b,n in [('current','final3',47),('special0','special3',33)]:
        group = pairs(root/a,root/b,n,versions)
        assert set(rows).isdisjoint(group)
        rows.update(group)
        for stem in group:
            sources[stem] = (root/a,root/b)
    assert len(rows)==80 and SNAPS<=rows.keys()
    # Never overwrite an existing original. The 47 candidate pictures and
    # these clean-build renders have distinct metadata and can differ in pixels.
    for stem in sorted(SNAPS):
        for folder,source,meta in zip(('before','after'),sources[stem],rows[stem]):
            target = HERE/folder/(stem+'.png')
            target.parent.mkdir(exist_ok=True)
            if not target.exists():
                shutil.copyfile(source/target.name,target)
            assert not target.is_symlink() and sha256(target.read_bytes()).hexdigest()==meta['hash']
    proof = HERE/'release'
    proof.mkdir(exist_ok=True)
    (proof/'photos.json').write_text(json.dumps(rows,indent=2,ensure_ascii=False)+'\n')
    print(len(rows),'matched views and',len(SNAPS),'pairs for the interactive gallery')


if __name__=='__main__':
    verify(*map(Path,sys.argv[1:]))
