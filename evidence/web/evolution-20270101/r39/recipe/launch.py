"""Recompute launch and drive evidence. Usage: python3 -B recipe/launch.py [--release] [--online]"""
from pathlib import Path
from statistics import median
import json
import sys

archive = Path(__file__).resolve().parents[1]
release = '--release' in sys.argv
root = archive/'second' if release else archive


def load(path):
    common = ('reference/', 'lab/old/', 'lab/survey39/', 'lab/handover39/', 'lab/preload/')
    base = archive if str(path).startswith(common) else root
    return json.loads((base/path).read_bytes())


old = load('reference/manifest.json')
new = load('lab/candidate.json')
base = load('lab/base.json')
assert old['commit'] == base['before']['commit'] != new['commit'] == base['after']['commit']
assert new['previous_runtime'] == base['before']['path'][:-4]
for m in (old, new):
    assert m['export_mode'] == 'release' and not m['dirty_tracked_files'] and not m['untracked_input_files']
    assert m['godot'] == old['godot'] and m['preset'] == old['preset']
    for r in m['files']:
        if r['path'].startswith('packs/g_'+m['commit'][:8]+'_'):
            assert base['packs'][Path(r['path']).name] == [r['bytes'], r['sha256']]
assert len(base['packs']) == 43


def drive(directory, build, n=16, published=False):
    folder = (archive if str(directory).startswith('reference/') else root)/directory
    d = load(folder/'result.json')
    s = d['start']
    t = s['marks']
    route = 'course_trk%d.pck'%n
    assert d['published'] == published and not d['errors'] and d['entrance'] == 'link'
    assert d['query'] == '?lang=zh&track=TRK-%d&car=gt&time=night&weather=rain'%n
    assert s['build'] == build['commit'] and s['track'] == 'TRK-%d'%n and s['car'] == 'gt'
    assert s['rain'] and s['time'] == 'night'
    assert t['engine'] < t['packs'] <= t['scene'] <= t['built'] <= t['warmed'] < t['driving']
    assert t['driving'] == d['go'] and t['warmed']-t['built'] == d['warm']
    assert t['packs']-t['engine'] == d['wait']
    assert not {'pack_error','pack_cancelled','failed'}.intersection(t)
    files = [r['file'] for r in d['responses']]
    assert all(r['status']==200 for r in d['responses'])
    expected = [route] + ([] if n==17 else ['city.pck'])
    assert sorted(f for f in files if not f.startswith('g_')) == sorted(expected)
    assets = [r for r in s['resources'] if r['file'] in expected]
    assert sorted(r['file'] for r in assets) == sorted(expected)
    course = next(r for r in assets if r['file'] == route)
    for r in assets:
        # WebKit may omit resource byte counts.
        assert not r['decoded'] or r['decoded'] == base['packs'][r['file']][0]
        assert r['last'] <= t['packs'] + 2
    if build == new:
        if release:
            mandatory = [r for r in s['resources'] if r['file'].startswith('g_') and r['file'].endswith(('.wasm','.pck'))]
            assert len(mandatory)==2
            assert course['start'] >= max(r['last'] for r in mandatory)-2
            assert course['start'] < t['packs']
        else:
            assert course['start'] < t['engine']
    for point in ('driving','stopped'):
        row = d[point]
        assert row['valid'] and not row['hits'] and row['phase']=='RUNNING'
        name = 'driving' if point=='driving' else 'braked'
        assert (folder/(name+'.png')).stat().st_size > 10000
    assert d['driving']['speed']>40 and d['stopped']['speed']<6
    assert d['driving']['quality'] == d['stopped']['quality']
    return dict(engine=d['engine'], version=d['version'], input=d['input'], canvas=s['canvas'],
                quality=d['driving']['quality'], engineMs=t['engine'], packsMs=d['wait'],
                requestedMs=course['start'], lastMs=max(r['last'] for r in assets),
                warmMs=d['warm'], goMs=d['go'], speed=d['driving']['speed'], stopped=d['stopped']['speed'])


def compare(engine, published=False):
    def source(b,i):
        return ('reference/direct/'+engine if b=='a' else 'pages/drive/l%d-%s-16-link'%(i,engine)) if published else \
            'lab/pairs/%s%d-%s-16-link'%(b,i,engine)
    rows = {b+str(i):drive(source(b,i), build, published=published)
            for b,build in [('a',old),('n',new)] for i in (1,2) if not (published and b=='a' and i==2)}
    for key in ['engine','version','input','canvas','quality']:
        assert all(row[key]==rows['a1'][key] for row in rows.values()), key
    result = dict(rows=rows)
    for key in ['packsMs','goMs','warmMs']:
        a,b = [median(v[key] for k,v in rows.items() if k.startswith(c)) for c in ('a','n')]
        result[key] = dict(old=a,new=b,changePercent=round(100*(b/a-1),2))
    if not published:
        assert result['goMs']['new'] < result['goMs']['old']
        assert result['packsMs']['changePercent'] <= (-25 if engine=='chromium' else 0)
    return result


def main():
    out = {}
    for engine in ('chromium','webkit'):
        out[engine] = compare(engine)
    out['courses'] = {}
    for n in (15,18):
        for i in (1,2):
            path = 'lab/old/a%d-chromium-%d-link'%(i,n)
            a = load(path+'/samples.json')
            assert a['build'] == old['commit'] and not a['errors'] and 'packs' not in a['marks']
            k = 'course_trk%d.pck'%n
            assert [s[1] for s in a['samples'] if s[0] == k] == [base['packs'][k][0]]
            assert (archive/path/'phase.png').stat().st_size > 10000
            b = drive('lab/courses/n%d-chromium-%d-link'%(i,n),new,n)
            assert b['version']==a['version'] and b['packsMs']<20000
            out['courses']['%d-%d'%(n,i)] = b
    if '--online' in sys.argv:
        out['online'] = {key:compare(key,True) for key in ('chromium','webkit')}
    print(json.dumps(out,indent=2))


if __name__ == '__main__':
    main()
