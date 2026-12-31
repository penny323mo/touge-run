"""Independent of admission, include all instrumented laps including slow runs."""
import csv
import json
import statistics
import sys
from pathlib import Path

from explain import breakdown
from release import here, lap, read, r33, r34, river_sample


def repeat(folder):
    d = read(folder/'shuto.json')
    timing = read(folder/'phase.json')
    assert timing == breakdown(d)
    row = lap(folder, r34, 'gt', 'shuto')
    out = {k:row[k] for k in ('avg','low1','p95','p99','max','over50','quality_held','host_busy_mean_pct',
                               'swapout_mib','wall_hits','penalty_ms','pass')}
    assert d['query'] == read(here/'pace/shuto/shuto.json')['query']
    assert row['over50'] == len(timing['stalls'])
    with (folder/'system.csv').open() as stream:
        samples = list(csv.DictReader(stream))
    out.update(total_samples=len(samples), idle_under_10=sum(float(s['idle_pct'])<10 for s in samples))
    out['river'] = river_sample(d)
    out['by_phase'] = dict(callback=0, between=0, mixed_or_unknown=0)
    out['external_gl_events'] = 0
    for item in timing['stalls']:
        out['external_gl_events'] += sum(item['gl_within_750ms'].values())
        portions = {p: sum(s['overlap_ms'] for s in item['windows'] if s['type']==p)
                    for p in ('callback','between')}
        peak = max(portions,key=portions.get)
        # Leave short, partially captured or ambiguous intervals unassigned.
        group = peak if portions[peak] >= item['elapsed_ms']*.66 else 'mixed_or_unknown'
        out['by_phase'][group] += 1
    return out


def startup(folder):
    rows = {}
    for v,build in zip('ab', (r33,r34)):
        for weather in ['clear','rain']:
            name = 'r3'+('3' if v=='a' else '4')+'/'+weather
            rows[name] = []
            for seq in (1,2):
                f = folder/f'{v}{seq}-18-{weather}.json'
                d = read(f)
                assert d['race']==f.stem and d['build']==build['built_utc'] and d['engine']=='webkit'
                assert d['version']=='27.2' and d['track']=='TRK-18' and d['car']=='gt'
                assert d['canvas']==[2532,1170] and d['quality']==read(here/'pace/shuto/summary.json')['first']
                assert d['q'].endswith('weather='+weather)
                assert [n for n in d['packs'] if n[0].startswith('course_')]==[['course_trk18.pck',200]]
                assert d['stages']['drive'] == d['marks']['driving']
                rows[name].append(d['stages']['drive'])
    return rows


def touch(folder):
    d = read(folder/'input.json')
    assert d['turning']['throttle']==1 and d['turning']['steer']>0
    assert d['released']['throttle']==d['released']['steer']==0
    if 'press' in d:
        assert not d['press'] and sum(r[0]=='start' for r in d['trace'])==10
        return dict(full_green_pixel_detections=0,attempts=10)
    first = folder.name=='rim-first'
    assert d['game']==(r33 if folder.name=='r33' else r34)['built_utc']
    assert d['track']=='TRK-18' and d['fade']==75 and len(d['trace'])==len(d['controls'])==20
    count=0
    for i,(event,state) in enumerate(zip(d['trace'],d['controls'])):
        assert event['trusted'] and event['type']==('touchend' if i%2 else 'touchstart')
        assert 0<event['done']<155
        def marked(sample):
            return (sample['high']-sample['low'])*(1 if i%2 else -1)>=25
        assert event['done']==next(x['elapsed'] for x in event['samples'] if marked(x))
        if not first and i:
            assert state['frame_id']>d['controls'][i-1]['frame_id']
        count += int(state['throttle']==(0 if i%2 else 1))
    assert (count!=20)==first
    report=dict(browser=d['browser'],input_matches=count,events=len(d['trace']))
    for start,key in enumerate(['down','up']):
        ms=[e['done'] for e in d['trace'][start::2]]
        report[key]=dict(median_ms=round(statistics.median(ms),2),max_ms=round(max(ms),2))
    report['process_rss_mib']=[round(sum(r['rssKiB'] for r in d[t])/1024,2) for t in ('before','after')]
    return report


if __name__=='__main__':
    base = here/'pace/recheck'
    report = {tag: repeat(base/tag) for tag in ('bday','aday')}
    report['navigation_to_driving_ms'] = startup(base/'loading')
    report['gas_pad'] = {n:touch(base/n) for n in ('input','rim-first','rim/r34','rim/r33')}
    f = base/'result.json'
    if '--record' in sys.argv:
        f.write_text(json.dumps(report,indent=2)+'\n')
    assert read(f)==report
    for k,v in report.items():
        print(k,v)
