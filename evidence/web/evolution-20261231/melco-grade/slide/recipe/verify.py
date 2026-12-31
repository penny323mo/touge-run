"""Validate actual 60 Hz laps of a short segment using physics frames, not display FPS."""
import csv
import gzip
import hashlib
import json
from itertools import groupby
from pathlib import Path
import sys


def longest(rows):
    return max((sum(1 for _ in run) for yes, run in groupby(rows) if yes), default=0)


def frames(p):
    if p.is_file():
        return p.read_bytes()
    return gzip.decompress(p.with_suffix('.csv.gz').read_bytes())


def measure(folder, replay):
    fixture = json.loads((Path(__file__).with_name('accept.json')).read_bytes())
    runs = json.loads((folder/'runs.json').read_bytes())
    assert [r['params'] for r in runs] == fixture
    if replay:
        assert (folder/'runs.json').read_bytes() == (replay/'runs.json').read_bytes()
    result = {}
    for run in runs:
        name = run['name']
        raw = frames(folder/(name+'.csv'))
        if replay:
            assert raw == frames(replay/(name+'.csv')), name
        rows = [{k: v if k == 'state' else float(v) for k, v in row.items()}
                for row in csv.DictReader(raw.decode().splitlines())]
        assert len(rows) == run['frames'] and rows[0]['kmh'] == run['speed0'] == 0.
        assert rows[0]['state']=='GRID'
        assert run['step'] <= 1 and run['off'] == run['resets'] == run['penalty'] == 0
        assert not run['air']
        t = run['trigger']
        assert t > 100
        assert [i for i, row in enumerate(rows) if row['handbrake']] == list(range(t, t+12))
        assert all(row['gas'] == row['applied_gas'] == 1 and
                   row['brake'] == row['applied_brake'] == 0 for row in rows[t:t+12])
        errors, valid, outside, whole, close = [], [], [], [], []
        bank_errors, slip_events = [], []
        for i, row in enumerate(rows):
            assert i == row['tick']
            assert abs(row['steer']) <= 1.0
            assert all(0 <= row[k] <= 1 for k in ('brake','gas','applied_brake','applied_gas'))
            hit = row['hits'] > 0 or row['scrape'] > 0
            if row['ground'] and not hit:
                errors.append(row['post_step_velocity_delta_kmh'])
            drift = row['state']=='DRIFTING' and abs(row['slip_deg']) >= 8 and row['kmh'] >= 40
            assert drift == bool(row['drift'])
            active = (t < i <= t + 90) and drift and not hit
            valid.append(active)
            outside.append(active and row['outside_centre_m'] > 0)
            whole.append(active and row['outside_nearest_m'] > 0)
            close.append(active and row['close'] > 0)
            if drift and not hit:
                slip_events.append(i)
                # These short slides have not reached the time-based multiplier.
                assert len(slip_events) < 90
                predicted = .045 * min(50.,abs(row['slip_deg'])) * min(180.,row['kmh']) / 60.
                if row['close']:
                    predicted *= 1.6
                bank_errors.append(abs((row['chain']-rows[i-1]['chain']) - predicted))
        assert max(errors) < .1 and max(bank_errors) < .00001, name
        assert longest(valid) >= 6, name
        if name.endswith('wall'):
            assert run['hits']==run['lost']==1 and run['wall']>0 and run['score']==0
            assert max(r['chain'] for r in rows)>1 and rows[-1]['chain']==0.
            assert not run['finish']
        else:
            assert run['finish'] and run['hits']==run['wall']==run['lost']==0
            assert run['margin']>.08 and run['bank'] > slip_events[-1]
            assert rows[-1]['total']==run['score']==int(max(r['chain'] for r in rows))>0
            assert run['score']==int(sum(max(0,rows[i]['chain']-rows[i-1]['chain'])
                                         for i in slip_events))
            if name.endswith('outer'):
                assert longest(outside) >= 6 and longest(whole)>=6 and sum(close)>=6, name
            else:
                assert all(row['outside_farthest_m'] < 0 for row in rows), name
        sample = [row for i,row in enumerate(rows) if outside[i]]
        if not sample:
            sample = [row for i,row in enumerate(rows) if valid[i]]
        result[name] = dict(
            csv_sha256=hashlib.sha256(raw).hexdigest(), frames=len(rows), trigger=t,
            first_slide=slip_events[0], last_slide=slip_events[-1], single_longest=longest(valid),
            outside_frames=sum(outside), outside_consecutive=longest(outside),
            whole_consecutive=longest(whole), near_frames=sum(close),
            sample=('outside' if any(outside) else 'control'), interval=[sample[0]['tick'],sample[-1]['tick']],
            stations=[sample[0]['station_m'],sample[-1]['station_m']],
            speed=[min(r['kmh'] for r in sample),max(r['kmh'] for r in sample)],
            min_abs_slip=min(abs(r['slip_deg']) for r in sample),
            rail_gap_m=min(r['rail_margin_m'] for r in rows), speed_at_trigger=rows[t]['kmh'],
            speed_half_second=rows[t+30]['kmh'] if t+30<len(rows) else None,
            pedal_frames=sum(r['brake']>0 for r in rows[t:t+30]),
            additional_brake_frames=sum(r['applied_brake']>r['brake'] or r['assist_scrub']>0
                                        for r in rows),
            max_owned_speed_error_kmh=max(errors), max_scoring_error=round(max(bank_errors),8),
            bank=run['bank'], score=run['score'], hit=run['hit_tick'], lost=run['lost'],
            completed=run['finish'])
    for key in ['forward-0','forward-5','reverse-0','reverse-5']:
        a, b = (result[key+'-'+suffix] for suffix in ['inside','outer'])
        assert abs(a['speed_at_trigger']-b['speed_at_trigger']) < 1
        assert abs(a['speed_half_second']-b['speed_half_second']) < 1
    return result


if __name__ == '__main__':
    directory = Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/'headless'
    second = Path(sys.argv[2]) if len(sys.argv)>2 else None
    print(json.dumps(measure(directory,second),indent=2))
