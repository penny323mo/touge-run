"""Check packaged GT runs in pairs. Do not mix rendered and headless warm-ups."""
import hashlib
import json
import sys
from pathlib import Path

MARKS = [280, 200, 150, 117, 94, 74, 60, 48, 39, 32, 24, 16, 8]


def read(path):
    return json.loads(path.read_bytes())


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def verify(root, expected, cases, output=None):
    report = {}
    for mode, a, b, case in cases:
        direction, time, weather = case.split('-')
        shots = mode == 'draw'
        assert mode in ('draw', 'fixed') and a != b and len(set(expected)) == 2
        pair = []
        files = {}
        for batch, version, label in zip([a, b], expected, ['before', 'after']):
            src = root / batch / case / 'store'
            run = read(src / 'result.json')
            build = run.pop('build')
            assert build['commit'] == version and not build['dirty'] and build['mode'] == 'release'
            assert run['finished'] and run['pass'] and run['valid']
            assert run['car'] == 'gt' and run['paint'] == 0 and run['assistance'] == [5, 5]
            assert ('rev' if run['reverse'] else 'fwd') == direction
            assert run['time'] == time and (run['weather'] or 'clear') == weather
            assert run['physics_hz'] == 60 and run['ticks'] > 1000
            assert not run['hits'] and not run['resets'] and len(run['trace_sha256']) == 64
            assert [f['name'] for f in run['frames']] == ([f'{x:03}.png' for x in MARKS] if shots else [])
            files[label] = {}
            for frame in run['frames']:
                path = src / frame['name']
                sha = frame.pop('hash')
                assert sha == digest(path)
                files[label][path.name] = sha
            if output:
                dest = output / mode / case / (label+'.json')
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes((src / 'result.json').read_bytes())
            pair.append(run)
        assert pair[0] == pair[1], (case, [k for k in pair[0] if pair[0][k] != pair[1][k]])
        assert (mode+'/'+case) not in report
        report[mode+'/'+case] = {key: run[key] for key in
                                ['track','ticks','trace_sha256','ms','splits','resets','hits','peak_kmh']}
        report[mode+'/'+case]['matched_cameras'] = len(run['frames'])
        report[mode+'/'+case]['image_sha256'] = files
    return dict(builds=expected, comparisons=report)


if __name__ == '__main__':
    base, dest, before, after, *specs = sys.argv[1:]
    assert specs and not Path(dest).exists()
    cases = []
    for spec in specs:
        mode, a, b, *scenes = spec.split(':')
        assert scenes
        cases.extend((mode, a, b, scene) for scene in scenes)
    result = verify(Path(base), [before, after], cases, Path(dest))
    (Path(dest) / 'results.json').write_text(json.dumps(result, indent=2)+'\n')
    for key, info in result['comparisons'].items():
        print(key, info['ticks'], info['ms'], info['matched_cameras'])
