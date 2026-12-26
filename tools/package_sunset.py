#!/usr/bin/env python3
"""Seal paired game captures and a continuous replay alongside an unchanged game."""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
from tempfile import TemporaryDirectory
from urllib.parse import parse_qs

from build_comparison import read, require
from package_comparison import inventory


# These are the six public views. The rest of the run, raw telemetry, local
# paths, reference research, screenshots of other products and QA logs stay private.
VIEWS = (
    ('summit', '山道斜陽', '路旁嘅樹蔭落到路面，望遠啲可以見到有層次嘅山脊。'),
    ('backroad', '山城遠景', '順住電線行，留意樹同遠處樓群之間嘅距離。'),
    ('straight', '晴天山路', '同一段路轉返日光，睇清護坡、路邊同陰影入面嘅白線。'),
    ('downtown', '城中黃昏', '兩旁店舖分開咗招牌、櫥窗同室內燈。低角度陽光由樓隙之間照入街。'),
    ('showcase', '雨夜街景', '轉到側後方睇車窗、店舖同濕路反光，雨夜冇疊加日照。'),
    ('gridSaloon', '街車近鏡', '兩次都用車頭視角。右邊架車換咗車身、輪圈同燈組。'),
)


def verify(folder):
    manifest = read(folder / 'BUILD_MANIFEST.json')
    items, sums, sha = inventory(folder)
    require(manifest['export_mode'] == 'release' and manifest['build_sha256'] == sha
            and items == manifest['files'] and sums == (folder / 'SHA256SUMS').read_bytes()
            and sum(x['bytes'] for x in items) == manifest['total_bytes'], 'unverified web build')
    return manifest


def replace_once(text, old, new):
    require(text.count(old) == 1, 'unexpected template structure')
    return text.replace(old, new)


def promote(source, stage):
    require(source.is_file() and not source.is_symlink() and source.suffix in ('.jpg', '.mp4'), 'media type')
    digest = hashlib.sha256(source.read_bytes()).hexdigest()
    name = 'sunset/' + digest[:20] + source.suffix
    require(not (stage / name).exists(), 'duplicate public media')
    shutil.copyfile(source, stage / name)
    return name


def media_info(path, height=390):
    cmd = ['ffprobe', '-v', 'error', '-show_entries',
           'stream=codec_type,codec_name,width,height:format=duration', '-of', 'json', str(path)]
    data = json.loads(subprocess.check_output(cmd))
    require(len(data['streams']) == 1, 'only a silent game frame or video allowed')
    s = data['streams'][0]
    require(s['codec_type'] == 'video' and s['width'] == 844 and s['height'] == height, 'unexpected capture size')
    return s['codec_name'], float(data.get('format', {}).get('duration', 0))


def view(name, title, note, evidence, captures, builds, stage):
    grid = name.startswith('grid')
    baseline = 'base-extra' if grid or name in ('backroad', 'showcase') else 'base'
    folders = [evidence / baseline, captures]
    before, after = records = [read(f / (name + '.json')) for f in folders]
    for d, m in zip(records, builds):
        require(not d['errors'] and d['build'] == m['built_utc'] and d['hash'] == m['build_sha256'],
                name + ' capture not from the selected export')
        require(d['kmh'] == 0 and d['car'] == 'gt' and d['ms'] >= (650 if grid else 5500),
                name + ' capture not settled')
    for k in ('track', 'query', 'quality', 'pos', 'progress', 'captureMinMs'):
        require(before[k] == after[k], name + ' different ' + k)
    for k in ('rain', 'sheltered'):
        require(before['weather'][k] == after['weather'][k], name + ' different weather')
    cameras = [dict(d['camera']) for d in records]
    fov = [c.pop('fov') for c in cameras]
    require(cameras[0] == cameras[1] and abs(fov[0] - fov[1]) <= (0.10 if grid else 0.002), name + ' camera mismatch')
    # Keep the clock aligned during a wipe, even if both players are stationary.
    require(abs(before['ms'] - after['ms']) <= 60, name + ' capture time mismatch')
    if grid:
        require(cameras[0]['hood'] and all(x['traffic']['on'] for x in records),
                name + ' moving car mismatch')
    q = parse_qs(after['query'])
    track = after['track']
    require(re.fullmatch(r'TRK-\d{2}', track) and q['track'] == [track] and q['s'][0].isdigit(), 'invalid track')
    files = []
    for folder in folders:
        p = folder / (name + '.jpg')
        require(media_info(p)[0] == 'mjpeg', 'JPEG expected')
        files.append(promote(p, stage))
    return dict(id=name, title=title, text=note, track=track, metres=int(q['s'][0]), files=files,
                ms=[d['ms'] for d in records], fov=[round(f, 4) for f in fov])


def retain_archive(directory, legacy, stage, prefix):
    selected = [f['path'] for f in legacy['files'] if f['path'].startswith('views/') or f['path'] == 'compare.jpg']
    require('compare.jpg' in selected and 'drive.html' in [x['path'] for x in legacy['files']], 'R10 archive missing')
    (stage / 'views').mkdir()
    for name in selected:
        require(name == 'compare.jpg' or re.fullmatch(r'views/[a-f0-9]{20}\.(jpg|mp4)', name), 'unexpected archive asset')
        shutil.copyfile(directory / name, stage / name)
    for page in ('compare.html', 'drive.html'):
        text = (directory / page).read_text(encoding='utf-8')
        text, count = re.subn(r'g_[0-9a-f]+_\d+(?=\.(apple-touch-icon|icon)\.png)', prefix, text)
        require(count == 2, 'unexpected R10 icons')
        text = replace_once(text, '<title>Touge Run', '<title>Touge Run　R10')
        if page == 'compare.html':
            text = replace_once(text, '<span class="brand">TOUGE RUN</span>',
                                '<a class="brand" href="sunset.html">R10 實錄 · 睇新版 ↗</a>')
            # The old gallery hides its header on landscape phones. Keep the
            # historical version visible on the image and on exported sheets.
            text = replace_once(text, '<figcaption>升級後</figcaption>', '<figcaption>R10 升級後</figcaption>')
            text = replace_once(text, '<div class="brand">TOUGE RUN</div>',
                                '<div class="brand">TOUGE RUN　/　R10</div>')
            text = replace_once(text, '<p id="hashes"></p>',
                                '<p id="hashes"></p><a href="sunset.html" style="display:inline-block;'
                                'line-height:44px;color:var(--amber)">睇 R11 山道同車流 ↗</a>')
            text = replace_once(text, "location.protocol === 'file:' ? 'http://127.0.0.1:51445/' : './'", "'./'")
        else:
            text = replace_once(text, '<a class="brand" href="./">TOUGE RUN</a>',
                                '<a class="brand" href="sunset.html">R10 實錄 · 睇新版 ↗</a>')
            text = replace_once(text, '<span>行駛實錄</span>', '<span>R10 行駛實錄</span>')
        (stage / page).write_text(text, encoding='utf-8')
    return len(selected) + 2


def replay(folder, current, start, duration, stage):
    raw = folder / 'run-traffic.webm'
    log = read(folder / 'run-run.json')
    frames = log['frames']
    require(not log['errors'] and len(frames) >= 5 and all(
        x['build'] == current['built_utc'] and x['car'] == 'gt' and x['track'] == 'TRK-01'
        and x['weather']['time'] == 'dusk' and x['traffic']['on'] for x in frames), 'wrong replay build')
    end = frames[-1]
    require(end['phase'] == 'FINISHED' and end['traffic']['best'] >= 2, 'no verified close-pass chain')
    codec, length = media_info(raw)
    require(codec in ('vp8', 'vp9') and 0 <= start < 32 and 12 <= duration <= 40 and start + duration < length,
            'invalid replay interval')
    # No rescaling, overlays, frame interpolation, speed change or synthetic soundtrack.
    with TemporaryDirectory() as tmp:
        movie = Path(tmp) / 'run.mp4'
        subprocess.run(['ffmpeg', '-nostdin', '-loglevel', 'error', '-ss', str(start), '-i', str(raw),
                        '-t', str(duration), '-map', '0:v:0', '-an', '-fps_mode', 'passthrough', '-c:v', 'libx264',
                        '-threads', '3', '-crf', '23', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', str(movie)], check=True)
        converted, runtime = media_info(movie)
        require(converted == 'h264' and abs(duration - runtime) < 0.15 and movie.stat().st_size <= 8 * 1024 ** 2,
                'invalid phone film or stream larger than 8 MiB')
        return dict(source=promote(movie, stage), seconds=round(runtime, 2))


def paired_motion(args, builds, stage):
    """Stack two real, matched, 25 fps takes. Retain the in-game clocks for inspection."""
    cue = read(args.evidence / 'recipe/alignment.json')
    folders = [args.evidence / 'base-drive', args.captures / 'drive']
    require(cue['sample_frames'] == [0, 60, 120, 180, 240] and len(cue['sources']) == 2,
            'five clock observations per take required')
    runs = [read(folder / 'sunset.json') for folder in folders]
    require(runs[0]['query'] == runs[1]['query'] and parse_qs(runs[0]['query']) == dict(
        lang=['zh'], track=['TRK-01'], car=['gt'], time=['dusk'], weather=['clear'], s=['22'],
        ghost=['0'], auto=['1']), 'paired drive mismatch')
    inputs = []
    for folder, build, run, take in zip(folders, builds, runs, cue['sources']):
        raw = folder / 'sunset.webm'
        require(not run['errors'] and [s['mark'] for s in run['samples']] == [2000, 5100, 7200, 10200]
                and all(s['build'] == build['built_utc'] and s['car'] == 'gt'
                        and s['quality'] == runs[0]['samples'][0]['quality']
                        and not s['camera']['hood'] for s in run['samples']), 'wrong drive capture')
        require(hashlib.sha256(raw.read_bytes()).hexdigest() == take['sha256'], 'alignment from another take')
        codec, length = media_info(raw)
        start = take['start_frame'] / 25
        require(codec in ('vp8', 'vp9') and 0 <= start <= length - 10, 'invalid drive interval')
        require(len(take['hud_ms']) == 5 and all(
            abs(t - 40 * f - 500) <= 100 for f, t in zip(cue['sample_frames'], take['hud_ms'])),
            'unexpected game clock')
        inputs += ['-ss', str(start), '-i', str(raw)]
    a, b = cue['sources']
    require(max(abs(x - y) for x, y in zip(a['hud_ms'], b['hud_ms'])) <= 40, 'takes more than a frame apart')
    with TemporaryDirectory() as tmp:
        clip = Path(tmp) / 'paired.mp4'
        subprocess.run(['ffmpeg', '-nostdin', '-loglevel', 'error', *inputs,
                        '-filter_complex', '[0:v][1:v]vstack=inputs=2:shortest=1[v]', '-map', '[v]',
                        '-frames:v', '250', '-an', '-fps_mode', 'passthrough', '-c:v', 'libx264',
                        '-threads', '3', '-crf', '23', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', str(clip)],
                       check=True)
        codec, seconds = media_info(clip, 780)
        stats = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-show_entries',
                           'stream=nb_frames,avg_frame_rate', '-of', 'json', str(clip)]))['streams'][0]
        require(codec == 'h264' and seconds == 10 and stats['nb_frames'] == '250'
                and stats['avg_frame_rate'] == '25/1' and clip.stat().st_size <= 5 * 1024 ** 2,
                'expected a 10-second 25 fps paired drive')
        return promote(clip, stage)


def package(args):
    old, current = verify(args.previous), verify(args.game)
    require(old['build_sha256'] == 'cbc0c86e9b9c11d0e3466b0ca4b7195aa539a6801ed158473847e231c5e1cca7', 'unexpected R10 predecessor')
    require(not args.output.exists() and args.output.parent.is_dir(), 'new destination required')
    with TemporaryDirectory(dir=args.output.parent) as tmp:
        stage = Path(tmp) / 'web'
        shutil.copytree(args.game, stage)
        prefix = next(x['path'].split('.')[0] for x in current['files'] if x['path'].endswith('.wasm'))
        archive_count = retain_archive(args.previous, old, stage, prefix)
        (stage / 'sunset').mkdir()
        rows = [view(*row, args.evidence, args.captures, (old, current), stage) for row in VIEWS]
        movie = replay(args.recording, current, args.start, args.duration, stage)
        motion = paired_motion(args, (old, current), stage)
        data = dict(views=rows, film=movie, before=old['build_sha256'], after=current['build_sha256'])
        html = (Path(__file__).resolve().parent.parent / 'web/sunset.template.html').read_text(encoding='utf-8')
        html = replace_once(html, '__CAPTURES__', json.dumps(data, ensure_ascii=False, separators=(',', ':')))
        html = replace_once(html, '__ICON__', prefix + '.apple-touch-icon.png')
        html = replace_once(html, '__DRIVE__', motion)
        html = replace_once(html, '__FIRST__', rows[0]['files'][1])
        (stage / 'sunset.html').write_text(html, encoding='utf-8')
        files, sums, digest = inventory(stage)
        require(len(files) == len(current['files']) + archive_count + len(rows) * 2 + 3
                and all(f in files for f in current['files']), 'game export changed during packaging')
        current.update(game_sha256=current['build_sha256'], build_sha256=digest,
                       archive_sha256=old['build_sha256'], files=files, total_bytes=sum(x['bytes'] for x in files))
        (stage / 'BUILD_MANIFEST.json').write_text(json.dumps(current, indent=2) + '\n', encoding='utf-8')
        (stage / 'SHA256SUMS').write_bytes(sums)
        verify(stage)
        stage.rename(args.output)
        print('Verified release', digest, 'with', len(rows), 'pairs and', len(files), 'files')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ('previous', 'game', 'evidence', 'captures', 'recording', 'output'):
        parser.add_argument('--' + arg, type=Path, required=True)
    parser.add_argument('--start', required=True, type=float)
    parser.add_argument('--duration', default=27.6, type=float)
    package(parser.parse_args())
