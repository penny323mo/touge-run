"""Bake the east waterfront flyovers and the separate promenade footbridge.

Only reads cached public CSDI geometry. No map textures or survey imagery.
"""

import argparse
from hashlib import sha256
import io
import json
from pathlib import Path
import struct
from zipfile import ZipFile

import numpy as np
import shapely as sh

from tools.hk.harbour.survey import Course, Models, decode_gltf, rows
from tools.hk.horizon.far_city import rgb
from tools.hk.horizon.landmarks import indexed
from tools.hk.horizon.survey import ATTRIBUTION
from tools.hk.horizon.verify import require
from tools.hk.streets import features

# Match to TD roads, HyD level-one polygons, and the elevated 3D pedestrian
# line. Separate road carriageways and the promenade are vertically distinct.
BYPASS = "I364971769207063C0"
SPUR = "I366601786307063C0"
WEST, WALK, EAST = "I365681772803063C0", "I366221777603063C0", "I369011779703063C0"
EARTH = "T36000174000106E12"
SECTIONS = {
    BYPASS: ("11-SW-5A", 35074),
    SPUR: ("11-SW-5A", 9649),
    WEST: ("11-SW-5A", 559),
    WALK: ("11-SW-5A", 2377),
    EAST: ("11-SW-5B", 2119),
    EARTH: ("11-SW-5A", 92268),
}


class Engineering(Models):
    """The near-field reader handles archive slice hashes and member CRCs."""

    def entries(self, sheet):
        if sheet not in self.directory:
            directory = (self.folder / f"{sheet}.central").read_bytes()
            require(sha256(directory).hexdigest() == self.sheet_hash[sheet], "Unexpected survey directory")
            tail = (self.folder / f"{sheet}.eocd").read_bytes()
            offset = struct.unpack_from("<I", tail, 16)[0]
            with ZipFile(io.BytesIO(directory + tail)) as archive:
                self.directory[sheet] = {
                    Path(e.filename).name: (e, e.header_offset + offset)
                    for e in archive.infolist()
                    if e.filename.startswith(("INFRASTRUCTURE/", "TERRAIN(TB)/"))
                }
        return self.directory[sheet]

    def triangles(self, key):
        sheet, count = SECTIONS[key]
        doc = self.member(sheet, key + ".gltf")
        buf = self.member(sheet, key + ".bin")
        p, i = decode_gltf(json.loads(doc), buf)
        require(len(i) == count and np.isfinite(p).all(), f"Unexpected survey revision {key}")
        self.used[key] = dict(sheet=sheet, sha256=sha256(doc + buf).hexdigest(), triangles=count)
        return p[i[:, ::-1]]


def pieces(tri):
    """Identify separate piers, deck skins and furniture in a non-indexed export."""
    vertices, labels = np.unique(np.round(tri.reshape(-1, 3), 3), axis=0, return_inverse=True)
    ix = labels.reshape(-1, 3)
    parent = np.arange(len(vertices))
    while True:
        before = parent.copy()
        roots = parent[ix]
        np.minimum.at(parent, roots, roots.min(axis=1)[:, None])
        parent = parent[parent]
        if np.array_equal(before, parent):
            break
    components = parent[ix[:, 0]]
    return np.split(
        np.argsort(components, kind="stable"), np.cumsum(np.unique(components, return_counts=True)[1])[:-1]
    )


def area_normals(tri):
    cross = np.cross(tri[:, 2] - tri[:, 0], tri[:, 1] - tri[:, 0])
    area = np.linalg.norm(cross, axis=1)
    return area, cross / np.maximum(area[:, None], 1.0e-10)


def prepare(tri, key, ledger):
    area, _ = area_normals(tri)
    tri = tri[area > 0.0002]
    # Raised columns can end at a surveyed pavement above our flatter quay.
    # Extend only the bottom ring into the ground or below the water datum.
    piers = 0
    kinds = np.zeros(len(tri), np.int8)
    for ix in pieces(tri):
        q = tri[ix]
        low, high = q.min(axis=(0, 1)), q.max(axis=(0, 1))
        dx, dy, dz = high - low
        span = max(dx, dz)
        if 0.83 < span < 12.0 and dy > 1.5 and low[1] < 8.1 and len(ix) >= 16:
            ring = q[:, :, 1] < low[1] + 0.13
            q[:, :, 1][ring] = np.minimum(q[:, :, 1][ring], 1.02)
            tri[ix] = q
            piers += 1
            kinds[ix] = 1
        elif span < 1.5 or len(ix) < 10:
            kinds[ix] = 2
        elif key == BYPASS and span < 14.0 and low[1] > 10.0 and dy > 1.9 and len(ix) < 150:
            kinds[ix] = 3
    ledger["piers"] = piers
    return tri, kinds


def cluster(tri, key):
    """Join local seams, retaining precise fascia and sign edges by the car."""
    p = tri.reshape(-1, 3)
    if key == BYPASS:
        step = np.select(
            [p[:, 0] < 813.0, p[:, 0] < 965.0, p[:, 0] < 1120.0], [0.043, 0.2, 0.38], default=0.95
        )
    elif key == SPUR:
        step = np.full(len(p), 0.39)
    else:
        step = np.full(len(p), 0.235 if key == EAST else 0.145)
        # Use original vertices where the three promenade pieces touch.
        joints = (abs(p[:, 0] - 818.0) < 2.5) | (abs(p[:, 0] - 1097.0) < 2.5)
        step[joints] = 0.001
    keys = np.c_[step, np.rint(p / step[:, None])]
    _, mapping, counts = np.unique(keys, axis=0, return_inverse=True, return_counts=True)
    means = np.zeros((len(counts), 3))
    np.add.at(means, mapping.ravel(), p)
    means /= counts[:, None]
    return means[mapping.ravel()].reshape(-1, 3, 3)


def clear_rail(tri, course):
    """Ease just the inboard edge of the real west approach beside the game barrier."""
    p = tri.reshape(-1, 3)
    west = (p[:, 0] < 810.0) & (p[:, 2] > -500.0)
    q = p[west][:, [0, 2]]
    nearest = course.index.nearest(sh.points(q))
    a, b = course.pairs[nearest].transpose(1, 0, 2)
    along = b - a
    t = np.sum((q - a) * along, axis=1) / np.maximum(np.sum(along * along, axis=1), 1.0e-10)
    offset = q - (a + along * np.clip(t[:, None], 0.0, 1.0))
    dist = np.linalg.norm(offset, axis=1)
    shift = np.maximum(0.0, course.widths[nearest] + 0.94 - dist)
    require(np.max(shift) < 0.4, "Approach no longer fits between the rail and the waterfront")
    q += offset * (shift / dist)[:, None]
    p[np.flatnonzero(west)[:, None], [0, 2]] = q
    return round(float(shift.max()), 4)


def embankment(ground, axis):
    """Sample the surveyed grade at the south end of the elevated Salisbury spur.

    TD 13381 is the at-grade continuation. The 3D terrain reaches ~10 mPD
    at the joint and ~7 mPD below the bypass. Joining to flat local paving
    at that joint would leave a 4 m air gap.
    """
    centres = np.linspace(0.0, axis.length, 32)
    mid = sh.get_coordinates(sh.line_interpolate_point(axis, centres))
    # Smooth the short survey line segments before forming parallel offsets.
    # Otherwise a sharp change in heading can fold the outer edge over itself.
    fit = np.polyfit(centres, mid, 3)
    smooth = np.column_stack([np.polyval(c, centres) for c in fit.T])
    require(np.linalg.norm(smooth - mid, axis=1).max() < 0.3, "Unexpected bend in the abutment")
    mid = smooth
    direction = np.gradient(mid, axis=0)
    right = np.c_[direction[:, 1], -direction[:, 0]]
    right /= np.linalg.norm(right, axis=1)[:, None]
    mid = np.vstack(
        (
            mid[0] - direction[0] * 4.0,
            mid[0] - direction[0],
            mid,
            mid[-1] + direction[-1] * 2.0,
            mid[-1] + direction[-1] * 7.0,
        )
    )
    right = right[np.clip(np.arange(len(mid)) - 2, 0, len(right) - 1)]
    # The edge is a retaining wall, not another wide sloping lane. A narrow
    # skirt keeps both halves of each wall panel at the same inclination.
    widths = np.r_[-8.83, np.arange(-8.75, 8.76, 1.25), 8.83]
    xz = mid[:, None, :] + widths[None, :, None] * right[:, None, :]
    points = xz.reshape(-1, 2)
    lo, hi = points.min(0), points.max(0)
    q = ground[:, :, [0, 2]]
    tri = ground[((q.max(1) >= lo) & (q.min(1) <= hi)).all(1)]
    n = np.cross(tri[:, 2] - tri[:, 0], tri[:, 1] - tri[:, 0])
    good = n[:, 1] > 0.0001
    tri, n = tri[good], n[good]
    j, k = sh.STRtree(sh.polygons(tri[:, :, [0, 2]])).query(sh.points(points), predicate="intersects")
    a = tri[k, 0]
    y = a[:, 1] - ((points[j] - a[:, [0, 2]]) * n[k][:, [0, 2]]).sum(1) / n[k, 1]
    heights = np.full(len(points), -100.0)
    np.maximum.at(heights, j, y)
    heights = heights.reshape(xz.shape[:2])
    require(heights.min() > 0 and 9.3 < heights[2, 8] < 10.5, "Salisbury grade not supported by terrain")
    # The sides and ends run into the existing ground, leaving no open rim.
    heights[[0, -1], :] = 1.15
    heights[:, [0, -1]] = 1.15
    vertices = np.stack((xz[:, :, 0], heights, xz[:, :, 1]), axis=-1)
    a, b, c, d = vertices[:-1, :-1], vertices[1:, :-1], vertices[1:, 1:], vertices[:-1, 1:]
    faces = np.stack((a, b, c, c, d, a), axis=2).reshape(-1, 3, 3)
    require((area_normals(faces)[1][:, 1] < 0).all(), "Fold in abutment surface")
    faces = faces[:, ::-1]
    return faces


def paint(key, tri, n, kinds):
    up = n[:, 1]
    y = tri[:, :, 1].mean(1)
    rise = np.ptp(tri[:, :, 1], axis=1)
    tone = np.tile(rgb("a7a398"), (len(n), 1))
    mat = np.full(len(n), 10)

    def set_colour(mask, colour, code):
        tone[mask], mat[mask] = rgb(colour), code

    if key == EARTH:
        set_colour(up > 0.93, "666665", 0)
        set_colour(up <= 0.93, "77786b", 10)
    else:
        walk = key in (WEST, WALK, EAST)
        set_colour(up > 0.81, "b6ab93" if walk else "5d6063", 0)
        set_colour(up < -0.28, "706e66", 0)
        set_colour((abs(up) < 0.48) & (rise < 0.56), "72867f" if walk else "969a98", 1)
        set_colour(kinds == 1, "aaa69d", 10)
        set_colour(kinds == 2, "78888c", 1)
        set_colour((kinds == 2) & (y > 15.0) & (rise < 0.21) & (up < -0.21), "ffe2a3", 5)
        set_colour(kinds == 3, "647981", 9)
        if walk:
            set_colour((kinds == 0) & (abs(up) < 0.35) & (rise < 1.7), "4d8190", 1)
    return np.column_stack((tone, mat))


def finish(key, tri, kinds):
    tri = tri.astype(np.float32)
    area, n = area_normals(tri)
    # Exact shared positions in the 3D field. Face culling is conservative
    # for opaque, closed concrete sections. Preserve thin two-sided screens.
    mask = area > 0.001
    if key != EARTH:
        hi = np.array([824.0, 15.0, 36.0])
        lo = np.array([-38.0, -14.0, -917.0])
        facing = np.sum(n * (np.where(n > 0.0, hi, lo) - tri[:, 0]), axis=1) > -1.0
        mask &= facing | (kinds >= 2)
    tri, n, kinds = tri[mask], n[mask], kinds[mask]
    return tri, n, paint(key, tri, n, kinds)


def verify(data, course):
    tri = data["p"][data["i"]].astype(float)
    normals = data["n"][data["i"]]
    area, n = area_normals(tri)
    require(
        np.min(area) > 0.0009 and np.min(np.sum(normals * n[:, None], axis=2)) > 0.999, "Winding or sliver"
    )
    require(all(np.isfinite(x).all() for x in data.values()), "Nonfinite attribute")
    # Convex hulls handle the zero-area projection of vertical surfaces.
    plans = sh.convex_hull(sh.multipoints(tri[:, :, [0, 2]]))
    require(not np.any(sh.intersects(course.clear, plans)), "Structure inside continuous race corridor")
    seg, face = sh.STRtree(plans).query(course.segments, predicate="dwithin", distance=course.widths + 1.4)
    gap = sh.distance(course.segments[seg], plans[face]) - course.widths[seg]
    require(gap.min() >= 0.8, "Insufficient lateral clearance")
    return {"triangles": len(tri), "min_margin_m": round(float(gap.min()), 4), "intrusions": 0}


def build(study, road, output):
    course = Course(road)
    source = Engineering(study)
    omitted = {r["model"] for r in rows(Path(__file__).parents[1] / "data/crossings.csv")}
    require(len(omitted) == 5 and omitted.isdisjoint(SECTIONS), "Duplicate crossing")
    routes = {a["id"]: (a, g) for a, g in features(study / "survey/roads_td.geojson")}
    require(all(routes[key][0]["level"] == 1 for key in (20956, 20958, 31437, 31440)), "Road level changed")
    require(routes[13381][0]["level"] == 0, "Missing ramp continuation")
    blocks = []
    seams = []
    for key in SECTIONS:
        tri = source.triangles(key)
        if key == BYPASS:
            road_faces = {tuple(sorted(map(tuple, t))) for t in tri.round(3)}
        elif key == WALK:
            repeated = np.array([tuple(sorted(map(tuple, t))) in road_faces for t in tri.round(3)])
            source.used[key]["repeated_with_bypass"] = int(repeated.sum())
            tri = tri[~repeated]
        if key == EARTH:
            tri = embankment(tri, routes[13381][1])
            kinds = np.zeros(len(tri), np.int8)
        else:
            tri, kinds = prepare(tri, key, source.used[key])
            tri = cluster(tri, key)
            if key == BYPASS:
                source.used[key]["max_rail_offset_m"] = clear_rail(tri, course)
        tri, n, rgba = finish(key, tri, kinds)
        if key in (WEST, WALK, EAST):
            seams.append(set(map(tuple, tri.reshape(-1, 3))))
        source.used[key]["kept"] = len(tri)
        blocks.append((tri, n, rgba))
    joints = [len(a & b) for a, b in zip(seams, seams[1:])]
    require(min(joints) >= 4, "Promenade pieces no longer meet")
    tri, n, rgba = map(np.concatenate, zip(*blocks))
    # Some footings occur verbatim in the road and promenade layers.
    _, vertex = np.unique(tri.reshape(-1, 3), axis=0, return_inverse=True)
    _, keep = np.unique(np.sort(vertex.reshape(-1, 3), axis=1), axis=0, return_index=True)
    keep.sort()
    data = indexed(tri[keep], n[keep], rgba[keep])
    # Continuous contact shading at the pier feet. A per-face value creates
    # a visible diagonal seam even on a flat concrete wall.
    y = data["p"][:, 1]
    data["c"][:, :3] *= np.clip(0.7 + 0.28 * (y - 3.0) / 5.0, 0.58, 0.98)[:, None]
    record = verify(data, course)
    record.update(
        credit=ATTRIBUTION,
        sections=source.used,
        shared_promenade_vertices=joints,
        removed_coincident_faces=len(tri) - len(keep),
        road_sha256=sha256(road.read_bytes()).hexdigest(),
    )
    output.mkdir(exist_ok=True, parents=True)
    path = output / "viaduct.npz"
    np.savez(path, **data)
    record["sha256"] = sha256(path.read_bytes()).hexdigest()
    (output / "viaduct.json").write_text(json.dumps(record, indent=2, ensure_ascii=False) + "\n")
    print(record)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("study", "road", "output"):
        parser.add_argument(name, type=Path)
    opts = parser.parse_args()
    build(opts.study, opts.road, opts.output)
