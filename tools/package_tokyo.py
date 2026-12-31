"""Add the verified C1 native comparison to the Pages archive, never to the game pack."""
import hashlib
import json
from pathlib import Path
import shutil
import struct

from build_comparison import require

ROOT = Path(__file__).resolve().parents[1]
# Each pair has two real Godot captures at the same physical point.
# The reference is deliberately the last build before the illustrated change.
SCENES = [
    ('night-rain-fwd', 12590, 'g0', '浜崎橋', '夜雨', '綠底路牌', '看上方預告牌的白字、綠底和後方天際線。'),
    ('day-clear-fwd', 1620, 'g0', '一之橋', '日晴', '高架投影', '留意高架橋下紅車的後窗和行車線兩側。'),
    ('night-rain-fwd', 6390, 'g1', '代官町', '夜雨', '樹冠補光', '看右側樹冠和枝葉間的空隙，左側仍然背光。'),
    ('day-clear-fwd', 8844, 'g3', '江戶橋前', '日晴', '街道日照', '拖到畫面左方，看鄰樓的影子落在哪一排窗。'),
    ('day-clear-fwd', 10445, 'g0', '東銀座', '日晴', '下沉路段', '看左右擋牆的高度，以及前方行車橋接入牆身的位置。'),
    ('day-clear-fwd', 11465, 'g0', '采女橋', '日晴', '急彎鋪面', '看紅色彎道鋪面、右側石牆和上層街道。'),
    ('day-clear-fwd', 12020, 'g2', '汐留', '日晴', '隧道反光', '比較牆上箭嘴的接縫和遠處的紅白對比。'),
]
CONDITIONS = ('camera','car','sample','track','road_m','weather','time','fov','reverse','size','msaa','scale')


RIVER = [
    (9020, '日本橋', '野村舊館', '看右邊護欄上方的啡磚、白色退台和銅頂。'),
    (8640, '常盤橋', '沿河視野', '留意右邊護欄的空隙、玻璃塔樓圓角和河對岸。'),
    (8960, '呉服橋', '街道轉角', '看左側深色窗框、右側沿河護欄及前方新舊大樓。'),
    (9011, '日本橋', '道路元標', '向左找橋名，向右找道路元標。前方兩線都通往主線。'),
    (9050, '日本橋', '本線門架', '看白色鋼架、本線指示及後方地標之間的距離。'),
    (9180, '江戶橋', '雨夜玻璃', '拖過右邊大樓，對比沿河貨倉、辦公室窗帶和雨中的路面。'),
    (9230, '江戶橋', '倉庫拱窗', '看右側貨倉的拱窗、雙窗和上方退台。'),
]


def river_scenes(folder, evidence, previous, release):
    # Only the clean exports may supply public views. Candidate screenshots
    # have their own article and distinct hashes, even at the same position.
    captures = json.loads((evidence/'release/photos.json').read_bytes())
    added, scenes = set(), []
    for station, place, title, note in RIVER:
        night = station==9180
        case = 'night-rain' if night else 'day-clear'
        key = f'TRK-18-{case}-fwd-{station}'
        old, new = captures[key]
        require(all(old[k]==new[k] for k in CONDITIONS), 'Unmatched river camera or driving pose')
        require(old['hash']!=new['hash'], 'Identical river frames')
        pair = []
        for side, build, meta in [('before',previous,old),('after',release,new)]:
            check_release(meta,build,station,case)
            dest = copy_frame(folder,evidence/side/(key+'.png'),meta)
            added.add(dest)
            pair.append(dest)
        scenes.append(dict(station=station,place=place,title=title,note=note,
                           time='夜雨' if night else '日晴',before='R33',after='R34',images=pair))
    return added, scenes


def check_release(meta, build, station, case):
    scene = meta['scene']
    require(scene['commit']==build.get('commit') and scene['built_utc']==build['built_utc']
            and not scene['dirty'] and scene['mode']=='release', 'Unmatched Tokyo release')
    require(meta['track']=='TRK-18' and meta['road_m']==station and not meta['reverse']
            and meta['msaa']==2 and meta['scale']==1 and meta['size']=='(1584, 732)'
            and meta['time']+'-'+meta['weather']==case, 'Unexpected river camera settings')


def copy_frame(folder, file, meta, *, existing=False):
    require(not file.is_symlink() and not (folder/'tokyo').is_symlink(), 'Unexpected link in Tokyo photos')
    data = file.read_bytes()
    digest = hashlib.sha256(data).hexdigest()
    require(digest==meta['hash'], 'C1 capture digest mismatch')
    require(data[:8]==b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',data[16:24])==(1584,732),
            'Expected original-size PNG')
    dest = 'tokyo/'+digest[:20]+'.png'
    target = folder/dest
    require(not target.is_symlink(), 'Unexpected link in Tokyo photos')
    if existing:
        require(target.is_file() and target.read_bytes()==data, 'Original C1 photo changed')
    else:
        require(not target.exists(), 'Duplicate study shot')
        target.parent.mkdir(exist_ok=True)
        shutil.copyfile(file,target)
    return dest


def publish(folder, evidence, *, refresh=None):
    page = folder/'tokyo.html'
    if refresh is not None:
        require(page.is_file() and not page.is_symlink(), 'Expected the original Tokyo page')
        added,scenes=river_scenes(folder,evidence.parent/'r34',*refresh)
    else:
        require(not page.exists() and not page.is_symlink(), 'Duplicate Tokyo page')
        added,scenes={'tokyo.html'},[]
    for case, station, stage, place, time, change, description in SCENES:
        pair = []
        for version in (stage, 'g4'):
            directory = evidence / 'views' / version
            file = directory / f'TRK-18-{case}-{station}.png'
            meta = json.loads(file.with_suffix('.json').read_bytes())
            require(meta['track']=='TRK-18' and meta['msaa']==2 and meta['scale']==1
                    and meta['road_m']==station and meta['size']=='(1584, 732)'
                    and meta['scene']['build_id'].startswith('C1-'+version+'-'), 'Wrong C1 scene')
            if pair:
                require(all(reference[k]==meta[k] for k in CONDITIONS), 'Unmatched stage, driving pose or camera')
            else:
                reference = meta
            dest = copy_frame(folder,file,meta,existing=refresh is not None)
            if refresh is None:
                added.add(dest)
            pair.append(dest)
        scenes.append(dict(station=station,place=place,time=time,title=change,note=description,
                           before=stage.upper(),after='G4',images=pair))
    template = (ROOT/'web/tokyo.template.html').read_text()
    require(all(template.count(tag)==1 for tag in ('__CAPTURES__', '__PAIRS__', '__HISTORY__')),
            'Invalid Tokyo page')
    require(len({r['station'] for r in scenes})==len(scenes), 'Duplicate Tokyo station')
    history = 'R33、R34 為相鄰兩次正式版實拍，' if refresh is not None else ''
    html = template.replace('__PAIRS__', str(len(scenes))).replace('__HISTORY__', history)
    html = html.replace('__CAPTURES__', json.dumps(scenes,ensure_ascii=False,separators=(',',':')))
    page.write_text(html)
    return added
