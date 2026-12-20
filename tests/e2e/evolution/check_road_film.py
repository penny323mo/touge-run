"""Verify a delivered mobile film against its still gallery and original takes."""
from argparse import ArgumentParser
from hashlib import sha256
import json
import re
from pathlib import Path
import shutil
import sys
from tempfile import TemporaryDirectory

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / 'tools'))
from package_road_film import CARS, inspect, inventory, read, require, sha, verify


def check(gallery, original, reel, delivered):
    previous, original_data, chapters = verify(gallery, original, reel)
    public = read(delivered / 'BUILD_MANIFEST.json')
    before = {f['path']: f for f in previous['files']}
    files, sums, digest = inventory(delivered)
    require(public['game_sha256'] == previous['game_sha256']
            and public['gallery_sha256'] == previous['build_sha256']
            and public['files'] == files and public['build_sha256'] == digest
            and (delivered / 'SHA256SUMS').read_bytes() == sums
            and public['total_bytes'] == sum(f['bytes'] for f in files), 'wrong package')
    after = {f['path']: f for f in files}
    require(set(before) <= set(after)
            and [k for k in before if before[k] != after[k]] == ['compare.html'], 'game content changed')
    player = (delivered / 'drive.html').read_text()
    details = json.loads(player.split('const source = ', 1)[1].splitlines()[0])
    added = set(after) - set(before)
    expected = {'drive.html', details['src'], *(c['poster'] for c in details['cars'])}
    require(len(added) == len(CARS) + 2 and expected == added, 'unexpected public file')
    for name in added - {'drive.html'}:
        require(name == 'views/' + after[name]['sha256'][:20] + Path(name).suffix,
                'non-canonical media name')
    require(len(details['cars']) == len(CARS) and details['seconds'] == 4.4, 'chapter count')
    for chapter, player_car in zip(chapters, details['cars']):
        expected_car = dict(chapter, poster=player_car['poster'])
        require(player_car == expected_car and player_car['poster'].endswith('.jpg'), 'wrong car')
    media = delivered / details['src']
    require(media.suffix == '.mp4' and media.stat().st_size == details['bytes'] <= 10 * 2**20,
            'unexpected movie')
    require(inspect(media) == inspect(reel, original=True), 'audio mismatch')
    clean = (delivered / 'compare.html').read_text()
    links = re.findall(r'<link rel="(?:icon|apple-touch-icon)" href="([^"]+)">', clean)
    require(len(set(links)) == 2 and all(name in before for name in links), 'missing game icons')
    icons = '\n' + ''.join(f'<link rel="{rel}" href="{name}">\n' for rel, name in
                            zip(('icon', 'apple-touch-icon'), links))
    require(icons in player and icons in clean, 'different player icons')
    clean = clean.replace(icons, '', 1)
    for item in ['<a id="watch" style="color:var(--amber);font-size:14px;line-height:44px" href="drive.html">▶ 行駛實錄</a>',
                 "\n byId('watch').hidden=group!=='fleet'\n byId('watch').parentNode.style.alignItems='center'\n byId('watch').href='drive.html?view='+(row.angle===139?'front':'side')+'#'+row.car"]:
        require(clean.count(item) == 1, 'missing player link')
        clean = clean.replace(item, '')
    # Only the presentation may change. Compare the exact serialized evidence as well
    # as the whole delivered page against an independent substitution of the template.
    source = (gallery / 'compare.html').read_text().split('const data = ', 1)[1].splitlines()[0]
    template = (Path(__file__).resolve().parents[3] / 'web' / 'compare.template.html').read_text()
    require(json.loads(source) == original_data and template.count('__CAPTURES__') == 1
            and clean == template.replace('__CAPTURES__', source), 'unexpected gallery changes')
    print('Unchanged game and photographs', len(before) - 1, 'files, new media', len(added),
          'files. Candidate', digest)
    # Corrupt an isolated receipt. Never change the gallery or the source movie.
    with TemporaryDirectory(prefix='film-check-') as tmp:
        recording = Path(tmp) / 'test.mp4'
        info = recording.with_suffix('.json')
        shutil.copyfile(reel, recording)
        base = read(reel.with_suffix('.json'))
        for fault, expected_error in [
            ('private', 'not the approved public film'), ('digest', 'not the approved public film'),
            ('stale', 'different build'), ('car', 'unexpected chapters'),
            ('gap', 'gapped recording'), ('mix', 'not the approved public film'),
        ]:
            receipt = json.loads(json.dumps(base))
            if fault == 'private':
                receipt['top'] = 'trial'
            elif fault == 'digest':
                receipt['sha256'] = sha256(b'wrong file').hexdigest()
            elif fault == 'stale':
                receipt['cuts'][0]['after']['build'] = previous['game_sha256']
            elif fault == 'car':
                receipt['cuts'][3]['car'] = 'coupe'
            elif fault == 'gap':
                receipt['cuts'][2]['before']['peak'] = 101
            else:
                receipt['stereo'] = 'baseline'
            info.write_text(json.dumps(receipt))
            try:
                verify(gallery, original, recording)
            except ValueError as error:
                require(expected_error in str(error), str(error))
                print('Rejected', fault, '-', error)
            else:
                raise ValueError('accepted ' + fault)
        require(sha(recording) == sha(reel), 'original movie not preserved')


if __name__ == '__main__':
    parser = ArgumentParser(description=__doc__)
    for arg in ['gallery', 'original', 'reel', 'delivered']:
        parser.add_argument(arg, type=Path)
    opts = parser.parse_args()
    check(opts.gallery, opts.original, opts.reel, opts.delivered)
