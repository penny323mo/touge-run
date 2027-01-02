"""Build both signed, reversible Hong Kong routes. Input E/N in EPSG:2326, elevation in mPD."""
import argparse
import csv
import json
import math
from pathlib import Path

import numpy as np
from shapely import LineString, Polygon

HERE = Path(__file__).resolve().parent
DATA = HERE / 'data'
SOURCE = 'Hong Kong SAR Government, CSDI Portal. Data rights retained by Government, TD, LandsD, HyD, CEDD and the relevant organisations.'


def table(name):
    return np.genfromtxt(DATA / (name + '.csv'), delimiter=',', names=True, encoding='utf-8')


def mix(values, sigma, circuit=False):
    """Gaussian smoothing in sample units, preserving the straight grade beyond each end."""
    radius = int(math.ceil(3.75 * sigma))
    window = np.exp(-.5 * (np.arange(-radius, radius+1) / sigma)**2)
    window /= window.sum()
    if circuit:
        extended = np.pad(values, radius, mode='wrap')
    else:
        extended = np.pad(values, radius, mode='reflect', reflect_type='odd')
    return np.convolve(extended, window, mode='valid')


def path_metrics(xz, closed):
    if closed:
        v = np.roll(xz, -1, axis=0) - np.roll(xz, 1, axis=0)
    else:
        v = np.gradient(xz, axis=0)
    return np.arctan2(-v[:, 0], -v[:, 1])


def street(raw):
    s = raw['s_m']
    x = raw['e'] - raw['e'][0]
    z = raw['n'][0] - raw['n']
    # Walk towards the centre of the same-level carriageway, not a wider
    # surface road above the tunnel. Keep traffic-node discontinuities local.
    east = raw['mid_e'] - raw['e']
    south = raw['n'] - raw['mid_n']
    weight = np.minimum(1., 2.4 / np.maximum(.001, np.hypot(east, south)))
    line = np.c_[x + east * weight, z + south * weight]
    # The last and first TD links make a dogleg through the Nathan Road
    # intersection. Use the open junction to connect the two carriageways.
    turn = s.copy()
    turn[s > 2500.] -= s[-1]
    anchors = np.array([[-37, 2.08,-36.0], [-26, 2.3,-25.0], [-18, 1.2,-17.4],
                        [-11, .5,-10.0], [-6, 1.8,-5.8], [0, 5.,-3.0],
                        [6, 9.5,-2.65], [13, 14.8,-3.75], [22, 20.,-6.7],
                        [30, 27.,-8.4], [40, 37.,-9.0]])
    blend = np.clip((37.-np.abs(turn))/10., 0., 1.)
    blend = (blend*blend*(3.-2.*blend))[:,None]
    line = line*(1.-blend)+blend*np.column_stack([
        np.interp(turn, anchors[:,0], xy) for xy in anchors[:,1:].T])
    width = np.clip(raw['span_m'] * .5 - .13, 3.22, 7.3)
    return line, raw['z_smooth_mPD'], width


def ridge(raw):
    s = raw['s_m']
    x = raw['e'] - raw['e'][0]
    z = raw['n'][0] - raw['n']
    y = raw['z_ground_mPD'].copy()
    # Five water crossings. Restrict the bridge geometry to its footprint,
    # with road-height anchors outside the abutments. DTM measures the stream.
    decks = table('decks')
    for a, b in [(1634, 1658), (2930, 2964), (4038, 4062), (7494, 7514), (8370, 8424)]:
        mask = (s >= a) & (s <= b)
        valid = (decks['s_m'] > a) & (decks['s_m'] < b)
        height = decks['model_top_mPD'][valid]
        # Opposite carriageway at a slightly different station. Keep surveyed
        # shared deck within the neighbouring height envelope.
        heights = np.r_[y[a//2], height, y[b//2]]
        stations = np.r_[a, decks['s_m'][valid], b]
        assert np.all(np.diff(stations) > 0)
        y[mask] = np.interp(s[mask], stations, heights)

    sides = []
    for side in ('left', 'right'):
        rm, hyd = [raw[key+'_'+side+'_m'] for key in ('rm','hyd')]
        # Discard slip roads, temporary missing kerbs and false centre islands.
        w = np.where((rm > 2.45) & (rm < 7.15), rm, hyd)
        good = (w > 2.45) & (w < 7.15)
        sides.append(np.interp(s, s[good], w[good]))
    l, r = sides
    width = np.clip((l+r) * .5 - .21, 3.35, 5.62)
    shift = np.clip((r-l)*.5, -.85, .85)
    # Never follow a zigzag across a short bus bay.
    shift = mix(shift, 5.)
    forward = path_metrics(np.c_[x, z], False)
    return np.c_[x + shift*np.cos(forward), z - shift*np.sin(forward)], y, width


def bake(name):
    closed = name == 'harbour'
    raw = table(name)
    line, y, width = street(raw) if closed else ridge(raw)
    s = raw['s_m']
    # Filter at a uniform half-metre interval. A TD network turn frequently
    # consists of several lane-change connectors and an abrupt right angle.
    size = round(s[-1] * 2)
    ds = s[-1] / size
    a = np.linspace(0, s[-1], size+int(not closed), endpoint=not closed)

    def sample(v, radius):
        return mix(np.interp(a, s, v), radius/ds, closed)

    sigma = 3.85 if closed else 6.3
    flat = np.column_stack([sample(axis, sigma) for axis in line.T])
    centre = np.column_stack([flat[:, 0], sample(y, 3.8 if closed else 6.8), flat[:, 1],
                              sample(width, 4.8 if closed else 8.)])
    if closed:
        centre = np.vstack((centre, centre[0]))
        a = np.append(a, s[-1])
    dist = np.r_[0., np.cumsum(np.linalg.norm(np.diff(centre[:, [0, 2]], axis=0), axis=1))]
    if closed:
        # Re-space by actual arc length before easing the short, tightly
        # clustered connector nodes at selected urban corners. This also
        # keeps the rail tangent monotone on the inner side of the turn.
        d0 = np.linspace(0., dist[-1], round(dist[-1]*2), endpoint=False)
        sm = np.interp(d0, dist, a)
        target = np.full(len(d0), 2.65)
        for station, radius in [(0., 10.0), (751., 7.0), (1432., 10.6), (2155., 7.55), (2401., 8.3)]:
            delta = abs(sm - station)
            near = np.clip((52.-np.minimum(delta, a[-1]-delta))/29., 0., 1.)
            target += near*near*(3.-2.*near)*(radius-2.65)
        points = np.column_stack([np.interp(d0, dist, v) for v in centre.T])
        for axis in (0,2):
            v = points[:,axis].copy()
            levels = [2.65, 7.0, 7.55, 8.3, 10.0, 10.6]
            kernels = np.array([mix(v, r/d0[1], True) for r in levels])
            # Interpolate between the two bracketing kernels on each row.
            index = np.clip(np.searchsorted(levels,target)-1,0,len(levels)-2)
            factor = (target - np.take(levels,index))/np.diff(levels)[index]
            order = np.arange(len(target))
            points[:,axis] = kernels[index,order]*(1.-factor) + kernels[index+1,order]*factor
        centre = np.vstack((points, points[0]))
        a = np.append(sm, a[-1])
        dist = np.r_[0., np.cumsum(np.linalg.norm(np.diff(centre[:, [0, 2]], axis=0), axis=1))]
    length = dist[-1]
    d = np.linspace(0., length, round(length/2)+1)
    q = np.column_stack([np.interp(d, dist, c) for c in centre.T])
    if closed:
        # Rounding a bend shortens the distance between surveyed heights.
        # Filter again in travelled metres to remove false vertical kinks.
        q[:-1, 1] = mix(q[:-1, 1], 2.55, True)
        q[-1] = q[0]
    stations = np.interp(d, dist, a)
    xz = q[:, [0, 2]]
    points = xz[:-1] if closed else xz
    angles = path_metrics(points, closed)
    if closed:
        turn = np.angle(np.exp(1j*(np.roll(angles,-1)-np.roll(angles,1)))) * .5
    else:
        turn = np.gradient(np.unwrap(angles))
    curvature = turn / d[1]
    if closed:
        angles = np.append(angles, angles[0])
        curvature = np.append(curvature, curvature[0])
    curvature[abs(curvature) < .00145] = 0
    return np.c_[stations, q, angles, d, curvature], raw


def check(name, q, raw):
    s, x, y, z, w, h, d, k = q.T
    route = LineString(q[:, [1, 3]])
    before = LineString(np.c_[raw['e'] - raw['e'][0], raw['n'][0] - raw['n']])
    closed = name == 'harbour'
    assert route.is_ring == closed and route.is_simple and np.all(np.diff(s) > 0)
    assert np.isfinite(q).all() and np.min(w) >= 3.2
    assert abs(d[-1]/s[-1]-1.) < .02 and np.all(abs(np.diff(d)-2.) < .001)
    assert np.max(abs(k)*w) < .7
    assert np.max(abs(np.diff(y)/np.diff(d))) < .15
    # Check the barriers AND their backing, and ensure every cross section
    # continues in the same direction. No inverted ribbon faces.
    for outside in [0., .78]:
        dx = (w + outside) * np.cos(h)
        dz = -(w + outside) * np.sin(h)
        a, b = [np.c_[x + sign*dx, z + sign*dz] for sign in (-1, 1)]
        left, right = LineString(a), LineString(b)
        assert left.is_simple and right.is_simple and left.disjoint(right)
        assert route.disjoint(left) and route.disjoint(right)
        for edge in (a, b):
            assert np.all(((np.diff(edge, axis=0)) * np.diff(q[:, [1, 3]], axis=0)).sum(axis=1) > 0)
    stats = dict(samples=len(q), length_m=d[-1], surveyed_m=s[-1], max_gap_m=route.hausdorff_distance(before),
                 min_width_m=2*w.min(), max_width_m=2*w.max(), tightest_m=1/max(abs(k)),
                 lowest_mPD=y.min(), highest_mPD=y.max(), highest_station_m=s[y.argmax()],
                 peak_grade=max(abs(np.diff(y)/np.diff(d))), closed=closed)
    if closed:
        tunnel = table('underpass')
        gaps = tunnel['roof_z_mPD'] - np.interp(tunnel['s_m'], s, y)
        stats['minimum_roof_m'] = gaps.min()
        stats['max_portal_height_error_m'] = max(abs(np.interp(tunnel['s_m'], s, y)-tunnel['road_z_mPD']))
        assert gaps.min() > 4.7 and y.min() < -5.6
    else:
        assert abs(y.max()-478.65) < 1.5 and abs(s[y.argmax()]-6566.) < 20
        stats['water_decks_mPD'] = {str(c): np.interp(c, s, y) for c in [1644, 2944, 4056, 7504, 8382]}
    return stats


def lighting(name, q, origin):
    """Project LandsD lamp posts onto their own kerb. Keep sources on the
    surface street out of both open cuts, under bridges and out of the race."""
    city = name == 'harbour'
    lights = table(name+'_lamps')
    xz = np.c_[lights['e']-origin[0],origin[1]-lights['n']]
    last = {-1: -100., 1: -100.}
    avoid = table('crossings') if city else []
    roof = table('underpass')['s_m'] if city else None

    def open_median(s):
        return roof is not None and (123. < s < roof[0]-4. or roof[-1]+4. < s < 475.)

    result = []
    for p in xz:
        i = np.argmin(np.sum((q[:,[1,3]]-p)**2,axis=1))
        s,x,_,z,w,h,d = q[i,:7]
        if d < 4 or d > q[-1,6]-4:
            continue
        if city and any(a['cross_start_m']-4<s<a['cross_end_m']+4 for a in avoid):
            continue
        lateral = (p[0]-x)*math.cos(h)-(p[1]-z)*math.sin(h)
        if city and 105 < s < 482:
            # LPO points on the median of the *open* ramps. Do not project
            # surface lamps over the deck down into the tunnel. Sit these
            # shafts on the 39 cm wide cap shared by both carriageways.
            if open_median(s) and .30 < lateral-w < .85:
                result.append((int(i),1,round(w+.225,3)))
            continue
        side = 1 if lateral>0 else -1
        gap = abs(lateral)-w
        if gap < -1.7 or gap > (5 if city else 3.5):
            continue
        result.append((int(i),side,round(w+np.clip(gap,.85,2.15 if city else 1.08),3)))
    lamps = []
    for i,side,x in sorted(result):
        if q[i,6]-last[side] < 10.:
            continue
        lamps.append([i,side*x])
        last[side] = q[i,6]
    assert lamps
    for i,x in lamps:
        if city and 105 < q[i,0] < 482:
            assert open_median(q[i,0]) and .21 < x-q[i,4] < .24
        else:
            assert abs(x)-q[i,4] > .84
    return lamps


def export(out, data):
    out.mkdir(exist_ok=True, parents=True)
    data.mkdir(exist_ok=True, parents=True)
    stats = {}
    for name, key in [('harbour', 'trk16'), ('twisk', 'trk17')]:
        q, raw = bake(name)
        record = stats[key] = check(name, q, raw)
        print(key, json.dumps(record, default=float))
        np.savetxt(out / (key+'.csv'), q[:, :7], delimiter=',', header='s,x,y,z,w,h,d',
                   comments='', fmt='%.7f')
        path = dict(source='https://portal.csdi.gov.hk/csdi-webpage/doc/TNC', attribution=SOURCE,
                    origin=[raw['e'][0], raw['n'][0]], length=round(record['length_m'], 5),
                    closed=record['closed'])
        if path['closed']:
            path['covered'] = np.interp([235.75,364.25], q[:,0], q[:,6]).round(3).tolist()
        path['lamps'] = lighting(name,q,path['origin'])
        record['lamp_posts'] = len(path['lamps'])
        path['samples'] = np.column_stack([q[:, 1:5].round(4), q[:, [5,7]].round(7)]).tolist()
        (data/(key+'.json')).write_text(json.dumps(path, separators=(',', ':'))+'\n')
    (out/'geometry.json').write_text(json.dumps(stats,indent=2)+'\n')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('out', type=Path, help='work dir for scenery generators and station metrics')
    cli.add_argument('--resources', type=Path, default=HERE.parents[1]/'game/resources')
    opt = cli.parse_args()
    export(opt.out, opt.resources)
