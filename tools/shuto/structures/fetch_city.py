"""Fetch and check only the public layers used by the off-line C1 city build."""
import argparse
import csv
import gzip
import hashlib
import json
import math
import sys
import time
import zlib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
import pyproj
import requests
import shapely as sh

SHUTO = Path(__file__).resolve().parents[1]
sys.path.append(str(SHUTO/'alignment'))
import plateau

Z = 16
MERCATOR_SIZE = math.tau * 6378137
PROJECT = pyproj.Transformer.from_crs(6677, 3857, always_xy=True).transform
DEM = 'https://gbank.gsj.jp/seamless/elev2/'
LAYERS = (('tokyo', Z), ('gsidem5a', 14), ('gsidem', 13))
EDITION = SHUTO / 'alignment/data/sources.json'
BRIDGES = SHUTO / 'elevation/data/bridge_hashes.csv'


def sha(data):
    return hashlib.sha256(data).hexdigest()


def dem_tiles(centre):
    road = np.genfromtxt(centre, dtype=float, delimiter=',', names=True)
    xy = np.stack(PROJECT(road['e'], road['n']), axis=1)
    path = sh.LineString(xy / [MERCATOR_SIZE, -MERCATOR_SIZE] * 2**Z + 2**(Z-1))
    a, b, c, d = map(int, path.bounds)
    for x in range(a-1, c+2):
        for y in range(b-1, d+2):
            if sh.box(x, y, x+1, y+1).distance(path) < .90:
                yield x, y


def dem_name(layer, z, x, y):
    prefix = '' if layer == 'tokyo' else f'{layer}_{z}_'
    return f'{prefix}{x}_{y}.webp'


def dem_sources(centre):
    tiles = list(dem_tiles(centre))
    for layer, z in LAYERS:
        factor = 2**(Z-z)
        for x, y in sorted({(i//factor, j//factor) for i, j in tiles}):
            yield layer, z, x, y


def attempt(job):
    for i in range(3):
        try:
            return job()
        except requests.RequestException:
            if i == 2:
                raise
            time.sleep(2**i)


def fetch(centre, root, cache):
    root.mkdir(exist_ok=True, parents=True)
    # The small GSI cache is shared with the alignment acquisition step. A
    # new run can start with an empty cache and keep all new tiles in raw.
    archive = None
    manifest = json.loads(EDITION.read_text())['GSI_2026']
    for name, digest in manifest['pbf_sha256'].items():
        z, x, y = map(int, name.split('/'))
        saved = root/'latest/gsi'/f'{x}_{y}.pbf'
        p = cache/'latest/gsi'/saved.name
        if saved.is_file():
            raw = saved.read_bytes()
        elif p.is_file():
            raw = p.read_bytes()
        else:
            if archive is None:
                from acquire import RangeReader
                from pmtiles.reader import Reader
                archive = Reader(RangeReader())
            raw = attempt(lambda z=z, x=x, y=y, a=archive: a.get(z, x, y))
        data = gzip.decompress(raw) if raw[:2] == b'\x1f\x8b' else raw
        if sha(data) != digest:
            raise ValueError(f'Unexpected GSI edition at {name}')
        if not saved.is_file():
            saved.parent.mkdir(exist_ok=True, parents=True)
            saved.write_bytes(raw)
    known = {r['name']: r['sha256'] for r in csv.DictReader(BRIDGES.open())}
    use = {}
    for ward in plateau.URL:
        index = cache/'catalog'
        if not (index/(ward+'.index')).is_file():
            index = root/'catalog'
        files = plateau.entries(ward, index)
        for name, member in sorted(files.items()):
            leaf = Path(name).name
            if name in ('codelists/LandUseDetailAttribute_orgLandUse.xml',
                        'codelists/Road_function.xml', 'codelists/TrafficArea_function.xml'):
                use.setdefault(leaf, (ward, member))
            if name.startswith(('udx/luse/', 'udx/wtr/')) and name.endswith('.gml'):
                use.setdefault(leaf, (ward, member))
            if ward+'-'+leaf in known and name.startswith('udx/brid/'):
                use[ward+'-'+leaf] = ward, member
    all_data = {}

    def fetch_plateau(item):
        label, (ward, member) = item
        path = root/(ward+'-'+Path(member.filename).name)
        if not path.is_file():
            data = attempt(lambda: plateau.fetch(ward, member))
            path.write_bytes(data)
        else:
            data = path.read_bytes()
        if len(data) != member.file_size or zlib.crc32(data) != member.CRC:
            raise ValueError(f'Corrupt {label}')
        digest = sha(data)
        if label in known and digest != known[label]:
            raise ValueError(f'Unexpected bridge edition {label}')
        print('PLATEAU', path.name, len(data), flush=True)
        return path.name, digest

    def fetch_dem(tile):
        layer, z, x, y = tile
        path = root/dem_name(layer, z, x, y)
        if not path.is_file():
            def single():
                r = requests.get(f'{DEM}{layer}/{z}/{x}/{y}.webp', timeout=30)
                if r.status_code == 404:
                    return None
                r.raise_for_status()
                return r.content
            data = attempt(single)
            if data is None:
                print('No DEM', path.name, flush=True)
                return path.name, None
            if not data.startswith(b'RIFF'):
                raise ValueError('Expected WebP tile')
            path.write_bytes(data)
        return path.name, sha(path.read_bytes())

    with ThreadPoolExecutor(4) as pool:
        small = [entry for entry in use.items() if entry[1][1].file_size < 80000000]
        all_data.update(pool.map(fetch_plateau, small))
        all_data.update(pool.map(fetch_dem, dem_sources(centre)))
    # Bound peak memory on the 400–560 MB parcel tiles.
    for entry in use.items():
        if entry[1][1].file_size >= 80000000:
            label, digest = fetch_plateau(entry)
            all_data[label] = digest
    return dict(sorted(all_data.items()))


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('centre', type=Path)
    cli.add_argument('alignment_cache', type=Path)
    cli.add_argument('raw', type=Path)
    args = cli.parse_args()
    table = fetch(args.centre, args.raw, args.alignment_cache)
    (args.raw/'sources.json').write_text(json.dumps(table, indent=2)+'\n')
    if table != json.loads(Path(__file__).with_name('sources.json').read_text()):
        raise ValueError('City data edition differs from the pinned manifest')
    print('Verified', len(table), 'source records')
