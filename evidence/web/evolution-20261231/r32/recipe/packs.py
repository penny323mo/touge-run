"""Inspect the clean game export before Pages adds a one-release fallback."""
import hashlib
import json
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parents[5]/'tools'))
from split_pck import read


web, source = map(Path, sys.argv[1:])
build = json.loads((web/'BUILD_MANIFEST.json').read_text())
assert not build['dirty_tracked_files'] and not build['untracked_input_files']
base, = web.glob('g_*.pck')
packs = web/'packs'/base.stem
paths = {r['path']:r['data'] for r in read(base)[1]}
result = dict(commit=build['commit'],base_bytes=base.stat().st_size,events={})
for event in ('15','16','17','18'):
    key = 'trk'+event
    file = packs/('course_'+key+'.pck')
    rows = read(file)[1]
    scene = {r['path']:r['data'] for r in rows}
    models = sorted(p.relative_to(source).as_posix() for p in
                    (source/'game/assets/models').glob(key+'_*.res'))
    if event=='18':
        assert {Path(s).stem for s in models} == {
            'trk18_'+kind for kind in
            ('solar','boards','guidance','return','woods','terrain','deck','bores','district','landmarks','skyline',
             'sun_day','sun_dawn','sun_dusk','facets','dawn_facets','dusk_facets','lit_facets')}
    assert models and set(scene)==set(models), (key,set(scene)^set(models))
    assert not set(paths).intersection(models)
    for name in models:
        assert scene[name]==(source/name).read_bytes(), name
    result['events'][key]=dict(count=len(scene),size=file.stat().st_size,
        files={k:hashlib.sha256(scene[k]).hexdigest() for k in sorted(scene)})
    if event!='15':
        for name in [f'game/resources/{key}.json',
                     f'game/resources/ghosts/trk-{event}.res', f'game/resources/ghosts/trk-{event}-rev.res']:
            assert (source/name).read_bytes()==paths[name], name
print(json.dumps(result,indent=2))
