"""Select the two actual views, verify frame identity, preserve the source WebP."""
import hashlib
import json
from pathlib import Path
import sys

ids = 'gt sprint roadster apex vector kart formula grandprix moto'.split()


def select(near, chase, out):
    out.mkdir(parents=True, exist_ok=True)
    results = {}
    for car in ids:
        row = {}
        for view, directory in [('trackside', near), ('chase', chase)]:
            source = directory / (car + '-day')
            data = json.loads((source / 'photo.json').read_bytes())
            assert data['track'] == 'TRK-15' and data['id'] == car
            assert data['time'] == 'day' and data['weather'] == 'clear'
            assert data['msaa'] == 2 and data['scale'] == 1 and data['resolution'] == '(1280, 720)'
            assert data['controls'] == [5,5] and data['hits'] == data['resets'] == 0
            assert data.get('view','trackside') == view
            photo, = (p for p in data.pop('photos') if p['name'] == '0322.webp')
            assert 322 <= photo['m'] <= 324.2 and photo['kmh'] > 80
            raw = (source / photo['name']).read_bytes()
            assert hashlib.sha256(raw).hexdigest() == photo['sha256']
            dest = out / (car + '-' + view + '.webp')
            if dest.exists():
                assert dest.read_bytes() == raw
            else:
                dest.write_bytes(raw)
            row[view] = dict(data, **photo)
        a, b = row.values()
        assert all(a[key] == b[key] for key in row['chase'] if key not in ('view','fov','lens','sha256'))
        assert a['lens'] != b['lens'] and a['sha256'] != b['sha256']
        results[car] = row
    (out / 'photos.json').write_text(json.dumps(results, indent=2) + '\n')
    print('Same tick, transform, progress and speed for',len(results),'pairs.')


if __name__ == '__main__':
    select(*map(Path,sys.argv[1:]))
