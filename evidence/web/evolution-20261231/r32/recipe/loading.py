"""Audit cold-page measurements. Never combine two different engines or routes."""
from pathlib import Path
import collections
import json
import re
import statistics

root = Path(__file__).resolve().parents[1]
manifest = {k:json.loads((root/'test'/('load-'+k+'.json')).read_text()) for k in ('base','512')}


def packs(k):
    return {Path(item['path']).name:(item['bytes'], item['sha256'])
            for item in manifest[k]['files'] if item['path'].startswith('packs/')}


assert packs('base') == packs('512')
sizes = packs('base')
groups = collections.defaultdict(lambda:collections.defaultdict(list))
invalid = []
for path in sorted((root/'loading').glob('*/*.json')):
    data=json.loads(path.read_bytes())
    if path.name=='base-18-clear-2.json':
        # The initial invocation placed the repeat number in the car slot.
        assert '&car=2&' in data['q'] and data['car']=='gt'
        invalid.append(path.name)
        continue
    key=path.stem.split('-')[0]
    group='-'.join((data['engine'],data['track']))
    assert data['car']=='gt' and '&car=gt&' in data['q'] and not data['errors']
    assert manifest[key]['built_utc']==data['build']
    scene='course_'+data['track'].replace('-','').lower()
    for name in ('city',scene):
        loaded=[int(m[1]) for s in data['consolePacks']
                if (m:=re.search(r'\[packs\] '+name+r': (\d+) bytes',s))]
        assert loaded==[sizes[name+'.pck'][0]],(path.name,loaded)
    assert data['speed']>=30
    m=data['marks']
    assert data['stages']==dict(engine=m['engine'],load=m['packs']-m['engine'],
        scene=m['built']-m['packs'],warm=m['warmed']-m['built'],
        countdown=m['driving']-m['warmed'], drive=m['driving'])
    groups[group][key].append(data)

report = {'excluded_for_wrong_url':invalid,'millis':{}}
for group,arms in sorted(groups.items()):
    def signatures(key):
        return sorted(json.dumps([r[k] for k in ('q','quality','version','canvas')]) for r in arms[key])
    assert signatures('base')==signatures('512')
    result={}
    for key in ['base','512']:
        records=arms[key]
        stats={k:statistics.median(r['stages'][k] for r in records) for k in records[0]['stages']}
        result[key]=dict(n=len(records),median=stats)
        print(group,key,len(records),stats)
    report['millis'][group]=result
t=report['millis']['webkit-TRK-18']
assert t['base']['n']>=3 and t['512']['median']['load']<=.75*t['base']['median']['load']
(root/'test'/'loading.json').write_text(json.dumps(report,indent=2)+'\n')
