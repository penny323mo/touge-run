"""Replay every complete race and retain all frame stalls, including failed repeats."""
from pathlib import Path
import csv
import importlib.util
import json
from itertools import accumulate

here = Path(__file__).resolve().parents[1]
old = here.parent / 'r31/pace'
prior = {'r31_first':old/'final/macau/macau.json', 'r31_day':old/'repeat/macau/macau.json',
         'r31_rain':old/'repeat/guiaWet/guiaWet.json'}
recipe = here.parents[1]/'evolution-20261230/r24/recipe/pace.py'
spec = importlib.util.spec_from_file_location('pace',recipe)
pace = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pace)
build = json.loads((here/'test/build.json').read_bytes())['built_utc']
output = {}


def record(key, source):
    packet = json.loads(source.read_bytes())
    summary = pace.measure(source)
    assert summary == json.loads((source.parent/'summary.json').read_bytes())
    assert summary['quality_held'] and summary['first']['render_scale']==1.
    assert summary['first']['msaa']==2 and summary['canvas']==[2532,1170]
    assert summary['engine']=='webkit' and not summary['errors'] and not summary['wall_hits']
    latest = not key.startswith('r31_')
    if latest:
        expected = build
        if key.startswith('approved'):
            expected = json.loads((here/'test/approved-build.json').read_bytes())['built_utc']
        if key.startswith('release'):
            expected = json.loads((here/'test/release-build.json').read_bytes())['built_utc']
        assert summary['game']==expected
        assert packet['reverse']==('dir=rev' in packet['query'])
    frame_end = [packet['scales'][0][0]+t for t in accumulate(packet['dt'])]
    all_long = [[end,ms] for end,ms in zip(frame_end,packet['dt']) if ms>50]
    assert all_long==[s[:2] for s in packet['stalls']]
    fields = 'game query avg low1 p95 p99 max over50 shader_links frames finish host_busy_mean_pct quality_held pacing_gate'
    row = {k:summary[k] for k in fields.split()}
    if 'TRK-15' in summary['query']:
        # The old R30 regression window on the approach to Lisboa.
        row['max_40_to_54_ms'] = max(ms for end,ms in zip(frame_end,packet['dt']) if 40000<=end<=54000)
    host = list(csv.DictReader((source.parent/'system.csv').open()))
    row['stalls'] = []
    for end,ms,progress in packet['stalls']:
        fraction=1-progress if 'dir=rev' in packet['query'] else progress
        at = packet['startedUtcMs']+end
        samples = [s for s in host if at-ms<=int(s['utc_ms'])<=at+1015]
        nearby = {name:sum(1 for t in events if abs(t-end)<=750)
                  for name,events in packet['trace'].items() if isinstance(events,list)}
        row['stalls'].append(dict(frame_end_ms=end, ms=ms, progress=progress, samples=samples,
                                  near_melco=('TRK-15' in summary['query'] and .73<=fraction<=.76),
                                  webgl_events_within_750ms=nearby))
    output[key] = row
    print(key,*(row[k] for k in ('avg','low1','p95','p99','max','over50','shader_links','pacing_gate')))


for name, source in prior.items():
    if source.is_file():
        record(name,source)
for p in sorted((here/'pace').glob('*/*/summary.json')):
    record(p.parent.relative_to(here/'pace').as_posix(),p.parent/(p.parent.name+'.json'))
(here/'test/laps.json').write_text(json.dumps(output,indent=2)+'\n')
