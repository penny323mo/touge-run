"""Deterministic street trees. Supplement the sparse iB1000 tree locations with planting rows."""
import csv
import math
import random

import numpy as np
import shapely as sh

from survey import E0, N0, digest, features, rows

# TD stations, side (+left), candidate offsets from race centre, spacing, crown diameter.
# Gaps keep sightlines into the underpass, across the harbour and into the hotel court.
ROWS = (
    (24, 124, -1, (33, 36, 39), 13., 5.4),
    (103, 226, 1, (16, 19, 25, 30), 10., 6.8),
    (146, 296, -1, (32, 35, 38), 15., 5.1),
    (380, 557, 1, (14, 21, 24, 29), 12.7, 6.8),
    (490, 606, -1, (33, 35, 38), 15.6, 5.2),
    (528, 802, 1, (10, 12, 14), 16.8, 4.8),
    (640, 891, -1, (33, 35, 37), 19.5, 5.6),
    (821, 979, 1, (8, 10, 12), 14., 4.4),
    (1004, 1190, 1, (8, 10, 13), 13., 5.3),
    (1041, 1234, -1, (10, 13, 16), 14., 6.1),
    (1198, 1414, 1, (9, 13, 18), 11., 6.6),
    (1258, 1390, -1, (9, 11, 13), 15., 5.1),
    (1436, 1542, -1, (13, 18, 22), 10., 6.8),
    (1419, 1552, 1, (10, 14, 19), 9.4, 7.2),
    (1574, 1784, 1, (10, 13, 19), 11., 6.2),
    (1583, 1886, -1, (18, 21, 24), 17.5, 5.3),
    (1814, 1903, 1, (11, 14, 19), 10.5, 7.7),
    (2408, 2657, -1, (15, 18, 20), 18., 4.1),
    (2534, 2718, 1, (7, 9, 12), 21., 4.3),
    (2661, 2707, -1, (16, 18), 17., 4.6),
)
# Additional groves on the inland plazas, independent of camera direction.
GARDENS = (
    ((110, -133, 284, -62), 45),
    ((318, -266, 398, -148), 47),
    ((365, -518, 482, -292), 89),
    ((407, -778, 551, -643), 95),
    ((457, -872, 530, -795), 31),
    ((565, -787, 635, -687), 27),
    ((396, -892, 460, -835), 28),
    ((-114, 28, -17, 110), 24),
)


def obstacles(study, folder):
    """Project actual upper façades, overhangs and the five bridge source meshes."""
    def project(tri):
        # Conservative range shared by trunks and crowns. Low foundation slabs
        # can be under the pavement and tall upper floors are beyond tree height.
        keep = (tri[:, :, 1].max(axis=1) > 4.3) & (tri[:, :, 1].min(axis=1) < 22.)
        return sh.convex_hull(sh.polygons(tri[keep][:, :, (0, 2)]))

    masks = []
    for name in ("district", "landmarks"):
        with np.load(folder / (name + ".npz"), allow_pickle=False) as data:
            masks.append(project(data["p"][data["i"]]))
    bridges = {b["model"] for b in rows(study / "survey" / "footbridges.csv")}
    for item in rows(study / "survey" / "engineering_meshes.csv"):
        if item["model"] not in bridges:
            continue
        path = study / "survey" / "engineering" / (item["model"] + ".npz")
        if digest(path) != item["sha256"]:
            raise ValueError("Bridge source digest mismatch")
        with np.load(path, allow_pickle=False) as data:
            xyz = (data["enu"][:, (0, 2, 1)] - (E0, 0., N0)) * (1., 1., -1.)
            masks.append(project(xyz[data["indices"]]))
    if len(masks) != len(bridges) + 2:
        raise ValueError("Missing footbridge geometry")
    return sh.STRtree(np.concatenate(masks))


def generate(study, course, footprints, covered, out):
    rng = random.Random(52709)
    roads = [p for a, p in features(study, "pavement_hyd") if a["type"] == 1]
    bridges = [p for a, p in features(study, "pedestrian_lines") if a["type"] == "FBR"]
    water = [p for a, p in features(study, "shore")]
    terrain = sh.STRtree(roads + bridges)
    shore = sh.STRtree(water)
    architecture = sh.STRtree(footprints + covered)
    upper = obstacles(study, out.parent)
    planted = []
    surveyed = 0

    def add(x, z, width, mature=False):
        location = sh.Point(x, z)
        radius = width * .5
        if (course.clear.distance(location) < radius + .8
                or any(math.hypot(px - x, pz - z) < .48 * (pw + width) + .8
                       for px, _, pz, _, pw, *_ in planted)):
            return False
        if len(terrain.query(location, predicate="dwithin", distance=1.25)):
            return False
        if len(architecture.query(location, predicate="dwithin", distance=radius + .67)):
            return False
        if len(shore.query(location, predicate="dwithin", distance=radius + 2.)):
            return False
        room = upper.geometries[upper.nearest(location)].distance(location) - .27
        if room * 2 < max(2.8, width * .6):
            return False
        width = min(width, 2. * room)
        height = (1.04 if mature else 1.14) * width + rng.uniform(1.4, 3.4)
        hue = rng.choice(((.88, .96, .81), (.87, .91, .75), (.78, .89, .84), (1., .98, .79), (.85, .98, .91)))
        planted.append((x, course.level((x, z)) - .4, z, height, width, rng.uniform(0., math.tau), *hue))
        return True

    for a, pt in features(study, "points"):
        if a["class"] == "Tree" and a["dist_m"] < 115.:
            surveyed += add(pt.x, pt.y, 9.2 if a["type"] == "OVT" else 6.5, True)
    for start, end, side, offsets, gap, width in ROWS:
        s = float(start)
        while s < end:
            i = int(np.argmin(abs(course.samples[:, 2] - s)))
            x, z = course.samples[i, :2]
            dx, dz = course.samples[i + 1, :2] - course.samples[i - 1, :2]
            k = side / math.hypot(dx, dz)
            for off in offsets:
                dist = off + rng.uniform(-.9, .9)
                if add(x + dz * k * dist, z - dx * k * dist, width * rng.uniform(.77, 1.19)):
                    break
            s += gap * rng.uniform(.82, 1.19)
    avenues = len(planted) - surveyed
    for (x0, z0, x1, z1), n in GARDENS:
        for _ in range(n):
            add(rng.uniform(x0, x1), rng.uniform(z0, z1), rng.uniform(5.4, 10.2))
    with out.open("w", newline="", encoding="utf-8") as handle:
        csvout = csv.writer(handle, lineterminator="\n")
        csvout.writerow("x y z height width turn r g b".split())
        csvout.writerows([[f"{c:.4f}" for c in row] for row in planted])
    return {"surveyed_locations": surveyed, "designed_avenues": avenues,
            "designed_groves": len(planted) - avenues - surveyed, "total": len(planted)}
