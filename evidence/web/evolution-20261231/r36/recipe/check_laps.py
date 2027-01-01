"""Re-evaluate complete, matched game runs. No clip frames in timing data."""
from pathlib import Path
import hashlib
import json
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'r35'/'recipe'))
from pace import measure


def read(path):
    return json.loads(path.read_bytes())


def compare(root):
    builds = read(root/'builds.json')
    assert builds['a'][1]!=builds['b'][1]
    result = {}
    for browser,scene in [('webkit','macau'),('chromium','guiaWet')]:
        runs = {}
        legs = ['a1','b1','b2','a2'] if browser == 'webkit' else ['b1','a1','a2','b2','b3','a3']
        for leg in legs:
            folder = root/browser/leg
            source = folder/(scene+'.json')
            raw = read(source)
            info = measure(source)
            assert info==read(folder/'summary.json')
            assert info['game']==builds[leg[0]][2] and info['engine']==browser
            assert raw['car']=='gt' and raw['race']['phase']=='FINISHED' and raw['race']['progress']==1
            assert not raw['errors'] and not info['errors']
            assert raw['race']['valid'] is False, 'Automated pacing is never a leaderboard entry'
            assert not info['wall_hits'] and info['quality_held']
            assert (folder/(scene+'-finish.jpg')).is_file()
            runs[leg]=dict(scene=scene, raw_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                           **{key:info[key] for key in (
                            'version','canvas','first','go','avg','low1','p95','p99','finish','frames','max',
                            'over25','over50','host_busy_mean_pct','busy_over90','swap_out_pages','query',
                            'stalls_during_busy_or_swapout','stalls_in_other_intervals',
                            'wall_hits','shader_links','quality_held','pacing_gate')})
            print(browser,leg,info['avg'],info['low1'],round(info['p95'],2),round(info['p99'],2),
                  info['over50'],info['max'],info['host_busy_mean_pct'],info['pacing_gate'])
        assert all(v[k]==runs['a1'][k] for v in runs.values() for k in ('canvas','version','first','scene','query'))
        result[browser]=runs
    return result


if __name__=='__main__':
    output = compare(Path(sys.argv[1]))
    if len(sys.argv)>2:
        Path(sys.argv[2]).write_text(json.dumps(output,indent=2)+'\n')
    else:
        assert output==read(Path(sys.argv[1])/'laps.json')
