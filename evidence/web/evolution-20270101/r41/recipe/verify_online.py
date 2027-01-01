"""Read-only audit of the stored GitHub Pages delivery and mobile controls."""
from pathlib import Path
import hashlib
import json
import sys


def check(root, game, main, pages, course):
    def read(file):
        return json.loads((root/file).read_bytes())

    manifest = read('manifest.json')
    assert not manifest['dirty_tracked_files'] and not manifest['untracked_input_files']
    assert manifest['commit'] == game
    digest = manifest['build_sha256']
    flow = read('workflow.json')
    assert (flow['headSha'],flow['status'],flow['conclusion']) == (pages,'completed','success')
    refs = (root/'remote-refs.txt').read_text().splitlines()
    assert {tuple(r.split()) for r in refs} == {(main,'refs/heads/main'),(pages,'refs/heads/gh-pages')}
    remote = read('http.json')
    assert remote['url'] == 'https://penny323mo.github.io/touge-run/' and remote['sha'] == digest
    assert not remote['errors'] and remote['count'] == len(remote['files'])
    served = {r['path']:r for r in remote['files']}
    hashes = {r['path']:r['sha256'] for r in manifest['files'] if r['path']!='.nojekyll'}
    hashes['BUILD_MANIFEST.json'] = hashlib.sha256((root/'manifest.json').read_bytes()).hexdigest()
    assert set(served) == set(hashes)|{'SHA256SUMS'} and len(served)==remote['count']
    for name, row in served.items():
        assert not row['exit'] and row['expected'] == row['observed'] == hashes.get(name,row['expected'])
    print('HTTP', len(served), digest, flow['url'])

    transition = read('handoff/handoff.json')
    assert not transition['errors'] and transition['before'] != digest == transition['after']
    assert transition['tag'] == manifest['previous_runtime']
    assert all(status == 200 for path,status in transition['packs'])
    assert any(transition['tag']+'/course_'+course.lower().replace('-','')+'.pck' in name
               for name,status in transition['packs'])
    old = transition['sample']
    assert old['game'] != manifest['built_utc'] and old['valid'] and old['speed']>40 and old['track']==course
    print('Old tab', old['game'], old['speed'])

    for engine in ('chromium','webkit'):
        for setting in ('day','rain'):
            run = read(f'drive/{engine}-{setting}/result.json')
            assert run['engine']==engine and run['published'] and not run['errors']
            first = run['start']
            assert first['build']==game and first['track']==course and first['car']=='gt'
            assert first['rain']==(setting=='rain') and first['time']==('day' if setting=='day' else 'night')
            moving,rest = run['driving'],run['stopped']
            assert moving['speed']>40 and rest['speed']<6
            assert all(row['valid'] and row['phase']=='RUNNING' and not row['hits'] for row in (moving,rest))
            print(engine,setting,run['input'],run['go'],moving['speed'],rest['speed'])

    menu = {}
    for choice,track in [('macau','TRK-15'),('harbour','TRK-16'),('twisk','TRK-17'),('tokyo','TRK-18')]:
        record = read('home/'+choice+'.json')
        sample = record['sample']
        assert record['sha']==digest and not record['errors'] and sample['game']==manifest['built_utc']
        assert sample['valid'] and sample['track']==track and sample['speed']>40 and not sample['hits']
        menu[choice]=sample['speed']
        test = read('touch/'+choice+'.json')
        assert not test['errors'] and test['info']['id']==track and test['info']['build']['commit']==game
        log=test['log']
        assert [step['label'] for step in log]==['pause','toggle','drive','restart','new run','restore']
        assert log[0]['line']==log[-1]['line'] and all(z['line']!=log[0]['line'] for z in log[1:-1])
        assert log[0]['paused'] and log[1]['paused'] and not log[2]['paused']
        assert log[3]['phase']=='COUNTDOWN' and log[4]['phase']=='RUNNING'
    repeated=read('restart/results.json')
    assert repeated['expected']==game and not repeated['errors'] and len(repeated['attempts'])==3
    for tryout in repeated['attempts']:
        row=tryout['sample']
        assert row['build']==game and row['track']==course and row['car']=='gt' and row['valid'] and row['line'] is False
        assert row['phase']=='RUNNING' and row['speed']>40 and not row['hits']
    print('Home',menu,course,'restart ms',[t['running_ms'] for t in repeated['attempts']])


if __name__=='__main__':
    check(Path(sys.argv[1]), *sys.argv[2:])
