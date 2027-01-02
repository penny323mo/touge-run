"""Recompute complete Hong Kong or Macau runs, including every failure. Keep SF and Godot captures separate."""
from pathlib import Path
from statistics import median
import argparse
import csv
import json
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT/'evolution-20261231/r37/recipe'))
from web_pairs import check as pairs
sys.path.insert(0, str(ROOT/'evolution-20270101/r40/recipe'))
from startup import stages
from stalls import inspect
sys.path.insert(0, str(ROOT/'evolution-20270101/r41/recipe'))
from idle import quiet


def read(path):
    return json.loads(path.read_bytes())


def cpu(folder, key, raw, lap, other):
    with (folder/key/'system.csv').open() as f:
        host = list(csv.DictReader(f))
    with (folder/'preflight'/key).with_suffix('.csv').open() as f:
        start = list(csv.DictReader(f))
    gate = read((folder/'preflight'/key).with_suffix('.json'))
    assert gate['samples'] == len(start) and quiet(start) == gate['quiet']
    assert gate['quiet'] or gate['seconds'] >= 180
    assert all(not quiet(start[:i]) for i in range(30,len(start)))
    t = raw['startedUtcMs']
    assert int(start[-1]['utc_ms']) <= int(host[0]['utc_ms']) <= t
    elapsed = sum(raw['dt'])
    rows = [s for s in host if t <= int(s['utc_ms']) <= t+elapsed]
    assert len(rows) == lap['host_samples'] and len(rows) > .8*elapsed/1000
    busy = sum(float(s['idle_pct']) < 10. for s in rows)
    swap = sum(int(s['swapouts']) >= 1024 for s in rows)
    gap = abs(lap['host_busy_mean_pct'] - other['host_busy_mean_pct'])
    return dict(preflight=gate, host_pressure=busy*10>len(rows) or swap>0,
                busy_over_90=busy, swapout_1024=swap, load_gap=gap>20,
                host_busy_gap_points=round(gap,2), samples=len(rows))


def run(folder, track='TRK-16'):
    dry,wet,route,expected = {
        'TRK-16': ('harbour','harbourWet','trk16',2678.93984),
        'TRK-15': ('macau','guiaWet','guia',6097.0062)
    }[track]
    # Full-run time, frame intervals, errors, recording validity, weather,
    # matched device and image quality checks are shared with the Macau test.
    results = pairs(folder,dry,wet)
    metres = read(ROOT.parents[1]/f'game/resources/{route}.json')['length']
    assert abs(metres - expected) < .01
    starts,boots,delays,heads,reports = {},{},{},{},{}
    for engine,clip,order in [('webkit',dry,'abba'), ('chromium',wet,'baab')]:
        rows = results[engine]
        def raw_file(label):
            return folder/engine/label/(clip+'.json')
        keys = sorted(rows,key=lambda x:read(raw_file(x))['startedUtcMs'])
        assert keys[:4] == [letter+str(i//2+1) for i,letter in enumerate(order)]
        flags = []
        for key in keys:
            src = raw_file(key)
            data = read(src)
            assert 'auto=1' in data['query'] and 'ghost=0' in data['query']
            assert ('time=night&weather=rain' if clip==wet else 'time=day&weather=clear') in data['query']
            assert data['track'] == track and data['engine'] == engine
            assert not data['errors'] and not data['wallHits']
            label = engine+'/'+key
            entry = rows[key]
            tier = entry['first']
            assert tier['render_scale'] == 1 and tier['msaa'] == 2 and tier['fx']
            starts[label] = start = {}
            boots[label] = stages(src)
            stalls = inspect(src, start)
            # R40's inspector expresses progress on the 11.38 km Twisk course.
            # Locate these observations on the matching road.
            for observation in stalls['over50']:
                observation['approx_metres'] = round(metres * observation['progress'], 1)
            delays[label] = stalls
            assert len(stalls['over50']) == entry['over50'] == len(data['stalls'])
            assert sum(event['coincident_host_pressure'] for event in stalls['over50']) == entry['stalls_during_busy_or_swapout']
            assert start['build'] == boots[label]['build'] == entry['game']
            assert len(start['link_at']) == entry['shader_links']
            start['quality_held'] = entry['quality_held']
            other = rows[('a' if key[0]=='b' else 'b')+key[1:]]
            heads[label] = cpu(folder,label,data,entry,other)
            if not entry['quality_held']:
                flags.append([key,'quality changed'])
            if not entry['pacing_gate']:
                flags.append([key,'pacing outside budget'])
            if start['compile_at'] or start['link_at']:
                flags.append([key,'shader work during driving'])
        matched = [k[1:] for k in keys if k.startswith('a') and rows[k]['same_quality_pair']]
        assert len(matched) >= 2
        diffs = {}
        for digit in matched:
            a,b = rows['a'+digit],rows['b'+digit]
            diffs[digit] = dict(low1_percent=round(100*(b['low1']/a['low1']-1),3),
                  p95_ms=round(b['p95']-a['p95'],3),p99_ms=round(b['p99']-a['p99'],3),
                  navigation_ms=round(b['go']-a['go'],2))
        for measure in ('p95_ms','p99_ms','low1_percent'):
            worse = [k for k,d in diffs.items() if (d[measure] < -10 if measure=='low1_percent' else d[measure]>2)]
            if len(worse)>=2:
                flags.append([worse,'repeated '+measure+' regression'])
        events = {k:read(raw_file(k))['stalls'] for k in keys}
        candidate = [k for k in keys if k.startswith('b')]
        repeats = [[i,x,j,y] for n,i in enumerate(candidate) for j in candidate[n+1:]
                   for x in events[i] for y in events[j] if abs(x[2]-y[2])<=.005]
        if repeats:
            flags.append(['b','repeated stall at one location'])
        central = {v:{k:round(median(rows[v+i][k] for i in matched),3)
                   for k in ('avg','low1','p95','p99','host_busy_mean_pct','go')} for v in 'ab'}
        reports[engine] = dict(order=keys,medians=central,matched_deltas=diffs,stalls_over_50ms=events,
                              nearby_in_separate_runs=repeats,investigate=flags)
    return dict(laps=results,start=starts, startup=boots,stalls=delays,preflight=heads,paired=reports)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('folder',type=Path)
    cli.add_argument('--save',action='store_true')
    cli.add_argument('--track',choices=['TRK-15','TRK-16'],default='TRK-16')
    opts = cli.parse_args()
    bundle = run(opts.folder, opts.track)
    for name,data in bundle.items():
        target = opts.folder/(name+'.json')
        if opts.save:
            with target.open('x') as f:
                f.write(json.dumps(data,indent=2)+'\n')
        assert read(target) == data
    for engine,report in bundle['paired'].items():
        print(engine,report['medians'],report['investigate'])
    if any(sets['investigate'] for sets in bundle['paired'].values()):
        raise SystemExit('Review original runs before release')
