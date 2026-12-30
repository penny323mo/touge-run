"""Compare the same driver on the same two approaches. Only the pilot straight request varies in fleet.json."""
import json,hashlib,sys
from pathlib import Path
folder=Path(__file__).resolve().parent
base=folder.parents[3]
def load(name):return json.loads((folder/name).read_bytes())
def brakes(lap):
    # The two brake applications are separated by Mandarin bend.
    rows=[]
    for begin,end in [(274,1022),(1078,1824)]:
        group=[x for x in lap['samples'] if begin<=x[1]<=end]
        top=max(group,key=lambda x:x[2])
        foot=next((x for x in group if x[4]>.05),None)
        # Use the last uninterrupted full-throttle application before braking,
        # not the shorter partial-pedal interval when a driver trims speed.
        until=group.index(foot) if foot else len(group)
        on=next(i for i in range(until-1,-1,-1) if group[i][3]>=.99)
        x=group[on]
        j=on
        while j>0 and group[j][1]>x[1]-100 and group[j-1][3]>=.99:j-=1
        a=group[j]
        increase=round(x[2]-a[2],2) if x[1]-a[1]>=100 else None
        rows.append(dict(peak=top[2],at=top[1],brake_at=foot[1] if foot else None,
          last_full=[a[1],x[1]],gain=increase,full_kmh=x[2]))
    return rows
def clean(lap):
    return lap['finish'] and lap['valid'] and not lap['hits'] and not lap['resets'] and lap['max_step']<=2 and len(lap['splits'])==2
def analyse():
    models=load('models/estimate.json')
    for path,digest in models['sha256'].items():
        assert hashlib.sha256((base/path).read_bytes()).hexdigest()==digest,path
    old=load('fleet.json')
    assert old['hz']==60 and len(old['laps'])==16 and len(old['flat'])==8
    summary=[]
    for f,limited,free in zip(old['flat'],old['laps'][:8],old['laps'][8:]):
        assert f['id']==limited['id']==free['id']
        assert (limited['straight_request'],free['straight_request'])==(43.,100.)
        assert all(clean(l) and (l['steer'],l['brake'])==(3,0) for l in [limited,free])
        delta=abs(f['kmh']-models['cars'][f['id']]['equilibrium_kmh'])
        assert delta<.1 and abs(f['delta'])<.01
        summary.append(dict(id=f['id'],name=f['name'],steady=round(f['kmh'],3),error=round(delta,5),
            sprint=round(f['to100_s'],2),braking=round(f['stop100_m'],2),pilot_ms=limited['ms'],
            pilot_top=round(limited['max_kmh'],2),free_ms=free['ms'],free_top=round(free['max_kmh'],2),
            held181=[round(q/60,2) for q in free['longest181_ticks']],approaches=brakes(free)))
    return summary
if __name__=='__main__':
    table=analyse()
    print('Original tracks',len(table),'Max error',max(t['error'] for t in table))
    print('GT',table[0])
    results={'fleet':table}
    if len(sys.argv)>1:
        tests=json.loads(Path(sys.argv[1]).read_bytes())['laps']
        assert len(tests)==12
        results['alternatives']=[]
        for t in tests:
            sectors=brakes(t)
            ok=clean(t)
            test=ok and all(x['peak']>210 and x['gain']!=None and x['gain']>=4 for x in sectors)
            status=dict(setup=[t['model'],t['steer'],t['brake'],t['wet']],peak=round(t['max_kmh'],2),
                        to100=round(t['t100'],2),valid=ok,lap_ms=t['ms'],contacts=t['hits'],recoveries=t['resets'],
                        approaches=sectors,meets_dry_gates=None if t['wet'] else test)
            results['alternatives'].append(status)
            print(status['setup'],ok,t['ms'],round(t['t100'],2),tuple((s['peak'],s['brake_at'],s['gain']) for s in sectors),t['hits'])
    (folder/'summary.json').write_text(json.dumps(results,indent=2)+'\n')
