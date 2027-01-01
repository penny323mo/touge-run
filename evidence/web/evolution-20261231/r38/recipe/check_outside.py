"""Check same native chase camera on other streets and courses at fixed 60 Hz.
Other routes exercise the same materials with the new switches disabled.
"""
from collections import Counter
from pathlib import Path
from hashlib import sha256
import sys
import json
from PIL import Image
import numpy as np


def evaluate(before, after, commits):
    names = sorted(p.name for p in before.glob('TRK-*.json'))
    assert names == sorted(p.name for p in after.glob('TRK-*.json'))
    assert Counter(p[4:6] for p in names) == {'16': 14, '15': 5, '17': 5, '18': 3}
    changes = {}
    for name in names:
        paths = [p / name for p in (before, after)]
        a, b = [json.loads(p.read_bytes()) for p in paths]
        for key in ('car', 'camera', 'fov', 'road_m', 'sample', 'msaa', 'size',
                    'scale', 'track', 'time', 'reverse', 'weather'):
            assert a[key] == b[key], (name, key)
        same = a['hash'] == b['hash']
        for record, commit, p in zip([a, b], commits, paths):
            assert record['hash'] == sha256(p.with_suffix('.png').read_bytes()).hexdigest()
            assert commit == record["scene"]["commit"] and not record["scene"]["dirty"]
            assert record['scene']['mode'] == 'release'
        assert a['msaa'] == 2 and a['size'] == '(1584, 732)' and a['scale'] == 1
        old, new = [np.asarray(Image.open(p.with_suffix('.png')).convert('RGB'), dtype=np.int16) for p in paths]
        diff = np.abs(new-old).max(axis=2)
        row = dict(before=a['hash'], after=b['hash'], track=a['track'], identical_png=same,
                   camera=a['camera'], road_m=a['road_m'], fov=a['fov'], car=a['car'],
                   differing_pixels=int(np.count_nonzero(diff)), max_channel=int(diff.max()),
                   mean_pixel_max=round(float(diff.mean()), 6), pixel_count=diff.size,
                   over_10=int((diff > 10).sum()))
        changes[name[:-5]] = row
        print(name[:-5],row['differing_pixels'],row['max_channel'],row['mean_pixel_max'],row['over_10'])
    return dict(versions=commits, comparisons=changes)


if __name__ == '__main__':
    a, b, c, first, second = sys.argv[1:]
    table = evaluate(Path(a), Path(b), [first, second])
    with Path(c).open('x') as handle:
        handle.write(json.dumps(table, indent=2)+'\n')
