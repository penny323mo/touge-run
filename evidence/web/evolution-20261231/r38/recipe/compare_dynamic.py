"""Separate cross-build differences from within-build variation on control courses."""
import json
from pathlib import Path
from hashlib import sha256
import sys
import numpy as np
from PIL import Image


def analyse(start, repeat, report):
    sections = {}
    raw = json.loads(report.read_bytes())
    for name, row in raw['comparisons'].items():
        if row['track'] == 'TRK-16':
            continue
        old, same = [folder/(name+'.png') for folder in (start, repeat)]
        a, b = [json.loads(p.with_suffix('.json').read_bytes()) for p in (old, same)]
        assert a['hash'] == row['before']
        for meta, source in [(a,old),(b,same)]:
            assert meta['hash'] == sha256(source.read_bytes()).hexdigest()
            assert meta['scene']['commit'] == raw['versions'][0] and not meta['scene']['dirty']
        assert {k: v for k,v in a.items() if k != 'hash'} == {k: v for k,v in b.items() if k != 'hash'}
        old_rgb, new_rgb = [np.asarray(Image.open(p).convert('RGB'), dtype=np.int16) for p in (old,same)]
        delta = np.abs(old_rgb-new_rgb).max(axis=2)
        sections[name] = dict(before=a['hash'], control=b['hash'], after=row['after'],
            count=delta.size, repeated_mean_max=round(float(delta.mean()),6),
            repeated_over_10=int((delta>10).sum()), compared_mean_max=row['mean_pixel_max'],
            compared_over_10=row['over_10'])
    assert len(sections) == 13
    return sections


if __name__ == '__main__':
    a,b,report,out=map(Path,sys.argv[1:])
    output=analyse(a,b,report)
    for track in ['TRK-15','TRK-17','TRK-18']:
        rows=[r for key,r in output.items() if key.startswith(track)]
        for col in ['repeated_mean_max','compared_mean_max','repeated_over_10','compared_over_10']:
            data=np.array([r[col] for r in rows])
            print(track,col,'min/median/max',data.min(),np.median(data),data.max())
    with out.open('x') as stream:
        stream.write(json.dumps(output,indent=2)+'\n')
