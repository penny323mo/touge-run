"""Screen-weighted shell selection from the attributed LandsD building layer."""

from dataclasses import dataclass
import json

import numpy as np
import shapely as sh

from tools.hk.harbour.survey import E0, N0
from tools.hk.horizon.roof_survey import ANCHORS
from tools.hk.horizon.survey import DATASET


@dataclass
class Parcel:
    key: int
    name: str
    base: float
    top: float
    footprint: sh.Polygon
    podium: bool
    distance: float = 0.0


def parcels(source):
    records = json.loads(source.read_bytes())
    if records["dataset"] != DATASET or records["srid"] != 2326:
        raise ValueError("Expected LandsD Building polygons on the Hong Kong 1980 grid")
    for item in records["features"]:
        a = item["attributes"]
        key = int(a["BuildingID"])
        rings = item["geometry"]["rings"]
        # Small courtyards and cutouts are not visible from the car.
        footprints = [sh.Polygon((np.asarray(r) - [E0, N0]) * [1.0, -1.0]).buffer(0.0) for r in rings]
        largest = max((q for p in footprints for q in sh.get_parts(p)), key=lambda q: q.area, default=None)
        if largest is None or largest.area < 25.0:
            continue
        yield Parcel(
            key,
            a["BuildingNameEN"] or "",
            a["BaseHeight"],
            a["TopHeight"],
            largest,
            a["BuildingBlockType"] == "Podium",
        )


def road_neighbours(local):
    return {int(f["properties"]["id"]) for f in json.loads(local.read_bytes())["features"]}


def select(buildings, road, near):
    """Keep the skyline and the visible floor shoulders, not a random fraction of towers.

    Accumulate a front-to-back profile in angular bins from a succession of
    viewpoints. Use both travel directions and several oblique views to keep
    buildings between camera samples. Each site is built once in world space.
    """
    available = [b for b in buildings if b.key not in near and b.key not in ANCHORS]
    poly = np.array([b.footprint for b in available])
    route = sh.LineString(road[:, [1, 3]])
    distances = sh.distance(poly, route)
    far = []
    for b, d in zip(available, distances):
        if 246.0 < d < 5780.0:
            b.distance = d
            far.append(b)
    corners = sh.bounds([b.footprint for b in far])
    x, z = ((corners[:, :2] + corners[:, 2:]) * 0.5).T
    width, depth = (corners[:, 2:] - corners[:, :2]).T
    top = np.array([b.top for b in far])
    base = np.array([b.base for b in far])
    d = np.array([b.distance for b in far])
    score = np.zeros(len(far))
    bins = 2048
    # Include reverse views at the open stretch preceding each bridge.
    stations = [
        0.0,
        51.0,
        423.0,
        463.0,
        481.0,
        552.0,
        615.0,
        713.0,
        766.0,
        826.0,
        911.0,
        1055.0,
        1280.0,
        1527.0,
        1822.0,
        2060.0,
        2318.0,
        2560.0,
        2692.0,
    ]
    for s in stations:
        _, cx, cy, cz, _, heading, _ = road[np.argmin(np.abs(road[:, 0] - s))]
        dx, dz = x - cx, z - cz
        dist = np.hypot(dx, dz)
        bearing = np.arctan2(dx, -dz)
        # Bounding boxes over-estimate facade exposure at oblique angles.
        radius = 0.39 * (width * abs(dz) + depth * abs(dx)) / dist
        step = bins / (2.0 * np.pi)
        start = np.floor((bearing - np.arctan2(radius, dist)) * step).astype(int) % bins
        count = np.maximum(1, np.ceil(2.0 * np.arctan2(radius, dist) * step).astype(int))
        elevation = (top - (cy + 2.7)) / dist
        floor = np.maximum(0.0, base - (cy + 2.7)) / dist
        skyline = np.zeros(bins * 2)
        in_view = np.abs(np.cos(heading + bearing)) > 0.46
        for i in np.argsort(dist, kind="stable"):
            if not in_view[i]:
                continue
            j, k = start[i], start[i] + count[i]
            patch = skyline[j:k]
            exposed = np.maximum(0.0, elevation[i] - np.maximum(floor[i], patch))
            score[i] = max(score[i], exposed.sum())
            np.maximum(patch, elevation[i], out=patch)
            if k > bins:
                skyline[: k - bins] = patch[bins - j :]
            if j < bins // 2:
                skyline[bins + j : bins + k] = patch
    # Retain occasional shoulders behind the first row. They reappear as
    # the car moves or rotates even when hidden in all stationary samples.
    minimum = np.sqrt(width * depth) * (top - base) / (d * d)
    priority = score + np.minimum(minimum * 0.48, 0.11)
    band = np.argsort(-priority, kind="stable")
    return [(far[i], float(priority[i])) for i in band if priority[i] > 0.0026]


def shape(b):
    """Keep tower orientation, the shore edge and the setbacks at closer range."""
    p = b.footprint
    limit = max(0.57, b.distance * 0.0022)
    if b.distance > 1820.0 and p.area < 2600.0:
        p = p.convex_hull
    candidate = p.simplify(limit)
    if candidate.geom_type != "Polygon" or candidate.area < 0.56 * p.area:
        candidate = p.convex_hull.simplify(limit * 0.48)
    if len(candidate.exterior.coords) > 17 and b.distance > 840.0:
        candidate = p.convex_hull.simplify(limit)
    return np.asarray(sh.orient_polygons(candidate).exterior.coords[:-1])


def finish(b):
    # Fixed per-building palette, with small variations within each estate.
    texture = int(b.key * 2654435761) % 17
    if b.podium:
        return ("a7a098", "b7ae9d", "75918f")[texture % 3], (10, 9, 7)[texture % 3]
    residential = any(
        k in b.name.lower()
        for k in ("house", "flat", "block ", "terrace", "estate", "court", "mansion", "garden", "residence")
    )
    if residential or (b.top - b.base < 92.0 and texture > 6):
        return ("bbb8ac", "acb2af", "b1aa9c", "a4a5a3", "bab099")[texture % 5], 8
    if b.top - b.base > 140.0:
        return ("85a0a3", "92aab1", "778b9c", "8c9796")[texture % 4], (6, 7, 6, 7)[texture % 4]
    return ("a1acac", "9ea0a0", "a79988", "a7a9a5", "889a9f")[texture % 5], (6, 7, 7, 8, 6)[texture % 5]


def rgb(value):
    return np.frombuffer(bytes.fromhex(value), dtype=np.uint8) / 255.0


# Full plan extent of the urban circuit plus camera, verge and a spectator
# margin. The underside of every canopy remains visible from the underpass.
EYE_MIN = np.array([-60.0, -22.0, -950.0])
EYE_MAX = np.array([855.0, 48.0, 60.0])


def visible_plane(xyz, n):
    # The support point of the spectator box gives a conservative proof:
    # only cull a face if the ENTIRE box lies behind its outward plane.
    support = np.where(n > 0.0, EYE_MAX, EYE_MIN)
    return np.einsum("ij,ij->i", n, support - xyz) > -1.0


def shell(p, base, top, colour, kind):
    """Clockwise wall strips. Roof faces hidden below the chase sightline are omitted."""
    nxt = np.roll(p, -1, axis=0)
    tt = np.stack((p, nxt, nxt, p), axis=1)
    n = len(tt)
    xyz = np.empty((n, 4, 3), dtype=np.float32)
    xyz[:, :, [0, 2]] = tt
    xyz[:, :, 1] = np.array([base, base, top, top])
    lateral = xyz[:, 1] - xyz[:, 0]
    normal = np.stack((lateral[:, 2], np.zeros(n), -lateral[:, 0]), axis=1)
    length = np.linalg.norm(normal, axis=1)
    normal /= length[:, None]
    mask = visible_plane(xyz[:, 0], normal)
    n = int(mask.sum())
    xyz, normal, length = xyz[mask], normal[mask], length[mask]
    # Keep material phase vertical across the full facade.
    uv = np.zeros((n, 4, 2))
    uv[:, 1:3, 0] = length[:, None]
    uv[:, :, 1] = xyz[:, :, 1]
    rgba = np.tile(np.r_[rgb(colour), kind], (n, 4, 1))
    rgba[:, :2, :3] *= 0.72
    idx = np.arange(n)[:, None] * 4 + np.array([0, 1, 2, 0, 2, 3])
    return dict(
        p=xyz.reshape(-1, 3),
        n=np.repeat(normal, 4, axis=0).astype(np.float32),
        uv=uv.reshape(-1, 2).astype(np.float32),
        c=rgba.reshape(-1, 4).astype(np.float32),
        i=idx.reshape(-1, 3).astype(np.int32),
    )


def neighbourhoods(selection, limit):
    """Project the wall below the mapped base to avoid floating on a simplified hillside."""
    layers = []
    counts, frame = {}, []
    faces = 0
    for b, visibility in selection:
        p = shape(b)
        if len(p) < 3:
            raise ValueError(f"Missing footprint {b.key}")
        colour, kind = finish(b)
        # Extend behind the hill where the survey clips to the simplified DTM.
        block = shell(p, 0.4, b.top, colour, kind)
        count = len(block["i"])
        if faces + count > limit:
            continue
        frame.append((b.key, round(b.distance, 2), round(visibility, 6), len(p), b.top))
        layers.append(block)
        faces += count
        zone = "street" if b.distance < 580 else "mid" if b.distance < 1600 else "far"
        counts[zone] = counts.get(zone, 0) + 1
        if limit - faces < 6:
            break
    return layers, frame, counts
