"""Re-use the original camera controls while checking a new export."""
import json
from pathlib import Path
import sys
from controls import read, stills, finishes, downloads


def audit(root):
    old = read(root/'compare.json')['before']
    second = root/'release'
    new = read(second/'tests/native/summary.json')['commit']
    origins = read(second/'shots.json')
    assert origins['after']['commit'] == new != origins['before']['commit']
    assert origins['before']['commit'] == read(root/'compare.json')['after']
    return dict(before=old, after=new, frames=stills(second,old,new,root),
                finishes=finishes(second,old,new,root), downloads=downloads(second,new))


if __name__ == '__main__':
    folder = Path(sys.argv[1])
    result = audit(folder)
    out = folder/'release/controls/checks.json'
    if '--save' in sys.argv:
        with out.open('x') as f:
            json.dump(result, f, ensure_ascii=False, indent=2)
            f.write('\n')
    assert read(out)==result
    print(result['after'], len(result['frames']), 'paired controls', len(result['finishes']), 'finishes')
