"""Replay the R33 Pages rollout checks, garage pacing and complete WebKit laps."""
import csv
import importlib.util
from itertools import accumulate
import json
from pathlib import Path
from urllib.parse import parse_qs

here = Path(__file__).resolve().parents[1]
older = here.parent / 'r32'
recipe = here.parents[1] / 'evolution-20261230/r24/recipe/pace.py'
spec = importlib.util.spec_from_file_location('pace', recipe)
pace = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pace)


def read(path):
    item = json.loads(path.read_bytes())
    assert not item.get('errors'), path
    return item


pages = here / 'pages'
release = read(pages / 'manifest.json')
prior = read(older / 'pages/manifest.json')
digest = release['build_sha256']
assert release['commit'] == '5f1cae894e28ed40218c1d45f81bd19a1136f3af'
assert not release['dirty_tracked_files'] and not release['untracked_input_files']


def published():
    workflow = read(pages / 'workflow.json')
    refs = {ref: sha for sha, ref in (line.split() for line in (pages / 'remote-refs.txt').read_text().splitlines())}
    assert workflow['headSha'] == refs['refs/heads/gh-pages'] and workflow['conclusion'] == 'success'
    assert release['commit'] == refs['refs/heads/main']
    http = read(pages / 'http.json')
    assert http['sha'] == digest and http['count'] == len(http['files']) == 475
    assert len({f['path'] for f in http['files']}) == 475
    assert all(f['expected'] == f['observed'] and len(f['observed']) == 64 and not f['exit'] for f in http['files'])
    old = read(pages / 'handoff/handoff.json')
    assert old['before'] == prior['build_sha256'] and old['after'] == digest
    assert old['sample']['game'] == prior['built_utc'] and old['sample']['valid'] and old['sample']['speed'] > 40
    launches = {}
    for route, num in [('macau', 15), ('harbour', 16), ('twisk', 17), ('tokyo', 18)]:
        row = read(pages / f'special_launch/{route}.json')
        assert row['sha'] == digest
        launches[route] = (row['sample'], f'TRK-{num}', 'gt')
        steps = read(pages / f'touch/{route}.json')['log']
        assert [s['label'] for s in steps] == ['pause', 'toggle', 'drive', 'restart', 'new run', 'restore']
        assert [s['line'] for s in steps] == [True, False, False, False, False, True]
        assert [s['paused'] for s in steps] == [True, True, False, False, False, True]
        assert steps[3]['phase'] == 'COUNTDOWN' and steps[4]['phase'] == 'RUNNING'
    for car in ('grandprix', 'formula', 'moto', 'apex', 'kart'):
        trial = car + ('-tokyo' if car == 'formula' else '-panel')
        row = read(pages / f'test_drives/{trial}.json')
        assert row['hash'] == digest
        launches[trial] = (row['sample'], 'TRK-18' if car == 'formula' else 'TRK-15', car)
    for name, (sample, track, car) in launches.items():
        assert (sample['game'], sample['track'], sample['car']) == (release['built_utc'], track, car), name
        assert sample['valid'] and sample['speed'] > 40 and not sample['hits']
    for engine in ['webkit', 'chromium']:
        archive = read(pages / f'studies/{engine}.json')
        assert [len(archive['routes']), archive['images'], len(archive['speeds'])] == [8, 130, 24]
        assert len(read(pages / f'tokyo_stills/{engine}.json')['loaded']) == 14
        assert len(read(pages / f'gallery/{engine}.json')['cases']) == 12
    views = [read(pages / f'garage_day/{form}.json')['checks'] for form in ['phone', 'small', 'landscape', 'desktop']]
    assert all(rows == views[0] for rows in views)
    cars = ['gt', 'sprint', 'roadster', 'apex', 'vector', 'kart', 'formula', 'grandprix', 'moto']
    assert [(r['id'], r['style']) for r in views[0]] == [(c, s) for c in cars for s in ('paced', 'flat')]
    menu = read(here / 'web/menu/results.json')
    assert len(menu['checks']) == 21 and menu['hash'] == digest
    return {name: s['speed'] for name, (s, _, _) in launches.items()}


def selection():
    out = {}
    for path in sorted((here / 'pace').glob('garage-*/*.json')):
        raw = read(path)
        assert raw['hash'] == digest and raw['built'] == release['built_utc']
        assert len(raw['order']) == len(set(raw['order'])) == 16
        runs = {a['id']: a for a in raw['runs']}
        row = out[path.stem] = {'launch_ms': raw['launch']}
        for action in ('mode', 'select-coupe', 'open'):
            if action in runs:
                row[action] = {k: runs[action][k] for k in ('maxMs', 'link')}
        for n in ('1', '2'):
            for group, keys in [('cars', raw['order']), ('settings', ('road', 'bay'))]:
                actions = [runs[k+n] for k in keys]
                row[group+n] = {'worst': max(actions, key=lambda a: a['maxMs'])['id'],
                                'maxMs': max(a['maxMs'] for a in actions),
                                'links': sum(a['link'] for a in actions)}
                if n == '2':
                    assert not row[group+n]['links']
    assert set(out) == {'webkit-gt', 'chromium-gt', 'webkit-menu', 'chromium-menu'}
    return out


def lap(root, source, car, scene):
    packet = read(root / (scene+'.json'))
    result = pace.measure(root / (scene+'.json'))
    assert result == read(root / 'summary.json') and result['game'] == source['built_utc']
    query = parse_qs(result['query'].lstrip('?'))
    assert query['car'] == [car] and query['auto'] == ['1'] and query['ghost'] == ['0']
    assert query['track'] == [packet['track']] == ['TRK-18' if scene.startswith('shuto') else 'TRK-15']
    assert query['weather'] == ['rain' if scene == 'shutoWet' else 'clear']
    assert query['time'] == ['night' if scene == 'shutoWet' else 'day']
    assert packet['car'] == car and packet['reverse'] == (scene == 'shutoRev')
    assert packet['race']['phase'] == 'FINISHED' and not packet['race']['valid']
    assert result['engine'] == 'webkit' and result['canvas'] == [2532, 1170]
    assert result['first'] == {'fx': True, 'glow': False, 'msaa': 2, 'render_scale': 1, 'shadows': False}
    ends = [t + packet['scales'][0][0] for t in accumulate(packet['dt'])]
    assert [(t, dt) for t, dt in zip(ends, packet['dt']) if dt > 50] == [(t,dt) for t,dt,_ in packet['stalls']]
    keys = ('game query version avg low1 p95 p99 max over50 frames rendered_ms wall_hits '
            'host_busy_mean_pct swapout_mib quality_held pacing_gate shader_links '
            'stalls_during_busy_or_swapout').split()
    row = {k: result[k] for k in keys}
    row['penalty_ms'] = packet['race']['penalty_ms']
    row['stalls'] = []
    with (root/'system.csv').open() as stream:
        host = list(csv.DictReader(stream))
    for t, ms, position in packet['stalls']:
        nearby = {name: sum(abs(x-t) <= 750 for x in events)
                  for name, events in packet['trace'].items() if isinstance(events, list)}
        at = packet['startedUtcMs']+t
        # Keep every sample overlapping the frame. Host counters refer
        # to the complete computer and cannot identify a single process.
        samples = [s for s in host if at-ms <= int(s['utc_ms']) <= at+1015]
        row['stalls'].append(dict(ms=ms, progress=position, events_within_750ms=nearby,
                                  host_samples=samples))
    row['pass'] = (row['quality_held'] and row['pacing_gate'] and not row['wall_hits'] and not row['penalty_ms'])
    return row


def compare():
    rows = {}
    for scene in ('shuto', 'shutoWet', 'shutoRev'):
        old = lap(older / 'pace/final' / scene, prior, 'gt', scene)
        new = lap(here / 'pace/gt' / scene, release, 'gt', scene)
        assert all(old[k] == new[k] for k in ('query', 'version'))
        rows['r32/gt/'+scene] = old
        rows['r33/gt/'+scene] = new
    for car in ('grandprix', 'moto'):
        rows['r33/'+car+'/macau'] = lap(here / 'pace' / car / 'macau', release, car, 'macau')
    for label in ('a1', 'b1', 'b2', 'a2'):
        build = prior if label.startswith('a') else release
        trial = lap(here / 'pace/order' / label, build, 'gt', 'shutoRev')
        assert all(trial[k] == rows['r33/gt/shutoRev'][k] for k in ('query', 'version'))
        rows['order/'+label] = trial
    for name, row in rows.items():
        print(name, *(row[k] for k in ('avg', 'low1', 'p95', 'p99', 'max', 'over50', 'wall_hits', 'pass')))
    return rows


if __name__ == '__main__':
    output = dict(moving_kmh=published(), garage=selection(), laps=compare())
    (here / 'test/browser.json').write_text(json.dumps(output, indent=2)+'\n')
