"""Compare the actual published Web base packs using the project's GDPC parser.
Run at the repo root. Arguments are previous site folder, new site folder and output.
"""
from pathlib import Path
import hashlib
import json
import sys

sys.path.insert(0, str(Path('tools').resolve()))
from split_pck import read


def inspect(folder):
    release = json.loads((folder/'BUILD_MANIFEST.json').read_bytes())
    prefix = 'g_'+release['commit'][:8]+'_'
    base = next(folder.glob(prefix+'*.pck'))
    rows = {r['path']: r for r in release['files']}
    assert hashlib.sha256(base.read_bytes()).hexdigest() == rows[base.name]['sha256']
    _, entries = read(base)
    assets = {row['path']: [len(row['data']), hashlib.sha256(row['data']).hexdigest()] for row in entries}
    assert len(assets) == len(entries)
    parts = {Path(p).name: [r['bytes'], r['sha256']] for p,r in rows.items()
             if p.startswith('packs/'+base.stem+'/')}
    return dict(commit=release['commit'], path=base.name, size=base.stat().st_size,
                files=len(assets), wasm=rows[base.stem+'.wasm']['sha256']), assets, parts


a, old, packs = inspect(Path(sys.argv[1]))
b, new, parts = inspect(Path(sys.argv[2]))
assert a['wasm'] == b['wasm']
assert old.keys() == new.keys()
assert packs == parts and len(packs) == 43 and 'packs.json' in packs
changed = {k: [old[k],new[k]] for k in sorted(old) if old[k] != new[k]}
assert [k for k in changed if k.endswith('.gdc')] == ['game/scripts/core/content_packs.gdc']
with Path(sys.argv[3]).open('x') as file:
    json.dump(dict(before=a, after=b, changed=changed, packs=packs),file,indent=2)
    file.write('\n')
print(len(packs)-1,'packs unchanged;',a['files'],'base entries;',len(changed),'bytewise differences')
