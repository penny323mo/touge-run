"""Summarise the transition separately from frame pacing on a real Macau lap."""
import json
from pathlib import Path
import sys

def read(folder):
    data=json.loads((folder/'check.json').read_text())
    assert not data['errors']
    view={e['name']:e for e in data['events']}
    assert [e['name'] for e in data['events']]==['fresh','loaded','next','finish','retry']
    q=lambda k:view[k]['quality']
    assert q('loaded')==q('next')==q('finish')
    assert all(x[-1]==q('next')['render_scale'] for x in data['samples'])
    assert view['finish']['best']>0 and view['finish']['best']==view['retry']['best'] and view['finish']['valid']
    assert view['next']['valid'] and view['finish']['phase']=='FINISHED'
    retry=data['retry']
    assert [e[1].split('/')[0] for e in retry['epochs']]==['FINISHED','COUNTDOWN','RUNNING']
    times=retry['times']
    result=dict(build=view['next']['build'],mode=data['mode'],engine=data['engine'],load_ms=data.get('loadMs'),
        size=data['screen'],parked=q('fresh')['render_scale'],start=q('next')['render_scale'],retry=q('retry')['render_scale'],
        best=view['finish']['best'],hits=view['finish']['hits'],input=retry.get('input'),epochs=retry['epochs'],
        max_ms=max(r[1] for r in times),
        phase_max_ms={k:max(r[1] for r in times if r[2]==k) for k in ('FINISHED','COUNTDOWN','RUNNING')})
    if 'gl' in retry:
        calls=retry['gl']['calls']
        result.update(compile=calls['compileShader']['n'],link=calls['linkProgram']['n'],
                      status_ms=calls['getProgramParameter']['ms']+calls['getShaderParameter']['ms'])
    return result

if __name__=='__main__':
    root=Path(__file__).resolve().parents[1]
    rows={}
    for name in sys.argv[1:]:
        result=read(root/name)
        rows[name]=result
        print(name,result['mode'],result['best'],result['max_ms'],result.get('compile'),result.get('link'))
    (root/'test/grid-timings.json').write_text(json.dumps(rows,indent=2)+'\n')
