"""Bind per-drive observations to the two clean local Web exports.
The diagnostic WebKit runs exercise the same routes separately from the timing runs.
"""
from pathlib import Path
from urllib.parse import parse_qs
import hashlib
import json
import re

R = Path(__file__).resolve().parents[1]
W = R / 'warm'


def load(f):
    return json.loads(f.read_bytes())


def run(version, mode):
    folder = W if version == 'old' else R
    manifest = load(folder / 'release/manifest.json')
    assert manifest == load(folder / ('ready-build.json' if version == 'old' else 'test/ready-build.json'))
    assert manifest['untracked_input_files'] == manifest['dirty_tracked_files'] == 0
    data = load(W / version / (mode+'.json'))
    assert manifest['built_utc'] == data['game']
    assert not data['errors'] and data['engine']=='27.2'
    rev = mode.startswith('reverse')
    query = parse_qs(data['query'].lstrip('?'))
    assert query['track']==['TRK-15'] and query['car']==['gt'] and query['auto']==['1']
    assert query.get('dir') == (['rev'] if rev else None)
    assert query['weather'] == (['rain'] if mode.endswith('wet') else ['clear'])
    assert query['time'] == (['night'] if mode.endswith('wet') else ['day'])
    assert .58 < data['start'] < .64 and data['end']>=.74 if rev else .2 < data['start'] < .24 and data['end']>=.335
    return dict(commit=manifest['commit'], built=manifest['built_utc'], build=manifest['build_sha256'],
                query=data['query'], before=data['before'], late=len(data['while_driving']),
                report_sha256=hashlib.sha256((W / version / (mode+'.json')).read_bytes()).hexdigest())


def packs(f):
    return {Path(v['path']).name: v['sha256'] for v in load(f)['files']
            if v['path'].startswith('packs/') and v['path'].endswith('.pck')}


if __name__=='__main__':
    a,b = [packs(p/'release/manifest.json') for p in [W,R]]
    assert a==b and 'course_trk15.pck' in a and len(a)==31
    data={}
    for mode in ('day','wet','reverse','reverse-wet'):
        new=run('clean',mode)
        assert new['late']==0
        pair=data[mode]={'after':new}
        if not mode.startswith('reverse'):
            old=pair['before']=run('old',mode)
            assert old['query']==new['query'] and old['commit']!=new['commit']
            assert old['late']==(6 if mode=='day' else 9)
            assert old['before']+old['late']==new['before']
    trace=(R/'test/moving-final.log').read_text()
    assert 'OpenGL API' in trace and 'RUNOFF errors 0' in trace
    boots=[json.loads(s) for s in re.findall(r'^\[TougeRun\] boot (.*)$',trace,re.M)]
    assert len(boots)==2 and all(not b['dirty'] and b['commit']==new['commit'] for b in boots)
    assert trace.count('[timing] warm-up ')==2
    for direction in ['forward','reverse']:
        assert trace.count('Cue '+direction+' station ')==3
    shots={p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in sorted((R/'onRoad').glob('*.png'))}
    assert len(shots)==13
    print('Both directions, dry and wet, no late WebGL links, identical content packs',len(a))
    (R/'test/verified-preload.json').write_text(json.dumps(dict(drives=data,packs=a,shots=shots),indent=2)+'\n')
