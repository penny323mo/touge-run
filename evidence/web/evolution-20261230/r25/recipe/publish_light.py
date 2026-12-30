"""Attach matched R24 and R25 Godot and WebKit captures to a verified Web export.
Call with the previous R24 site, checked game export and a fresh output directory.
cwebp and ffmpeg are required only on the first run.
"""
from pathlib import Path
from tempfile import TemporaryDirectory
import json
import re
import shutil
import sys

HERE = Path(__file__).resolve()
ROOT = HERE.parents[5]
NEW = HERE.parents[1]
OLD = NEW.parent / 'r24'
sys.path[:0] = [str(OLD / 'recipe'), str(ROOT / 'tools')]
from publish_streets import promote, archive
from package_pages import active_runtime, verify, inventory
from package_streets import release_tag, manifest_digest, export, photo
from build_comparison import read, require

VIEWS = [
    ('street', 'night-dropoff', '司警局・上落客區', 'Police drop-off',
     '由近至遠睇簷燈下面嘅地磚，留意柱腳嘅暗位，同兩盞燈之間嘅明暗變化。',
     'Follow the pools of light along the tiled pavement and the shade at the base of each pillar.'),
    ('street', 'night-ground', '星際・酒店入口', 'StarWorld entrance',
     '沿住藍色燈幕下面嘅簷篷，望入正門同左邊行人道。可以對住馬路顏色比較。',
     'Compare the entrance and the side pavement under the blue screen. Use the road as a reference.'),
    ('street', 'day-pj', '司警局・門前車位', 'Police forecourt',
     '望向鐵網後面，留意車頂警燈、後窗、車門同後備輪。車位後面先係車道同入口。',
     'Look past the fence at the light bars, rear glass, doors and spare tyres. A driveway separates the bays from the entrance.'),
    ('street', 'night-pj', '司警局・夜間前庭', 'Forecourt at night',
     '留意停車位後面嘅大堂、柱廊同簷篷底嘅燈盤。',
     'Look beyond the parked vehicles at the lobby, columns and ceiling lights.'),
    ('desktop', 'bridge-high', '友誼大馬路・橋底', 'Below the flyover',
     '右邊黃黑欄杆駛入天橋陰影。對住路面睇，欄杆受光有變，地面唔會再疊多層影。',
     'The yellow barrier on the right enters the bridge shadow. Check the road below for double shadows.'),
    ('desktop', 'reverse-high', '友誼大馬路・反向', 'Reverse approach',
     '沿左邊欄杆望向遠處，留意邊一截重新照到太陽。',
     'Follow the left barrier and see where it catches the sun again.'),
    ('phone', 'policeBlue', '司警局・駕駛視角', 'Passing the police building',
     '喺右邊圍網同停泊車輛之間望入門廊。用實際駕駛視角睇，變化比地面鏡頭細。',
     'Look through the fence on the right. The portico change is subtler from the driving camera.'),
    ('phone', 'starPodMoon', '星際・駕駛視角', 'Passing StarWorld',
     '左邊招牌下方可以望到大堂邊緣。遠處同天空可用作對照。',
     'Look at the edge of the entrance below the sign on the left, then compare the distant skyline.'),
]
SOURCES = {
    'phone': (['WebKit 手機模擬 · 靜止車位','Mobile WebKit simulation · stationary'], [2532,1170]),
    'desktop': (['桌面 WebKit · 靜止車位','Desktop WebKit · stationary'], [1280,720]),
    'street': (['Godot 地面機位 · 非駕駛視角','Godot street camera · off track'], [1280,1280])
}


def capture_pair(kind, key, builds):
    folders = {'phone':[OLD/'final', NEW/'ready/phone'], 'desktop':[NEW/'before-rail', NEW/'ready/rail'],
               'street':[OLD/'look-final', NEW/'ready']}[kind]
    source, size = SOURCES[kind]
    stamp, hits = [], []
    for d, m in zip(folders, builds):
        r = read(d/(key+'.json'))
        if kind == 'street':
            require(not r['scene_dirty'] and r['scene_commit']==m['commit'], key+' dirty or wrong native build')
            stamp.append({k:v for k,v in r.items() if k not in ('scene_commit','sha256')})
        else:
            require(not r['errors'] and r['sha']==m['build_sha256'], key+' web errors or wrong release')
            a,b = r['a'],r['b']
            require(a['build']==b['build']==m['built_utc'] and a['canvas']==b['canvas']==size
                    and a['speed']==b['speed']==0 and a['pos']==b['pos'] and a['q']==b['q']
                    and a['q']['render_scale']==1 and a['q']['msaa']==2, key+' unstable camera or tier')
            stamp.append([r['query'],r['engine'],a['pos'],a['q'],a.get('transparency')])
        hits.append((d, r.get('sha256') if kind=='street' else None))
    require(stamp[0]==stamp[1], 'Different conditions for '+key)
    return hits,source,size


def add_views(stage, builds):
    rows=[]
    with TemporaryDirectory(dir=stage.parent) as tmp:
        area=Path(tmp)
        (area/'streets').mkdir()
        (stage/'light').mkdir()
        for kind,key,zh,en,desc,why in VIEWS:
            hits,src,size=capture_pair(kind,key,builds)
            photos=[]
            for folder, expected in hits:
                name=photo(area,folder,key+'.png',tuple(size),expected)
                dest='light/'+Path(name).name
                if (stage/name).exists():
                    require((area/name).read_bytes()==(stage/name).read_bytes(),'Digest collision')
                    (area/name).unlink()
                    dest=name
                else:
                    (area/name).rename(stage/dest)
                photos.append(dest)
            require(photos[0]!=photos[1],key+' identical captures')
            time='day' if kind=='desktop' or key.startswith('day-') else 'night'
            rows.append(dict(id=key,source=src,size=size,photos=photos,title=[zh,en],note=[desc,why],
                             time=time,reverse=key=='reverse-high'))
    data=dict(pairs=rows,versions=['R24','R25'],builds=[m['commit'][:8] for m in builds])
    text=(ROOT/'web/light.template.html').read_text()
    text=text.replace('__PAIRS__',json.dumps(data,ensure_ascii=False).replace('<',r'\u003c'))
    (stage/'light.html').write_text(text.replace('__GAME__',release_tag(builds[1])))


def assemble(previous, game, output):
    require(not output.exists() and not output.is_symlink(),'Choose an empty location')
    output.parent.mkdir(parents=True,exist_ok=True)
    old=export(verify(previous))
    current=export(verify(game))
    with TemporaryDirectory(dir=output.parent) as tmp:
        stage=Path(tmp)/'site'
        result, keep=promote(previous,old,game,stage)
        if 'r25_light' in old:
            group=old['r25_light']
            for row in group['files']:
                name=row['path']
                require(re.fullmatch(r'light.html|light/[0-9a-f]{20}\.webp|g_[a-f0-9]+_\d+\.(?:apple-touch-)?icon\.png',name),'Invalid page resource')
                target=stage/name
                target.parent.mkdir(exist_ok=True)
                if not target.exists():
                    shutil.copyfile(previous/name,target)
            keep+=group['files']
        else:
            initial=[export(read(OLD/'final/BUILD_MANIFEST.json')),export(read(NEW/'test/ready-build.json'))]
            require(initial[0]['commit']==old['commit'] and initial[1]==current, 'Wrong checked builds')
            add_views(stage,initial)
            # Keep the released gallery data and assets intact. Only replace the
            # time comparison in the known R24 page, including when rebuilding.
            page=stage/'streets.html'
            key='  const time=video.currentTime\n'
            src=page.read_text()
            exact='899ea0bbdb12577b23a15b763f41a4bba64bc381ab7cbc5ee49d88394872420a'
            require(any(r['path']==page.name and r['sha256']==exact for r in keep)
                    and src.count(key)==1, 'Unexpected R24 film player')
            template=(ROOT/'web/streets.template.html').read_text()
            begin='function highlight(){\n'
            end='  movie.chapters.forEach('
            correction=template.split(begin,1)[1].split(end,1)[0]
            require(correction.endswith('  const time=Math.round(video.currentTime*1000)/1000\n')
                    and correction.count('\n')==2,'Unexpected chapter marker patch')
            page.write_text(src.replace(key,correction))
        rows,sums,sha=inventory(stage)
        by_name={r['path']:r for r in rows}
        previous=old['r24_gallery']['archive_sha256']
        digest=manifest_digest(archive(stage,rows))
        if 'r25_light' not in old:
            keep=[by_name['streets.html'] if r['path']=='streets.html' else r for r in keep]
            result['r24_gallery']=dict(old['r24_gallery'],archive_sha256=digest,
                                       original_archive_sha256=previous)
        else:
            require(digest==previous,'Older gallery differs')
        require(all(by_name.get(r['path'])==r for r in keep),'New release lost previous resources')
        text=(stage/'light.html').read_text()
        support=set(re.findall(r'g_[a-z0-9]+_\d+\.(?:apple-touch-)?icon\.png|light/[a-f0-9]{20}\.webp',text))
        support.add('light.html')
        rows25=[by_name[n] for n in sorted(support)]
        require(all(n in by_name for n in re.findall(r'streets/[a-f0-9]{20}\.webp',text)),'Missing photo')
        require((stage/'.nojekyll').read_bytes()==b'', 'Missing or invalid Pages marker')
        expected={r['path'] for r in keep}|support|{'.nojekyll'}
        require(set(by_name)==expected, 'Inventory differs at '+str(sorted(set(by_name)^expected)))
        result.update(files=rows,build_sha256=sha,total_bytes=sum(r['bytes'] for r in rows),
            historical_gallery_sha256=old['build_sha256'],r25_light=dict(files=rows25,archive_sha256=manifest_digest(rows25)))
        (stage/'BUILD_MANIFEST.json').write_text(json.dumps(result,indent=2)+'\n')
        (stage/'SHA256SUMS').write_bytes(sums)
        require(result['total_bytes']+len(sums)+(stage/'BUILD_MANIFEST.json').stat().st_size<1_000_000_000,'Site budget')
        require(verify(stage)==result and active_runtime(stage,result)[0]==release_tag(result),'Inventory differs')
        stage.rename(output)
    print('Verified',len(rows),'files',result['total_bytes'],'bytes',sha)


if __name__=='__main__':
    assemble(*map(Path,sys.argv[1:]))
