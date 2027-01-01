"""Recheck the build, offline faults, real browser starts and deployment receipts."""
from launch import root, archive, release, old, new, load, drive
from pathlib import Path
from statistics import median
import sys


def entry(parent):
    for n,name in enumerate(['macau','harbour','twisk','tokyo'],15):
        item = load(parent/(name+'.json'))
        assert item['sha'] == new['build_sha256']
        sample = item['sample']
        assert sample['track'] == 'TRK-%d'%n and sample['game'] == new['built_utc']
        assert sample['car'] == 'gt' and sample['valid'] and sample['speed'] > 40
        assert all(code == 200 for _,code in item['packs'])
        for target in ['course_trk%d.pck'%n] + ([] if n==17 else ['city.pck']):
            assert sum(name==target for name,_ in item['packs']) == 1
        assert (parent/(name+'-moving.png')).stat().st_size > 10000


def restart(path, build):
    report = load(path/'results.json')
    assert len(report['attempts'])==3 and not report['errors']
    for row in report['attempts']:
        car=row['sample']
        assert car['build']==build['commit'] and car['track']=='TRK-18' and car['car']=='gt'
        assert car['valid'] and not car['hits'] and car['speed']>40 and car['phase']=='RUNNING'
    assert len(list(path.glob('*.png')))==6
    print('Three restarts',build['commit'][:8],[r['running_ms'] for r in report['attempts']])


def trials():
    data=load('tests/native/summary.json')
    assert data['commit']==new['commit'] and data['verified_import_errors']==0
    assert sum(data['checks'].values())==data['total']==458
    for family, count in data['checks'].items():
        r=load('tests/native/'+family+'.json')
        if 'results' in r:
            assert all(t['pass'] for t in r['results']) and len(r['results'])==count
        elif 'cases' in r or 'runs' in r:
            assert not r['failures'] and len(r.get('runs',r.get('cases')))==count
        else:
            assert r['pass'] and not r['failures'] and count==1
    for key,build in ([] if release else [('a',old),('b',new)]):
        # The unsteered controls hit the outside barrier. Retain these trials.
        row=load('lab/twisk/'+key+'0/result.json')
        assert row['start']['build']==build['commit'] and not row['errors']
        assert not row['driving']['hits'] and row['stopped']['hits']==1
        assert load('lab/twisk/'+key+'1/result.json')['turnLeftPx']==21
        drive('lab/twisk/'+key+'1',build,17)
    if release:
        drive('lab/twisk/b1',new,17)
        assert load('lab/twisk/b1/result.json')['turnLeftPx']==21
    for n in (15,17,18):
        record=load('lab/survey39/a1-chromium-%d-link/samples.json'%n)
        target='course_trk%d.pck'%n
        sizes=next(item['sizes'] for item in record['reads'] if item['file']==target)
        print('R38 diagnostic',target,len(sizes),'reads',sum(sizes),'bytes')
    for engine in ['webkit','chromium']:
        for stage in ['b','d']:
            rows=[load('lab/handover39/%s%d-%s-16-link/result.json'%(stage,i,engine)) for i in [1,2]]
            assert all(not r['errors'] and sum(x['file']=='course_trk16.pck' for x in r['responses'])==1 for r in rows)
            print('Ablation',stage,engine,'packs',median(d['wait'] for d in rows),'GO',median(d['go'] for d in rows))
    rejected=load('lab/preload/exception.json')
    assert sum(x['file']=='course_trk16.pck' for x in rejected['responses'])==2


def touch(path, all_four=False):
    routes=[('tokyo','TRK-18'), ('harbour','TRK-16')]
    if all_four:
        routes.extend([('twisk','TRK-17'), ('macau','TRK-15')])
    for name, track in routes:
        data=load(path/(name+'.json'))
        info, events=data['info'],data['log']
        assert not data['errors'] and info['build']['commit']==new['commit'] and info['id']==track
        start=info['initial']
        assert isinstance(start,bool)
        assert [e['label'] for e in events]==['pause','toggle','drive','restart','new run','restore']
        assert [e['paused'] for e in events]==[True,True,False,False,False,True]
        assert [e['line'] for e in events]==[start]+[not start]*4+[start]
        assert [e['phase'] for e in events]==['RUNNING']*3+['COUNTDOWN','RUNNING','RUNNING']
        for kind in ['menu','options']:
            assert (path/(name+'-'+kind+'.png')).stat().st_size>10000


def recovery():
    for name in ['stop','city','swap','deadline']:
        r=load('tests/inflight/'+name+'.json')
        assert not r['errors']
        if release and name=='swap':
            assert set(r['requests'])=={'course_trk18.pck','city.pck'} and len(r['requests'])==2
            assert 'socketClosedMs' not in r
        elif name=='deadline':
            assert 18500<=r['socketClosedMs']<22500
        else:
            assert 0<r['socketClosedMs']<15000
        if name=='stop':
            assert 'pack_cancelled' in r['marks'] and 'driving' not in r['marks']
        else:
            assert r['build']==new['commit'] and r['result']['track']=='TRK-18'
            assert r['result']['speed']>35 and r['marks']['packs']<r['marks']['driving']
            if name!='swap':
                assert r['marks']['pack_error']<r['marks']['packs']
    for mode in ['retry','truncated','cancel']:
        d=load('tests/recovery/'+mode+'.json')
        assert not d['errors']
        if mode=='cancel':
            assert d['seen']==['cancel'] and 'result' not in d
        else:
            assert d['seen']==[mode,'full']
            assert d['result']['game']==new['built_utc'] and d['result']['kmh']>=35
    if release:
        # Synthetic readiness widens a race window. Time here is not a normal start time.
        late=load('tests/late/swap.json')
        assert late['injected']=='engine held, progress(1,1)' and not late['errors']
        assert late['transfers']==['course_trk15.pck','course_trk18.pck','city.pck']
        assert 0<=late['closedAfterSelectMs']<=late['firstLifetimeMs']<15000
        run=late['run']
        assert run['commit']==new['commit'] and run['track']=='TRK-18' and run['car']=='gt'
        assert run['speed']>40 and run['valid'] and not run['hits']
    touch(root/'tests/touch')
    entry(root/'tests/home')
    restart(archive/'reference/tokyo',old)
    restart(root/'tests/restart',new)


def published():
    assert load('pages/manifest.json')==new
    workflow=load('pages/workflow.json')
    assert workflow['conclusion']=='success' and workflow['status']=='completed'
    assert workflow['headSha']+'	refs/heads/gh-pages' in (root/'pages/remote-refs.txt').read_text()
    hand=load('pages/handoff/handoff.json')
    assert hand['before']==old['build_sha256'] and hand['after']==new['build_sha256']
    assert hand['sample']['speed']>40 and hand['sample']['valid'] and not hand['errors']
    checked=load('pages/http.json')
    assert not checked['errors'] and checked['sha']==new['build_sha256']
    assert checked['count']==len(checked['files'])==len(new['files'])+1
    assert all(not f['exit'] and f['observed']==f['expected'] for f in checked['files'])
    restart(root/'pages/restart',new)
    entry(root/'pages/home')
    touch(root/'pages/touch', all_four=True)
    for n in [15,18]:
        drive('pages/routes/l1-chromium-%d-link'%n,new,n,True)


if __name__=='__main__':
    trials()
    if '--lab-only' not in sys.argv:
        recovery()
    if '--online' in sys.argv:
        published()
    print('Checks completed',new['commit'])
