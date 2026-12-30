"""Prepare a verified Pages directory from a previous site and a clean game export.
Requires the R26 full-resolution originals, the matched in-game film and its poster
for the first release, and just the old site when carrying the gallery forward.
"""
from pathlib import Path
import hashlib
import json
import re
import shutil
import sys
import tempfile
from urllib.parse import parse_qs

BASE = Path(__file__).resolve().parents[1]
ROOT = BASE.parents[3]
sys.path[:0] = [str(BASE.parent / 'r25/recipe'), str(ROOT / 'tools')]
from publish_light import assemble as promote
from package_pages import active_runtime, inventory, verify
from package_streets import export, release_tag, manifest_digest, photo
from build_comparison import read, require


def checksum(file):
    return hashlib.sha256(file.read_bytes()).hexdigest()


def build_photos(site, folder, first, last):
    shots = read(BASE / 'recipe/gallery.json')
    require(2 <= len(shots) == len({row[0] for row in shots}), 'Missing or repeated angles')
    groups = []
    (site / 'reflections').mkdir()
    with tempfile.TemporaryDirectory(dir=site.parent) as tmp:
        area = Path(tmp)
        (area / 'streets').mkdir()
        for key, zh, en, zh_note, en_note in shots:
            require(re.fullmatch('[A-Za-z0-9]+', key), 'Invalid view ID')
            same, urls = [], []
            for target, manifest in [(BASE / 'base', first), (folder, last)]:
                state = read(target / (key + '.json'))
                a, b = state['a'], state['b']
                require(not state['errors'] and state['sha'] == manifest['build_sha256']
                        and a['build'] == b['build'] == manifest['built_utc'], 'Inconsistent export '+key)
                require(a['canvas'] == b['canvas'] == [2532,1170] and a['speed'] == b['speed'] == 0
                        and a['q'] == b['q'] and a['q']['render_scale'] == 1 and a['q']['msaa'] == 2
                        and a['pos'] == b['pos'] and a['track'] == b['track'] == 'TRK-15', 'Capture mismatch '+key)
                require(any(t['actual'] == 4 and [t['w'],t['h']] == a['canvas'] for t in a['gl']['samples']),
                        'MSAA missing '+key)
                same.append([state['query'],state['engine'],a['car'],a['pos'],a['q'],a['transparency']])
                origin = target / (key+'.png')
                expected = read(folder/'surfaces.json')[key]['source_sha256'][len(urls)]
                source = photo(area,target,origin.name,(2532,1170),expected)
                name = 'reflections/' + Path(source).name
                require(not (site/name).exists(), 'Repeated image '+key)
                (area/source).rename(site/name)
                urls.append(name)
            require(same[0] == same[1] and urls[0] != urls[1], 'Different camera or identical captures '+key)
            cfg = parse_qs(same[0][0].lstrip('?'))
            require(cfg['car'] == [same[0][2]] and cfg['track'] == ['TRK-15'], 'Wrong route')
            groups.append(dict(id=key,title=[zh,en],note=[zh_note,en_note],
                source=['WebKit 手機模擬 · 靜止車位','Mobile WebKit simulation · stationary'],
                photos=urls, size=[2532,1170],car=cfg['car'][0],time=cfg['time'][0],
                weather=cfg.get('weather',['clear'])[0],reverse=cfg.get('dir')==['rev']))
    return groups


def attach(site, old, current, archive):
    first = export(read(BASE/'base/manifest.json'))
    folder = BASE/'release'
    last = export(read(folder/'manifest.json'))
    require(first['commit'] == old['commit'] and first['built_utc'] == old['built_utc']
            and last == current, 'Gallery versions do not match game exports')
    pairs = build_photos(site,folder,first,last)
    film = read(BASE/'movie/film.json')
    require(film['builds'] == [first['build_sha256'],last['build_sha256']], 'Footage from another build')
    for name in ('macau-reflections.mp4','macau-reflections.jpg'):
        media = archive/name
        require(checksum(media) == film['media'][name] and 0 < media.stat().st_size < 40_000_000,'Wrong film')
        shutil.copyfile(media,site/name)
    payload = dict(pairs=pairs,versions=['R25','R26'],builds=[first['commit'][:8],last['commit'][:8]],
                   movie=dict(url='macau-reflections.mp4',poster='macau-reflections.jpg',
                              bytes=(site/'macau-reflections.mp4').stat().st_size))
    template = (ROOT/'web/light.template.html').read_text()
    require(template.count('__PAIRS__')==1,'Template mismatch')
    data = json.dumps(payload,ensure_ascii=False,allow_nan=False,separators=(',',':')).replace('<',r'\u003c')
    html = template.replace('__PAIRS__',data).replace('__GAME__',release_tag(last))
    (site/'reflections.html').write_text(html)


def assemble(previous,game,out,archive=None):
    require(not out.exists() and not out.is_symlink(),'Expected a fresh site path')
    for src in (previous,game,archive):
        if src is not None:
            require(src.resolve() not in out.resolve().parents,'Keep staging separate from the source')
    out.parent.mkdir(parents=True,exist_ok=True)
    old,current = export(verify(previous)),export(verify(game))
    require('r25_light' in old,'Expected a verified R25 site or newer')
    with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
        stage=Path(tmp)/'site'
        promote(previous,game,stage)
        manifest=export(verify(stage))
        keep={r['path']:r for r in manifest['files']}
        allowed=r'reflections\.html|reflections/[0-9a-f]{20}\.webp|macau-reflections\.(?:mp4|jpg)|g_[0-9a-f]+_\d+\.(?:apple-touch-)?icon\.png'
        if 'r26_glass' in old:
            for f in old['r26_glass']['files']:
                name=f['path']
                require(re.fullmatch(allowed,name),'Unexpected filename')
                (stage/name).parent.mkdir(exist_ok=True)
                if not (stage/name).exists():
                    shutil.copyfile(previous/name,stage/name)
                keep[name]=f
        else:
            require(archive is not None, 'Missing film')
            attach(stage,old,current,archive)
        rows,sums,sha=inventory(stage)
        by_name={r['path']:r for r in rows}
        require(all(by_name.get(key)==r for key,r in keep.items()),'Game or history changed')
        html=(stage/'reflections.html').read_text()
        keys=set(re.findall(allowed,html)) | {'reflections.html'}
        require(keys <= set(by_name) and set(by_name)==set(keep)|keys,'Unexpected or missing file')
        group=[by_name[k] for k in sorted(keys)]
        digest=manifest_digest(group)
        if 'r26_glass' in old:
            require(digest==old['r26_glass']['archive_sha256'],'Prior gallery changed')
        manifest.update(files=rows,build_sha256=sha,total_bytes=sum(r['bytes'] for r in rows),
                        r26_glass=dict(files=group,archive_sha256=digest))
        index=stage/'BUILD_MANIFEST.json'
        index.write_text(json.dumps(manifest,indent=2)+'\n')
        (stage/'SHA256SUMS').write_bytes(sums)
        require(manifest['total_bytes']+len(sums)+index.stat().st_size<1_000_000_000,'Site budget exceeded')
        require(verify(stage)==manifest and active_runtime(stage,manifest)[0]==release_tag(current),
                'Staged version or payload does not match')
        stage.rename(out)
        print('Verified',len(rows),'files',manifest['total_bytes'],'bytes',sha)


if __name__=='__main__':
    assemble(*map(Path,sys.argv[1:]))
