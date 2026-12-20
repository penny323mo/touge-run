#!/usr/bin/env python3
"""Build a read-only screenshot viewer. Only selected, verified JPEGs may leave the evidence tree."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
from urllib.parse import parse_qs

MODELS = {
    'muscle': ('V8 MUSCLE', '加長車頭、四圓燈、寬車肩同四出尾喉。'),
    'coupe': ('SPORT COUPE', '雙門快背、四圓尾燈、翼子板出風口同上翹尾唇。'),
    'hyper': ('HYPER GT', '低車頭、側入風口、引擎蓋散熱片同雙支架尾翼。'),
    'sedan': ('STREET SEDAN', '四門三廂、古銅輪圈，燈組向車側延伸。'),
    'pod': ('AERO POD', '收短車頂同後窗，換成三門斜背、低身入風口同雙支架尾翼。'),
    'liner': ('STREAMLINER', '修長低頂、密輻輪圈同貫穿式尾燈。'),
    'gt': ('CONCEPT GT', '保留原有車型，重做尾部細節、漆面、玻璃反光同接地陰影。'),
    'tofu': ('TOFU HATCH', '自家製黑白三門斜背、深色八輻輪圈。入 360° 車房，撳「頭燈」試揭燈。'),
}
ANGLES = {'-side': '斜後', '-front': '斜前', '-profile': '正側', '': '追車'}
SCENES = {
    'straight': ('日光山脊', '後窗映住天空，車尾肩線同牌座由暗位分開。'),
    'forest': ('樹蔭', '留意樹冠遮住反光嘅位置，同埋路面明暗交界。'),
    'summit': ('黃昏', '暖色天空同陰影交界，車窗同金屬反光各有層次。'),
    'showcase': ('雨夜街燈', '斜後方望車肩、濕路反光同街燈。'),
    'tunnel': ('隧道', '入隧道後，玻璃收起室外日光，車燈仍然可見。'),
    'wet': ('雨夜追車', '留意煞車燈、瀝青反光同路線嘅可讀性。'),
    'coast': ('海岸', '留意車側反光有冇隨光源同板件角度改變。'),
    'approach': ('入彎', '留意轉彎路線同車尾外框。'),
    'snow': ('山上積雪', '比較強光背景下嘅車尾細節。'),
    'downtown': ('市區黃昏', '檢視高樓陰影、天色同車身反射。'),
    'dark': ('山路夜雨', '遠景、車燈同暗位層次。'),
    'low': ('低畫質日景', '同一低檔設定下嘅接地同反光。'),
    'lowWet': ('低畫質雨夜', '同一低檔設定下嘅濕地同路線。'),
    'hood': ('車頭鏡頭', '檢視路面同儀表，無追車角度遮擋。'),
    'coupe': ('雙門跑車黃昏', '喺海岸日落睇新舊車尾同玻璃。'),
    'hatch': ('經典掀背', '比較黑白斜背喺樹蔭下嘅車漆、後窗同尾燈。'),
}


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def require(ok, reason):
    if not ok:
        raise ValueError(reason)


def gallery_html(payload):
    """Keep the view current without changing the captured data or its provenance."""
    template = (Path(__file__).resolve().parents[1] / 'web' / 'compare.template.html').read_text(encoding='utf-8')
    data = json.dumps(payload, ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c')
    require(template.count('__CAPTURES__') == 1, 'missing comparison data slot')
    return template.replace('__CAPTURES__', data)


def compare(evidence, revision, group, key, original):
    """Reject non-comparable shots. Timestamps are reported, never normalised."""
    rows = []
    # Keep both captures. Compare the later pair only when both runs
    # deliberately waited for camera easing to end at the same marker.
    shots = Path(group)
    if all((evidence / label / group / 'settled' / (key + '.json')).is_file()
           for label in (original, revision)):
        shots /= 'settled'
    for label in [original, revision]:
        root = evidence / label
        snapshot = read(root / shots / (key + '.json'))
        if shots.name == 'settled':
            require(snapshot.get('captureMinMs') == 5500 and snapshot['ms'] >= 5500,
                    f'{key} camera not settled')
        manifest = read(root / 'BUILD_MANIFEST.json')
        require(snapshot['hash'] == manifest['build_sha256'] and snapshot['build'] == manifest['built_utc'],
                f'{key} wrong build')
        require(snapshot['kmh'] == 0 and not snapshot['errors'], f'{key} moving or runtime error')
        file = root / shots / (key + '.jpg')
        require(file.is_file() and not file.is_symlink(), f'{key} missing local JPEG')
        rows.append((snapshot, file))
    first, second = (pair[0] for pair in rows)
    for field in ['track', 'car', 'query', 'pos', 'progress', 'camera', 'quality']:
        require(first[field] == second[field], f'{key} changed {field}')
    for field in ['sheltered', 'rain']:
        require(first['weather'][field] == second['weather'][field], f'{key} changed {field}')
    condition = parse_qs(first['query'])
    return {
        'id': f'{group}-{key}', 'car': first['car'], 'track': first['track'],
        'metres': int(condition['s'][0]), 'angle': int(condition.get('orbit', [0])[0]),
        'time': [first['ms'], second['ms']], 'draws': [x[0]['load']['draw_calls'] for x in rows],
        'sha256': [hashlib.sha256(x[1].read_bytes()).hexdigest() for x in rows],
        'files': [x[1] for x in rows],
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('evidence', type=Path)
    ap.add_argument('revision')
    ap.add_argument('destination', type=Path)
    ap.add_argument('--original', default='baseline', help='also compare with a rejected intermediate version')
    ap.add_argument('--public', action='store_true', help='only ship selected, unaltered views')
    args = ap.parse_args()
    dst = args.destination
    entries = []
    for car, (title, reason) in MODELS.items():
        for suffix, view in ANGLES.items():
            if car == 'gt' and suffix not in ('-side', ''):
                continue
            row = compare(args.evidence, args.revision, 'fleet', car + suffix, args.original)
            row.update(title=title, reason=reason, view=view, group='fleet')
            entries.append(row)
    for key, (title, reason) in SCENES.items():
        row = compare(args.evidence, args.revision, 'scenes', key, args.original)
        row.update(title=title, reason=reason, view='賽道', group='scenes')
        entries.append(row)
    dst.mkdir(exist_ok=True, parents=True)
    hashes = [read(args.evidence / x / 'BUILD_MANIFEST.json')['build_sha256'] for x in [args.original, args.revision]]
    if args.public:
        entries = [r for r in entries if
                   (r['group'] == 'fleet' and r['car'] != 'gt' and r['view'] in ('斜後', '斜前'))
                   or r['id'] in ('scenes-straight', 'scenes-summit', 'scenes-forest', 'scenes-showcase', 'scenes-tunnel')]
        (dst / 'views').mkdir(exist_ok=True)
    for row in entries:
        links = []
        for i, photo in enumerate(row.pop('files')):
            if args.public:
                path = dst / 'views' / (row['sha256'][i][:20] + '.jpg')
                shutil.copyfile(photo, path)
                require(hashlib.sha256(path.read_bytes()).hexdigest() == row['sha256'][i], 'copy failed')
            else:
                path = photo
            links.append(Path(os.path.relpath(path, dst)).as_posix())
        row['files'] = links
    payload = {'hashes': hashes, 'rows': entries}
    (dst / 'compare.html').write_text(gallery_html(payload), encoding='utf-8')
    (dst / 'comparison.json').write_text(json.dumps(payload, ensure_ascii=False, indent=2), encoding='utf-8')
    print(len(entries), 'verified pairs', *(h[:8] for h in hashes), 'max capture offset',
          max(abs(r['time'][0]-r['time'][1]) for r in entries), 'ms')


if __name__ == '__main__':
    main()
