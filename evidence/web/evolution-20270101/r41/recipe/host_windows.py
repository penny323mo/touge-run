"""Line up whole-host samples with each >50 ms browser frame. No attribution."""
from pathlib import Path
from bisect import bisect_left
import csv
import hashlib
import json
import sys


def timings(path):
    data = json.loads(path.read_bytes())
    host = path.with_name('system.csv')
    with host.open() as stream:
        raw = list(csv.DictReader(stream))
    base = data['startedUtcMs']
    samples = [int(r['utc_ms'])-base for r in raw]
    assert samples[0] < 0 and samples == sorted(samples)
    report = []
    for end, dt, progress in data['stalls']:
        # Counters are deltas from the preceding sample. Retain every
        # interval that straddles the frame. Do not use the flight check.
        start = end-dt
        first = max(1,bisect_left(samples,start))
        last = min(len(samples)-1,bisect_left(samples,end))
        assert first <= last
        rows = []
        for i in range(first,last+1):
            r = raw[i]
            assert samples[i-1] <= end and samples[i] >= start
            rows.append(dict(sample_end_ms=samples[i], interval_ms=samples[i]-samples[i-1],
                             idle_pct=float(r['idle_pct']),
                             **{k:int(r[k]) for k in ('compressions','decompressions','swapins','swapouts','pageouts')}))
        trace = {key:sum(start <= t <= end for t in ts)
                 for key,ts in data['trace'].items() if isinstance(ts,list)}
        report.append(dict(progress=progress,end_ms=round(end,3),frame_ms=round(dt,3),during=trace,windows=rows))
    assert len(report)==data['measure']['over50']
    return dict(raw_sha256=hashlib.sha256(path.read_bytes()).hexdigest(),
                host_sha256=hashlib.sha256(host.read_bytes()).hexdigest(),
                frames=data['measure']['frames'],over50=report)


def collect(root):
    result = {}
    for browser in ('webkit','chromium'):
        for folder in sorted((root/browser).iterdir()):
            if not folder.is_dir():
                continue
            source, = [p for p in folder.glob('*.json') if p.name != 'summary.json']
            result[browser+'/'+folder.name] = timings(source)
    return result


if __name__ == '__main__':
    print(json.dumps(collect(Path(sys.argv[1])),indent=2))
