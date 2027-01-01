"""Recompute complete WebKit and Chromium laps and check matched conditions."""
from pathlib import Path
import hashlib
import json
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "r35" / "recipe"))
from pace import measure


def read(file):
    return json.loads(file.read_bytes())


def check(root, dry, wet):
    builds = read(root / 'builds.json')
    for i in range(3):
        assert builds['a'][i] != builds['b'][i]
    results = {}
    for browser, scene, order in [('webkit', dry, 'abba'), ('chromium', wet, 'baab')]:
        block = root / browser
        runs = {}
        legs = [label+str(1+i//2) for i,label in enumerate(order)]
        assert all((block/leg).is_dir() for leg in legs)
        for leg in legs + sorted({p.name for p in block.iterdir() if p.is_dir()} - set(legs)):
            folder = block / leg
            source = folder / (scene + '.json')
            race = read(source)
            row = measure(source)
            assert row == read(folder / 'summary.json')
            assert row['game'] == builds[leg[0]][2] and row['engine'] == browser
            assert race['car'] == 'gt' and not race['reverse']
            assert race['race']['phase'] == 'FINISHED' and race['race']['progress'] == 1
            assert race['race']['valid'] is False, 'Automated runs must not be leaderboard times'
            assert not row['errors'] and not row['wall_hits']
            assert (folder / (scene + '-finish.jpg')).stat().st_size > 1000
            runs[leg] = dict(row, raw_sha256=hashlib.sha256(source.read_bytes()).hexdigest())
            print(browser, leg, *(round(row[k],2) for k in ('avg','low1','p95','p99','max','over50')), row['pacing_gate'])
        assert all(v[k] == runs['a1'][k] for v in runs.values() for k in ('canvas','version','first','query'))
        # Preserve every lap, including failures. Only an actual change of
        # graphics settings excludes a pair from a like-for-like comparison.
        # Never drop a run just because its timing is bad.
        ids = {leg[1:] for leg in runs}
        assert set(runs) == {prefix+i for i in ids for prefix in 'ab'}
        allowed = []
        for i in sorted(ids):
            a, b = runs['a'+i], runs['b'+i]
            comparable = a['quality_held'] and b['quality_held']
            if comparable:
                allowed.append(i)
            print('pair', i, 'same quality', comparable, 'B pacing', b['pacing_gate'])
            for r in (a,b):
                r['same_quality_pair'] = comparable
        assert len(allowed) >= 2, 'Need at least two complete same-quality pairs per browser'
        results[browser] = runs
    return results


if __name__ == '__main__':
    folder, daytime, rain, dest = sys.argv[1:]
    data = check(Path(folder), daytime, rain)
    with Path(dest).open('x') as out:
        out.write(json.dumps(data, indent=2)+'\n')
    failed = [(engine, leg) for engine, rows in data.items() for leg, row in rows.items()
              if leg.startswith('b') and not (row['quality_held'] and row['pacing_gate'])]
    if failed:
        sys.exit('Candidate runs outside acceptance: '+repr(failed))
