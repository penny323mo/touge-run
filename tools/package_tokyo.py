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


def publish(folder, evidence):
    added = {'tokyo.html'}
    scenes = []
    for case, station, stage, place, time, change, description in SCENES:
        pair = []
        for version in (stage, 'g4'):
            directory = evidence / 'views' / version
            file = directory / f'TRK-18-{case}-{station}.png'
            meta = json.loads(file.with_suffix('.json').read_bytes())
            data = file.read_bytes()
            digest = hashlib.sha256(data).hexdigest()
            require(not file.is_symlink() and digest == meta['hash'], 'C1 capture digest mismatch')
            require(data[:8] == b'\x89PNG\r\n\x1a\n' and struct.unpack('>II',data[16:24]) == (1584,732),
                    'Expected original-size PNG')
            require(meta['track']=='TRK-18' and meta['msaa']==2 and meta['scale']==1
                    and meta['road_m']==station and meta['size']=='(1584, 732)'
                    and meta['scene']['build_id'].startswith('C1-'+version+'-'), 'Wrong C1 scene')
            if pair:
                require(all(reference[k]==meta[k] for k in CONDITIONS), 'Unmatched stage, driving pose or camera')
            else:
                reference = meta
            dest = 'tokyo/'+digest[:20]+'.png'
            require(dest not in added and not (folder/dest).exists(), 'Duplicate study shot')
            (folder/'tokyo').mkdir(exist_ok=True)
            shutil.copyfile(file,folder/dest)
            added.add(dest)
            pair.append(dest)
        scenes.append(dict(station=station,place=place,time=time,title=change,note=description,
                           before=stage.upper(),images=pair))
    template = (ROOT/'web/tokyo.template.html').read_text()
    require(template.count('__CAPTURES__')==1 and not (folder/'tokyo.html').exists(), 'Invalid Tokyo page')
    html = template.replace('__CAPTURES__', json.dumps(scenes,ensure_ascii=False,separators=(',',':')))
    (folder/'tokyo.html').write_text(html)
    return added
