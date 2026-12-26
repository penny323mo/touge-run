#!/usr/bin/env python3
"""Add the reviewed traffic films to a sealed game without exporting QA data."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory

from build_comparison import read, require
from package_comparison import inventory
from package_sunset import replace_once, verify


PREVIOUS = '7aeb6c8db2f92fdb7018dbd659d487df7ff69477cc1b31207720310300fea3da'
SCENES = (
    ('lamps', '04', 'night', 'rain', '雨夜市區', '左邊銀色車嘅尾燈映落濕地。聽住左邊嘅胎聲，過晒車身先會聽到一下短促嘅洩氣聲。'),
    ('wet', '02', 'day', 'rain', '雨中山路', '留意黑色車兩邊後輪。水霧由輪胎散開，車尾嘅紅光亦跟住路面起伏。'),
    ('dusk', '01', 'dusk', 'clear', '日落連超', '第二次貼身超車，相隔 0.46 米。上方兩架車顯示超越方向，左上角保留今場已達標嘅記號。'),
    ('ridge', '09', 'day', 'clear', '高速環道', '右邊嘅車同你並排嗰刻，聽胎聲由近變遠。留多啲空間超車，一樣會計入乾淨連超。'),
)


def digest(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def retain(folder, manifest, stage, prefix):
    selected = [x['path'] for x in manifest['files']
                if x['path'] == 'compare.jpg' or x['path'].startswith(('views/', 'sunset/'))]
    require(len(selected) == 61, 'incomplete R10/R11 archive')
    for name in selected:
        require(name == 'compare.jpg' or re.fullmatch(r'(views|sunset)/[0-9a-f]{20}\.(mp4|jpg)', name),
                'invalid archive path')
        (stage / name).parent.mkdir(exist_ok=True)
        shutil.copyfile(folder / name, stage / name)
    for name in ['compare', 'drive', 'sunset']:
        page = name + '.html'
        html, count = re.subn(r'g_[0-9a-f]+_\d+(?=\.(apple-touch-icon|icon)\.png)',
                              prefix, (folder / page).read_text(encoding='utf-8'))
        require(count == (1 if name == 'sunset' else 2), 'unexpected archived icon')
        if name == 'sunset':
            html = replace_once(html, '<title>Touge Run', '<title>Touge Run　R11')
            html = replace_once(html, '<footer class="footer">',
                                '<a href="pass.html" style="display:inline-flex;align-items:center;'
                                'min-height:46px;color:var(--amber)">聽 R12 車流聲畫對照 ↗</a><footer class="footer">')
        (stage / page).write_text(html, encoding='utf-8')
    return len(selected) + 3


def promote(source, sha, stage):
    require(not source.is_symlink() and source.is_file() and digest(source) == sha, 'wrong media digest')
    name = 'passes/' + sha[:20] + source.suffix
    require(not (stage / name).exists(), 'duplicate capture')
    streams = read_streams(source)
    if source.suffix == '.jpg':
        require(len(streams) == 1 and streams[0]['codec_name'] == 'mjpeg' and
                (streams[0]['width'], streams[0]['height']) == (1688, 780), 'wrong frame size')
    else:
        require([s['codec_name'] for s in streams] == ['h264', 'aac'], 'unexpected streams')
        v, a = streams
        require(v['nb_frames'] == '300' and v['avg_frame_rate'] == '30/1'
                and (v['width'], v['height']) == (1272, 588) and v['pix_fmt'] == 'yuv420p'
                and a['channels'] == 2 and a['sample_rate'] == '48000'
                and abs(float(a['duration']) - 10) < 0.025 and source.stat().st_size <= 6 * 1024 ** 2,
                'expected two five-second stereo captures')
    shutil.copyfile(source, stage / name)
    return name


def read_streams(path):
    return json.loads(subprocess.check_output(
        ['ffprobe', '-loglevel', 'error', '-show_streams', '-of', 'json', str(path)]))['streams']


def thumbnail(source, stage):
    # Derive a rail-sized preview from the verified frame. Keep the comparison full resolution.
    temp = stage.parent / 'preview.jpg'
    subprocess.run(['ffmpeg', '-nostdin', '-loglevel', 'error', '-i', str(source),
                    '-map_metadata', '-1', '-frames:v', '1', '-vf', 'scale=636:294:flags=lanczos',
                    '-threads', '1', '-q:v', '4', '-bitexact', str(temp)], check=True)
    streams = read_streams(temp)
    require(len(streams) == 1 and streams[0]['codec_name'] == 'mjpeg' and
            (streams[0]['width'], streams[0]['height']) == (636, 294)
            and temp.stat().st_size <= 40 * 1024, 'preview outside budget')
    name = 'passes/' + digest(temp)[:20] + '.jpg'
    require(not (stage / name).exists(), 'duplicate preview')
    temp.rename(stage / name)
    return name


def paired(scene, evidence, builds, stage):
    name, track, time, weather, title, note = scene
    folder = evidence / 'final/media'
    data = read(folder / 'recordings.json')[name]
    query = f'?lang=zh&track=TRK-{track}&car=gt&time={time}&weather={weather}&traffic=1'
    require(len(data['takes']) == 2 and data['query'] == query + '&auto=1&ghost=0', 'scene mismatch')
    images, clocks = [], []
    for i, (build, row) in enumerate(zip(builds, data['takes'])):
        version = 'final' if i else ('night-base' if name == 'lamps' else 'base')
        source = evidence / version / 'takes' / name
        require(row['stamp'] == build['built_utc'] and digest(source.with_suffix('.json')) == row['telemetry']
                and digest(source.with_suffix('.webm')) == row['raw'], 'wrong source capture')
        run = read(source.with_suffix('.json'))
        require(run['query'] == data['query'] and run['build']['built_utc'] == build['built_utc']
                and not run['errors'] and run['state'] == 'running', 'wrong build or failed take')
        times = run['samples']
        require(0 <= row['start'] < row['frame'] < row['start'] + 5 < times[-1]['wall'] / 1000,
                'interval outside recording')
        frame = min(times, key=lambda s: abs(s['wall'] - row['frame'] * 1000))
        require(frame['phase'] == 'RUNNING' and frame['traffic']['on'] and frame['weather']['time'] == time
                and frame['weather']['rain'] == (weather == 'rain') and abs(frame['ms'] - row['clock']) < 450,
                'unmatched scene near the selected frame')
        clocks.append(row['clock'])
        images.append(promote(folder / (name + str(i) + '.jpg'), row['image'], stage))
    require(abs(clocks[1] - clocks[0]) <= 40, 'unaligned stills')
    film = promote(folder / (name + '.mp4'), data['film'], stage)
    preview = thumbnail(stage / images[1], stage)
    return dict(id=name, track=track, title=title, note=note, images=images, preview=preview,
                clock=clocks, movie=film, play='./' + query)


def package(args):
    old, game = verify(args.previous), verify(args.game)
    require(old['build_sha256'] == PREVIOUS and 'game_sha256' not in game, 'unexpected base or repackaged game')
    require(not args.output.exists() and args.output.parent.is_dir(), 'use a new output location')
    with TemporaryDirectory(dir=args.output.parent) as tmp:
        stage = Path(tmp) / 'web'
        shutil.copytree(args.game, stage)
        prefix = next(x['path'].split('.')[0] for x in game['files'] if x['path'].endswith('.wasm'))
        archive_count = retain(args.previous, old, stage, prefix)
        (stage / 'passes').mkdir()
        scenes = [paired(scene, args.evidence, (old, game), stage) for scene in SCENES]
        html = (Path(__file__).resolve().parents[1] / 'web/pass.template.html').read_text(encoding='utf-8')
        html = replace_once(html, '__ICON__', prefix + '.apple-touch-icon.png')
        html = replace_once(html, '__SCENES__', json.dumps(scenes, ensure_ascii=False, separators=(',', ':')))
        (stage / 'pass.html').write_text(html, encoding='utf-8')
        files, sums, sha = inventory(stage)
        require(len(files) == len(game['files']) + archive_count + len(scenes) * 4 + 1
                and all(f in files for f in game['files']), 'game files modified')
        game.update(game_sha256=game['build_sha256'], archive_sha256=old['build_sha256'], build_sha256=sha,
                    files=files, total_bytes=sum(f['bytes'] for f in files))
        (stage / 'BUILD_MANIFEST.json').write_text(json.dumps(game, indent=2) + '\n', encoding='utf-8')
        (stage / 'SHA256SUMS').write_bytes(sums)
        verify(stage)
        stage.rename(args.output)
        print('Verified release', sha, 'files', len(files), 'bytes', game['total_bytes'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for key in ('previous', 'game', 'evidence', 'output'):
        parser.add_argument('--' + key, type=Path, required=True)
    package(parser.parse_args())
