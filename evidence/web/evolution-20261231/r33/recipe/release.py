"""Recompute the acceptance summary, rejecting failed or incomplete final runs."""
from hashlib import sha256
import json
from pathlib import Path
from advice import read
from laps import cars, classics, root, verify

stages = {'e7flat':16, 'e7tokyo':12, 'e7guia':36, 'e7hk':18, 'e7c1':18, 'nodrift7':6}


def check():
    groups = {}
    saved = json.loads((root/'test/laps.json').read_bytes())
    for label, count in stages.items():
        source = root/'drive'/label
        cases = groups[label] = verify(source)
        assert cases == saved[label] and len(cases)==count
        assert not any(row['issues'] for row in cases)
        for name, digest in json.loads((source/'source.json').read_bytes()).items():
            file = (root if name.startswith('recipe/') else root.parents[3])/name
            assert sha256(file.read_bytes()).hexdigest() == digest, name
    assert {r['id'] for r in groups['e7flat']} == classics | cars
    for suffix in ('guia','hk','c1'):
        assert {r['id'] for r in groups['e7'+suffix]}==cars
    assert all(r['input']=='flat' and not r['drift_assist'] for r in groups['nodrift7'])
    assert all('contact_or_reset' in r['issues'] for r in saved['nodrift5'])
    old = read(root/'advice/before/approach.json')
    final = read(root/'advice/brake7/approach.json')
    assert sorted(old)==sorted(final)
    checks = {'zero':0, 'classic_low':0, 'grip_entry':0}
    for key, item in final.items():
        car, radius, surface, level = key
        if level == 0:
            assert old[key]['entry_kmh'] == item['entry_kmh']
            checks['zero']+=1
        if car in classics and level in (0,5):
            assert old[key] == item
            checks['classic_low']+=1
        if car not in classics and level == 10:
            assert item['entry_use'] < 1, (key,item)
            checks['grip_entry']+=1
    assert checks=={'zero':96, 'classic_low':96, 'grip_entry':48}
    output = dict(main_laps=sum(len(groups[x]) for x in stages if x.startswith('e7')),
                  no_slide=len(groups['nodrift7']), form_entries=checks,
                  highest_entry_load=max(item['entry_use'] for key,item in final.items()
                                         if key[0] not in classics and key[-1]==10))
    print(output)
    (root/'test/native.json').write_text(json.dumps(output,indent=2)+'\n')


if __name__ == '__main__':
    check()
