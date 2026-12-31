"""Recalculate all C1 runs from the supplied WebKit callback and host traces."""
import csv
import importlib.util
import json
from itertools import accumulate
from pathlib import Path
from urllib.parse import parse_qs

here = Path(__file__).resolve().parents[1]
recipe = here.parents[1]/'evolution-20261230/r24/recipe/pace.py'
spec = importlib.util.spec_from_file_location('pace',recipe)
pace = importlib.util.module_from_spec(spec)
spec.loader.exec_module(pace)
output = {}
matching = {}


def record(group, case, source):
    packet = json.loads(source.read_bytes())
    summary = pace.measure(source)
    assert summary == json.loads((source.parent/'summary.json').read_bytes())
    manifest = json.loads((here/'test'/(group+'-build.json')).read_bytes())
    assert summary['game']==manifest['built_utc']
    assert summary['engine']=='webkit' and summary['canvas']==[2532,1170]
    query = parse_qs(summary['query'].lstrip('?'))
    assert query['track']==['TRK-18'] and query['car']==['gt'] and query['auto']==['1']
    assert packet['track']=='TRK-18' and packet['reverse']==(query.get('dir')==['rev'])
    assert packet['race']['phase']=='FINISHED' and not packet['race']['valid']
    setup = (summary['query'],summary['version'],summary['first'],summary['canvas'])
    assert matching.setdefault(case,setup)==setup
    frame_end = [packet['scales'][0][0]+t for t in accumulate(packet['dt'])]
    assert [[end,ms] for end,ms in zip(frame_end,packet['dt']) if ms>50]==[s[:2] for s in packet['stalls']]
    fields = ('game query avg low1 p95 p99 max over25 over50 shader_links frames finish rendered_ms '
              'host_busy_mean_pct busy_over90 swapout_mib quality_held pacing_gate wall_hits errors')
    row = {k:summary[k] for k in fields.split()}
    # Approximate 8.75–9.10 km in physical chainage. Use the contiguous
    # one-second telemetry samples bordering the window to include a hitch
    # whose callback landed just beyond the boundary.
    times = [s[0] for s in packet['stats'] if .631<=(1-s[1] if packet['reverse'] else s[1])<=.658]
    assert len(times)>3
    offset = packet['stats'][0][0]
    span = [ms for end,ms in zip(frame_end,packet['dt']) if times[0]-1050<=end+offset<=times[-1]+1050]
    assert len(span)>120
    row['edo_window'] = dict(start_ms=times[0]-1050, end_ms=times[-1]+1050, samples=len(span),
                             max_ms=max(span),over50=sum(ms>50 for ms in span))
    row['marks'] = dict(packet['marks'])
    row['msaa']=summary['first']['msaa']
    row['render_scale']=summary['first']['render_scale']
    row['penalty_ms']=packet['race']['penalty_ms']
    row['peak_kmh']=round(max(s[2] for s in packet['stats']),2)
    with (source.parent/'system.csv').open() as f:
        host = list(csv.DictReader(f))
    row['stalls'] = []
    for end,ms,progress in packet['stalls']:
        at = packet['startedUtcMs']+end
        samples = [s for s in host if at-ms<=int(s['utc_ms'])<=at+1015]
        nearby = {name:sum(1 for t in events if abs(t-end)<=750)
                  for name,events in packet['trace'].items() if isinstance(events,list)}
        row['stalls'].append(dict(frame_end_ms=end, ms=ms, progress=progress, samples=samples,
                                  webgl_events_within_750ms=nearby))
    row['pass'] = (row['pacing_gate'] and row['quality_held'] and row['msaa']==2 and row['render_scale']==1
                   and not row['errors'] and not row['penalty_ms'] and not row['wall_hits'])
    output[group+'/'+case] = row
    print(group,case,*(row[k] for k in ('avg','low1','p95','p99','max','over50','shader_links','pass')))


for path in sorted((here/'pace').glob('*/*/summary.json')):
    folder = path.parent
    record(folder.parent.name,folder.name,folder/(folder.name+'.json'))
assert all(group+'/'+case in output for group in ('g2','final') for case in ('shuto','shutoWet','shutoRev'))
(here/'test/laps.json').write_text(json.dumps(output,indent=2)+'\n')
