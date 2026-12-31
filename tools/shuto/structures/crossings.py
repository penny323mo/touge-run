"""Cross-street, railway and canal spans, using surveyed chainages in metres."""
import math

import numpy as np
import shapely as sh
from circuit import spans, unit
from network import Deck, ease, limit_grade
from scipy.ndimage import gaussian_filter1d

# Centre chainage, nominal full width and level of the lower bridge over water.
# Tokyo road symbols describe width classes. Span widths are an artistic fit.
CANAL = (
    (107., 27., 4.1), (257., 14., 3.7), (531., 24., 4.5), (998., 23., 5.1),
    (1323., 14.2, 5.1), (1527., 4.3, 4.4), (7295., 21., 5.7), (7479., 21., 4.5),
    (7844., 24.3, 5.4), (8073., 22.7, 5.1), (8415., 31.5, 4.7), (8650., 24.8, 3.6),
    (8726., 21.8, 4.2), (8886., 8.2, 3.2), (9022., 42.2, 4.65), (9245., 26.1, 6.1)
)


def rail_corridor(c, ground, st, lo, hi, count):
    """Fit a shared axis to all tracks of a corridor in the GSI RailTrCL layer."""
    q, r, t = c.position(st), c.sample(st, c.right), c.sample(st, c.dir)
    lines = [g for code, _, geom in ground.rail if (code == 2813) == (count == 2)
             for g in sh.get_parts(geom) if g.length > .2]
    x = np.arange(lo, hi+1., 5.)
    a = q+x[:, None]*r
    probes = sh.linestrings(np.stack((a-t*239., a+t*239.), axis=1))
    i, j = sh.STRtree(lines).query(probes)
    points, keys = sh.get_coordinates(sh.intersection(probes[i], np.asarray(lines)[j]),
                                      return_index=True)
    delta = (points-q)@t
    samples = np.full(len(x), np.nan)
    for k in range(len(x)):
        u = np.sort(delta[i[keys] == k])
        # Adjacent vector tiles contain near-duplicate strokes near the edge.
        if not len(u):
            continue
        u = u[np.r_[True, np.diff(u) > .6]]
        if len(u) == count:
            samples[k] = np.median(u)
    valid = np.isfinite(samples)
    if valid.mean() < .66:
        raise ValueError(f'Insufficient railway coverage at {st}')
    # Interpolate the brief cartographic breaks under C1. Keep linear slopes
    # at the two ends when filtering the remaining quantisation steps.
    offset = np.interp(x, x[valid], samples[valid])
    trend = np.linspace(offset[0], offset[-1], len(x))
    offset = trend+gaussian_filter1d(offset-trend, 1.07, mode='nearest')
    path = a+offset[:, None]*t
    d = np.r_[0., np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    h = np.linspace(0., d[-1], math.ceil(d[-1]/(10. if count == 2 else 17.))+1)
    points = np.column_stack([np.interp(h, d, v) for v in path.T])
    return points, h-np.interp(0., x, d)


def shiodome_axis(rail, z, count):
    """Fit the two north/south rail corridors west of the Hamarikyu bend."""
    # GSI splits the individual tracks at tile edges and sometimes draws
    # a turnout or a second copy of the same line along the boundary.
    lines = [g for code, _, geom in rail if (code == 2813) == (count == 2)
             for g in sh.get_parts(geom) if g.length > .2]
    probes = sh.linestrings(np.stack([np.column_stack((np.full(len(z), x), z))
                                     for x in (185., 386.)], axis=1))
    i, j = sh.STRtree(lines).query(probes)
    points, keys = sh.get_coordinates(sh.intersection(probes[i], np.asarray(lines)[j]),
                                      return_index=True)
    x = np.full(len(z), np.nan)
    for k in range(len(z)):
        hits = np.sort(points[i[keys] == k, 0])
        if not len(hits):
            continue
        hits = hits[np.r_[True, np.diff(hits) > .6]]
        if count <= len(hits) <= count+1:
            x[k] = .5*(hits[0]+hits[-1])
    good = np.flatnonzero(np.isfinite(x))
    if len(good) < .8*len(z) or good[0] != 0 or good[-1] != len(z)-1:
        raise ValueError(f'Insufficient Shiodome coverage for {count} tracks')
    return np.column_stack((np.interp(np.arange(len(z)), good, x[good]), z))


def crossings(c, ground):
    street = [g for _, _, geom in ground.street for g in sh.get_parts(geom) if g.length > 3.]
    tree = sh.STRtree(street)

    def axis(st):
        centre = c.position(st)
        r = c.sample(st, c.right)
        point = sh.Point(centre)
        matches = []
        for i in tree.query(point, predicate='dwithin', distance=24.):
            g = street[i]
            u = g.project(point)
            near = np.asarray(g.interpolate(u).coords[0])
            a, b = g.interpolate(max(0., u-4)), g.interpolate(min(g.length, u+4))
            direction = unit(np.asarray(b.coords[0])-a.coords[0])
            if abs(direction@r) < .54:
                continue
            matches.append((np.linalg.norm(near-centre)+5.*(1.-abs(direction@r)), i,
                            direction*np.sign(direction@r)))
        return min(matches, key=lambda m: m[:2])[2] if matches else r

    for st, w, level in CANAL:
        u = axis(st)
        length = 50. if st < 2000. else 83.
        along = np.linspace(-length*.5, length*.5, 9)
        p = c.position(st)+along[:, None]*u
        end = np.maximum(ground.y(p[[0, -1]]), level-1.65)
        y = level + (np.interp(along, along[[0, -1]], end)-level)*ease((abs(along)/length-.3)*5.)
        yield Deck('河橋-'+str(int(st)), 'canal', p, limit_grade(p, y, .08), w)

    for group in spans(c.cover == 'overpass'):
        start, stop = c.s[group[0]], c.s[group[-1]]
        st = (start+stop)*.5
        if st >= 12200:
            continue
        u = axis(st)
        dot = abs(c.sample(st, c.right)@u)
        # Span the survey stations including the half-sample at each end.
        w = max(4.2, (stop-start+3.1)*dot)
        left, right_end = (-27., 35.) if st > 6900 else (-23., 27.)
        stations = np.linspace(left, right_end, 11)
        p = c.position(st)+stations[:, None]*u
        y = np.median(c.upper[group])
        # A consistent ceiling height leaves room for steel ribs and the game
        # camera. Some lower bridge surveys have only 5.52 m deck-to-deck.
        top = np.max(c.y[(c.s > start-9.) & (c.s < stop+9.)])
        y = max(y, top+6.83)
        end = np.maximum(ground.y(p[[0, -1]]), y-1.45)
        h = y+(np.interp(stations, [left, right_end], end)-y)*ease((abs(stations)-17.)/18.)
        yield Deck('跨線橋-'+str(round(st)), 'cross', p, limit_grade(p, h, .08), w)

    # Short upper layers without a full cross-street road symbol. First the
    # covered walkway across Shiodome, then the Takeshiba pedestrian deck.
    for st, h, w, skew in ((12383., 17.26, 14.1, -.11), (13102., 18.72, 8.4, -.06)):
        u = unit(c.sample(st, c.right)+c.sample(st, c.dir)*skew)
        p = c.position(st)+np.linspace(-107., 92., 18)[:, None]*u
        y = np.full(len(p), h)
        yield Deck('步道-'+str(round(st)), 'walk', p, y, w)

    # JR tracks go under C1 along the Nihonbashi River and near the start.
    # The bay transit lines cross over C1. The second elevated line at 13689
    # also has a PLATEAU soffit at TP +20.3 to +20.9, independent of the road.
    for st, height, width, count, lo, hi, fall, kind in (
            (8359., 9.66, 46.8, 10, -155., 200., .008, 'jr'),
            (13737., 5.27, 36.8, 8, -260., 170., .003, 'jr'),
            (12941., 18.36, 9.5, 2, -190., 130., .006, 'yurikamome'),
            (13689., 21.66, 5.9, 2, -245., 195., -.009, 'monorail')):
        p, along = rail_corridor(c, ground, st, lo, hi, count)
        level = height+along*fall
        if kind == 'yurikamome':
            # Follow the tight turn back towards Shiodome rather than ending
            # the guideway in mid-air beside the driver's sightline.
            z = np.r_[-526., -530., -536., -544., -553., -563., -575.,
                      np.linspace(-592., -1030., 15)]
            extension = shiodome_axis(ground.rail, z, 2)
            p = np.vstack((p, extension))
            level = np.r_[level, level[-1] + (z-z[0])*.003]
        yield Deck('軌道-'+str(int(st)), 'rail', p, level, width, tracks=count, railway=kind)

    # The six conventional and two high-speed tracks share a low viaduct.
    # As for the other secondary decks, level and width are scenic estimates.
    z = np.linspace(-1020., -502., 17)
    p = shiodome_axis(ground.rail, z, 8)
    yield Deck('汐留・鉄道', 'rail', p, 8.6-.003*(z+780.), 36.8,
               tracks=8, railway='jr')
