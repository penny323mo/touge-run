"""Deterministic planting in mapped parks, along embankments and on wide boulevards."""
import csv
import math
from collections import Counter

import numpy as np
import shapely as sh
from circuit import right, unit
from scipy.spatial import cKDTree

TINTS = np.array([[.87, .969, .882], [.932, 1., .844], [.839, .923, .821],
                  [.963, .967, .855], [.871, .953, .918], [.909, .977, .904]])


def samples(line, offset, spacing):
    s = np.arange(spacing*.57, line.length-1., spacing)
    if not len(s):
        return np.empty((0, 2))
    a, m, b = [sh.get_coordinates(sh.line_interpolate_point(line, s+v)) for v in (-1., 0., 1.)]
    return m+right(unit(b-a))*offset


def candidates(ground, rng):
    c = ground.c
    # A jittered lattice cropped to actual park and temple parcels. Use the same
    # random sequence across tile boundaries to avoid a visible planting seam.
    b = ground.domain.bounds
    x, z = np.meshgrid(np.arange(b[0], b[2], 6.15), np.arange(b[1], b[3], 6.15))
    q = np.column_stack((x.ravel(), z.ravel()))
    q += rng.uniform(-2.85, 2.85, q.shape)
    sh.prepare(ground.green)
    q = q[sh.contains_xy(ground.green, *q.T)]
    d, _ = c.tree.query(q)
    patch = np.cos(q[:, 0]*.039+.033*q[:, 1])*np.sin(.066*q[:, 1])
    probability = np.interp(d, [0, 65, 105, 167, 218], [.94, .86, .53, .18, 0.])
    probability *= .82+.38*patch
    yield 'parks', q[rng.random(len(q)) < probability]

    rows = []
    for code, w, geom in ground.street:
        if code != 2701 or w < 13.5:
            continue
        for line in sh.get_parts(geom):
            if line.length < 18:
                continue
            length = 12.8 if w > 18 else 15.8
            for side in (1., -1.):
                rows.extend(samples(line, side*(w*.48+1.85), length))
    yield 'avenues', np.asarray(rows)

    shore = []
    for _, _, body in ground.shore:
        for g in sh.get_parts(sh.boundary(body)):
            if g.length < 50:
                continue
            for sign in (-1., 1.):
                pts = samples(g, sign*4.55, 12.4)
                shore.extend(pts[~sh.contains_xy(body, *pts.T)])
    yield 'rivers', np.asarray(shore)

    q = []
    for side in (-1., 1.):
        s = np.arange(3., c.period, 15.6)+rng.uniform(-2., 2., len(np.arange(3., c.period, 15.6)))
        offsets = side*(c.sample(s, c.half)+rng.uniform(4.9, 9.4, len(s)))
        q.extend(c.position(s, offsets))
    yield 'verges', np.asarray(q)
    # Keep the existing bankside sites, then close only the gaps that have
    # room for crowns outside all bridge footprints and building outlines.
    rows = [ground.walk.row(offset, interval)[:, :2]
            for offset, interval in ((2.13, 10.1), (10.86, 8.8))]
    rows.extend(ground.walk.row(offset, interval, ground.walk.plaza)[:, :2]
                for offset, interval in ((19.4, 9.7), (28.1, 13.5)))
    yield 'Kawabata', np.vstack(rows)


def shiba_screen(ground, roads, street, accepted):
    """Tower approach. Follow the planted strip beyond the counterflow and ramp."""
    rng = np.random.default_rng(8100910)
    # Available width shrinks to less than six metres beside the low building.
    # Search across each section, preserving access to the local street.
    stations = np.linspace(812., 909., 24)
    s = stations + rng.uniform(-.48, .48, len(stations))
    offsets = np.arange(16., 31.5, .25)
    pts = ground.c.position(s[:, None], offsets[None, :]).reshape(-1, 2)
    sites = sh.points(pts)
    floor = ground.actual(pts)
    valid = (floor > 2.) & ~sh.contains_xy(ground.water, *pts.T)
    width = np.full(len(pts), 7.9)
    for tree, margin in ((roads, .50), (ground.bldg, .16)):
        distance = sh.distance(sites, tree.geometries.take(tree.nearest(sites)))
        width = np.minimum(width, 2.*(distance-margin))
    valid[street.query(sites, predicate='dwithin', distance=.80)[0]] = False
    valid &= width > 3.25
    nearby = [(x, z, w) for x, _, z, _, w, *_ in accepted]
    previous = np.asarray(nearby)
    count = 0
    for j, station in enumerate(s):
        ids = np.arange(len(offsets))+j*len(offsets)
        ids = ids[valid[ids]]
        if not len(ids):
            continue
        # Prefer the narrow roadside strip. Do not add a second trunk on top
        # of the trees already placed by the park/avenue survey.
        target = np.interp(station, [812., 842., 861., 909.], [26., 24., 18.4, 19.6])
        side = offsets[ids % len(offsets)]
        score = .8*width[ids]-.65*abs(side-target)+rng.uniform(-.3, .3, len(ids))
        for i in ids[np.argsort(-score)]:
            radius = width[i]*rng.uniform(.88, 1.)*.5
            if np.any(np.sum((previous[:, :2]-pts[i])**2, axis=1) <
                      np.maximum(2.7, .55*(radius+previous[:, 2]*.5))**2):
                continue
            # Frame the tower with taller street trees at either end of the
            # approach, dropping the central canopy just below the lower arch.
            top = rng.uniform(15.75, 18.7)
            tint = TINTS[rng.integers(len(TINTS))] * rng.uniform(.94, 1.)
            if 844. <= station <= 889.:
                crown = np.interp(station, [844., 851., 859., 869., 876., 889.],
                                  [17.4, 19.05, 17.08, 17.55, 18.43, 18.8])
                top = .23*top+.77*crown
                tint *= [.93, .84, .71] if j % 3 else [.98, .96, .78]
            height = min(16.75, top-floor[i])
            x, z = pts[i]
            accepted.append((x, floor[i]-.065, z, height, radius*2., rng.random()*math.tau, *tint))
            previous = np.vstack((previous, [x, z, radius*2.]))
            count += 1
            break
    return count


def moat_groves(ground, roads, street, accepted):
    """Mixed-age broadleaf groups along the Chidorigafuchi cutting and portal."""
    c = ground.c
    rng = np.random.default_rng(61306510)
    # The general park pass skips stations whose *centre* is in a tunnel.
    # The banks remain in sight from both approaches. Sample their actual
    # land parcels, leaving the portal opening and the bare stone coping free.
    s, r = np.meshgrid(np.arange(6130., 6510., 5.75), np.arange(10., 65., 5.6))
    s = np.tile(s.ravel(), 2)
    side = np.r_[r.ravel(), -r.ravel()]
    pts = c.position(s+rng.uniform(-2., 2., len(s)), side+rng.uniform(-2., 2., len(s)))
    pts = pts[sh.contains_xy(ground.green, *pts.T)]
    d, k = c.tree.query(pts)
    sites = sh.points(pts)
    floor = ground.actual(pts)
    width = 2.*(d-c.half[k]-2.1)
    for tree, margin in ((roads, .64), (ground.bldg, .40)):
        distance = sh.distance(sites, tree.geometries.take(tree.nearest(sites)))
        width = np.minimum(width, 2.*(distance-margin))
    valid = np.isfinite(floor) & (width > 4.) & (ground.bank.query(pts)[0] > 1.8)
    valid[street.query(sites, predicate='dwithin', distance=1.25)[0]] = False
    nearby = np.array([(x, z, w) for x, _, z, _, w, *_ in accepted]).reshape(-1, 3)
    nearby = nearby[cKDTree(pts).query(nearby[:, :2])[0] < 20.]
    count = 0
    for i in rng.permutation(np.flatnonzero(valid)):
        x, z = pts[i]
        # Offset understory and high crowns. Let their branch tips overlap
        # while retaining open patches between stands along the shore.
        stand = np.sin(.086*x+.14*z)*np.cos(.111*z)
        if stand < -.52:
            continue
        tall = rng.random() < .34+.26*stand
        w = min(width[i], rng.uniform(9.2, 13.9) if tall else rng.uniform(5., 8.1))
        dist2 = np.sum((nearby[:, :2]-pts[i])**2, axis=1)
        if np.any(dist2 < np.maximum(3.4, (w+nearby[:, 2])*(.30 if tall else .235))**2):
            continue
        height = w*rng.uniform(1.11, 1.34) if tall else w*rng.uniform(.57, .91)
        tint = np.array([.93, .89, .78]) if tall else np.array([.85, .84, .75])
        tint *= rng.uniform(.81, 1.05)
        accepted.append((x, floor[i]-.065, z, height, w, rng.random()*math.tau, *tint))
        nearby = np.vstack((nearby, [x, z, w]))
        count += 1
    return count


def plant(ground, decks, path):
    c = ground.c
    rng = np.random.default_rng(323131)
    stat, accepted = Counter(), []
    lookup = {}
    spans = []
    for d in decks:
        offset = d.cross*(d.w*.5+.14)[:, None]
        a, b = d.xy-offset, d.xy+offset
        spans.extend(sh.polygons(np.stack((a[:-1], a[1:], b[1:], b[:-1]), axis=1)))
    roads = sh.STRtree(spans)
    street = sh.STRtree(sh.get_parts(ground.asphalt))
    sh.prepare(ground.water)
    for group, pts in candidates(ground, rng):
        d, k = c.tree.query(pts)
        keep = (d > c.half[k]+3.4) & (d < (208. if group == 'parks' else 112.))
        keep &= (c.kind[k] != 'tunnel')
        pts, d, k = pts[keep], d[keep], k[keep]
        floor = ground.actual(pts)
        keep = np.isfinite(floor)
        pts, d, k, floor = pts[keep], d[keep], k[keep], floor[keep]
        sites = sh.points(pts)
        size = rng.uniform(.68, 1.22, len(pts))
        if group == 'parks':
            size *= 1.07+.15*np.sin(.13*pts[:, 0]-.071*pts[:, 1])
        height = size*{'parks': 11.8, 'avenues': 9.65, 'rivers': 8.9, 'verges': 8.7,
                       'Kawabata': 8.45}[group]
        width = height*rng.uniform(.48, .85, len(pts))
        valid = d > c.half[k]+width*.51+1.76
        # Tree crowns can shade local streets, but do not pierce concrete, water,
        # buildings or the dedicated racing corridor.
        wall_gap = width*(.5 if group == 'Kawabata' else .42)
        for tree, distance in ((roads, width*.5+.47), (street, 1.05),
                               (ground.bldg, wall_gap)):
            i, _ = tree.query(sites, predicate='dwithin', distance=distance)
            valid[i] = False
        valid &= ~sh.contains_xy(ground.water, *pts.T)
        colours = TINTS[rng.integers(0, len(TINTS), len(pts))]
        colours *= rng.uniform(.90, 1.00, (len(pts), 1))
        turns = rng.random(len(pts))*math.tau
        for j in np.flatnonzero(valid):
            x, z = pts[j]
            i, l = int(x//9), int(z//9)
            neighbours = [other for aa in range(i-1, i+2) for bb in range(l-1, l+2)
                          for other in lookup.get((aa, bb), ())]
            if any((x-a)**2+(z-b)**2 < (.34*(width[j]+w))**2 for a, b, w in neighbours):
                continue
            lookup.setdefault((i, l), []).append((x, z, width[j]))
            accepted.append((x, floor[j]-.065, z, height[j], width[j], turns[j], *colours[j]))
            stat[group] += 1
    stat['shiba'] = shiba_screen(ground, roads, street, accepted)
    stat['moat_groves'] = moat_groves(ground, roads, street, accepted)
    with path.open('w', encoding='utf8', newline='') as f:
        out = csv.writer(f, lineterminator='\n')
        out.writerow(['x', 'y', 'z', 'height', 'width', 'turn', 'r', 'g', 'b'])
        for row in accepted:
            out.writerow([f'{v:.4f}' for v in row])
    return dict(stat)
