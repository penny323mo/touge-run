"""Fault-injection checks against a photographed release. Never modify the originals."""
import argparse
import json
from pathlib import Path
import shutil
import sys
import tempfile

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / 'tools'))
from package_comparison import attach, inventory, package


def check(game, approved):
    with tempfile.TemporaryDirectory(prefix='gallery-test-') as temp:
        area = Path(temp)
        source = area / 'raw'
        shutil.copytree(approved, source)
        payload = source / 'comparison.json'
        original = payload.read_text()
        cover = (source / 'cover.sha256').read_text()
        name = json.loads(original)['rows'][0]['files'][0]
        extra = source / 'views' / 'private.jpg'
        shutil.copyfile(source / name, extra)
        (source / 'local-only.txt').write_text('Not part of the game.')
        # A photograph from the wrong game is invalid even if every JPEG matches.
        for case, reason in [('game', 'different game'), ('path', 'unexpected release image path'),
                             ('pair', 'incorrect gallery car link'), ('cover', 'invalid gallery image'),
                             ('digest', 'invalid gallery image'), ('missing', 'missing')]:
            content = json.loads(original)
            row = next(r for r in content['rows'] if r['group'] == 'fleet')
            if case == 'game':
                content['hashes'][1] = '0' * 64
            elif case == 'path':
                row['files'][0] = '../private.jpg'
            elif case == 'pair':
                row['car'] = 'gt'
            elif case == 'cover':
                (source / 'cover.sha256').write_text('0' * 64)
            elif case == 'digest':
                row['sha256'][0] = row['sha256'][0][:20] + '0' * 44
            elif case == 'missing':
                (source / name).unlink()
            payload.write_text(json.dumps(content))
            destination = area / case
            try:
                attach(game, source, destination)
            except ValueError as err:
                assert reason in str(err), err
            except FileNotFoundError:
                assert case == 'missing'
            else:
                raise AssertionError('accepted invalid gallery: ' + case)
            assert not destination.exists(), 'partial release escaped staging'
            print('rejected', case)
            (source / 'cover.sha256').write_text(cover)
            if case == 'missing':
                shutil.copyfile(approved / name, source / name)
        payload.write_text(original)
        good = area / 'good'
        attach(game, source, good)
        files, sums, digest = inventory(good)
        manifest = json.loads((good / 'BUILD_MANIFEST.json').read_text())
        assert files == manifest['files'] and sums == (good / 'SHA256SUMS').read_bytes()
        assert digest == manifest['build_sha256']
        assert manifest['game_sha256'] == json.loads(original)['hashes'][1]
        assert not (good / 'views/private.jpg').exists() and not (good / 'local-only.txt').exists()
        assert len(list((good / 'views').iterdir())) == 38
        try:
            package(source, good)
        except ValueError as err:
            assert 'destination not empty' in str(err)
        else:
            raise AssertionError('allowed overwrite')
        print('verified full release and excluded both unlisted files, overwrite refused')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('game', type=Path)
    parser.add_argument('gallery', type=Path)
    args = parser.parse_args()
    check(args.game, args.gallery)
