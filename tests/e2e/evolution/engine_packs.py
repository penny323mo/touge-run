"""Verify the actual exported archive membership, PCM resource bytes and budget."""
import argparse
import hashlib
import json
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[3] / 'tools'))
import split_pck


EXPANSION = ('sprint', 'roadster', 'apex', 'vector', 'kart', 'formula', 'grandprix', 'moto')
CARS = ('muscle', 'hyper', 'liner', 'coupe', 'sedan', 'pod') + EXPANSION
PREFIX = 'game/assets/audio/motors/'


def digest(data):
    return hashlib.sha256(data).hexdigest()


def inspect(web, game, original):
    def manifest(p):
        return {Path(f['path']).name: f for f in json.loads(p.read_text())['files']}

    base = manifest(original)
    current = manifest(web / 'BUILD_MANIFEST.json')
    seen = set()
    files = sorted(web.rglob('*.pck'))
    if not files:
        raise ValueError('no exported packs')
    for pack in files:
        header, entries = split_pck.read(pack)
        motors = [x for x in entries if x['path'].startswith(PREFIX)]
        car = pack.stem.removeprefix('car_')
        if car not in CARS:
            if motors:
                raise ValueError('engine file in ' + pack.name)
            continue
        if len(motors) != 1 or motors[0]['path'] != PREFIX + car + '.res' or car in seen:
            raise ValueError('incorrect engine count or name in ' + pack.name)
        if not any(x['path'] == 'game/assets/models/cars/' + car + '.scn' for x in entries):
            raise ValueError('model missing in ' + pack.name)
        data = motors[0]['data']
        if len(data) > 96 * 1024 or data != (game / motors[0]['path']).read_bytes():
            raise ValueError('engine bytes do not match source')
        n = pack.stat().st_size
        if car in EXPANSION:
            # These packs did not exist in the eight-car release. Allow one
            # 96 KiB note plus PCK headers, directory records and padding.
            model = game / 'game/assets/models/cars' / car
            budget = model.with_suffix('.scn').stat().st_size + model.with_name(car + '_shadow.res').stat().st_size
            budget += 96 * 1024 + 1024
        else:
            budget = base[pack.name]['bytes']
        if n > budget or n != current[pack.name]['bytes'] or digest(pack.read_bytes()) != current[pack.name]['sha256']:
            raise ValueError('bad pack size or hash for ' + pack.name)
        seen.add(car)
        print(car, len(data), n, budget)
    if seen != set(CARS):
        raise ValueError('missing full set of motors')
    print(len(files), 'packs verified including base.', len(seen), 'model+motor pairs, zero unrelated motors.')


if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('web', type=Path)
    parser.add_argument('project', type=Path)
    parser.add_argument('original', type=Path)
    args = parser.parse_args()
    inspect(args.web, args.project, args.original)
