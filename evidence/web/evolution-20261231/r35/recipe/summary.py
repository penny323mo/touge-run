"""Derive stall windows from the full interaction timeline, including waits between taps."""
from pathlib import Path
from statistics import median
import json
import sys


def summary(path):
    d=json.loads(path.read_bytes())
    assert not d['errors'] and not d['detail'] and len(d['frames'])>20
    assert all(code==200 for f,code in d['packs'])
    assert all(d['frames'][i]>=d['frames'][i-1] for i in range(1,len(d['frames'])))
    values=[(t,round(t-p,1)) for p,t in zip(d['frames'],d['frames'][1:])]
    scope = [{'id':'startup','t':0},{'id':'afterLaunch','t':d['launch']}]+d['runs']
    links = [e[0] for e in d['events'] if e[1]=='linkProgram']
    assert len(set(d['order']))==len(d['order'])
    assert d["viewport"] == {"width":844,"height":390} or "desktop" in path.stem
    if not d['firstOnly']:
        assert len(d['order'])==16
        for lap in ("1","2"):
            assert [r['id'] for r in d['runs'] if r['id'].endswith(lap)] == [
                n+lap for n in d['order']+['road','bay']]
        assert sorted(set(k for k,code in d["packs"] if k.startswith("car_"))) == sorted(
            "car_"+name+".pck" for name in d["order"] if name!="gt")
    rows={}
    for i,r in enumerate(scope):
        end=scope[i+1]['t'] if i+1<len(scope) else d['end']
        times = [dt for t,dt in values if r['t']<=t<end]
        longest=max(times,default=0)
        if i>=2:
            assert abs(longest-r['maxMs'])<.11,(path,longest,r)
        rows[r['id']]=dict(max_ms=longest,over50=[x for x in times if x>50],
            excess_ms=round(sum(max(x-33.34,0) for x in times),2),
            links=sum(r['t']-1<=ms<end-1 for ms in links))
    regular=d['entry']=='menu'
    intervals=[t for t in rows if t!='startup']
    target = 'select-coupe' if regular else ('coupe1' if d['entry']=='gt' else 'muscle1')
    result = {
        'build':d['hash'], 'browser':d['browser'], 'entry':d['entry'],
        'order':d['order'], 'gpu':d['gpu'], 'viewport':d['viewport'],
        'packs':sorted(n for n,x in d['packs'] if n.startswith('car_')),
        'launch':d['launch'], 'startup':rows['startup']['max_ms'],
        'wait':rows['afterLaunch']['max_ms'],
        'worst':max(rows[i]['max_ms'] for i in intervals),
        'excess_ms':round(sum(rows[i]['excess_ms'] for i in intervals),1),
        'over50':sum(len(rows[i]['over50']) for i in intervals),
        'first':rows[target]['max_ms'], 'first_links':rows[target]['links'],
        'again_links':sum(rows[i]['links'] for i in intervals if i.endswith('2')),
        'again_ms':max((rows[i]['max_ms'] for i in intervals if i.endswith('2')),default=None),
        'actions':rows
    }
    if regular:
        result.update(mode=rows['mode']['max_ms'], open=rows['open']['max_ms'], open_links=rows['open']['links'])
    return result


def paired(base,dest):
    # ABBA or a longer, balanced run. Include every same-case, fresh-browser record.
    sets=sorted(p for p in base.iterdir() if p.is_dir() and p.name[0] in 'ab' and p.name[1:].isdigit())
    assert len(sets)>=4 and len(sets)%2==0
    assert {p.name[1:] for p in sets if p.name[0]=='a'}=={p.name[1:] for p in sets if p.name[0]=='b'}
    cases=sorted(p.stem for p in sets[0].glob('*.json'))
    assert all(sorted(p.stem for p in s.glob('*.json'))==cases for s in sets)
    result={}
    for name in cases:
        rows={s.name:summary(s/(name+'.json')) for s in sets}
        first=next(iter(rows.values()))
        assert all(all(r[k]==first[k] for k in ['entry','browser','packs','order','viewport','gpu']) for r in rows.values())
        trial={k:[r for key,r in rows.items() if key[0]==k] for k in 'ab'}
        assert trial['a'][0]['build']!=trial['b'][0]['build']
        metrics=['launch','startup','wait','first','first_links','worst','excess_ms','over50','again_links']
        if first['again_ms'] is not None:
            metrics+=['again_ms']
        if first['entry']=='menu':
            metrics+=['mode','open','open_links']
        medians={}
        for k,logs in trial.items():
            assert len(set(r['build'] for r in logs))==1
            medians[k]={m:round(median(r[m] for r in logs),2) for m in metrics}
        result[name]=dict(medians=medians,runs=rows)
        print(name,[(k,medians['a'][k],medians['b'][k]) for k in metrics])
    dest.write_text(json.dumps(result,indent=2)+'\n')


if __name__=='__main__':
    if sys.argv[1]=='--paired':
        paired(Path(sys.argv[2]),Path(sys.argv[3]))
    else:
        for path in map(Path,sys.argv[1:]):
            d=summary(path)
            print(path.stem,{k:v for k,v in d.items() if k not in ['actions','build','packs','browser','order','viewport','gpu']})
