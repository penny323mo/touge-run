"""Independent checks on the final float32 buffers and travel directions."""

import argparse
from hashlib import sha256
import json
from pathlib import Path

import numpy as np
import shapely as sh


def require(value, message):
    if not value:
        raise ValueError(message)


def upper_profile(triangles, eye, axis):
    """Sample the highest visible point above horizontal on each image column.

    Orthogonal image axes in a pinhole camera aimed at the original landmark.
    2,640 bins per unit focal length samples a 660 px focal length at 4x.
    Every triangle edge is tested, including the interiors of long spans.
    """
    p = triangles - eye
    depth = p[:, :, 0] * axis[0] + p[:, :, 2] * axis[1]
    require(np.min(depth) > 100.0, "Camera unexpectedly inside landmark")
    u = ((p[:, :, 0] * axis[1] - p[:, :, 2] * axis[0]) * 2640.0 / depth).ravel()
    v = (p[:, :, 1] / depth).ravel()
    require(abs(u).max() < 2048.0, "Profile overflows image")
    u2 = np.roll(u.reshape(-1, 3), 1, axis=1).ravel()
    v2 = np.roll(v.reshape(-1, 3), 1, axis=1).ravel()
    first = np.ceil(np.minimum(u, u2)).astype(int)
    size = np.ceil(np.maximum(u, u2)).astype(int) - first
    edge = np.repeat(np.arange(len(u)), size)
    sample = np.arange(len(edge)) + np.repeat(first + size - np.cumsum(size), size)
    t = (sample - u[edge]) / (u2[edge] - u[edge])
    profile = np.zeros(4096)
    np.maximum.at(profile, sample + 2048, v[edge] + (v2[edge] - v[edge]) * t)
    return profile


def profiles(layer, road, anchors, roofs):
    """Compare the actual baked roof spans to the raw survey, without occluders."""
    with np.load(layer, allow_pickle=False) as data:
        triangles = data["p"][data["i"]]
    scores = {}
    end = 0
    for record in anchors:
        key = record["key"]
        start = record["first_face"]
        require(start >= end, "Overlapping landmark ranges")
        end = start + record["triangles"]
        mesh = triangles[start:end]
        require(
            len(mesh) == record["triangles"]
            and abs(float(mesh[:, :, 1].max()) - record["baked_top_mpd"]) < 0.001,
            "Wrong landmark height",
        )
        with np.load(roofs / f"{key}.npz", allow_pickle=False) as source:
            require(
                str(source["sha256"]) == record["sha256"] and str(source["model"]) == record["model"],
                "Wrong survey edition",
            )
            raw = source["p"][source["i"]]
        require(abs(float(raw[:, :, 1].max()) - record["source_top_mpd"]) < 0.001, "Wrong survey height")
        results = {}
        for target in (481, 750, 977):
            eye = road[np.argmin(abs(road[:, 6] - target)), 1:4] + [0.0, 2.7, 0.0]
            axis = record["centre_xz"] - eye[[0, 2]]
            axis /= np.linalg.norm(axis)
            a = upper_profile(raw, eye, axis)
            b = upper_profile(mesh, eye, axis)
            intersection = np.minimum(a, b).sum()
            union = np.maximum(a, b).sum()
            require(union > 0.0, "Empty roof profile")
            results[str(target)] = round(float(intersection / union), 5)
        scores[str(key)] = results
        require(min(results.values()) >= 0.97, f"Skyline changed at {key}")
    return scores


def check_mesh(layer, road, hills):
    with np.load(layer, allow_pickle=False) as data:
        require(set(data.files) == {"p", "i", "n", "c", "uv"}, f"{layer.name}: schema")
        p, n, i, c, uv = (data[k] for k in ("p", "n", "i", "c", "uv"))
    for x, cols in ((p, 3), (n, 3), (c, 4), (uv, 2)):
        require(
            x.dtype == np.float32 and x.shape == (len(p), cols) and np.isfinite(x).all(),
            f"{layer.name}: attribute",
        )
    require(
        i.dtype == np.int32 and len(i) > 0 and i.shape[1] == 3 and i.min() >= 0 and i.max() < len(p),
        f"{layer.name}: indices",
    )
    require(np.max(abs(np.linalg.norm(n, axis=1) - 1.0)) < 1.0e-4, f"{layer.name}: normal")
    require(
        c.min() >= 0
        and c[:, :3].max() <= 1
        and (np.rint(c[:, 3]) == c[:, 3]).all()
        and c[:, 3].max() <= (7 if hills else 12),
        f"{layer.name}: colour",
    )
    require(np.max(np.ptp(c[i, 3], axis=1)) == 0.0, f"{layer.name}: material seam")
    tri = p[i].astype(float)
    a, b, d = tri.transpose(1, 0, 2)
    cross = np.cross(d - a, b - a)
    areas = np.linalg.norm(cross, axis=1)
    require(np.min(areas) > 1.0e-5, f"{layer.name}: degenerate triangles")
    dot = (n[i] * (cross / areas[:, None])[:, None]).sum(axis=2)
    require(np.min(dot) > 0.0, f"{layer.name}: reversed triangles")
    plan = sh.polygons(tri[:, :, [0, 2]])
    path = sh.LineString(road[:, [1, 3]])
    closest = plan[sh.STRtree(plan).nearest(path)]
    clearance = closest.distance(path)
    require(clearance > 160.0, f"{layer.name}: distance to racing surface")
    if hills:
        require(np.all(cross[:, 1] > 0.0) and np.max(p[:, 1]) > 510.0, "Terrain coverage")
    else:
        require(len(i) <= 50000, "Tower budget")
    return dict(
        triangles=len(i),
        vertices=len(p),
        nearest_road_m=round(clearance, 2),
        min_normal_alignment=round(float(dot.min()), 5),
        highest_mpd=round(float(p[:, 1].max()), 2),
        hash=sha256(layer.read_bytes()).hexdigest(),
    )


def bearings(road, sites):
    # Absolute azimuth measured clockwise from North. Relative angle to the
    # right is positive. Bearings alone never imply an unobstructed sightline.
    result = []
    for station in (481.0, 620.0, 729.0, 841.0, 2648.0):
        s, x, y, z, w, h, d = road[np.argmin(np.abs(road[:, 0] - station))]
        for landmark in sites:
            tx, tz = landmark["centre_xz"]
            dx, dz = tx - x, tz - z
            distance = np.hypot(dx, dz)
            right = (np.degrees(np.arctan2(dx, -dz) + h) + 180.0) % 360.0 - 180.0
            reverse = (right + 360.0) % 360.0 - 180.0
            altitude = np.degrees(np.arctan2(landmark["baked_top_mpd"] - y - 2.7, distance))
            result.append(
                dict(
                    id=landmark["key"],
                    requested_s_m=station,
                    station_m=round(s, 2),
                    race_m=round(d, 2),
                    distance_m=round(distance, 1),
                    elevation_deg=round(altitude, 2),
                    right_fwd_deg=round(right, 2),
                    right_rev_deg=round(reverse, 2),
                )
            )
    # Regress orientation using the prior field study, which used a slightly
    # different centreline and a different footprint edition.
    check = {r["id"]: r for r in result if r["requested_s_m"] == 620.0}
    for key, expected in ((1103124251, 149.0), (1103127344, 173.0), (1103122766, -172.0)):
        diff = (check[key]["right_fwd_deg"] - expected + 180.0) % 360.0 - 180.0
        require(abs(diff) < 7.5, "Landmark placed on wrong bearing")
    return result


def check(folder, road, anchors, roofs=None):
    street = check_mesh(folder / "skyline.npz", road, False)
    hills = check_mesh(folder / "hills.npz", road, True)
    require(street["triangles"] + hills["triangles"] < 100000, "Over triangle budget")
    require(len({anchor["key"] for anchor in anchors}) == len(anchors) == 13, "Missing shoreline feature")
    icc = next(anchor for anchor in anchors if anchor["key"] == 1108242547)
    require(490.0 < icc["baked_top_mpd"] < 494.0, "ICC crown")
    maximum = max(abs(r["baked_top_mpd"] - r["source_top_mpd"]) for r in anchors)
    require(maximum < 2.0, "Envelope lost during reduction")
    result = dict(
        skyline=street, hills=hills, top_delta_m=round(maximum, 3), bearings=bearings(road, anchors)
    )
    if roofs is not None:
        result["profile_iou"] = profiles(folder / "skyline.npz", road, anchors, roofs)
    return result


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path)
    parser.add_argument("road", type=Path)
    parser.add_argument("--roofs", type=Path)
    args = parser.parse_args()
    report = json.loads((args.output / "horizon.json").read_bytes())
    observed = check(
        args.output, np.loadtxt(args.road, delimiter=",", skiprows=1), report["anchors"], args.roofs
    )
    if args.roofs is None:
        report["checks"].pop("profile_iou")
    require(report["checks"] == observed, "Stored mesh hashes or measurements changed")
    print("Verified", observed["skyline"], observed["hills"])
