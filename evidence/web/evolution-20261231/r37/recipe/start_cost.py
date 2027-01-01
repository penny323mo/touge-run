"""Locate GO-time shader work and nearby frame intervals, separately from long laps."""
from pathlib import Path
from itertools import accumulate
import csv
import json
import sys


def read(path):
    return json.loads(path.read_bytes())


def examine(folder, scene):
    raw = read(folder/(scene+'.json'))
    summary = read(folder/'summary.json')
    assert raw['race']['phase']=='FINISHED' and not raw['race']['valid']
    assert not raw['errors'] and not raw['wallHits']
    t0 = raw['startedUtcMs']
    with (folder/'system.csv').open() as file:
        host = list(csv.DictReader(file))
    links = raw['trace']['linkProgram']
    compiles = raw['trace']['compileShader']
    assert len(links) == summary['shader_links']
    assert summary['frames'] == len(raw['dt'])
    def line(t, dt):
        sample = min(host, key=lambda s:abs(int(s['utc_ms'])-t0-t))
        return dict(at=round(t,2), interval=round(dt,2), host_nearest_ms=round(int(sample['utc_ms'])-t0-t),
                    idle=float(sample['idle_pct']), swapout=int(sample['swapouts']))
    frames = list(zip(accumulate(raw['dt']),raw['dt']))
    near = [line(t,dt) for t,dt in frames if any(t-dt-20<=s<=t+20 for s in links)]
    return dict(build=raw['build'], browser=raw['browser'], engine=raw['engine'], scene=scene, query=raw['query'],
                quality_held=summary['quality_held'], go=raw['goMs'], time_ms=raw['race']['final_ms'], frames=len(frames),
                compile_at=compiles, link_at=links, near_links=near,
                first_10s_max_ms=round(max(dt for t,dt in frames if t<10000),2),
                longest_ms=round(max(raw['dt']),2), over50=[line(t,dt) for t,dt in frames if dt>50])


if __name__ == '__main__':
    path, day, wet, out, *flags = sys.argv[1:]
    rows = {}
    for browser, scene in [('webkit',day),('chromium',wet)]:
        folder = Path(path)/browser
        for directory in sorted(folder.iterdir()):
            if not directory.is_dir():
                continue
            data = examine(directory,scene)
            key = browser+'/'+directory.name
            rows[key] = data
            print(key, data['first_10s_max_ms'], data['link_at'], len(data['over50']))
            if '--check' in flags and directory.name.startswith('b'):
                assert not data['link_at'] and not data['compile_at'], key
        assert set(rows) >= {browser+'/a1',browser+'/b1'}
    with Path(out).open('x') as target:
        target.write(json.dumps(rows,indent=2)+'\n')
