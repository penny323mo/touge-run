"""Rejected first candidate. Compare real control inputs and advisory calls on a fixed, flat approach."""
from pathlib import Path
import json
import sys

aero = {'grandprix','formula','apex','vector'}


def read(source):
    cases=json.loads(source.read_bytes())
    def key(d):
        return d['id'],d['radius_m'],d['surface'],d['level']
    data={key(d):d for d in cases}
    assert len(data)==len(cases)==288
    assert len({r[0] for r in data})==16
    for item in data.values():
        assert 'entry_kmh' in item
        if item['level']==0:
            assert 'brake_m' not in item
    return data


def compare(root):
    a,b=[read(root/key/'approach.json') for key in ('before','aero-only')]
    assert set(a)==set(b)
    result={'unchanged':0,'changed':0,'fixed_input':0,'rows':[]}
    for (id,r,s,l),old in sorted(a.items()):
        now=b[id,r,s,l]
        if id not in aero:
            assert old==now,(id,r,s,l)
            result['unchanged']+=1
            continue
        assert abs(now['lat_use']-.95) < .0001
        assert old['target_kmh']<now['target_kmh']
        assert now['initial_kmh']==old['initial_kmh']
        if l==0:
            assert old['entry_kmh']==now['entry_kmh']
            result['fixed_input']+=1
        if s==.86:
            assert now['target_kmh']<b[id,r,1.,l]['target_kmh']
        if 'board_kmh' in now:
            assert abs(now['board_kmh']-now['target_kmh'])<.51
        result['changed']+=1
        if l==10:
            pair={'id':id,'radius_m':r,'grip':s}
            for field in ['target_kmh','brake_m','cue_m','amber_m','red_m','entry_kmh','entry_use']:
                pair[field]=[None if d.get(field) is None else round(d[field],4) for d in (old,now)]
            result['rows'].append(pair)
            if id=='grandprix':
                print(id,r,s,'advice',pair['target_kmh'],'brakes',pair['brake_m'],'at entry',pair['entry_kmh'],'load',pair['entry_use'])
    assert result['unchanged']==216 and result['changed']==72 and result['fixed_input']==24
    return result


if __name__=='__main__':
    folder=Path(sys.argv[1]) if len(sys.argv)>1 else Path(__file__).resolve().parents[1]/'advice'
    report=compare(folder)
    (folder/'results.json').write_text(json.dumps(report,indent=2)+'\n')
