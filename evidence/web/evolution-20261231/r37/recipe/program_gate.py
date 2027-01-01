"""Compare program signatures only. GPU timings come from the full-lap tests."""
from collections import Counter
from pathlib import Path
import json
import sys


def variants(data):
    return [p for p in data['programs'] if 'm_crown' in p['symbols'] and 'm_lamp_return' in p['symbols']]


def signatures(data):
    return Counter((tuple(p['lengths']),tuple(p['flags']),tuple(sorted(p['symbols']))) for p in data['programs'])


def record(data):
    assert not data['errors']
    return dict(build=data['build'], engine=data['engine'], browser=data['browser'], query=data['query'],
                total=len(data['programs']), during=[p['at'] for p in data['programs'] if p['phase']=='RUNNING'],
                canopy=[(p['phase'],p['at'],p['lengths']) for p in variants(data)])


def analyse(root):
    detail = {}
    for name, engine in [('clear','webkit'),('rain','chromium')]:
        pilot, final = [json.loads((root/(name+'-'+tag+'.json')).read_bytes()) for tag in ['pilot','final']]
        assert pilot['engine']==final['engine']==engine and pilot['query']==final['query']
        assert pilot['browser']==final['browser'] and pilot['build']!=final['build']
        assert signatures(pilot)==signatures(final)
        assert len(variants(pilot))==len(variants(final))==2
        assert all(p['phase']=='RUNNING' and 3000<p['at']<5800 for p in variants(pilot))
        assert all(p['at']==0 and p['phase']!='RUNNING' for p in variants(final))
        old, new = record(pilot),record(final)
        assert len(old['during'])==2 and not new['during']
        print(engine,old['total'],old['during'],new['during'])
        detail[name] = dict(pilot=old,final=new)
    baseline = json.loads((root/'clear-baseline.json').read_bytes())
    assert not record(baseline)['during']
    detail['baseline'] = record(baseline)
    return detail


if __name__ == '__main__':
    report=analyse(Path(sys.argv[1]))
    if len(sys.argv)>2:
        with Path(sys.argv[2]).open('x') as target:
            target.write(json.dumps(report,indent=2)+'\n')
