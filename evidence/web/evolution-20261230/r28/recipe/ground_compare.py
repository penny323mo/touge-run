"""Check camera, engine, resource build and PNG digest for the street-level pairs.
No pixel edits. Does not assert that the real-world pose is uniquely determined.
"""
import json
from pathlib import Path
import hashlib
import struct
import sys
ROOT = Path(__file__).resolve().parents[1]


def read(p):
    return json.loads(p.read_bytes())


def compare(root, first, last, name):
    pair=[]
    for folder,manifest in ((first,'base'),(last,'release')):
        r=read(root/folder/(name+'.json'))
        assert not r['scene_dirty'] and r['scene_commit']==read(root/manifest/'manifest.json')['commit']
        assert r['track']=='TRK-15' and r['weather']=='clear' and r['hour']==name.split('-')[0]
        assert r['msaa']==4 and r['scale']==1 and r['engine'].startswith('4.7.2-')
        img=(root/folder/(name+'.png')).read_bytes()
        assert r['sha256']==hashlib.sha256(img).hexdigest()
        assert img[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',img[16:24])==(r['width'],r['height'])
        pair.append(r)
    a,b=pair
    assert a['scene_commit']!=b['scene_commit']
    fixed={k:v for k,v in a.items() if k not in ('scene_commit','sha256')}
    assert all(b[k]==v for k,v in fixed.items())
    return dict(fixed,hashes=[r['sha256'] for r in pair])


if __name__=='__main__':
    for first,last,expected,report in [
        ('old','final',11,'ground'), ('park/base','park/final',24,'garden')
    ]:
        names=sorted(p.stem for p in (ROOT/last).glob('*.json'))
        if sys.argv[1:]:
            names=[k for k in names if k in sys.argv[1:]]
        rows={key:compare(ROOT,first,last,key) for key in names}
        if not sys.argv[1:]:
            assert len(rows)==expected
            (ROOT/'test'/(report+'.json')).write_text(json.dumps(rows,indent=2)+'\n')
        print('Matched',last,list(rows))
