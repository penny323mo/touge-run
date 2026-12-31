"""Read real 60 Hz runs with the production car input channel and 10 Hz traces.

From the repository root, run python3 -B <this file>. The report keeps every
rejected run. For raw sample indices see drive.gd.
"""
from hashlib import sha256
import json
from pathlib import Path

root = Path(__file__).resolve().parents[1]
cars = {'gt','apex','vector','sprint','roadster','kart','formula','grandprix','moto'}
classics = {"gt", "coupe", "muscle", "sedan", "tofu", "hyper", "pod", "liner"}
grip = {'apex','vector','kart','formula','grandprix','moto'}


def runup(samples, start, end):
    """Compare the last continuous full-throttle 100+ m before first brake."""
    group = [r for r in samples if start <= r[1] <= end]
    if not group:
        return None
    peak = max(group, key=lambda row: row[2])
    stop = next((i for i,r in enumerate(group) if r[4] > .05), len(group))
    first = group[stop][1] if stop < len(group) else None
    last = next((i for i in range(stop-1, -1, -1) if group[i][3] >= .99), None)
    result = dict(peak_kmh=peak[2], at_m=peak[1], brake_m=first)
    if last is None:
        return result
    a = last
    while a and group[a][1] > group[last][1]-100 and group[a-1][3] >= .99:
        a -= 1
    metres = group[last][1]-group[a][1]
    if metres >= 100:
        result.update(start_m=group[a][1], end_m=group[last][1], metres=metres,
                      gain_kmh=round(group[last][2]-group[a][2], 2))
    return result


def measure(f):
    raw = f.read_bytes()
    row = json.loads(raw)
    data = row.pop('samples')
    car = row['id']
    assert car == row['physics_id'] and car in cars | classics
    assert row['body'] == ('concept' if car == 'gt' else car)
    assert car in classics or row['packaged_shell']
    assert data and all(len(v)==9 for v in data)
    assert all(a[0]<=b[0] and b[0]-a[0]<=101 for a,b in zip(data,data[1:]))
    assert max(s[2] for s in data) <= row['max_kmh']+.02
    issues=[]
    if not row['finish'] or not row['valid']:
        issues.append('invalid_or_unfinished')
    if row['hits'] or row['resets'] or row['contacts']:
        issues.append('contact_or_reset')
    if row['max_step']>2:
        issues.append('sampling_jump')
    if len(row['splits'])!=2 or not 0<row['splits'][0]<row['splits'][1]<row['ms']:
        issues.append('gates')
    if row['finish'] and not 0<=row['ms']-data[-1][0]<=117:
        issues.append('clock')
    if car in grip and row['drift_frames']:
        issues.append('unintended_drift')
    if car == 'kart' and row['max_gear']!=1:
        issues.append('single_speed')
    if car == 'moto' and (row['lean_deg']<15 or min(s[-1] for s in data)>=0 or max(s[-1] for s in data)<=0):
        issues.append('rider')
    if row['track']=='TRK-15':
        if row['pin_clearance'] is None or row['pin_clearance']<=0:
            issues.append('hairpin_box')
        if not row['reverse']:
            straights=[runup(data,274,1022),runup(data,1078,1824)]
            row['straights']=straights
            if car in ('apex','vector') and row['weather']=='clear' and row['brake']==5:
                if any(not s or s['peak_kmh']<=210 or s.get('gain_kmh',0)<4 for s in straights):
                    issues.append('GT_straight')
    row.update(issues=issues, trace=len(data), sha256=sha256(raw).hexdigest())
    return row


def verify(directory):
    laps = [measure(f) for f in sorted(directory.glob('*-TRK-*.json'))]
    assert laps, directory
    assert len({(s['id'], s['track'], s['reverse'], s['steer'], s['brake'], s['weather']) for s in laps}) == len(laps)
    if (directory/'matrix.json').is_file():
        matrix = json.loads((directory/'matrix.json').read_text())
        assert sorted(f.name for f in directory.glob('*-TRK-*.json')) == sorted(matrix)
    else:
        assert {r['id'] for r in laps} == cars and len(laps) == len(cars)
        assert len({(s['track'],s['reverse'],s['weather'],s['steer'],s['brake']) for s in laps}) == 1
    failures = [(r['id'], r['issues']) for r in laps if r['issues']]
    print(directory.name, len(laps), 'flagged', failures)
    return laps


if __name__=='__main__':
    groups={d.name:verify(d) for d in sorted((root/'drive').iterdir()) if d.is_dir()}
    assert groups
    (root/'test'/'laps.json').write_text(json.dumps(groups,indent=2)+'\n')
