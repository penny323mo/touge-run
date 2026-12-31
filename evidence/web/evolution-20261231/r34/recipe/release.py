"""Check the archived exports and point the drive comparison at the correct builds."""
import hashlib
import json
from pathlib import Path
import sys

here = Path(__file__).resolve().parents[1]
previous = here.parent/'r33'
sys.path.insert(0, str(previous/'recipe'))
from web_results import lap, read, prior as r32, release as r33

r34 = read(here/'release/manifest.json')
builds = r32, r33, r34
assert r34['commit'] == '073ae1ed691ddd16bd99b620a5493fbeae3e02d1'
assert r34['export_mode']=='release' and not r34['dirty_tracked_files'] and not r34['untracked_input_files']


def inventory(build):
    files = {r['path']:r for r in build['files']}
    assert len(files)==len(build['files'])
    return files


def runtime(build):
    files = inventory(build)
    tag, = [p[:-5] for p in files if p.endswith('.wasm') and not p.startswith(build['previous_runtime'])]
    return tag, {p.replace(tag,'@'):f for p,f in files.items() if tag in p}


def versions():
    old, new = map(inventory, (r33,r34))
    base,a = runtime(r33)
    active,b = runtime(r34)
    assert r34['previous_runtime']==base and len(a)==len(b)==51 and set(a)==set(b)
    assert all(new[f['path']]==f for f in a.values())
    assert all(r33['previous_runtime'] in p for p in set(old)-set(new))
    assert {p for p in old.keys()&new.keys() if old[p]!=new[p]}=={'index.html','tokyo.html'}
    assert sum(p.startswith('tokyo/') and p not in old for p in new)==14
    assert all(p.startswith('tokyo/') or active in p for p in new.keys()-old.keys())
    changed = {p:[a[p]['bytes'],b[p]['bytes']] for p in a if a[p]['sha256']!=b[p]['sha256']}
    assert set(changed)=={'@.pck','packs/@/course_trk18.pck','packs/@/packs.json'}
    assert changed['@.pck']==[25677816]*2
    for rev, site in ((previous,r33),(here,r34)):
        pk = read(rev/('test' if rev==previous else 'release')/'packs.json')
        assert site['commit']==pk['commit']
        tag, files = runtime(site)
        for i in range(15,19):
            assert files[f'packs/@/course_trk{i}.pck']['bytes']==pk['events']['trk'+str(i)]['size']
    return dict(changes_bytes=changed,active=active,fallback=base,kept=len(a),tree_files=len(new)+2)


def matched_captures():
    photos = read(here/'release/photos.json')
    assert len(photos)==80
    meta = read(here/'release/samples.json')
    assert meta['original']==r33['commit'] and len(meta['artwork'])==15
    assert len(meta['matched'])==47 and meta['matched'].keys()<=photos.keys()
    frames = set()
    for stem,(old,new) in photos.items():
        assert old.keys()==new.keys()
        assert all(old[k]==new[k] for k in old if k not in ('cover','scene','hash'))
        for rec,build in [(old,r33),(new,r34)]:
            scene = rec['scene']
            assert not scene['dirty'] and scene['mode']=='release'
            assert scene['built_utc']==build['built_utc'] and scene['commit']==build['commit']
            assert rec['size']=='(1584, 732)' and rec['msaa']==2 and rec['scale']==1
        if (here/'after'/(stem+'.png')).is_file():
            assert old['hash']!=new['hash']
            for side,p in [('before',old),('after',new)]:
                digest=hashlib.sha256((here/side/(stem+'.png')).read_bytes()).hexdigest()
                assert digest==p['hash']
                frames.add('tokyo/'+digest[:20]+'.png')
    assert frames==set(p for p in inventory(r34).keys()-inventory(r33).keys() if p.startswith('tokyo/'))
    movie = here/'compare'
    for line in (movie/'SHA256SUMS').read_text().splitlines():
        digest,path = line.split()
        assert hashlib.sha256((movie/path).read_bytes()).hexdigest()==digest
    for mode,n in [('clear',600),('rain',300)]:
        rows=[]
        for label,build in zip(['before','after'],(r33,r34)):
            packet=read(movie/f'{label}-{mode}.json')
            assert packet['scene']['commit']==build['commit'] and not packet['scene']['dirty']
            assert packet['msaa']==2 and packet['render_scale']==1 and packet['car']=='gt'
            assert packet['fps']==30 and packet['physics_hz']==60 and packet['size']=='(1280, 592)'
            assert not packet['hits'] and not packet['resets'] and len(packet['samples'])==n
            rows.append([r[:-1] for r in packet['samples']])
        assert rows[0]==rows[1]
    return dict(fixed_pairs=len(photos),public_pairs=len(frames)//2,movie_pairs=900)


def capacities():
    # The browser's WebAssembly.Memory byteLength does not identify residency.
    samples = []
    for ver,f in zip(builds,['a1','b1','c1']):
        d = read(here/'pace/capacity'/(f+'.json'))
        assert d['commit']==ver['commit'] and d['browser']=='27.2'
        assert d['query']=='?track=TRK-18&car=gt&auto=1&ghost=0&lang=zh&time=day&weather=clear&dir=rev'
        last = d['samples'][-1]
        assert last[2]>=28000 and last[3]>.06 and last[5:8]==['RUNNING','gt',True]
        assert last[8]==dict(fx=True,glow=False,msaa=2,render_scale=1,shadows=False)
        assert len(last[1])==1
        samples.append(dict(commit=d['commit'], race_ms=last[2], progress=last[3],
                            capacity_bytes=last[1][0], max_bytes=max(n for s in d['samples'] for n in s[1])))
    return samples


def preflight():
    return dict(runtime=versions(),matched=matched_captures(),wasm=capacities())


if __name__=='__main__' and '--preflight' in sys.argv:
    print(json.dumps(preflight(),indent=2))


def river_sample(packet):
    # Use the exact centreline plus the extra samples in TrackPath.for_race(1).
    # Snapshots are about a second apart. Only stalls carry per-frame progress.
    length = 13846.59317
    timed = length*(1+31/6923)

    def station(progress):
        s = (timed*progress) % length
        return length-s if packet['reverse'] else s

    section = [s[4] for s in packet['stats'] if 8500<=station(s[1])<=9300]
    assert len(section)>=12
    stalls = [[ms,round(station(pos))] for _,ms,pos in packet['stalls'] if 8500<=station(pos)<=9300]
    return dict(samples=len(section),max_calls=max(x['draw_calls'] for x in section),
                max_primitives=max(x['primitives'] for x in section),
                median_primitives=sorted(x['primitives'] for x in section)[len(section)//2],
                over50_ms_and_approx_m=stalls)


def compare(samples, scenes=('shutoRev','shuto','shutoWet')):
    out={}
    for scene in scenes:
        data = {}
        for label,path,build in [('r33',previous/'pace/gt'/scene,r33),('r34',samples/scene,r34)]:
            row = lap(path,build,'gt',scene)
            packet = read(path/(scene+'.json'))
            row['river'] = river_sample(packet)
            data[label]=row
        assert all(data['r33'][k]==data['r34'][k] for k in ('query','version'))
        out[scene]=data
    return out


def public():
    pages = here/'pages'
    build = read(pages/'manifest.json')
    assert build==r34
    digest = build['build_sha256']
    refs = {ref:sha for sha,ref in (x.split() for x in (pages/'remote-refs.txt').read_text().splitlines())}
    assert refs['refs/heads/main']=='a02c5364ac82f836520b718e06ee19e3d0048180'
    run = read(pages/'workflow.json')
    assert run['headSha']==refs['refs/heads/gh-pages']=='a05ad548c8cc85735957372f247972f275c513e2'
    assert run['conclusion']=='success' and run['status']=='completed'
    http = read(pages/'http.json')
    assert http['sha']==digest
    hashes = {f['path']:f['sha256'] for f in build['files'] if f['path']!='.nojekyll'}
    hashes['BUILD_MANIFEST.json']=hashlib.sha256((pages/'manifest.json').read_bytes()).hexdigest()
    assert http['count']==len(http['files'])==len(hashes)+1==497
    assert {f['path'] for f in http['files']}==set(hashes)|{'SHA256SUMS'}
    assert all(row['expected']==row['observed']==hashes.get(row['path'],row['expected'])
               and len(row['expected'])==64 and row['exit']==0 for row in http['files'])
    handoff = read(pages/'handoff/handoff.json')
    assert handoff['before']==r33['build_sha256'] and handoff['after']==digest
    assert handoff['tag']==build['previous_runtime']
    assert handoff['sample']['game']==r33['built_utc'] and handoff['sample']['track']=='TRK-15'
    assert handoff['sample']['valid'] and handoff['sample']['speed']>40
    launches={}
    for name,route in [('macau','15'),('harbour','16'),('twisk','17'),('tokyo','18')]:
        trial = read(pages/'special_launch'/(name+'.json'))
        assert trial['sha']==digest
        launches[name]=(trial['sample'],'TRK-'+route,'gt')
        touch = read(pages/'touch'/(name+'.json'))
        assert touch['info']['build']['built_utc']==r34['built_utc'] and touch['info']['id']=='TRK-'+route
        sequence = touch['log']
        assert [r['label'] for r in sequence]==['pause','toggle','drive','restart','new run','restore']
        assert [r['line'] for r in sequence]==[True,False,False,False,False,True]
        assert [r['paused'] for r in sequence]==[True,True,False,False,False,True]
        assert sequence[3]['phase']=='COUNTDOWN' and sequence[4]['phase']=='RUNNING'
    for trial,route in [('grandprix-panel','TRK-15'),('formula-tokyo','TRK-18')]:
        check = read(pages/'test_drives'/(trial+'.json'))
        assert check['hash']==digest
        launches[trial]=(check['sample'],route,trial.split('-')[0])
    for sample,route,car in launches.values():
        assert (sample['game'],sample['track'],sample['car'])==(r34['built_utc'],route,car)
        assert sample['valid'] and sample['speed']>40 and not sample['hits']
    for engine in ('webkit','chromium'):
        viewer=read(pages/f'tokyo_stills/{engine}.json')
        # Only the loopback check aborts a request. Browsers may re-fetch
        # a previously decoded image while traversing the historical gallery.
        local = read(here/f'release/retry/{engine}.json')
        expected = {'/touge-run/'+p for p in hashes if p.startswith('tokyo/') and p.endswith('.png')}
        assert len(expected)==28 and set(viewer['loaded'])==set(local['loaded'])==expected
        assert local['retry'] and 'retry' not in viewer and local['engine']==viewer['engine']==engine
        assert local['version']==viewer['version']
        assert all(65<=r['cut']<=88 for report in (viewer,local) for r in report['views'])
        assert all(row['width']==row['scroll'] for row in viewer['views'])
        assert {r['width'] for r in viewer['views']}=={320,390,568,844}
        study=read(pages/f'studies/{engine}.json')
        assert (len(study['routes']),study['images'],len(study['speeds']))==(8,130,24)
        assert len(read(pages/f'gallery/{engine}.json')['cases'])==12
    for station,night in [(9020,False),(9180,True)]:
        opened = read(pages/'from_viewer'/(str(station)+'.json'))
        sample = opened['sample']
        assert opened['hash']==digest and sample['game']==build['built_utc']
        assert sample['weather']['rain']==night and sample['weather']['time']==('night' if night else 'day')
        assert sample['speed']>42 and sample['valid'] and not sample['hits'] and sample['track']=='TRK-18'
        assert all(code==200 and build['previous_runtime'] not in path for path,code in opened['packs'])
    variants = [read(pages/'garage_day'/(form+'.json'))['checks']
                for form in ('phone','small','landscape','desktop')]
    assert len(variants[0])==18 and all(group==variants[0] for group in variants[1:])
    return dict(http_files=http['count'],handoff_kmh=handoff['sample']['speed'],
                active_kmh={key:shot['speed'] for key,(shot,_,_) in launches.items()})


if __name__=='__main__' and '--preflight' not in sys.argv:
    report = preflight()
    report['laps'] = compare(here/'pace')
    report['pages'] = public()
    proof = here/'release/verification.json'
    if '--record' in sys.argv:
        proof.write_text(json.dumps(report,indent=2)+'\n')
    assert read(proof)==report
    print(report['pages'])
    for scene,data in report['laps'].items():
        print(scene,{k:[row[n] for n in ('avg','low1','p95','p99','max','over50','pass')] for k,row in data.items()})
