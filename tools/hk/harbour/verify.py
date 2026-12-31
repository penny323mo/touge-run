"""Offline audits of the exported float32 meshes, support and centreline clearance."""
import math
import zlib

import numpy as np
import shapely as sh

from survey import digest, rows
from trees import obstacles


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def silhouette(tri, basis, low, scale):
    """Sample the front-facing projection at pixel centres before and after QEM."""
    projected = (tri @ basis - low) * scale - .5
    area = ((projected[:, 1, 0] - projected[:, 0, 0]) * (projected[:, 2, 1] - projected[:, 0, 1])
            - (projected[:, 1, 1] - projected[:, 0, 1]) * (projected[:, 2, 0] - projected[:, 0, 0]))
    grid = np.zeros((128, 128), dtype=bool)
    for part in np.array_split(projected[area > 1e-7], max(1, len(tri) // 2500)):
        if not len(part):
            continue
        x0, y0 = np.maximum(np.ceil(part.min(axis=1)).astype(int), 0).T
        x1, y1 = np.minimum(np.floor(part.max(axis=1)).astype(int), 127).T
        width = np.maximum(x1 - x0 + 1, 0)
        length = width * np.maximum(y1 - y0 + 1, 0)
        ids = np.repeat(np.arange(len(part)), length)
        q = np.arange(len(ids)) - np.repeat(np.cumsum(length) - length, length)
        x = x0[ids] + q % width[ids]
        y = y0[ids] + q // width[ids]
        inside = np.ones(len(ids), dtype=bool)
        for a, b in ((0, 1), (1, 2), (2, 0)):
            dx, dy = (part[ids, b] - part[ids, a]).T
            inside &= (x - part[ids, a, 0]) * dy <= (y - part[ids, a, 1]) * dx
        grid[y[inside], x[inside]] = True
    return grid


def preservation(original, reduced):
    """Screen-space diagnostic. No hidden surface or exact watertightness claims."""
    missing, extra = [], []
    for angle in range(0, 360, 45):
        t = math.radians(angle)
        basis = np.array(((math.cos(t), 0.), (0., 1.), (math.sin(t), 0.)))
        points = original.reshape(-1, 3) @ basis
        scale = 126. / np.maximum(.01, np.ptp(points, axis=0))
        low = points.min(axis=0) - 1. / scale
        before, after = (silhouette(data, basis, low, scale) for data in (original, reduced))
        missing.append(np.count_nonzero(before & ~after) / max(1, np.count_nonzero(before)))
        extra.append(np.count_nonzero(after & ~before) / max(1, np.count_nonzero(before)))
    return {"worst_missing_percent": round(max(missing) * 100., 4),
            "worst_added_percent": round(max(extra) * 100., 4)}


def clearances(course, projections, allowance):
    """Compare entire projected triangles/root discs against each closed road segment."""
    limit = course.widths.max() + 6. + np.max(allowance)
    item, station = course.index.query(projections, predicate="dwithin", distance=limit)
    if not len(station):
        return 6.
    d = sh.distance(projections[item], course.segments[station]) - course.widths[station]
    d -= np.broadcast_to(allowance, len(projections))[item]
    j = np.argmin(d)
    require(d[j] >= .75, f"Clearance {d[j]:.4f} m at s={course.samples[station[j], 2]:.2f}")
    return min(6., float(d[j]))


def check_mesh(path, course):
    with np.load(path, allow_pickle=False) as data:
        require(set(data) == {"p", "n", "uv", "c", "i"}, "Unexpected NPZ array keys")
        p, n, uv, c, i = (data[k] for k in ("p", "n", "uv", "c", "i"))
    for arr, width in ((p, 3), (n, 3), (uv, 2), (c, 4)):
        require(arr.dtype == np.float32 and arr.shape == (len(p), width), "Bad mesh layout")
        require(np.isfinite(arr).all(), "Non-finite vertex attribute")
    require(i.dtype == np.int32 and i.shape == (len(i), 3), "Bad face layout")
    require(i.min() >= 0 and i.max() < len(p), "Index outside vertex array")
    require(np.min(c) >= 0. and np.max(c[:, :3]) <= 1., "Invalid sRGB tint")
    require(np.isin(c[:, 3], np.arange(13)).all(), "Unexpected material code")
    require(np.max(np.ptp(c[i, 3], axis=1)) == 0., "Mixed material on a triangle")
    errors = np.abs(np.linalg.norm(n, axis=1) - 1.)
    require(errors.max() < .0001, "Non-unit normal")
    xyz = p[i].astype(float)
    cross = np.cross(xyz[:, 1] - xyz[:, 0], xyz[:, 2] - xyz[:, 0])
    area2 = np.linalg.norm(cross, axis=1)
    require(np.all(area2 > 1e-6), "Degenerate face")
    alignment = np.einsum("ij,ikj->ik", cross / area2[:, None], n[i])
    # The only smooth portion is the Space Museum shell. Test every corner
    # against the geometric normal, inclusive of flat/smooth transition edges.
    threshold = np.full(len(p), -.999)
    if path.stem == "landmarks":
        from mesh import TILE, rgb
        from planetarium import ALUMINIUM

        # The north end extends beyond the radius of the rounder south end.
        # Restrict smooth corners to their dedicated finish and survey bounds.
        finish = np.all(c[:, :3] == np.array(rgb(ALUMINIUM), np.float32), axis=1)
        inside = np.all((p > (-59., 4., 29.)) & (p < (-12., 26.6, 78.5)), axis=1)
        threshold[(c[:, 3] == TILE) & finish & inside] = -.965
    require(np.all(alignment < threshold[i]), "Winding and normal disagree")
    distance = 6.
    for block in np.array_split(xyz, len(xyz) // 16000 + 1):
        # A vertical wall can project to a line. The hull preserves that case.
        projected = sh.convex_hull(sh.polygons(block[:, :, (0, 2)]))
        distance = min(distance, clearances(course, projected, 0.))
    base = xyz[(np.min(xyz[:, :, 1], axis=1) < .02) & (np.max(xyz[:, :, 1], axis=1) > .5)]
    ground_contacts = sh.convex_hull(sh.polygons(base[:, :, (0, 2)]))
    codes, amounts = np.unique(c[i[:, 0], 3], return_counts=True)
    return {
        "sha256": digest(path), "vertices": len(p), "triangles": len(i),
        "bytes": path.stat().st_size, "zlib_bytes_estimate": len(zlib.compress(path.read_bytes())),
        "min_clearance_m_capped_at_6": round(distance, 5),
        "max_normal_error": round(float(errors.max()), 8),
        "worst_signed_winding_cosine": round(float(alignment.max()), 7),
        "min_area_m2": round(float(area2.min()) * .5, 8),
        "material_triangles": {str(int(k)): int(m) for k, m in zip(codes, amounts)},
    }, ground_contacts


def check_site(buildings, course, contact):
    foot = [b.footprint for b in buildings]
    footprint = sh.STRtree(foot)
    roots = sh.STRtree(contact)
    # Special buildings use source mesh support at the actual shell heights.
    high = {"1810178253", "1810178226", "1108244290", "1108244035"}
    ground = [b for b in buildings if b.grounded and b.id not in high]
    raised = [b for b in buildings if not b.grounded and b.id not in high]
    for b in ground:
        near = roots.query(b.footprint.boundary, predicate="dwithin", distance=.28)
        require(len(near), f"No ground-contact surface at {b.id}")
    for b in raised:
        found = any(abs(buildings[k].roof - b.base - .09) < .011
                    and b.footprint.intersection(foot[k]).area > .15 * b.footprint.area
                    for k in footprint.query(b.footprint, predicate="intersects"))
        require(found, f"Missing support deck for {b.id}")
    points = sh.points(course.samples[:, :2])
    nearest = sh.distance(points, np.array(foot, dtype=object)[footprint.nearest(points)])
    intervals = []
    for start in range(0, int(course.samples[-1, 2]), 250):
        group = (course.samples[:, 2] >= start) & (course.samples[:, 2] < start + 250)
        require(group.any(), "Missing route interval")
        intervals.append({"from_s": start, "samples": int(group.sum()),
                          "max_nearest_footprint_m": round(nearest[group].max(), 3)})
    return {"grounded_parts_checked": len(ground), "supported_parts_checked": len(raised),
            "special_upper_models": sorted(high), "intervals": intervals}


def check_trees(study, path, course, buildings, canopies):
    raw = rows(path)
    require(raw and list(raw[0]) == "x y z height width turn r g b".split(), "Unexpected trees CSV")
    data = np.array([[float(v) for v in q.values()] for q in raw])
    require(np.isfinite(data).all() and np.min(data[:, 3:5]) > 0., "Invalid tree dimensions")
    require(np.min(data[:, 6:]) >= 0. and np.max(data[:, 6:]) <= 1., "Invalid tree colours")
    points = sh.points(data[:, (0, 2)])
    distance = clearances(course, points, data[:, 4] / 2)
    shapes = np.array([b.footprint for b in buildings] + canopies, dtype=object)
    nearest = sh.STRtree(shapes).nearest(points)
    gap = sh.distance(points, shapes[nearest]) - data[:, 4] / 2
    require(gap.min() > .55, "Tree overlaps architecture")
    tangible = obstacles(study, path.parent)
    relief = sh.distance(points, tangible.geometries[tangible.nearest(points)]) - data[:, 4] / 2
    require(relief.min() > .25, "Tree overlaps an overhang or surveyed footbridge")
    require(np.max(data[:, 1] + data[:, 3]) < 22., "Tree exceeds obstacle check height")
    return {"sha256": digest(path), "rows": len(data), "min_crown_to_footprint_m": round(float(gap.min()), 5),
            "min_crown_to_facade_or_bridge_m": round(float(relief.min()), 5),
            "min_crown_to_course_m_capped_at_6": round(distance, 5)}


def inspect(study, folder, course, buildings, canopies):
    result = {}
    contacts = []
    for name in ("district", "landmarks"):
        result[name], roots = check_mesh(folder / (name + ".npz"), course)
        contacts.append(roots)
    result["trees"] = check_trees(study, folder / "trees.csv", course, buildings, canopies)
    result["site"] = check_site(buildings, course, np.concatenate(contacts))
    result["triangles"] = result["district"]["triangles"] + result["landmarks"]["triangles"]
    return result


def inspect_sources(models, buildings):
    """Compare the twelve retained mesh shells with their original survey geometry."""
    from landmarks import MASTERPIECE, MODELS, model_mesh

    footprints = {b.id: b for b in buildings}
    targets = {**MODELS, "1108244035": MASTERPIECE}
    mesh, records = {}, {}
    for identity, (identifier, name, budget) in targets.items():
        v, f = models.load(identifier)
        tri = model_mesh(v, f, budget).astype(np.float32)
        qa = preservation(v[f], tri)
        require(max(qa.values()) < 1., f"Lost silhouette on {name}")
        records[name] = {"model": identifier, "input_faces": len(f), "simplified_faces": len(tri), **qa}
        mesh[identity] = tri
    for upper, lower in (("1108244290", "1108244288"), ("1810178253", "1810178263"),
                         ("1810178226", "1810178227"), ("1108244035", "1108247384")):
        underside = mesh[upper][:, :, 1].min()
        if lower in mesh:
            tri = mesh[lower]
            n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            hit = (n[:, 1] > .0001) & (tri[:, :, 1].max(axis=1) >= underside - .25)
            support = sh.union_all(sh.polygons(tri[hit][:, :, (0, 2)]), grid_size=.02)
        else:
            require(footprints[lower].roof >= underside - .25, "Support deck lower than tower")
            support = footprints[lower].footprint
        shape = footprints[upper].footprint
        overlap = support.intersection(shape).area / shape.area
        require(overlap > .8, f"Insufficient projected support under {upper}")
        records[targets[upper][1]]["support_overlap"] = round(overlap, 4)
    return records
