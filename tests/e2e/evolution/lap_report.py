"""Read paired browser traces. Keep every run, including a failed cold attempt."""
import argparse
import json
import math
from pathlib import Path
from statistics import mean, median


def read(p):
    return json.loads(p.read_text(encoding='utf-8'))


def paired(before, after):
    if not before or not after:
        return 'UNVERIFIED'
    if before.get('engine', 'webkit') != after.get('engine', 'webkit'):
        return 'UNVERIFIED engine'
    for k in ('browser', 'canvas', 'query', 'track', 'car', 'first'):
        if before[k] != after[k]:
            return 'UNVERIFIED ' + k
    if draws(after) > 1.08 * draws(before):
        return 'FAIL draws'
    return 'PASS'


def draws(run):
    return max(s[4]['draw_calls'] for s in run['stats'])


def profile(data, version):
    errors = []
    if data['build'] != version or data['errors'] or data['race']['phase'] != 'FINISHED':
        errors.append('run')
    if data['trace']['linkProgram']:
        errors.append('links')
    if len(data['scales']) != 1 or data['first'] != data['final']:
        errors.append('quality')
    times = sorted(data['dt'])
    # Derive the budget values from the raw intervals, not engine counters.
    avg = 1000 / mean(times)
    low = 1000 / mean(times[-math.ceil(.01 * len(times)):])
    p95, p99 = [times[math.ceil(q * len(times)) - 1] for q in (.95, .99)]
    if avg < 57 or low < 40 or p95 > 21 or p99 > 25:
        errors.append('pace')
    if max(times) > 50:
        errors.append('stalls')
    vals = [f'{v:.2f}' for v in (avg, low, mean(times), p95, p99, max(times))]
    vals += [sum(v > 1000 / 30 for v in times), sum(v > 50 for v in times),
             round(data['goMs']), draws(data), max(s[4]['primitives'] for s in data['stats']),
             len(data['trace']['linkProgram'])]
    return vals, errors


def rows(path):
    files = list((path / 'laps').glob('*.json')) + list((path / 'model-laps').glob('*/*.json'))
    files += list((path / 'mode-laps').glob('*.json'))
    return {p.relative_to(path).as_posix(): read(p) for p in files}


def print_table(evidence, old_label, new_label):
    roots = [evidence / x for x in (old_label, new_label)]
    old, new = [rows(p) for p in roots]
    stamps = [read(p / 'BUILD_MANIFEST.json')['built_utc'] for p in roots]
    print('# 實際行車紀錄\n')
    print('時間單位為 ms。1% Low 按最慢 1% 畫面平均間隔換算。>33 欄採 1000/30 ms，'
          'Draw 同三角圖元係每秒抽樣最大值。Links 係由 GO 至衝線嘅著色程式連結數。\n')
    print('| 路線及版本 | 平均 FPS | 1% Low | 平均幀 | P95 | P99 | 最慢 | >33 | >50 | 至 GO | Draw | 圖元 | Links | 門檻 |')
    print('| --- |' + ' ---: |' * 12 + ' --- |')
    for key in sorted(set(old).union(new)):
        pair = paired(old.get(key), new.get(key))
        for i, (source, label) in enumerate([(old, old_label), (new, new_label)]):
            if key not in source:
                continue
            values, faults = profile(source[key], stamps[i])
            status = ('FAIL ' + ', '.join(faults)) if faults else ('PASS' if not i else pair)
            engine = source[key].get('engine', 'webkit')
            link = f'[{key[:-5]} {label} · {engine}](../{label}/{key})'
            print('| ' + ' | '.join(map(str, [link, *values, status])) + ' |')
    base = ['laps/' + x + '.json' for x in ('day', 'night', 'day2', 'night2')]
    if all(key in new and key in old for key in base):
        a, b = [median(r[key]['goMs'] for key in base) for r in (old, new)]
        same = all(not paired(old[k], new[k]).startswith('UNVERIFIED') for k in base)
        status = ('PASS' if b <= 1.2 * a else 'FAIL') if same else 'UNVERIFIED'
        print(f'\n主要四圈導航至 GO 中位 {a:.0f} → {b:.0f} ms（{100*(b/a-1):+.1f}%）。{status}。')
    print('\n額外重跑會獨立保留。單一版本缺對照時只可判讀個別幀數，唔可以聲稱有改善。')
    second = [f'laps/{label}.json' for label in ('day3', 'night3', 'day4', 'night4')]
    if all(k in old and k in new for k in second):
        print('\n## 同時段交錯重測\n')
        print('每次用單獨 WebKit 進程，兩組日夜順序舊新、新舊、新舊、舊新。用導航至首次觀察到已開跑計算。'
              '表中分段取自啟動標記，預備包括著色器、字形及畫面，唔單獨歸因。單位 ms。\n')
        print('| 場景 | 版本 | 引擎 | 內容包 | 場景建立 | 預備 | 倒數至觀察開跑 | 合計 |')
        print('|---|---|---:|---:|---:|---:|---:|---:|')
        same = True
        for key in second:
            for run, version in [(old[key], old_label), (new[key], new_label)]:
                marks = dict(run['marks'])
                points = [0, *(marks['touge-' + m] for m in ['engine', 'packs', 'built', 'warmed']), run['goMs']]
                parts = [round(b - a) for a, b in zip(points, points[1:])]
                print('| ' + ' | '.join(map(str, [Path(key).stem, version, *parts, round(run['goMs'])])) + ' |')
            same &= not paired(old[key], new[key]).startswith('UNVERIFIED')
        a, b = [median(r[key]['goMs'] for key in second) for r in (old, new)]
        status = ('PASS' if b <= 1.2 * a else 'FAIL') if same else 'UNVERIFIED'
        print(f'\n同時段四圈導航至 GO 中位 {a:.1f} → {b:.1f} ms（{100*(b/a-1):+.1f}%）。{status}。')
    modes = [key for key in sorted(set(old) | set(new)) if key.startswith('mode-laps/')]
    if modes:
        print('\n## 完賽前後\n')
        print('比較 FINISHED 狀態出現前最後一秒（包括跨越邊界嘅幀）及之後至少 1.6 秒。'
              '上載數係終點前最後一秒內嘅 WebGL 貼圖呼叫概數。唔單憑次數判斷幀間隔原因。\n')
        print('| 模式 | 版本 | 前一秒最長 ms | 之後最長 ms | 上載數 | 門檻 |')
        print('|---|---|---:|---:|---:|---|')
        for key in modes:
            for source, version in [(old, old_label), (new, new_label)]:
                if key not in source:
                    continue
                run = source[key]
                # Upload times start at monitor setup. The first rAF records
                # quality but doesn't contribute its own interval to dt.
                end = run['scales'][0][0] + sum(run['dt'])
                before = []
                for dt in reversed(run['dt']):
                    before.append(dt)
                    if sum(before) >= 1000:
                        break
                after = run.get('after', [])
                uploads = sum(x >= end - 1000 for k in ('texImage2D','texSubImage2D') for x in run['trace'][k])
                verdict = 'PASS' if max(before + after) <= 50 else 'FAIL'
                if sum(after) < 1600:
                    verdict = 'UNVERIFIED'
                post = f'{max(after):.1f}' if after else '—'
                print(f'| {Path(key).stem} | {version} | {max(before):.1f} | {post} | {uploads} | {verdict} |')
    print('\n## 輸入回饋及進程取樣')

    for r in roots:
        file = r / 'input-metal' / 'input.json'
        if not file.is_file():
            continue
        d = read(file)
        values = [a['elapsed'] for a in d['press']]
        released = all(d['released'][k] == 0 for k in ('steer', 'brake', 'throttle'))
        ok = len(values) == 10 and released and median(values) <= 35
        print(f"\nChromium {d['browser']} {r.name}　{len(values)}/10 次觸控按鈕反應。中位 {median(values):.2f} ms，"
              f"最慢 {max(values):.2f} ms。放手歸零 {released}。{'PASS' if ok else 'FAIL'}。")
        for name in ('renderer', 'GPU'):
            def total(stage, key):
                return sum(p[key] for p in d[stage] if p['type'] == name)
            before, after = [total(t, 'rssKiB') / 1024 for t in ('before', 'after')]
            cpu = total('after', 'secs') - total('before', 'secs')
            print(f"- {name} 進程合計 RSS {before:.1f} → {after:.1f} MiB，{d['elapsedMs']} ms 內 CPU 時間差 {cpu:.2f} s。")
    print('\n觸控至按鈕像素亮起係瀏覽器代理量度。GPU 進程 CPU 時間唔代表 GPU 使用率。實機發熱、記憶體及觸控延遲 UNVERIFIED。')


if __name__ == '__main__':
    ap = argparse.ArgumentParser()
    ap.add_argument('evidence', type=Path)
    ap.add_argument('original')
    ap.add_argument('revision')
    options = ap.parse_args()
    print_table(options.evidence, options.original, options.revision)
