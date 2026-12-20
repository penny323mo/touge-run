"""Read complete laps collected by laps.cjs, without cutting slow frames."""
import argparse
import json
from pathlib import Path

MODES = ('duel', 'traffic', 'chase', 'lead')


def load(path):
    return json.loads(path.read_text())


def window(lap, gate):
    # The first recorded rAF has a quality entry but no dt. Its game clock
    # is stats[0][0]. Anchor subsequent split times to that first observation.
    first = lap['scales'][0][0]
    start = lap['stats'][0][0]
    mid = first + (lap['race']['splits'][gate] - start if gate < 2 else sum(lap['dt']))
    lo, hi = mid - 300, mid + 300
    times = []
    cursor = first
    for frame in lap['dt']:
        if cursor + frame >= lo and cursor <= hi:
            times.append(frame)
        cursor += frame
    # Capture post-flag dt separately. The WebGL trace stops at FINISHED.
    if gate == 2:
        for frame in lap['after']:
            if cursor > hi:
                break
            times.append(frame)
            cursor += frame
    counts = [sum(lo <= t <= hi for t in lap['trace'][key]) for key in ('texImage2D', 'texSubImage2D')]
    return mid, max(times), counts


def compare(source, target, n):
    print('# 首兩個時間閘及結算\n')
    print('WebKit 同車、同路、同畫質。每一行來自完整遊戲，取首個畫面樣本嘅賽鐘同瀏覽器時間做對齊，')
    print('每個實際累計時間前後各 300 ms 內重疊嘅畫面。終點用見到 FINISHED 嘅一幀，延續讀取畫面時間，')
    print('上載數只量至 FINISHED。數目分別係 texImage2D 同 texSubImage2D。唔用時間相近證明因果。')
    print('\n| 模式 | 遊戲 | CP1 上載 | 最慢 ms | CP2 上載 | 最慢 ms | 衝線上載 | 最慢 ms |')
    print('|---|---|---:|---:|---:|---:|---:|---:|')
    issues = []
    for name in MODES:
        controls = []
        counts = []
        for root, attempt in [(source, ''), (target, n)]:
            lap = load(root / 'mode-laps' / (name + attempt + '.json'))
            manifest = load(root / 'BUILD_MANIFEST.json')
            assert lap['build'] == manifest['built_utc']
            assert lap['race']['phase'] == 'FINISHED' and not lap['errors']
            assert len(lap['race']['splits']) == 2 and len(lap['dt']) > 3500
            assert lap['first'] == lap['final'] and len(lap['scales']) == 1
            controls.append([lap[k] for k in ('query', 'engine', 'browser', 'canvas', 'track', 'car', 'first')])
            cells = [name, manifest.get('game_sha256', manifest['build_sha256'])[:8]]
            for i in range(3):
                _, maximum, pair = window(lap, i)
                cells.extend([' + '.join(map(str, pair)), f'{maximum:.1f}'])
                if i == 0:
                    counts.append(sum(pair))
            print('| ' + ' | '.join(cells) + ' |')
        assert controls[0] == controls[1], name
        if counts[1] * 2 > counts[0]:
            issues.append((name, counts))
    print('\nP7 首閘上載減半　' + ('FAIL ' + str(issues) if issues else 'PASS'))
    print('完整幀率、最慢 1%、衝線前一秒及衝線後數據另見全場表。')
    return not issues


if __name__ == '__main__':
    cli = argparse.ArgumentParser()
    cli.add_argument('source', type=Path)
    cli.add_argument('target', type=Path)
    cli.add_argument('--repeat', default='', choices=['', '2', '3', '4'])
    args = cli.parse_args()
    raise SystemExit(0 if compare(args.source, args.target, args.repeat) else 1)
