"""Shuto side decks. Preserve mapped links and resolve the vertical order of each route."""
import csv
import hashlib
import itertools
import math
import sys
from collections import defaultdict
from dataclasses import dataclass
from pathlib import Path

import numpy as np
import pyproj
import shapely as sh
from circuit import SHUTO, right, unit
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree

sys.path.append(str(SHUTO/'alignment'))
import route

GRAPH = '5e23061196ce32dc4bd74c302b884c2cd44d799a3bf93cb4fc26efb61152aa03'
TABLE = Path(__file__).with_name('branches.csv')


def ease(x):
    t = np.clip(x, 0., 1.)
    return t*t*(3.-2.*t)


def interp(values, t):
    return PchipInterpolator(np.linspace(0, 1, len(values)), values)(t)


def limit_grade(points, levels, grade=.093):
    """Centre the small, local adjustments needed at steep survey joins."""
    s = np.r_[0., np.cumsum(np.linalg.norm(np.diff(points, axis=0), axis=1))]
    ramp = grade*s

    def lower(y):
        forward = np.minimum.accumulate(y-ramp)+ramp
        backward = np.minimum.accumulate((y+ramp)[::-1])[::-1]-ramp
        return np.minimum(forward, backward)

    return (lower(levels)-lower(-levels))*.5


def split_road(c):
    """Remove the clockwise GSI cycle and split the remainder at real junctions."""
    source = route.DATA/'check_2026.csv'
    if hashlib.sha256(source.read_bytes()).hexdigest() != GRAPH:
        raise ValueError('Branch numbers require a review after a map update')
    line = sh.LineString(np.loadtxt(route.DATA/'national.csv', skiprows=1,
                                    delimiter=',', usecols=(1, 2)))
    loop = route.circuit(line, source)[0]
    edges = np.loadtxt(source, skiprows=1, delimiter=',')
    ends = edges[:, :4].astype(int).reshape(-1, 2, 2)
    route.stitch(ends)
    vertices, inverse = np.unique(ends.reshape(-1, 2), return_inverse=True, axis=0)
    scale = math.tau*6378137/65536
    merc = (vertices/4096-32768)*[scale, -scale]
    en = np.column_stack(pyproj.Transformer.from_crs(3857, 6677, always_xy=True).transform(*merc.T))
    idx = cKDTree(en).query(sh.get_coordinates(loop))[1]
    ring = {tuple(sorted(pair)) for pair in itertools.pairwise(idx)}
    adjacency = defaultdict(dict)
    for i, (a, b) in enumerate(inverse.reshape(-1, 2)):
        if tuple(sorted((a, b))) not in ring:
            adjacency[a][b] = adjacency[b][a] = i
    course = set(idx)

    def terminal(v):
        return v in course or len(adjacency[v]) != 2

    seen, segments = set(), []
    xy = c.local(*en.T)
    for v in sorted(adjacency):
        if not terminal(v):
            continue
        for b, i in sorted(adjacency[v].items()):
            if i in seen:
                continue
            path = [v, b]
            seen.add(i)
            while not terminal(b):
                nxt, j = next((k, j) for k, j in adjacency[b].items() if k != path[-2])
                if j in seen:
                    break
                seen.add(j)
                path.append(nxt)
                b = nxt
            d, _ = c.tree.query(xy[path])
            g = sh.LineString(xy[path])
            if min(d) <= 310 and g.length >= 2:
                segments.append(g)
    if len(segments) != 106 or len(seen)+len(ring) != len(edges):
        raise ValueError('Incomplete GSI network')
    return segments


class Floor:
    def __init__(self, path):
        with np.load(path) as data:
            tri = np.concatenate([data[k] for k in data.files])
        self.tree = sh.STRtree(sh.polygons(tri[:, :, :2]))
        self.origin = tri[:, 0]
        self.n = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])

    def nearest(self, points, guide, tolerance=.81):
        a, b = self.tree.query(sh.points(points), predicate='intersects')
        p, n = self.origin[b], self.n[b]
        h = p[:, 2] - ((points[a]-p[:, :2])*n[:, :2]).sum(axis=1)/n[:, 2]
        distance = abs(h-guide[a])
        result = np.full(len(guide), np.nan)
        for j in np.argsort(-distance):
            if distance[j] < tolerance:
                result[a[j]] = h[j]
        return result


@dataclass
class Deck:
    name: str
    type: str
    xy: np.ndarray
    y: np.ndarray
    w: np.ndarray
    observed: int = 0
    samples: int = 0
    tracks: int = 0
    railway: str = ''

    def __post_init__(self):
        self.w = np.broadcast_to(self.w, (len(self.xy),)).copy()
        self.s = np.r_[0., np.cumsum(np.linalg.norm(np.diff(self.xy, axis=0), axis=1))]
        if np.min(np.diff(self.s)) < .025:
            raise ValueError('Collapsed station in '+self.name)
        tangent = unit(np.diff(self.xy, axis=0))
        t = np.concatenate((tangent[:1], unit(tangent[1:]+tangent[:-1]), tangent[-1:]))
        self.tangent = t
        self.right = right(t)
        # The modest miter limit avoids bulging kerbs on the tightest gore corners.
        align = (t[:-1]*tangent).sum(axis=1)
        self.cross = self.right / np.maximum(.90, np.r_[align, 1.])[:, None]

    def at(self, s):
        p = np.stack([np.interp(s, self.s, v) for v in self.xy.T], axis=1)
        t = unit(np.stack([np.interp(s, self.s, v) for v in self.tangent.T], axis=1))
        return p, t, np.interp(s, self.s, self.y), np.interp(s, self.s, self.w)


def gsi_decks(c, work):
    network = split_road(c)
    floor = Floor(work/'bridges.npz')
    with TABLE.open(encoding='utf8', newline='') as stream:
        records = list(csv.DictReader(stream))
    for row in records:
        key = int(row['id'])
        line = network[key]
        side = row['side']
        width = float(row['width_m'])
        n = math.ceil(line.length/1.75)+1
        t = np.linspace(0., 1., n)
        xy = sh.get_coordinates(sh.line_interpolate_point(line, t, normalized=True))
        xy = gaussian_filter1d(xy, 1.65, axis=0, mode='nearest')
        xy[[0, -1]] = np.asarray(line.coords)[[0, -1]]
        st, lat, i = c.project(xy)
        cy = c.sample(st, c.y)
        cw = c.sample(st, c.half)
        guide = interp(np.fromstring(row['tp_knots_m'], sep=' '), t)
        y = guide.copy()
        observed = floor.nearest(xy, guide)
        if row['source'] == 'P':
            ok = np.isfinite(observed)
            y[ok] += .62*(observed[ok]-guide[ok])
        w = np.full(len(t), width)
        if side in ('L', 'R', 'IL', 'EL') and width < 7.6:
            if abs(lat[0]) < 5.1:
                w *= .23+.77*ease(t*line.length/36.)
            if abs(lat[-1]) < 5.1:
                w *= .23+.77*ease((1.-t)*line.length/36.)
        reserve = cw+1.44+w*.5
        # Resolve shared GSI centerlines at merge noses before sweeping the
        # visual carriageway. The layer transitions are local to each junction.
        goal = lat.copy()
        if side in ('L', 'R', 'IL', 'EL'):
            sign = 1 if side == 'R' else -1
            goal = sign*np.maximum(reserve, lat*sign)
            if side == 'EL':
                goal += 2.6*ease((t-.83)*6)
        elif side == 'SW':
            goal = np.minimum(lat, -reserve)*(1.-ease((t-.45)*5.))+lat*ease((t-.45)*5.)
            y = np.minimum(y, cy-3.+13.*(1.-ease((t-.45)*4.)))
        elif side in ('IU', 'TU'):
            # Ichi-no-hashi and Tanimachi have a second path *above* a lower
            # road with almost identical plan coordinates.
            high = np.clip((12.-abs(lat))*.5, 0., 1.)
            y += np.maximum(0., cy+7.45-y)*high
        elif side == 'MY':
            # Route 4 ramp rises out of the shared open cut at Miyakezaka.
            blend = ease((st-4765.)/39.)
            goal = np.minimum(lat, -reserve)*(1.-blend) + (lat+2.0)*blend
            goal += np.where(st < 4800, 0., -.4)
            # Grade through the portal instead of making the route follow a
            # sudden minimum-clearance step as it crosses the highway edge.
            portal = PchipInterpolator([4625., 4690., 4755., 4784., 4830.],
                                       [10.4, 14.55, 19.55, 20.71, 22.17])
            y = np.maximum(y, portal(np.clip(st, 4625., 4830.)))
        elif side == 'EK':
            goal += np.maximum(0., reserve-lat)*(1.-ease((t-.59)*6.))
        elif side == 'HA':
            goal += np.maximum(0., reserve-lat)*(1.-ease((t-.082)*18.))
            y += np.maximum(0., cy+7.22-y)*ease((t-.035)*18.)*(1.-ease((t-.235)*8.))
        elif side != 'F':
            raise ValueError(side)
        xy += (goal-lat)[:, None]*c.right[i]
        # Smooth the projected joins, preserving the endpoint and its vertical level.
        xy = gaussian_filter1d(xy, 1.35, axis=0, mode='nearest')
        y = gaussian_filter1d(y, 1.6, mode='nearest')
        visible = c.tree.query(xy)[0] < 313.
        distance = np.r_[0., np.cumsum(np.linalg.norm(np.diff(xy, axis=0), axis=1))]
        # The road layer generally faces the driver for only a few seconds.
        # Keep 7 m samples around interchanges and use coarser steps at distance.
        sel = np.flatnonzero(visible)
        if not len(sel):
            continue
        steps = [sel[0]]
        for k in sel[1:-1]:
            if distance[k]-distance[steps[-1]] >= (10. if abs(lat[k]) > 100. else 6.35):
                steps.append(k)
        if distance[sel[-1]]-distance[steps[-1]] < 1.15:
            steps.pop()
        steps.append(sel[-1])
        yield Deck(row['area']+'-'+str(key), 'branch', xy[steps],
                   limit_grade(xy[steps], y[steps]), w[steps],
                   int(np.isfinite(observed).sum()), len(xy))


def inner_decks(c):
    """Counterflow of the C1. The GSI symbol can represent both directions."""
    def section(lo, hi, step=7.8):
        s = np.linspace(lo, hi, math.ceil((hi-lo)/step)+1)
        return s, c.sample(s, c.half), c.sample(s, c.y)

    def road(name, s, lateral, h, w):
        return Deck(name, 'inner', c.position(s, lateral), h, w)

    s, half, h = section(-114., 3758., 6.4)
    base = half+5.77
    lateral = base.copy()
    # Iikura has a visible continuous deck across both tunnel mouths.
    known = (c.s >= 1445.) & (c.s <= 3105.) & np.isfinite(c.upper)
    upper = gaussian_filter1d(c.upper[known], 2.45, mode='nearest')
    shift = np.interp(s, [1160, 1278, 1345, 1392, 1446, 1498, 1600, 1734, 1864,
                          1990, 2088, 2216, 2300, 2500, 2710, 2833, 2980, 3054, 3105, 3155, 3250],
                      [10.9, 13.5, 13.4, 10.6, 3.6, .4, .2, 1.7, 1., 2.3, 1., -1.7, -2.2,
                       -1.9, -1.4, -2.5, -1., .6, 4.3, 10.8, 10.9])
    region = ease((s-1150.)/40.)*(1.-ease((s-3175.)/90.))
    lateral += (shift-lateral)*region
    h += (np.interp(s, c.s[known], upper)-h)*ease((s-1170.)/232.)*(1.-ease((s-3110.)/229.))
    w = 8.9+1.75*ease((s-1332.)/66.)*(1.-ease((s-3133.)/83.))
    yield road('芝公園・飯倉・谷町', s, lateral, h, w)

    for name, lo, hi in [('霞が関北', 4524., 4852.), ('千鳥ヶ淵', 6002., 6486.),
                         ('北の丸', 6642., 6956.), ('神田橋西', 7494., 7990.),
                         ('常磐橋', 8346., 8638.), ('銀座・築地川', 11078., 11983.)]:
        s, half, h = section(lo, hi)
        lateral = half+5.74
        if name == '千鳥ヶ淵':
            lateral += 2.4*ease((s-6140.)/151.)
        if name == '北の丸':
            lateral += 1.28
            h += (14.6-h)*ease((s-6740.)/202.)
        if name == '銀座・築地川':
            lateral += 1.6
        yield road(name, s, lateral, h, 8.8)

    # The Shiodome ramp exits to street level along the crown of the trench.
    s, half, h = section(12232., 13201.)
    # A separate, much higher footbridge crosses at 12383 m. Continue at
    # the old road's level across this brief gap in the measured upper deck.
    k = (c.s >= 12226.) & (c.s < 12373.) & np.isfinite(c.upper)
    y = np.interp(s, c.s[k], c.upper[k])
    h += (y-h)*(1.-ease((s-12409.)/136.))
    lateral = 2.25 + (half+5.96-2.25)*ease((s-12358.)/69.)
    yield road('汐留・浜離宮', s, lateral, h, 9.2)
