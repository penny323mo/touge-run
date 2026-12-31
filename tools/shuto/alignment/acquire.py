"""Re-extract the small open-data inputs for the C1 horizontal alignment.

Use a dedicated external work directory. Reacquisition is optional. The pinned
CSVs are sufficient to regenerate every output without a network connection.
"""
import argparse
import csv
import gzip
import hashlib
import io
import json
import math
from pathlib import Path
import zipfile
import zlib
from xml.etree import ElementTree as ET

import mapbox_vector_tile
import numpy as np
from pmtiles.reader import Reader
import pyproj
import requests
import shapely as sh
from shapely.geometry import shape

import plateau

NATIONAL = 'https://nlftp.mlit.go.jp/ksj/gml/data/N06/N06-25/N06-25_GML.zip'
N06_HASH = '742c8785dfb2f900f167972abe00d5c36103365c0f9fb11dc8a883aa358ac23e'
TILES = 'https://cyberjapandata.gsi.go.jp/xyz/optimal_bvmap-v1/'
ARCHIVE = TILES + 'optimal_bvmap-v1.pmtiles'
C1 = '首都高速都心環状線'
PROJECT = pyproj.Transformer.from_crs(6668, 6677, always_xy=True).transform
MERCATOR = pyproj.Transformer.from_crs(6677, 3857, always_xy=True).transform
HASH = lambda data: hashlib.sha256(data).hexdigest()


def write_csv(path, columns, rows):
    with path.open('w', newline='', encoding='utf-8') as out:
        csv.writer(out, lineterminator='\n').writerows([columns, *rows])


def national(output):
    """Current 2025 features only. Exclude the separate 1-lane connecting link."""
    response = requests.get(NATIONAL, timeout=60)
    response.raise_for_status()
    if HASH(response.content) != N06_HASH:
        raise ValueError('N06 archive changed. Review the source edition before using it.')
    with zipfile.ZipFile(io.BytesIO(response.content)) as archive:
        def read(name):
            data = archive.read(f'N06-25_GML/UTF-8/N06-25_{name}.geojson')
            for item in json.loads(data.decode('utf-8-sig'))['features']:
                xy = sh.get_coordinates(shape(item['geometry']))
                yield item['properties'], np.column_stack(PROJECT(*xy.T))

        roads = [(p['N06_004'], xy) for p, xy in read('HighwaySection')
                 if p['N06_007'] == C1 and p['N06_010'] > 1 and p['N06_003'] == 9999]
        if [key for key, _ in roads] != [f'EA02_17100{i}' for i in range(1, 10)]:
            raise ValueError('Expected the nine connected C1 sections')
        if any(not np.array_equal(xy[0], roads[i-1][1][-1]) for i, (_, xy) in enumerate(roads)):
            raise ValueError('N06 section endpoints do not form a closed path')
        rows = [(key, *p) for key, xy in roads for p in xy[:-1]]
        rows.append((roads[-1][0], *roads[-1][1][-1]))
        line = sh.LineString([row[1:] for row in rows])
        if not line.is_ring or sh.is_ccw(line):
            raise ValueError('Invalid C1 orientation')
        write_csv(output / 'national.csv', ['section', 'e', 'n'], rows)
        points = [(p['N06_015'], p['N06_018'], *xy[0]) for p, xy in read('Joint')
                  if p['N06_014'] == 9999 and sh.Point(xy[0]).distance(line) < 100]
        write_csv(output / 'nodes.csv', ['node', 'name', 'e', 'n'], points)
    return line


class RangeReader:
    """Small PMTiles byte ranges only. A server ignoring Range must not send 16 GB."""
    def __init__(self):
        self.cache = {}
        self.etag = None

    def __call__(self, start, length):
        if (start, length) not in self.cache:
            if not 0 < length <= 2_000_000:
                raise ValueError('Unexpected PMTiles read size')
            ends = f'{start}-{start+length-1}'
            headers = {'Range': f'bytes={ends}', 'Accept-Encoding': 'identity'}
            with requests.get(ARCHIVE, headers=headers, stream=True, timeout=60) as r:
                r.raise_for_status()
                tag = r.headers.get('ETag')
                if r.status_code != 206 or not r.headers.get('Content-Range', '').startswith(f'bytes {ends}/'):
                    raise ValueError(f'Range was not honoured: {ends}')
                if not tag or (self.etag and tag != self.etag):
                    raise ValueError('The PMTiles archive changed during extraction')
                self.etag = tag
                body = r.content
                if len(body) != length:
                    raise ValueError('Incomplete range')
            self.cache[start, length] = body
        return self.cache[start, length]


def road_segments(body, x, y):
    layer = mapbox_vector_tile.decode(body, default_options={'y_coord_down': True})['RdCL']
    if layer['extent'] != 4096:
        raise ValueError('Unexpected RdCL extent')
    for item in layer['features']:
        p = item['properties']
        if not (p.get('vt_rdctg') == '高速自動車国道等'
                or p.get('vt_tollsect') == '有料' or p.get('vt_motorway') == 1):
            continue
        for geom in sh.get_parts(shape(item['geometry'])):
            if geom.geom_type != 'LineString':
                continue
            points = np.rint(geom.coords).astype(int) + [4096*x, 4096*y]
            # Each tile has a buffer. Own only edges whose midpoint is in this tile.
            for a, b in zip(points, points[1:]):
                mid = (a + b) * .5 - [4096*x, 4096*y]
                if np.array_equal(a, b) or not np.all((mid >= 0) & (mid < 4096)):
                    continue
                rank = p['vt_rnkwidth'].split('m')[0]
                yield (*a, *b, p['vt_code'], p['vt_lvorder'], rank)


def network(ring, cache, output, latest):
    reader = Reader(RangeReader()) if latest else None
    tile_m = math.tau * 6378137 / 65536
    merc = np.column_stack(MERCATOR(*sh.get_coordinates(ring).T))
    grid = sh.LineString(merc / [tile_m, -tile_m] + 32768)
    x0, y0, x1, y1 = map(int, grid.bounds)
    folder = cache / ('latest/gsi' if latest else 'gsi')
    folder.mkdir(parents=True, exist_ok=True)
    hashes, edges = {}, []
    for x in range(x0-1, x1+2):
        for y in range(y0-1, y1+2):
            if sh.box(x, y, x+1, y+1).distance(grid) >= .26:
                continue
            file = folder / f'{x}_{y}.pbf'
            if not file.is_file():
                if latest:
                    body = reader.get(16, x, y)
                else:
                    r = requests.get(f'{TILES}16/{x}/{y}.pbf', timeout=40)
                    r.raise_for_status()
                    body = r.content
                file.write_bytes(body)
            body = file.read_bytes()
            if body.startswith(b'\x1f\x8b'):
                body = gzip.decompress(body)
            hashes[f'16/{x}/{y}'] = HASH(body)
            edges.extend(road_segments(body, x, y))
    name = 'check_2026.csv' if latest else 'network.csv'
    write_csv(output / name, ['ax', 'ay', 'bx', 'by', 'code', 'level', 'min_width_m'], edges)
    return hashes


def mesh_bounds(mesh):
    lon = 100 + int(mesh[2:4]) + int(mesh[5])/8 + int(mesh[7])/80
    lat = int(mesh[:2])/1.5 + int(mesh[4])/12 + int(mesh[6])/120
    return sh.box(*PROJECT(lon, lat), *PROJECT(lon+1/80, lat+1/120))


def surfaces(body):
    """Read only LOD2 road faces. Elevations in this layer are not deck heights."""
    for _, item in ET.iterparse(io.BytesIO(body), events=('end',)):
        if not item.tag.endswith('}Road'):
            continue
        if item.findtext('{*}name') == C1:
            section = item.findtext('.//{*}sectionType', default='-')
            for area in item.iter():
                if not area.tag.endswith(('}TrafficArea', '}AuxiliaryTrafficArea')):
                    continue
                code = area.findtext('{*}function')
                for poly in area.findall('{*}lod2MultiSurface//{*}Polygon'):
                    rings = []
                    for coords in poly.iterfind('.//{*}posList'):
                        lat, lon, _ = np.fromstring(coords.text, sep=' ').reshape(-1, 3).T
                        rings.append(np.column_stack(PROJECT(lon, lat)))
                    face = sh.Polygon(rings[0], rings[1:])
                    yield sh.to_wkt(face, rounding_precision=4), (section, code)
        item.clear()


def pavement(ring, cache, output):
    jobs = []
    for ward in plateau.URL:
        for name, info in plateau.entries(ward, cache / 'catalog').items():
            if '/tran/' not in name or not name.endswith('.gml'):
                continue
            mesh = Path(name).name[:8]
            if mesh_bounds(mesh).distance(ring) <= 190:
                jobs.append((ward, info))
    if len(jobs) != 34:
        raise ValueError('Unexpected Tokyo mesh selection')
    members, faces = {}, {}
    for ward, member in sorted(jobs, key=lambda job: (job[0], job[1].filename)):
        key = ward + '_' + Path(member.filename).name
        file = cache / 'citygml' / key
        body = file.read_bytes() if file.exists() else plateau.fetch(ward, member)
        if zlib.crc32(body) != member.CRC or len(body) != member.file_size:
            raise ValueError(f'Damaged CityGML member {key}')
        members[key] = f'{member.CRC:08x}'
        for wkt, tags in surfaces(body):
            faces[wkt] = (*tags, key[:14])
    rows = [(*tags, wkt) for wkt, tags in faces.items()]
    write_csv(output / 'pavements.csv', ['section', 'function', 'ward_mesh', 'wkt'], rows)
    return members


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('cache', type=Path, help='External archive index and tile cache')
    cli.add_argument('output', type=Path, help='Empty review directory on external storage')
    args = cli.parse_args()
    args.output.mkdir(parents=True, exist_ok=False)
    line = national(args.output)
    index = {
        'N06': {'url': NATIONAL, 'sha256': N06_HASH},
        'GSI_2023': {'url': TILES+'16/{x}/{y}.pbf', 'pbf_sha256': network(line, args.cache, args.output, False)},
        'GSI_2026': {'url': ARCHIVE, 'pbf_sha256': network(line, args.cache, args.output, True)},
        'PLATEAU': {'url': plateau.URL, 'crc32': pavement(line, args.cache, args.output)}
    }
    for v in index.values():
        print(v['url'])
    path = args.output / 'sources.json'
    path.write_text(json.dumps(index, indent=2, sort_keys=True) + '\n', encoding='utf-8')
    print('Verify the source hashes and CSVs against the pinned data directory.')


if __name__ == '__main__':
    main()
