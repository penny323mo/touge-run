"""Read back the shipped offline geometry, including actual neighbouring triangles."""
import argparse
import hashlib
import json
from pathlib import Path
import sys

import numpy as np
from PIL import Image
import shapely as sh

# Import the same prism test as the neighbouring roads. Give the mainline
# Survey precedence over the independent bridge survey of the same filename.
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'structures'))
sys.path.insert(0, str(Path(__file__).resolve().parents[1]/'road'))
from survey import Survey
from structure import CAP, FASCIA
from circuit import Circuit
from verify import boxes, collisions, touches

from lettering import GUTTER, PAGE, rectangle_uv
from route_signs import separations, timetable


def read_mesh(path):
    with np.load(path, allow_pickle=False) as mesh:
        p, n, uv, c, i = [mesh[k] for k in ('p', 'n', 'uv', 'c', 'i')]
    assert i.ndim == 2 and i.shape[1] == 3 and i.dtype == np.int32
    assert 10_000 <= len(i) <= 25_000 and i.min() == 0 and i.max() == len(p)-1
    for arr, width in ((p, 3), (n, 3), (uv, 2), (c, 4)):
        assert arr.shape == (len(p), width)
        assert arr.dtype == np.float32 and np.isfinite(arr).all()
    assert abs(np.linalg.norm(n, axis=1)-1).max() < 1.e-5
    assert uv.min() >= 0 and uv.max() <= 1
    assert c[:, :3].min() >= 0 and c[:, :3].max() <= 1
    assert np.array_equal(np.unique(c[:, 3]), [0, 2, 3])
    assert (np.ptp(c[i, 3], axis=1) == 0).all()
    tri = p[i].astype(float)
    normal = np.cross(tri[:, 2]-tri[:, 0], tri[:, 1]-tri[:, 0])
    area = np.linalg.norm(normal, axis=1)
    assert area.min() > 1.e-4 and np.all((normal*n[i[:, 0]]).sum(axis=1) > .995*area)
    return tri, n[i[:, 0]], uv[i[:, 0]], c[i[:, 0], 3]


def check_sheet(path, rects):
    im = np.asarray(Image.open(path))
    assert im.shape == (PAGE, PAGE, 3) and path.stat().st_size < 2*1024**2
    for x, y, w, h in rects.values():
        crop = im[y:y+h, x:x+w]
        assert np.max(crop)-np.min(crop) > 150
        padded = im[y-GUTTER:y+h+GUTTER, x-GUTTER:x+w+GUTTER]
        assert np.array_equal(padded, np.pad(crop, ((GUTTER, GUTTER), (GUTTER, GUTTER), (0, 0)),
                                             mode='edge'))


def read_triangles(path):
    with np.load(path, allow_pickle=False) as data:
        return data['p'][data['i']]


def attached_to(path):
    with np.load(path, allow_pickle=False) as data:
        return data['c'][data['i'][:, 0], 3]


def intersect_segments(a, b, tri):
    """Two-sided Möller–Trumbore. Omit only the camera and target endpoints."""
    ab = b-a
    v, e1, e2 = tri[:, 0], tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0]
    h = np.cross(ab, e2)
    det = (e1*h).sum(axis=1)
    active = np.abs(det)>1.e-7
    f = 1./np.where(active, det, 1.)
    u = ((a-v)*h).sum(axis=1)*f
    q = np.cross(a-v, e1)
    w = (ab*q).sum(axis=1)*f
    d = (e2*q).sum(axis=1)*f
    return active & (u >= 0.) & (w >= 0.) & (u+w <= 1.) & (d > .0001) & (d < .99999)


class Scene:
    def __init__(self, tri):
        self.tri = tri
        self.index = sh.STRtree(boxes(tri))
        self.low = tri[:, :, 1].min(axis=1)
        self.high = tri[:, :, 1].max(axis=1)

    def neighbours(self, geometry):
        a, b = self.index.query(boxes(geometry))
        floor = geometry[:, :, 1].min(axis=1)
        ceiling = geometry[:, :, 1].max(axis=1)
        keep = (floor[a] <= self.high[b]) & (ceiling[a] >= self.low[b])
        return a[keep], b[keep]

    def blockers(self, origin, target):
        a, b = self.neighbours(np.stack([origin, target], axis=1))
        blocked = np.zeros(len(origin), dtype=bool)
        for i in range(0, len(a), 50_000):
            j, k = a[i:i+50_000], b[i:i+50_000]
            hit = intersect_segments(origin[j], target[j], self.tri[k].astype(float))
            blocked[j[hit]] = True
        return blocked

    def contacts(self, tri):
        a, b = self.neighbours(tri)
        hit = touches(tri[a], self.tri[b].astype(float), top=0., under=0.)
        return a[hit], b[hit]


def sightlines(q, scenes, groups, tri, uv, kind, normals, rects):
    """Both low and high eyes. Check view rays against faces, not just waypoint gaps."""
    origins, targets, samples = [], [], {}
    marked = np.zeros(len(q.s), dtype=bool)
    minimum_gate_gap = minimum_light_gap = minimum_cover_gap = np.inf
    for g in groups:
        a, b = g['start'], g['end']
        face_kind = 3 if g['kind'] == 'turn' else 2
        assert np.isin(kind[a:b], (0, face_kind)).all()
        printed = a+np.flatnonzero(kind[a:b:2] == face_kind)*2
        d = g['direction']
        assert len(printed)
        if g['kind'] == 'turn':
            i = int(round(g['first']/q.s[1]))
            j = int(round(g['last']/q.s[1]))
            side = g['side']
            assert j-i == len(printed) == g['panels']*2
            assert (q.k[i:j+1]*side>0).all()
            assert np.min(abs(q.s[i:j+1, None]-timetable(q))) > 30
            assert (np.sum(normals[printed]*(-side*q.r[i:j]), axis=1) > .98).all()
            assert g['arrow'] == ('left' if d*side > 0 else 'right')
            marked[i:j+1] = True
            rect = rects[g['arrow']]
            assert np.all(uv[printed, 0] >= rect[0]/PAGE)
            assert np.all(uv[printed, 0] <= (rect[0]+rect[2])/PAGE)
            start = q.s[i] if d == 1 else q.s[j]
            panel = printed[:8] if d == 1 else printed[-8:]
            label = f"turn-{round(start)}"
            distances = (20, 40)
            aim = tri[panel].mean(axis=1)
        else:
            start = g['station']
            i = int(round(start/q.s[1]))
            timing, light, roof = separations(q, start)
            minimum_gate_gap = min(timing, minimum_gate_gap)
            minimum_light_gap = min(light, minimum_light_gap)
            assert timing > 30 and light > 5.
            is_gate = g['kind'] == 'gantry'
            if is_gate:
                minimum_cover_gap = min(minimum_cover_gap, roof)
                assert roof > 27. and abs(g['metres']-g['distance']) < 20.
                assert g['destination'] not in {'新富町', '常磐橋', '汐留JCT', '神田橋JCT'}
                assert len(printed) == 1+int(g['advisory'])
            shield = 'shield' if d == 1 else 'reverse_shield'
            if is_gate:
                keys = [str(d)+'/'+g['name']]
            elif g['kind'] == 'confirmation':
                minimum_cover_gap = min(minimum_cover_gap, roof)
                assert roof > 27. and len(printed) == 2
                keys = [shield, 'mainline']
            elif g['kind'] == 'riverside':
                assert len(printed) == 1 and g['title'] in ('bridge', 'origin')
                keys = [g['title']]
            else:
                assert g['kind'] == 'marker' and len(printed) == 1
                keys = [shield]
            assert np.min(normals[printed]@(-q.f[i]*d)) > .999
            aims = []
            for panel, key in zip(printed, keys):
                assert np.allclose(uv[panel], rectangle_uv(rects[key])[0])
                corners = np.vstack([tri[panel], tri[panel+1, 2]])
                assert (corners[1]-corners[0]) @ (q.r[i]*d) > 0
                assert corners[0, 1] > corners[3, 1]
                centre = corners.mean(axis=0)
                aims.append(np.vstack((centre, centre+(corners-centre)*.90)))
            aim = np.concatenate(aims)
            if is_gate or g['kind'] == 'confirmation':
                label = g.get('destination', f"mainline-{round(start)}")
                distances = (35, 60, 90, 120)
            else:
                label = f"shield-{round(start)}" if g['kind'] == 'marker' else g['title']
                distances = (25, 40)
        assert label not in samples, label
        samples[label] = []
        for distance in distances:
            eye = round(((start-d*distance) % q.length)/q.s[1])
            for height in [1.15, 2.85]:
                source = q.p[eye]+np.array([0., height, 0.])
                delta = aim-source
                # In the camera's forward hemisphere, within 38 degrees.
                in_view = delta@(q.f[eye]*d) > .788*np.linalg.norm(delta, axis=1)
                first = len(origins)
                targets.extend(aim)
                origins.extend([source]*len(aim))
                samples[label].append((distance, height, first, in_view))
    assert marked[abs(q.k) >= .01].all()
    a, b = np.array(origins), np.array(targets)
    visible = ~np.logical_or.reduce([scene.blockers(a, b) for scene in scenes])
    result, counts = {}, {}
    for label, checks in samples.items():
        views = {}
        turn = label.startswith('turn')
        category = 'arrow' if turn else ('badge' if label.startswith('shield') else 'gantry')
        if label in ('bridge', 'origin'):
            category = 'riverside'
        elif label.startswith('mainline-'):
            category = 'confirmation'
        for distance, height, first, in_view in checks:
            clear = in_view & visible[first:first+len(in_view)]
            # At least one of the first few outside-wall markers, or the text
            # centre and all four inset corners of a main or side board.
            passed = bool(clear.any() if turn else clear.all())
            tested = counts.setdefault(category, {}).setdefault(str(distance), [0, 0])
            tested[0] += int(passed)
            tested[1] += 1
            required = 60 if category in ('gantry', 'confirmation') else checks[0][0]
            if not passed and distance <= required:
                raise AssertionError(('near view occluded', label, distance, height, clear))
            if passed:
                views[str(height)] = distance
        result[label] = views
    return dict(views=result, pass_and_total=counts, rays=len(a), severe_samples=int(np.sum(abs(q.k) >= .01)),
                gate_separation=round(minimum_gate_gap, 2),
                lamp_separation=round(minimum_light_gap, 2),
                roof_separation=round(minimum_cover_gap, 2))


def audit(source, road, out):
    q = Survey(source)
    c = Circuit(source/'alignment'/'centre.csv', source/'elevation'/'profile.csv')
    placements = json.loads((out/'placements.json').read_text())
    check_sheet(out/'atlas.png', placements['rects'])
    # Keep cuttings and parapets in the visibility test. Only the socket
    # shoes and batten bases are designed to meet these meshes.
    deck = Scene(read_triangles(road/'deck.npz'))
    bores = Scene(read_triangles(road/'bores.npz'))
    terrain = Scene(read_triangles(source/'structures'/'terrain.npz'))
    # Palette buildings can be safely filtered by distance, but their full
    # height must be used for both visibility and clearance near viaducts.
    near = sh.STRtree(boxes(np.stack((q.p[:-1], q.p[1:]), axis=1)))
    parts = []
    for layer in ('district', 'landmarks', 'skyline'):
        faces = read_triangles(source/'architecture'/(layer+'.npz'))
        picked = np.unique(near.query(boxes(faces), predicate='dwithin', distance=28.)[0])
        parts.append(faces[picked])
    city = Scene(np.concatenate(parts))
    report = {'atlas_bytes': (out/'atlas.png').stat().st_size}
    for key, d in [('guidance', 1), ('return', -1)]:
        tri, n, uv, kind = read_mesh(out/(key+'.npz'))
        groups = placements[key]
        assert all(g['direction'] == d for g in groups)
        assert groups[0]['start'] == 0 and groups[-1]['end'] == len(tri)
        assert all(a['end'] == b['start'] for a, b in zip(groups, groups[1:]))
        # Check all road faces including the closing seam. The guard wall and
        # its fixtures can sit outside the surveyed edge, not inside it.
        idx, road_i = collisions(c, tri, margin=.05, top=5.30, under=.1)
        assert not len(idx), (key, idx[:10], q.s[road_i[:10]])
        # Round clearance *down* to the nearest centimetre at each bisection.
        lo, hi = 530, 650
        while hi-lo > 1:
            mid = (hi+lo)//2
            hit, _ = collisions(c, tri, margin=.05, top=mid/100, under=.1)
            if len(hit):
                hi = mid
            else:
                lo = mid
        clear_cm = lo
        assert 530 <= clear_cm < 560  # Expect first contact on a sign's bottom trim.
        for name, scene in [('local streets and bridges', terrain), ('buildings', city)]:
            contacts, _ = scene.contacts(tri)
            if len(contacts):
                raise AssertionError((key, name, len(contacts),
                                      [g for g in groups if np.any(
                                          (contacts >= g['start']) & (contacts < g['end']))]))
        # There must be no intrusion by the signs into the screens or tunnels.
        # Sockets meet the deck below one metre and the retaining wall cap
        # at its interpolated height. Check all of the pieces above the mounts.
        for name, scene in [('deck', deck), ('bores', bores)]:
            contacts, other = scene.contacts(tri)
            materials = attached_to(road/(name+'.npz'))[other]
            for g in groups:
                hit = (contacts >= g['start']) & (contacts < g['end'])
                if not hit.any():
                    continue
                if g['kind'] == 'turn':
                    assert name == 'deck' and np.all(materials[hit] == CAP)
                    # A board overlaps the parapet cap by 9 mm at its foot.
                    # A hit on the top of the noise screen is never a socket.
                    lo = int(round(g['first']/q.s[1]))
                    hi = int(round(g['last']/q.s[1]))
                    assert np.all(scene.high[other[hit]] <= q.y[lo:hi+1].max()+1.12)
                    continue
                i = round(g['station']/q.s[1])
                cut = g.get('cut', False)
                barrier = g.get('barrier', False)
                expected = CAP if cut else FASCIA
                if barrier:
                    assert cut and name=='deck', (name, g)
                assert np.all(materials[hit] == expected), (name, g, materials[hit][:4])
                # Deep cuts mount on the .92 m inner parapet. Elsewhere
                # the gantry uses the 2.65 m coping or the exposed fascia.
                limit = 2.85 if cut and not barrier else 1.0
                assert (scene.high[other[hit]] < q.y[i]+limit+.17).all(), (name, g)
        sights = sightlines(q, [deck, bores, terrain, city, Scene(tri)], groups, tri, uv,
                            kind, n, placements['rects'])
        gates = [g for g in groups if g['kind'] == 'gantry']
        marks = [g for g in groups if g['kind'] == 'marker']
        panels = [g for g in groups if g['kind'] == 'turn']
        report[key] = dict(triangles=len(tri), stations=len(q.s)-1, intrusions=len(idx),
                           clearance_m=clear_cm/100, overhead=len(gates), sides=len(marks),
                           confirmations=sum(g['kind']=='confirmation' for g in groups),
                           riverside=sum(g['kind']=='riverside' for g in groups),
                           turns=len(panels), chevrons=sum(g['panels'] for g in panels), **sights)
        print(key, len(tri), 'triangles,', len(gates), 'frames,',
              clear_cm, 'cm clear,', sights['rays'], 'approach rays')
    report['sha256'] = {f: hashlib.sha256((out/f).read_bytes()).hexdigest() for f in
                        ('atlas.png', 'guidance.npz', 'return.npz', 'placements.json')}
    (out/'audit.json').write_text(json.dumps(report, indent=2, ensure_ascii=False)+'\n',
                                  encoding='utf-8')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ('source', 'road', 'out'):
        cli.add_argument(arg, type=Path)
    args = cli.parse_args()
    audit(args.source, args.road, args.out)
