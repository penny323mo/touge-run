"""Verify the warm-up fix against all original gameplay cameras.
The evidence includes the two scene ids, raw image digests and matched
camera measurements. Only store extra PNGs if they actually differ.
"""
import argparse
import hashlib
import json
from pathlib import Path


def verify(before, after, original, game, output):
    def find(d):
        return {f.stem for f in d.glob('TRK-17-*.png')}

    def load(d, name, version):
        raw = (d / (name+'.png')).read_bytes()
        meta = json.loads((d / (name+'.json')).read_bytes())
        scene = meta.pop('scene')
        assert scene['commit'] == version and not scene['dirty']
        assert scene['mode'] == 'release' and meta['track'] == 'TRK-17'
        assert meta['msaa'] == 2 and meta['scale'] == 1.0
        assert meta['size'] == '(1584, 732)'
        digest = hashlib.sha256(raw).hexdigest()
        assert meta.pop('hash') == digest
        return dict(scene=scene, settings=meta, sha256=digest)

    assert game != original
    keys = find(before)
    assert len(keys) == 23 and keys == find(after)
    tests = {}
    for key in sorted(keys):
        one = load(before, key, original)
        two = load(after, key, game)
        assert one['settings'] == two['settings'], key
        tests[key] = dict(before=one['sha256'], after=two['sha256'], same_bytes=one['sha256']==two['sha256'])
    with output.open('x') as f:
        json.dump(dict(before=one['scene'], after=two['scene'], results=tests), f, indent=2)
        f.write('\n')
    matches = sum(r['same_bytes'] for r in tests.values())
    print('Identical PNGs:', matches, '/', len(keys))
    assert matches == len(keys)


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('before', type=Path)
    cli.add_argument('after', type=Path)
    cli.add_argument('original')
    cli.add_argument('game')
    cli.add_argument('output', type=Path)
    verify(**vars(cli.parse_args()))
