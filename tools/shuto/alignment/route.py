"""Offline Tokyo C1 outer circuit, horizontal only. See docs/specs/shuto/ALIGNMENT.md."""
import argparse
from collections import defaultdict
import csv
import hashlib
import heapq
import json
import math
from pathlib import Path

import numpy as np
import pyproj
import shapely as sh

DATA = Path(__file__).resolve().parent / 'data'
COLUMNS = 's_m,e,n,code,w_m,level,gsi_s_m,lanes'
FORMATS = ['%.5f', '%.5f', '%.5f', '%d', '%.4f', '%d', '%.4f', '%d']


def sample(line, distances):
    return sh.get_coordinates(sh.line_interpolate_point(line, distances))


def stitch(edges):
    """Match degree-one tile seam endpoints that differ by one quantisation unit."""
    xy, counts = np.unique(edges.reshape(-1, 2), axis=0, return_counts=True)
    single = xy[counts == 1]
    vertices = sh.points(single)
    pairs = sh.STRtree(vertices).query(vertices, predicate='dwithin', distance=1)
    matches = 0
    for i, j in pairs.T:
        if i >= j:
            continue
        a, b = single[i], single[j]
        if np.any((a == b) & (a % 4096 == 0)):
            edges[np.all(edges == b, axis=2)] = a
            matches += 1
    return matches


def circuit(reference, filename):
    """Find the least-cost complete clockwise loop through a known mainline point."""
    table = np.loadtxt(filename, skiprows=1, delimiter=',')
    ends = table[:, :4].astype(int).reshape(-1, 2, 2)
    matches = stitch(ends)
    vertices, index = np.unique(ends.reshape(-1, 2), return_inverse=True, axis=0)
    index = index.reshape(-1, 2)
    size = math.tau * 6378137 / 65536
    merc = (vertices / 4096 - 32768) * [size, -size]
    transform = pyproj.Transformer.from_crs(3857, 6677, always_xy=True)
    xy = np.column_stack(transform.transform(*merc.T))
    length = np.linalg.norm(xy[index[:, 0]] - xy[index[:, 1]], axis=1)
    mid = xy[index].mean(axis=1)
    s = sh.line_locate_point(reference, sh.points(mid))
    delta = mid - sample(reference, s)
    tangent = sample(reference, (s+10) % reference.length) - sample(reference, (s-10) % reference.length)
    lateral = np.sum(delta * tangent[:, ::-1] * [-1, 1], axis=1) / np.linalg.norm(tangent, axis=1)
    # On split carriageways the outside of a clockwise circuit is on the
    # driver's left. A wide shared road axis can lie on the median itself.
    target = np.where(table[:, 6] >= 13, 0., 6.)
    weight = np.exp(np.clip((target-lateral)*.02, -1.9, 1.9)) + np.maximum(0., abs(lateral)-65)*.04
    cost = length*weight
    angle = np.arctan2(xy[:, 1]+36200, xy[:, 0]+6750)
    start = int(np.argmin(np.linalg.norm(xy - reference.interpolate(4900).coords[0], axis=1)))
    links = defaultdict(dict)
    for j, (a, b) in enumerate(index):
        links[a][b] = links[b][a] = j

    # Winding number excludes a local ramp loop as an acceptable lap.
    queue = [(0., 0, start, None)]
    closed = {}
    while queue:
        distance, turn, i, prev = heapq.heappop(queue)
        state = turn, i
        if state in closed:
            continue
        closed[state] = prev
        if state == (1, start):
            break
        for k, edge in links[i].items():
            winding = turn + round((angle[k]-angle[i]) / math.tau)
            if -1 <= winding <= 1 and (winding, k) not in closed:
                heapq.heappush(queue, (distance+cost[edge], winding, k, state))
    else:
        raise ValueError('No complete clockwise loop in road data')
    path = []
    while state:
        path.append(state[1])
        state = closed[state]
    path.reverse()
    edges = [links[a][b] for a, b in zip(path, path[1:])]
    line = sh.LineString(xy[path])
    if not line.is_ring or sh.is_ccw(line):
        raise ValueError('Not a simple outer loop')
    return line, np.r_[0., np.cumsum(length[edges])], table[edges, 4:6], matches


def smooth(v, sigma):
    if v.ndim > 1:
        return np.column_stack([smooth(x, sigma) for x in v.T])
    radius = int(np.ceil(sigma*3.7))
    weights = np.exp(-.5*(np.arange(-radius, radius+1)/sigma)**2)
    weights /= weights.sum()
    return np.convolve(np.pad(v, radius, mode='wrap'), weights, mode='valid')


def transects(raw, normal, polygon):
    """Intersect a 76 m cross-section with each nearby component of the road surface."""
    cross = sh.linestrings(np.stack([raw-normal*38, raw+normal*38], axis=1))
    parts = sh.get_parts(polygon)
    a, b = sh.STRtree(parts).query(cross, predicate='intersects')
    segs, k = sh.get_parts(sh.intersection(cross[a], parts[b]), return_index=True)
    index = a[k]
    sections = [[] for _ in raw]

    def offset(end):
        delta = sh.get_coordinates(sh.get_point(segs, end)) - raw[index]
        return np.einsum('ij,ij->i', delta, normal[index])

    for i, lo, hi in zip(index, offset(0), offset(-1)):
        sections[i].append(sorted((float(lo), float(hi))))
    return sections


def choose(station, prior, sections):
    """Score candidate widths against reviewed horizontal offsets at stacked roads."""
    if 3452 <= station < 4150:
        # No reliable surface association between the overlapping Kasumigaseki tubes.
        return prior, 8.15, 2
    choices = []
    for source, parts in enumerate(sections):
        for a, b in parts:
            span = b - a
            if span < 5 or not a-1.2 <= prior <= b+1.2:
                continue
            score = .34*source
            if span > 14:
                # Exclude the other direction and the flare into a diverging ramp.
                if b - prior < prior - a:
                    a = max(a, b-8.4)
                else:
                    b = min(b, a+8.4)
                if abs((a+b)*.5-prior) > 2.5:
                    a, b = prior-4.2, prior+4.2
                score += 1.25
            centre = np.clip(prior, a+4.68, b-4.68) if b-a > 9.6 else (a+b)*.5
            score += abs(centre-prior)*.50 + max(0, 7.-span) + .02*max(0, span-10)
            choices.append((score, centre, b-a, source))
    return min(choices)[1:] if choices else (prior, 8.35, 3)


def fit(line, s, faces):
    raw = smooth(sample(line, s), 6.)
    tangent = np.roll(raw, -4, 0) - np.roll(raw, 4, 0)
    normal = tangent[:, ::-1] * [-1, 1] / np.linalg.norm(tangent, axis=1, keepdims=True)
    prior = np.interp(s, *np.loadtxt(DATA/'offsets.csv', delimiter=',', skiprows=1).T)
    sections = [transects(raw, normal, poly) for poly in faces]
    target, width, kinds = np.array([choose(i, prior[i], v) for i, v in enumerate(zip(*sections))]).T
    # Periodic regularisation removes sharp tile vertices without adding an origin seam.
    road = raw + normal*target[:, None]
    f = np.fft.rfftfreq(len(s)) * np.pi * 2
    curve = np.fft.irfft(np.fft.rfft(road, axis=0)/(1.+(f*10)**4)[:, None], n=len(s), axis=0)
    return curve, width, np.bincount(kinds.astype(int), minlength=4).tolist()


def race_samples(line, chain, tags, faces):
    s = np.arange(0, line.length, 1.)
    curve, width, counts = fit(line, s, faces)
    chord = np.diff(np.vstack([curve, curve[:1]]), axis=0)
    d = np.r_[0., np.cumsum(np.linalg.norm(chord, axis=1))]
    # Move the start to the straight west of Hamazakibashi, away from the ramp.
    origin = np.interp(13535., s, d[:-1])
    pos = np.linspace(0., d[-1], round(d[-1]/2)+1)
    dist = (pos+origin) % d[-1]
    st = np.interp(dist, d, np.r_[s, line.length])

    def at(v):
        return np.interp(dist, d, np.r_[v, v[0]])

    xy = np.column_stack([at(x) for x in curve.T])
    code, level = tags[np.searchsorted(chain[1:], st)].T
    # Nominal race widths include clearance. Widen only the two long shared decks.
    lanes = np.where(((st>9065) & (st<9730)) | ((st>11760) & (st<12930)), 3, 2)
    span = at(smooth(np.clip(width, 7.5, 9.5), 12))
    span += np.interp(st, [8910, 9050, 9630, 9750, 11640, 11790, 12845, 12988],
                     [0, 2.85, 2.85, 0, 0, 2.85, 2.85, 0])
    return np.column_stack([pos, xy, code, span, level, st, lanes]), counts


def sections(rows):
    cuts = np.flatnonzero(np.diff(rows[:-1, 3])) + 1
    for ix in np.split(np.arange(len(rows)-1), cuts):
        yield round(rows[ix[0], 0], 3), round(rows[ix[-1]+1, 0], 3), int(rows[ix[0], 3])


def build(output):
    reference = sh.LineString(np.loadtxt(DATA/'national.csv', delimiter=',', skiprows=1, usecols=(1, 2)))
    with (DATA/'pavements.csv').open(encoding='utf-8') as f:
        areas = [(r['function'], sh.from_wkt(r['wkt'])) for r in csv.DictReader(f)]
    faces = [sh.union_all([g for code, g in areas if code == '1000']), sh.union_all([g for _, g in areas])]
    base, chain, tags, seams = circuit(reference, DATA/'network.csv')
    check, _, _, check_seams = circuit(reference, DATA/'check_2026.csv')
    delta = float(sh.hausdorff_distance(base, check, densify=.1))
    if delta > 1:
        raise ValueError(f'The two road epochs disagree by {delta:.2f} m. Review the alignment.')
    rows, counts = race_samples(base, chain, tags, faces)
    loop = sh.LineString(rows[:, 1:3])
    if not loop.is_ring or sh.is_ccw(loop):
        raise ValueError('Resampled track was not a single clockwise ring')
    output.mkdir(exist_ok=True, parents=True)
    np.savetxt(output/'centre.csv', rows, fmt=FORMATS, delimiter=',', header=COLUMNS, comments='')
    with (output/'sections.csv').open('w', newline='', encoding='utf-8') as stream:
        csv.writer(stream).writerows([['start_m', 'end_m', 'code'], *sections(rows)])
    chord_s = np.r_[0., np.cumsum(np.linalg.norm(np.diff(rows[:, 1:3], axis=0), axis=1))]
    nodes = []
    with (DATA/'nodes.csv').open(encoding='utf-8') as f:
        for r in csv.DictReader(f):
            p = sh.Point(float(r['e']), float(r['n']))
            station = np.interp(loop.project(p), chord_s, rows[:, 0])
            nodes.append([round(station, 1), r['name'], r['node'], round(loop.distance(p), 1)])
    with (output/'junctions.csv').open('w', newline='', encoding='utf-8') as stream:
        csv.writer(stream).writerows([['s_m', 'name_2025', 'source_id', 'distance_m'], *sorted(nodes)])
    # Overlay closures and directional access separately from the 2025 anchor names.
    with (DATA/'access.csv').open(encoding='utf-8') as f:
        current = {r['source_id']: r for r in csv.DictReader(f)}
    if set(current) != {node[2] for node in nodes}:
        raise ValueError('Reconcile changed access points against the current operator map')
    with (output/'access.csv').open('w', newline='', encoding='utf-8') as stream:
        out = csv.writer(stream)
        out.writerow(['near_s_m', 'name', 'outer_access', 'context', 'source_id'])
        for station, _, key, _ in sorted(nodes):
            r = current[key]
            out.writerow([station, r['display_name'], r['outer_access'], r['context'], key])
    report = dict(measured_m=loop.length, sampling=2., cycle=loop.is_ring, clockwise=not sh.is_ccw(loop),
                  count=len(rows), previous_m=reference.length, station_end_m=float(rows[-1, 0]),
                  gsi_2023_m=base.length, gsi_2026_m=check.length, gsi_hausdorff_m=delta,
                  tile_seams=[seams, check_seams], samples_by_surface=counts,
                  width_range_m=[float(rows[:, 4].min()), float(rows[:, 4].max())],
                  sha256={f: hashlib.sha256((output/f).read_bytes()).hexdigest()
                          for f in ('centre.csv', 'sections.csv', 'junctions.csv', 'access.csv')})
    (output/'report.json').write_text(json.dumps(report, indent=2)+'\n', encoding='utf-8')
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path, help='Destination for the horizontal hand-off')
    print(json.dumps(build(parser.parse_args().output), indent=2))
