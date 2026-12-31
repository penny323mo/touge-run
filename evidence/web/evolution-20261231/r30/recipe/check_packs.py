"""Verify that every light chart is byte-identical in the Macau pack, and absent in the base pack.
Inputs are clean, unprocessed Web exports and a corresponding checked-out source tree.
"""
from pathlib import Path
import json, sys, hashlib
sys.path.insert(0, str(Path(__file__).resolve().parents[5] / 'tools'))
from split_pck import read
before, current, root = map(Path, sys.argv[1:])
def pack(base):
    rows = list(base.glob('packs/*/course_trk15.pck'))
    assert len(rows) == 1
    return rows[0]
def digest(data):
    return hashlib.sha256(data).hexdigest()
old, new = pack(before), pack(current)
game, = current.glob('g_*.pck')
delta = new.stat().st_size - old.stat().st_size
assert delta < 1024**2, delta
charts = ['game/assets/models/trk15_' + v + '.res' for v in (
    'facets', 'lit_facets', 'dusk_facets', 'arcades', 'porches', 'district', 'landmarks', 'woods', 'light', 'sun_dawn', 'sun_day', 'sun_dusk')]
rows = read(new)[1]
data = {row['path']:row['data'] for row in rows if row['path'] in charts}
assert set(data) == set(charts)
assert not {r['path'] for r in read(game)[1]}.intersection(charts)
for key in charts:
    assert data[key] == (root / key).read_bytes(), key
print(json.dumps(dict(previous=old.stat().st_size, current=new.stat().st_size, added=delta,
    payload={key:dict(bytes=len(buf),sha256=digest(buf)) for key,buf in data.items()}), indent=2))
