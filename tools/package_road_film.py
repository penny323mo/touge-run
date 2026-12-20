#!/usr/bin/env python3
"""Add the public-vs-current race recording to a verified still gallery.

The game itself is never exported again here. Only the comparison page, the
standalone player and its media may differ from the photographed release.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
from urllib.parse import parse_qs

from build_comparison import gallery_html, read, require
from package_comparison import inventory


CARS = ('muscle', 'coupe', 'sedan', 'hyper', 'pod', 'tofu', 'liner')
FPS = 30
FRAMES = 132
SCALE = 'scale=844:784:flags=lanczos,setsar=1'


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def run(*args):
    return subprocess.run(args, check=True, text=True, stdout=subprocess.PIPE,
                          stderr=subprocess.PIPE)


def ffmpeg(*args):
    return run('ffmpeg', '-nostdin', '-hide_banner', '-loglevel', 'error', '-xerror', *args)


def inspect(path, original=False):
    streams = json.loads(run('ffprobe', '-v', 'error', '-show_streams', '-of', 'json',
                             path).stdout)['streams']
    require(len(streams) == 2, 'unexpected media streams')
    video, audio = streams
    expected = (1266, 1176) if original else (844, 784)
    require((video['width'], video['height']) == expected and video['codec_name'] == 'h264'
            and video['pix_fmt'] == 'yuv420p' and video['r_frame_rate'] == f'{FPS}/1'
            and int(video['nb_frames']) == FRAMES * len(CARS), 'unexpected video dimensions or cadence')
    require(audio['codec_name'] == 'aac' and audio['channels'] == 2
            and audio['sample_rate'] == '48000', 'stereo AAC required')
    for stream in streams:
        require(abs(float(stream['duration']) - FRAMES * len(CARS) / FPS) < .001, 'incorrect duration')
    return ffmpeg('-i', path, '-map', '0:a:0', '-c:a', 'copy', '-f', 'hash', '-hash', 'sha256', '-').stdout.strip()


def verify(gallery, baseline, recording):
    require(not recording.is_symlink() and recording.suffix == '.mp4', 'regular film file required')
    manifest = read(gallery / 'BUILD_MANIFEST.json')
    game = manifest.get('game_sha256')
    files, sums, digest = inventory(gallery)
    require(manifest.get('export_mode') == 'release' and manifest['files'] == files
            and digest == manifest['build_sha256'] and sums == (gallery / 'SHA256SUMS').read_bytes()
            and sum(f['bytes'] for f in files) == manifest['total_bytes'], 'gallery contents changed')
    original = read(baseline)['build_sha256']
    html = (gallery / 'compare.html').read_text()
    data = json.loads(html.split('const data = ', 1)[1].splitlines()[0])
    require(data['hashes'] == [original, game] and len(data['rows']) == 2 * len(CARS) + 5, 'stills from other builds')
    game_sums = b''.join(line for line in sums.splitlines(keepends=True)
                         if not line[66:].startswith((b'views/', b'compare.html\n', b'compare.jpg\n')))
    require(hashlib.sha256(game_sums).hexdigest() == game, 'game differs from photographed version')
    report = read(recording.with_suffix('.json'))
    require(report['top'] == 'baseline' and report['bottom'] == report['stereo'] == 'candidate'
            and sha(recording) == report['sha256'], 'not the approved public film')
    require(report['framesPerCar'] == FRAMES and report['lengthPerCarMs'] == 4400
            and [cut['car'] for cut in report['cuts']] == list(CARS), 'unexpected chapters')
    cars = []
    for cut in report['cuts']:
        query = parse_qs(cut['query'], strict_parsing=True)
        car = cut['car']
        require(query['car'] == [car] and query['auto'] == ['1'] and query['ghost'] == ['0'],
                'unexpected recording setup')
        require(cut['before']['build'] == original and cut['after']['build'] == digest,
                'footage from a different build')
        require(max(cut[side]['peak'] for side in ('before', 'after')) <= 100,
                'gapped recording')
        track = query['track'][0]
        require(re.fullmatch(r'TRK-[0-9]{2}', track), 'invalid track')
        title = next(r['title'] for r in data['rows'] if r['id'] == 'fleet-' + car + '-side')
        cars.append(dict(id=car, title=title, track=track,
                         time={'day': '日間', 'dusk': '黃昏', 'night': '夜間'}[query['time'][0]],
                         rain=query['weather'] == ['rain']))
    return manifest, data, cars


def transcode(source, work):
    audio_digest = inspect(source, original=True)
    target = work / 'fleet.mp4'
    # Give the tree-lined sections more bits than the tunnel. Keep a keyframe
    # at each chapter so the phone can play any selected start.
    args = ['-i', source, '-map', '0:v:0', '-map_metadata', '-1', '-map_chapters', '-1',
            '-vf', SCALE, '-c:v', 'libx264', '-threads', '4', '-preset', 'veryslow',
            '-x264-params', 'aq-mode=2:psy-rd=0.35,0:ref=5',
            '-pix_fmt', 'yuv420p', '-b:v', '2510k', '-maxrate', '4600k', '-bufsize', '6900k',
            '-g', str(FRAMES), '-force_key_frames', f'expr:gte(n,n_forced*{FRAMES})',
            '-passlogfile', work / 'motion']
    ffmpeg(*args, '-pass', '1', '-an', '-f', 'null', '-')
    ffmpeg(*args, '-pass', '2', '-map', '0:a:0', '-movflags', '+faststart', '-c:a', 'copy', target)
    size = target.stat().st_size
    require(size <= 10 * 1024 ** 2, 'mobile film exceeds ten MiB')
    require(inspect(target) == audio_digest, 'audio packets changed')
    ffmpeg('-i', target, '-map', '0:v:0', '-map', '0:a:0', '-f', 'null', '-')
    # The master uses milliseconds, the mobile encode a 1/15360 time base.
    # A 0.33 ms rounding mismatch otherwise pairs a frame with its predecessor.
    # Validate every real PTS first, then compare the same frame numbers.
    def timestamps(path):
        values = run('ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries',
                     'packet=pts_time', '-of', 'csv=p=0', path).stdout.splitlines()
        return sorted(map(float, values))
    original, compressed = timestamps(source), timestamps(target)
    require(len(original) == len(compressed) == FRAMES * len(CARS), 'unexpected frame count')
    gap = max(abs(a-b) for a, b in zip(original, compressed))
    require(gap < .001, 'mismatched frame timestamps')
    same_time = f'settb=1/{FPS},setpts=N'
    diagnostic = run('ffmpeg', '-hide_banner', '-nostdin', '-i', source, '-i', target,
                     '-filter_complex', f'[0:v]{same_time},{SCALE}[ref];[1:v]{same_time}[out];[ref][out]ssim',
                     '-an', '-f', 'null', '-')
    match = re.search(r'SSIM .*?All:([0-9.]+)', diagnostic.stderr)
    print('Transcode', size, 'bytes, maximum time error ms', round(gap * 1000, 4),
          'SSIM', match.group(1) if match else 'unavailable', flush=True)
    require(match and float(match.group(1)) >= .94, 'film quality below target')
    ffmpeg('-i', target, '-an', '-vf', "select='eq(mod(n,132),6)'",
           '-fps_mode', 'vfr', '-q:v', '3', '-threads', '1', work / 'poster-%d.jpg')
    print('Mobile film', size, 'bytes, SSIM', match.group(1), 'audio', audio_digest)
    return target


def attach(gallery, baseline, recording, destination):
    require(not destination.exists() and not destination.is_symlink()
            and gallery.resolve() not in destination.resolve().parents, 'use a fresh output directory')
    manifest, data, cars = verify(gallery, baseline, recording)
    # The footage stays bound to the exact release it was recorded on.
    # Render both pages with today's templates and the original, verified captures.
    html = gallery_html(data)
    parent_hash = manifest['build_sha256']
    destination.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix='road-film-', dir=os.environ['TMPDIR']) as scratch:
        work = Path(scratch)
        video = transcode(recording, work)
        stage = work / 'web'
        shutil.copytree(gallery, stage)
        added = {'drive.html'}
        require(not (stage / 'drive.html').exists(), 'existing player')
        def media(file):
            name = 'views/' + sha(file)[:20] + file.suffix
            require(not (stage / name).exists(), 'duplicate media')
            shutil.copyfile(file, stage / name)
            added.add(name)
            return name
        for idx, car in enumerate(cars, start=1):
            car['poster'] = media(work / f'poster-{idx}.jpg')
        payload = dict(cars=cars, src=media(video), bytes=video.stat().st_size,
                       seconds=FRAMES / FPS)
        player = Path(__file__).with_name('road_film.template.html').read_text()
        require(player.count('__FILM__') == 1, 'missing player data slot')
        script = json.dumps(payload, ensure_ascii=False, separators=(',', ':')).replace('<', r'\u003c')
        # Reuse the racing game's icon artwork, including iPhone home screens.
        links = []
        for rel in ('icon', 'apple-touch-icon'):
            names = [f['path'] for f in manifest['files']
                     if re.fullmatch(r'g_[a-f0-9]+_[0-9]+\.' + rel + r'\.png', f['path'])]
            require(len(names) == 1 and f'href="{names[0]}"' in (gallery / 'index.html').read_text(),
                    'ambiguous game icon')
            links.append(f'<link rel="{rel}" href="{names[0]}">')
        icons = '\n'.join(links) + '\n'
        player = player.replace('<title>', icons + '<title>')
        (stage / 'drive.html').write_text(player.replace('__FILM__', script))
        # Preserve file-only comparison builds. Only this sealed edition offers playback.
        anchors = [
            ('<head>', '\n' + icons),
            ('<div class="sources">', '<a id="watch" style="color:var(--amber);font-size:14px;line-height:44px" href="drive.html">▶ 行駛實錄</a>'),
            ("byId('home').href=base", "\n byId('watch').hidden=group!=='fleet'\n byId('watch').parentNode.style.alignItems='center'\n byId('watch').href='drive.html?view='+(row.angle===139?'front':'side')+'#'+row.car"),
        ]
        for anchor, insertion in anchors:
            require(html.count(anchor) == 1, 'comparison template changed')
            html = html.replace(anchor, anchor + insertion)
        (stage / 'compare.html').write_text(html)
        files, sums, digest = inventory(stage)
        old = {f['path']: f for f in manifest['files']}
        require({f['path'] for f in files} == set(old) | added and len(added) == len(CARS) + 2
                and all(f['path'] in added or f['path'] == 'compare.html' or f == old[f['path']]
                        for f in files), 'unexpected release change')
        manifest.update(files=files, total_bytes=sum(f['bytes'] for f in files),
                        build_sha256=digest, gallery_sha256=parent_hash)
        (stage / 'SHA256SUMS').write_bytes(sums)
        (stage / 'BUILD_MANIFEST.json').write_text(json.dumps(manifest, indent=2))
        stage.rename(destination)
    print('Game', manifest['game_sha256'], 'stills', parent_hash, 'with film', digest)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('gallery', type=Path)
    parser.add_argument('baseline', type=Path, help='original BUILD_MANIFEST.json')
    parser.add_argument('recording', type=Path, help='paired MP4 with matching JSON receipt')
    parser.add_argument('destination', type=Path)
    args = parser.parse_args()
    attach(args.gallery, args.baseline, args.recording, args.destination)
