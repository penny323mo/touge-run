"""Read actual navigation and engine marks alongside host-wide counters.
Samples are whole-system one-second intervals. They are not GPU timings.
"""
from pathlib import Path
import csv
import json
import statistics
import sys


def stages(path):
    lap = json.loads(path.read_bytes())
    names = ['engine', 'packs', 'scene', 'built', 'warmed', 'driving']
    gaps = ['engine_ms', 'packs_ms', 'scene_ms', 'build_ms', 'warm_ms', 'countdown_ms']
    marks = dict(lap['marks'])
    times = [0] + [marks['touge-'+name] for name in names]
    assert times == sorted(times) and times[-1] <= lap['goMs']+1
    t = lap['startedUtcMs'] - lap['goMs']
    with (path.parent/'system.csv').open() as f:
        samples = list(csv.DictReader(f))
    def host(start, end):
        seen = [r for r in samples if t+start <= int(r['utc_ms']) < t+end]
        busy = [100-float(r['idle_pct']) for r in seen]
        return dict(samples=len(seen),
                    mean_busy_pct=round(statistics.mean(busy),2) if seen else None,
                    busy_over90=sum(v>90 for v in busy),
                    swapout_pages=sum(int(r['swapouts']) for r in seen),
                    compressed_pages=sum(int(r['compressions']) for r in seen))
    return dict(build=lap['build'], query=lap['query'], start_ms=round(lap['goMs'],2),
                steps=dict(zip(gaps, (b-a for a, b in zip(times,times[1:])))),
                driving_to_sample_ms=round(lap['goMs']-times[-1],2),
                warm_host=host(times[4],times[5]), startup_host=host(0,lap['goMs']))


if __name__=='__main__':
    root, target = map(Path, sys.argv[1:])
    output={}
    for directory, name in [('webkit','harbour'), ('chromium','harbourWet')]:
        for path in sorted((root/directory).glob('*/'+name+'.json')):
            key=directory+'/'+path.parent.name
            result=stages(path)
            output[key]=result
            print(key, result['start_ms'], result['steps']['warm_ms'], result['warm_host']['mean_busy_pct'])
    assert len(output)>=8
    with target.open('x') as file:
        file.write(json.dumps(output, indent=2)+'\n')
