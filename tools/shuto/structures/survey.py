"""Reduce city, map and terrain layers to the C1 corridor. No network access."""
import argparse
import gzip
import json
import math
from collections import Counter
from pathlib import Path
from xml.etree import ElementTree as ET

import mapbox_vector_tile
import numpy as np
import pyproj
import shapely as sh
from circuit import Circuit
from fetch_city import EDITION, LAYERS, MERCATOR_SIZE, PROJECT, Z, sha
from PIL import Image
from scipy import ndimage
from shapely.geometry import shape

JAPAN = pyproj.Transformer.from_crs(6668, 6677, always_xy=True).transform
PLANE = pyproj.Transformer.from_crs(3857, 6677, always_xy=True).transform
GML_ID = '{http://www.opengis.net/gml}id'
SOURCE_TABLE = Path(__file__).with_name('sources.json')
DEM_STEP = 3.
MARGIN = 340.


def altitude(pixel):
    """Signed 24-bit GSJ centimetres with the transparent no-data flag."""
    col = pixel.astype(int)
    h = col[:, :3] @ [65536, 256, 1]
    h[h >= 2**23] -= 2**24
    return np.where((abs(h) < 10000) & (col[:, 3] == 255), h*.01, np.nan)


def ground(c, raw, sources, work):
    """A small regular 3 m grid for the drive. Track filled and missing samples separately."""
    box = np.array(c.line.bounds).reshape(2, 2)
    box += np.array([[-1.], [1.]])*(MARGIN+48)
    grid = [np.arange(math.floor(a), math.ceil(b)+DEM_STEP, DEM_STEP) for a, b in box.T]
    xz = np.stack(np.meshgrid(*grid, indexing='ij'), axis=-1)
    en = xz*[1, -1] + c.origin
    merc = np.stack(PROJECT(*np.moveaxis(en, -1, 0)), axis=-1)
    ij = (merc/[MERCATOR_SIZE, -MERCATOR_SIZE]+.5) * (2**Z)
    elev = np.full(ij.shape[:2], np.nan, np.float32)

    def tile(key, z, i, j):
        factor = 2**(Z-z)
        # Local tile box first, then mask. Avoid a city-sized mask for each tile.
        pred = np.array(PLANE((i/2**z-.5)*MERCATOR_SIZE, (.5-j/2**z)*MERCATOR_SIZE))
        pos = (pred-c.origin)*[1, -1]
        a, b = [slice(max(0, v.searchsorted(t-15*factor)), v.searchsorted(t+525*factor))
                for v, t in zip(grid, pos)]
        local = (ij[a, b]/factor-[i, j])*512.
        valid = np.all((local >= 0) & (local < 512), axis=2) & np.isnan(elev[a, b])
        if not valid.any():
            return
        px = local[valid].astype(int)
        img = np.asarray(Image.open(raw/key).convert('RGBA'))
        if img.shape[:2] != (512, 512):
            raise ValueError(f'Unexpected DEM image dimensions {key}')
        elev[a, b][valid] = altitude(img[px[:, 1], px[:, 0]])

    # Invalid WebP pixels are transparent, including the interior of some
    # otherwise complete tiles. Do not turn them into sea-level depressions.
    for layer, z in LAYERS:
        for key, digest in sorted(sources.items()):
            if not key.endswith('.webp') or not digest:
                continue
            parts = Path(key).stem.split('_')
            source = 'tokyo' if len(parts) == 2 else parts[0]
            if source == layer:
                tile(key, z, *map(int, parts[-2:]))
        if z == Z:
            fallback = np.isnan(elev)
        print('DEM', layer, 'valid cells', np.isfinite(elev).sum(), flush=True)
    gaps = np.isnan(elev)
    near = ndimage.distance_transform_edt(gaps, return_distances=False, return_indices=True)
    dem = elev[tuple(near)]
    # Smooth local levelling and retaining-wall spikes, never the mainline survey.
    dem = ndimage.gaussian_filter(ndimage.median_filter(dem, size=3), .8)
    # The compressed input stores only the road corridor. Centimetre deltas
    # are a compact interchange format, not a statement of survey accuracy.
    buffer = c.line.simplify(4.).buffer(MARGIN)
    inside = sh.contains_xy(buffer, xz[:, :, 0], xz[:, :, 1])
    cm = np.rint(np.where(inside, dem, 0.)*100).astype('<i2')
    delta = np.diff(cm, axis=1, prepend=np.zeros_like(cm[:, :1]))
    np.savez_compressed(work/'dem.npz', x=grid[0], z=grid[1], delta_cm=delta,
                        missing=gaps & inside, fallback=fallback & inside)
    print('DEM', dem.shape, 'TP', float(dem.min()), float(dem.max()), flush=True)


def ring(c, node):
    raw = np.fromstring(node.text, sep=' ').reshape(-1, 3)
    return np.column_stack((c.local(*JAPAN(raw[:, 1], raw[:, 0])), raw[:, 2]))


def members(raw, kind):
    for key in sorted(json.loads(SOURCE_TABLE.read_text())):
        if key.endswith('.gml') and f'_{kind}_' in key:
            yield raw/key


def decks(c, raw, work):
    """Keep the surveyed bridge top triangles as height observations, without textures."""
    seen, out = set(), {}
    for path in members(raw, 'brid'):
        for b in ET.parse(path).findall('.//{*}Bridge'):
            key = b.attrib[GML_ID]
            if key in seen:
                continue
            seen.add(key)
            xyz = [ring(c, k) for k in b.findall('.//{*}OuterFloorSurface//{*}posList')]
            tri = np.asarray([v[:3] for v in xyz if len(v) == 4])
            if not len(tri):
                continue
            d, _ = c.tree.query(tri[:, :, :2].mean(axis=1))
            good = abs(np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])[:, 2]) > .005
            keep = tri[(d < MARGIN+35) & good]
            if len(keep):
                out[key[5:13]] = keep.round(4)
    np.savez_compressed(work/'bridges.npz', **out)
    print('Bridges', len(out), 'floor triangles', sum(map(len, out.values())), flush=True)


def waters(c, raw, area):
    seen = set()
    for path in members(raw, 'wtr'):
        for b in ET.parse(path).findall('.//{*}WaterBody'):
            key = b.attrib[GML_ID]
            if key in seen:
                continue
            seen.add(key)
            q = [k.text for k in b.findall('.//{*}lod1MultiSurface//{*}posList')]
            if not q:
                continue
            xyz = np.fromstring(' '.join(q), sep=' ').reshape(-1, 4, 3)
            if not np.all(xyz[:, 0] == xyz[:, 3]):
                raise ValueError('Unexpected non-triangular water surface')
            pt = c.local(*JAPAN(xyz[:, :, 1], xyz[:, :, 0]))
            if not area.intersects(sh.box(*pt.min(axis=(0, 1)), *pt.max(axis=(0, 1)))):
                continue
            polys = sh.polygons(pt)
            sel = sh.intersects(polys, area)
            if not sel.any():
                continue
            body = sh.union_all(polys[sel], grid_size=.01).intersection(area)
            if body.area > 70:
                z = float(np.median(xyz[sel, :3, 2]))
                yield 'water', b.findtext('{*}name'), round(z, 2), body.simplify(.64)


def green(c, raw, area):
    # The 2021 Tokyo surveys embedded in the 2025 release also cover the palace
    # and temple grounds. Exclude buildings and roads in the planting pass.
    allowed = ('3001', '3002', '6130', '6200', '8000', '9000', '1123')
    for path in members(raw, 'luse'):
        print('Land parcels', path.name, flush=True)
        # Only ~1% of this large layer is relevant. Filter before parsing the
        # geometry. Keeping one cityObjectMember at a time caps memory usage.
        with path.open('rb') as stream:
            for _, element in ET.iterparse(stream, events=('end',)):
                if not element.tag.endswith('}cityObjectMember'):
                    continue
                tag = element.findtext('.//{*}orgLandUse')
                if tag in allowed:
                    for p in element.findall('.//{*}lod1MultiSurface//{*}Polygon'):
                        rings = [ring(c, node)[:, :2] for node in p.findall('.//{*}posList')]
                        g = sh.Polygon(rings[0], rings[1:])
                        if g.area > 75 and area.intersects(g):
                            yield 'garden', tag, 0, g.buffer(0).intersection(area).simplify(.75)
                element.clear()


def vector_tiles(c, cache, area):
    manifest = json.loads(EDITION.read_text())['GSI_2026']
    for name, digest in sorted(manifest['pbf_sha256'].items()):
        z, x, y = map(int, name.split('/'))
        raw = (cache/'latest/gsi'/f'{x}_{y}.pbf').read_bytes()
        if raw[:2] == b'\x1f\x8b':
            raw = gzip.decompress(raw)
        if sha(raw) != digest:
            raise ValueError(f'Unexpected GSI tile {name}')
        data = mapbox_vector_tile.decode(raw, default_options={'y_coord_down': True})
        for key in ('RdCL', 'RailTrCL', 'BldA'):
            if key not in data:
                continue
            extent = data[key]['extent']
            for feat in data[key]['features']:
                props = feat['properties']
                code = props['vt_code']
                if key == 'RdCL' and (props.get('vt_motorway') == 1 or code not in (2701, 2703)):
                    continue
                if key == 'RailTrCL' and code not in (2801, 2803, 2813):
                    continue
                # GSI tiles contain buffered geometry beyond the tile edges.
                # Retain the buffer for the building and street exclusion union.
                obj = shape(feat['geometry'])
                def convert(v, extent=extent, x=x, y=y, z=z):
                    flat = ((v/extent+[x, y])/2**z - .5) * [MERCATOR_SIZE, -MERCATOR_SIZE]
                    return c.local(*PLANE(*flat.T))
                geom = sh.transform(obj, convert)
                if not area.intersects(geom):
                    continue
                if key == 'BldA':
                    yield 'building', code, 0, geom.buffer(0).simplify(.5)
                elif key == 'RailTrCL':
                    yield 'rail', code, props.get('vt_drworder', 0), geom
                else:
                    rank = props['vt_rnkwidth']
                    # The symbol width is not a pavement measurement.
                    width = {'3m未満': 2.8, '3m-5.5m未満': 4.4, '5.5m-13m未満': 7.8,
                             '13m-19.5m未満': 13.6, '19.5m以上': 23.0}[rank]
                    yield 'road', code, width, geom


def save(path, rows):
    keys = []
    with gzip.GzipFile(filename=str(path), mode='wb', mtime=0) as f:
        for kind, category, value, geometry in rows:
            if geometry.is_empty:
                continue
            rec = (kind, category, value, sh.to_wkt(geometry, rounding_precision=3))
            f.write((json.dumps(rec, ensure_ascii=False)+'\n').encode())
            keys.append(kind)
    print(path.name, Counter(keys), flush=True)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ('centre', 'profile', 'raw', 'work'):
        cli.add_argument(name, type=Path)
    args = cli.parse_args()
    args.work.mkdir(exist_ok=True, parents=True)
    c = Circuit(args.centre, args.profile)
    area = c.line.simplify(3).buffer(MARGIN).simplify(2)
    sh.prepare(area)
    table = json.loads(SOURCE_TABLE.read_text())
    for key, expected in table.items():
        if expected and sha((args.raw/key).read_bytes()) != expected:
            raise ValueError(f'Unexpected city source {key}')
    ground(c, args.raw, table, args.work)
    decks(c, args.raw, args.work)
    save(args.work/'water.gz', waters(c, args.raw, area))
    save(args.work/'streets.gz', vector_tiles(c, args.raw, area))
    save(args.work/'parks.gz', green(c, args.raw, area))


if __name__ == '__main__':
    main()
