"""Preserve individual drives of an ineligible build, never paired estimates."""
from pathlib import Path
import hashlib
import json
import sys

from host_windows import collect
sys.path.insert(0, str(Path(__file__).resolve().parents[2]/'r40/recipe'))
from stalls import inspect
from startup import stages
sys.path.insert(0, str(Path(__file__).resolve().parents[3]/'evolution-20261231/r35/recipe'))
from pace import measure


def check(root):
    builds = json.loads((root/'builds.json').read_bytes())
    windows = collect(root)
    assert json.loads((root/'host_windows.json').read_bytes()) == windows
    results = {}
    for label, frames in windows.items():
        engine, tag = label.split('/')
        path = root/label/('twiskWet.json' if engine == 'chromium' else 'twisk.json')
        full = json.loads(path.read_bytes())
        assert full['race']['phase'] == 'FINISHED' and full['race']['progress'] == 1
        assert full['car'] == 'gt' and not full['reverse'] and not full['race']['valid']
        row = measure(path)
        assert row == json.loads(path.with_name('summary.json').read_bytes())
        assert row['game'] == builds[tag[0]][2] and row['engine'] == engine
        assert not row['errors'] and not row['wall_hits']
        assert frames['raw_sha256'] == hashlib.sha256(path.read_bytes()).hexdigest()
        start = {}
        stalls = inspect(path, start)['over50']
        assert len(stalls) == len(frames['over50']) == row['over50']
        assert len(start['link_at']) == row['shader_links']
        results[label] = dict(start=start, stages=stages(path), summary=row,
                              frames_at_pressure=sum(e['coincident_host_pressure'] for e in stalls))
    assert len(results) == 8
    assert any(v['start']['link_at'] for k,v in results.items() if '/b' in k)
    return results


if __name__ == '__main__':
    print(json.dumps(check(Path(sys.argv[1])), indent=2))
