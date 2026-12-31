"""Recheck archived R31.3 production-export runs, after results.py and slide/recipe/verify.py."""
from pathlib import Path
from hashlib import sha256
import gzip
import json
import sys

here = Path(__file__).resolve().parents[1]


def load(path):
    return json.loads((here/path).read_bytes())


build = load('test/release-build.json')
assert not build['dirty_tracked_files'] and not build['untracked_input_files']
assert build['commit'] == load('test/release-packs.json')['commit']
drift = load('test/release-drift.json')
assert build['commit'] == drift['version'] and drift['camera_and_frame_match']
assert len(drift['headless']) == 12 and len(drift['captures']) == 8
for case, digest in drift['headless'].items():
    got = gzip.decompress((here/'slide/headless'/(case+'.csv.gz')).read_bytes())
    assert sha256(got).hexdigest() == digest
for case, image in drift['captures'].items():
    assert sha256((here/'slide/photos'/case).read_bytes()).hexdigest() == image['sha256']
laps = load('test/laps.json')
batch = sys.argv[1] if len(sys.argv)>1 else 'release-art'
for key, track, rev, sky in [('macau',15,False,'day'), ('guiaWet',15,False,'night'),
                             ('melcoRev',15,True,'day'), ('twisk',17,False,'day'),
                             ('twiskRev',17,True,'day')]:
    d = load(f'pace/{batch}/{key}/{key}.json')
    s = laps[f'{batch}/{key}']
    assert s['game'] == d['build'] == build['built_utc']
    assert d['engine'] == 'webkit' and d['track'] == 'TRK-'+str(track)
    assert d['reverse'] == rev and d['car'] == 'gt'
    assert f'time={sky}&weather='+('rain' if sky=='night' else 'clear') in d['query']
    assert s['pacing_gate'] and s['quality_held'] and not s['shader_links']
    assert not d['errors'] and not d['wallHits']
    r = d['race']
    assert r['phase'] == 'FINISHED' and r['progress'] == 1 and r['penalty_ms'] == 0
    assert not r['valid'] and not r['new_record'] and 'auto=1' in d['query']
    if track == 15:
        assert s['max_40_to_54_ms'] <= 50
    print(key, r['final_ms'], s['low1'], s['max'], s['over50'])
for key in ('day','night','reverse'):
    d = load(f'test/entry/{key}-release.json')
    assert d['build'] == build['built_utc'] and d['done'] and not d['errors'] and not d['trace']
    upfront = {(row[2],row[3]) for row in d['surfaces'] if row[0] == 0}
    assert {('drawElements',1512),('drawArrays',3024),('drawArrays',444)} <= upfront
    assert not any(row[0] > (115000 if key=='reverse' else 35000) for row in d['surfaces'])
    print(key, 'apron before GO')
extra = laps['release-confirm/twiskRev']
assert extra['game'] == build['built_utc'] and extra['pacing_gate'] and extra['quality_held']
assert extra['query'] == laps['release-art/twiskRev']['query']
old = laps['release-art/twiskRev']['stalls']
new = extra['stalls']
coincident = [s for s in old if any(abs(s['progress']-t['progress']) <= .001 for t in new)]
print('Twisk reverse repeat:', extra['low1'], extra['over50'], 'common within ~11.4 metres', len(coincident))
print('Release', build['commit'])
