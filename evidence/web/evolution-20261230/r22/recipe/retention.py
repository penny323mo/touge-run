"""Check that an open tab can still request its launch art and lazy-loaded game.
This also exercises a second publication where there are already two runtimes.
"""
from pathlib import Path
import re
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[5] / 'tools'))
from package_pages import active_runtime, verify


def check(folder):
    manifest = verify(folder)
    entry = (folder / 'index.html').read_text()
    tag, rows = active_runtime(folder, manifest)
    names = {row['path'] for row in rows}
    images = set(re.findall(r'showroom_[0-9a-f]{16}\.jpg', entry))
    assert len(images) == 1 and images <= names, 'Missing cover for the previous index'
    assert tag + '.pck' in names and 'packs/' + tag + '/course_trk15.pck' in names
    assert all(p in images or p.startswith((tag+'.','packs/'+tag+'/')) for p in names)
    old = manifest.get('previous_runtime')
    if old:
        assert old != tag and not any(old in path for path in names)
    for omit in [next(iter(images)), tag+'.wasm', 'packs/'+tag+'/course_trk15.pck']:
        partial = {'files':[f for f in manifest['files'] if f['path'] != omit]}
        try:
            active_runtime(folder,partial)
        except ValueError:
            continue
        raise AssertionError('An incomplete previous build was accepted')
    print(tag, len(names), 'active assets, cover included, no older fallback, missing files rejected')


if __name__ == '__main__':
    for source in sys.argv[1:]:
        check(Path(source))
