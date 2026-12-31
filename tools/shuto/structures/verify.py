"""Validate a C1 artist exchange and intersect the continuous road clearance volume."""
import argparse
import hashlib
import json
from pathlib import Path

import numpy as np
import shapely as sh
from circuit import Circuit, spans
from mesh import ASPHALT, GRASS, PAVING, UP, xyz


def road_prisms(c, margin=.75):
    w = c.right*(c.half+margin)[:, None]
    a, b = xyz(c.xy-w, c.y), xyz(c.xy+w, c.y)
    # Split each strip cell along the same diagonal throughout the closed lap.
    return np.stack((np.stack((a[:-1], b[:-1], b[1:]), axis=1),
                     np.stack((b[1:], a[1:], a[:-1]), axis=1)), axis=1).reshape(-1, 3, 3)


def projections(x, axis):
    return np.einsum('ijk,ik->ij', x, axis)


def separate(tri, base, axis, top, under):
    p, q = projections(tri, axis), projections(base, axis)
    h = axis[:, 1] * (top+under)
    floor = q.min(axis=1)-axis[:, 1]*under+np.minimum(h, 0.)
    roof = q.max(axis=1)-axis[:, 1]*under+np.maximum(h, 0.)
    return (p.max(axis=1) < floor-1.e-7) | (p.min(axis=1) > roof+1.e-7)


def touches(tri, base, top, under):
    """Separating axis test for an arbitrary triangle and a sloping triangular prism."""
    a = np.roll(tri, -1, axis=1)-tri
    b = np.roll(base, -1, axis=1)-base
    separated = (separate(tri, base, np.cross(a[:, 0], a[:, 1]), top, under) |
                 separate(tri, base, np.cross(b[:, 0], b[:, 1]), top, under))
    for j in range(3):
        separated |= separate(tri, base, np.cross(b[:, j], UP), top, under)
        separated |= separate(tri, base, np.cross(a[:, j], UP), top, under)
        for k in range(3):
            separated |= separate(tri, base, np.cross(a[:, j], b[:, k]), top, under)
    return ~separated


def boxes(x):
    return sh.box(x[:, :, 0].min(axis=1), x[:, :, 2].min(axis=1),
                  x[:, :, 0].max(axis=1), x[:, :, 2].max(axis=1))


def collisions(c, tri, margin=.75, top=5.3, under=.10):
    base = road_prisms(c, margin)
    idx, cell = sh.STRtree(boxes(base)).query(boxes(tri))
    ymin = np.min(tri[:, :, 1], axis=1)
    ymax = np.max(tri[:, :, 1], axis=1)
    low = base[:, :, 1].min(axis=1)
    high = base[:, :, 1].max(axis=1)
    possible = (ymin[idx] <= high[cell]+top) & (ymax[idx] >= low[cell]-under)
    idx, cell = idx[possible], cell[possible]
    hit = touches(tri[idx].astype(float), base[cell], top, under)
    return idx[hit], cell[hit]//2


def headroom(c, tri):
    """Independent vertical ray tests for deck cover and ground continuity."""
    eligible = abs(np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])[:, 1]) > .0002
    tri = tri[eligible].astype(float)
    cells = sh.STRtree(sh.polygons(tri[:, :, [0, 2]]))
    missing = np.zeros(len(c.xy), dtype=bool)
    gap = np.full(len(c.xy), np.inf)
    for offset in (0., -1., 1.):
        xy = c.xy+offset*c.right*c.half[:, None]
        a, j = cells.query(sh.points(xy), predicate='intersects')
        p = tri[j]
        n = np.cross(p[:, 1]-p[:, 0], p[:, 2]-p[:, 0])
        h = (p[:, 0, 1]-c.y[a] -
             np.sum((xy[a]-p[:, 0, ::2])*n[:, ::2], axis=1)/n[:, 1])
        missing |= ~np.isin(np.arange(len(xy)), a[h < -.1])
        if offset == 0.:
            np.minimum.at(gap, a[h >= 0], h[h >= 0])
    return gap, missing


def intervals(c, condition):
    return [[round(float(c.s[a[0]]), 1), round(float(c.s[a[-1]]), 1)]
            for a in spans(condition)]


def road_uv(uv):
    """Independently decode the C1 shader's station/lane classification."""
    # Flat streets use explicit paint strips. Reject a face that interpolates
    # the reserved band zero into a viaduct or crosses a lane-count boundary.
    lane = np.rint(uv[:, :, 1]/32.)
    assert np.all(np.ptp(lane, axis=1) == 0)
    lane = lane[:, 0]
    street = lane == 0
    assert np.all(uv[street] == 0.)
    assert np.all((lane >= 0.) & (lane <= 6.))
    painted = uv[~street]
    count = lane[~street]
    assert np.all(np.ptp(painted[:, :, 0], axis=1) > .01)
    extent = 1.7*count+.78
    across = painted[:, :, 1]-32.*count[:, None]
    assert np.allclose(across.min(axis=1), -extent, atol=.00003)
    assert np.allclose(across.max(axis=1), extent, atol=.00003)
    return {'street_triangles': int(street.sum()), 'deck_triangles': len(painted),
            'deck_lanes': {str(int(i)): int((count == i).sum()) for i in np.unique(count)}}


def planting_contact(tri, material, roots):
    """Intersect the exported tree roots with the actual triangulated land."""
    ground = tri[np.isin(material, [GRASS, PAVING])].astype(float)
    n = np.cross(ground[:, 1]-ground[:, 0], ground[:, 2]-ground[:, 0])
    active = abs(n[:, 1]) > .0002
    n, ground = n[active], ground[active]
    index = sh.STRtree(sh.polygons(ground[:, :, [0, 2]]))
    xy = roots[:, ::2]
    a, j = index.query(sh.points(xy), predicate='intersects')
    # A railway or footbridge can share the same projected footprint.
    height = ground[j, 0, 1] - np.sum((xy[a]-ground[j, 0, ::2])*n[j, ::2], 1)/n[j, 1]
    delta = np.full(len(roots), np.inf)
    np.minimum.at(delta, a, np.abs(height-roots[a, 1]-.065))
    return delta


def promenade_uv(uv):
    """The local bank-distance code may never interpolate into ordinary paving."""
    band = uv[:, :, 1] > 1023.
    assert np.all(band == band[:, :1])
    walk = uv[band[:, 0]]
    assert np.all((walk[:, :, 1] >= 1024.) & (walk[:, :, 1] < 1036.05))
    return len(walk)


def validate(c, path, trees=None, debug=False):
    with np.load(path) as mesh:
        p, n, uv, col, i = (mesh[k] for k in ('p', 'n', 'uv', 'c', 'i'))
    for name, arr, width in (('p', p, 3), ('n', n, 3), ('uv', uv, 2), ('c', col, 4)):
        assert arr.shape == (len(p), width) and arr.dtype == np.float32, name
        assert np.isfinite(arr).all(), name
    assert i.ndim == 2 and i.shape[1] == 3 and i.dtype == np.int32
    assert i.min() >= 0 and i.max() < len(p)
    assert np.max(abs(np.linalg.norm(n, axis=1)-1.)) < 1.e-5
    assert col[:, :3].min() >= 0 and col[:, :3].max() <= 1
    assert np.isin(col[:, 3], np.arange(8)).all()
    assert np.all(np.ptp(col[i, 3], axis=1) == 0)
    tri = p[i]
    cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
    assert np.all(np.sum(cross[:, None, :]*n[i], axis=2) < -.0005)
    edge = np.linalg.norm(tri-np.roll(tri, 1, axis=1), axis=-1)
    assert edge.max() < 100.
    hits, station = collisions(c, tri)
    gap, missing = headroom(c, tri)
    extra, _ = collisions(c, tri, margin=1., top=5.5, under=.5)
    covered = np.isfinite(gap)
    checks = {}
    for kind in ('stacked', 'overpass'):
        mask = c.cover == kind
        runs = []
        for indices in spans(mask):
            visible = gap[indices][covered[indices]]
            runs.append({
                'start_m': round(float(c.s[indices[0]]), 1),
                'end_m': round(float(c.s[indices[-1]]), 1),
                'min_gap_m': round(float(visible.min()), 3) if len(visible) else None,
                'max_gap_m': round(float(visible.max()), 3) if len(visible) else None,
            })
        checks[kind] = {'observed': int(mask.sum()), 'found': int(np.sum(mask & covered)),
                        'missing': intervals(c, mask & ~covered), 'ranges': runs}
    result = {
        'sha256': hashlib.sha256(path.read_bytes()).hexdigest(),
        'vertices': len(p), 'triangles': len(i), 'longest_edge_m': round(float(edge.max()), 3),
        'road_uv': road_uv(uv[i[col[i[:, 0], 3] == ASPHALT]]),
        'promenade_triangles': promenade_uv(uv[i[col[i[:, 0], 3] == PAVING]]),
        'materials': {str(int(m)): int((col[i[:, 0], 3] == m).sum()) for m in np.unique(col[:, 3])},
        'tested_cells': len(c.xy)-1, 'clearance_hits': len(np.unique(hits)),
        'clearance_stations': intervals(c, np.isin(np.arange(len(c.s)), station)),
        'cover': checks, 'overhead': intervals(c, covered),
        'additional_cover': intervals(c, covered & ~np.isin(c.cover, ['stacked', 'overpass'])),
        'ground_rays': 3*len(c.xy), 'missing_ground': intervals(c, missing),
        'stress_hits': len(np.unique(extra)),
        'centre_min_gap_m': round(float(min(gap)), 3) if covered.any() else None,
    }
    if trees:
        rows = np.genfromtxt(trees, delimiter=',', names=True)
        for key in ('x', 'y', 'z', 'width', 'height', 'turn', 'r', 'g', 'b'):
            assert np.isfinite(rows[key]).all()
        assert np.all((rows['width'] > 0.) & (rows['height'] > 0.))
        for key in ('r', 'g', 'b'):
            assert np.all((rows[key] >= 0.) & (rows[key] <= 1.))
        crowns = sh.points(np.stack([rows['x'], rows['z']], axis=1))
        clearance = sh.distance(c.corridor(.75), crowns) - rows['width']*.5
        roots = np.column_stack((rows['x'], rows['y'], rows['z']))
        delta = planting_contact(tri, col[i[:, 0], 3], roots)
        assert np.max(delta) < .01, f'Unseated tree root at {roots[np.argmax(delta)]}'
        result.update(trees=len(rows), crown_margin_m=round(float(min(clearance)), 3),
                      max_root_error_m=round(float(np.max(delta)), 5))
        assert min(clearance) > 0.
    if debug:
        for k in np.unique(hits)[:8]:
            print(k, col[i[k, 0]], 's=', c.s[station[hits == k][0]], tri[k].round(2))
    return result


if __name__ == '__main__':
    ap = argparse.ArgumentParser(description=__doc__)
    for par in ('centre', 'profile', 'terrain'):
        ap.add_argument(par, type=Path)
    ap.add_argument('--trees', type=Path)
    ap.add_argument('--report', type=Path)
    ap.add_argument('--debug', action='store_true')
    a = ap.parse_args()
    road = Circuit(a.centre, a.profile)
    summary = validate(road, a.terrain, a.trees, a.debug)
    if a.report:
        a.report.write_text(json.dumps(summary, indent=2)+'\n')
    print(json.dumps(summary))
    if summary['clearance_hits']:
        raise SystemExit('C1 driving volume obstructed')
    if summary['missing_ground'] or any(x['missing'] for x in summary['cover'].values()):
        raise SystemExit('Missing C1 terrain or surveyed cover')
