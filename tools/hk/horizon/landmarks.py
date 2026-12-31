"""Simplify relief and assign facade treatments for the two shores.

Distances are hundreds of metres to several kilometres. Preserve the outer
silhouette and lit crowns instead of modelling individual sub-pixel balusters.
"""

import numpy as np

from tools.hk.horizon.far_city import rgb, shape, shell, visible_plane
from tools.hk.horizon.roof_survey import ANCHORS


# Cluster widths in metres and material treatment for each surveyed shell.
# A global aggressive edge collapse changed the overhanging HKCEC roof to a
# pointed wedge. Use only local neighbours in the same voxel instead.
BUDGET = {
    1108242547: (3.0, "8caaaf", 6),  # ICC stepped cap
    1103122766: (3.0, "87a4ab", 6),  # Two IFC silver shell
    1103123390: (2.0, "698b9f", 7),  # The Center
    1810069947: (2.0, "899ba1", 6),  # Tamar
    1103126797: (1.5, "a99574", 7),  # Central Plaza
    1103124251: (3.0, "708a91", 2),  # HKCEC and its swept roof
    1103127344: (1.0, "6d91a6", 6),  # Bank of China Tower
    1810105325: (1.55, "789298", 2),  # Jockey Club Innovation Tower
    1108242475: (1.4, "8caaa2", 6),  # Metropolis Tower
    1108243016: (1.55, "b9ab98", 7),  # Harbour Plaza Metropolis
    1108242869: (1.9, "b7afa0", 8),  # Harbourview Horizon
    1108242115: (1.6, "bcae93", 8),  # Royal Peninsula
    1108243405: (2.6, "b4b7b0", 8),  # Harbourfront Horizon
}


def reduce(points, indices, pitch):
    # Keep the measured centroid of the cladding, not the grid centre.
    keys, mapping, counts = np.unique(
        np.rint(points / pitch), axis=0, return_inverse=True, return_counts=True
    )
    p = np.zeros_like(keys)
    np.add.at(p, mapping.ravel(), points)
    p /= counts[:, None]
    ix = mapping.ravel()[indices].astype(np.int32)
    a, b, c = p[ix].transpose(1, 0, 2)
    ix = ix[np.linalg.norm(np.cross(b - a, c - a), axis=1) > 0.002]
    # Collapsing two adjacent seams can produce coincident triangles.
    # Drop only same-order duplicates since some components are open skins.
    rotation = np.argmin(ix, axis=1)[:, None]
    ordered = np.take_along_axis(ix, (rotation + np.arange(3)) % 3, axis=1)
    ix = ix[np.sort(np.unique(ordered, axis=0, return_index=True)[1])]
    # Survey winding is CCW. Reject true slivers in the final precision.
    triangles = p[ix[:, ::-1]].astype(np.float32)
    a, b, c = triangles.transpose(1, 0, 2)
    cross = np.cross(c - a, b - a)
    area = np.linalg.norm(cross, axis=1)
    keep = area > 0.006
    triangles, n = triangles[keep], cross[keep] / area[keep, None]
    face = visible_plane(triangles[:, 0], n)
    return triangles[face], n[face]


def assign(key, tri, n):
    _, colour, material = BUDGET[key]
    tones = np.tile(rgb(colour), (len(n), 1))
    kinds = np.full(len(n), material)
    y = tri[:, :, 1].mean(axis=1)
    rise = np.ptp(tri[:, :, 1], axis=1)
    up = n[:, 1]
    vertical = abs(up) < 0.29

    def paint(mask, tint, code):
        tones[mask], kinds[mask] = rgb(tint), code

    paint(~vertical, "829093", 1)
    paint(up < -0.39, "575c5d", 0)
    if key == 1103124251:
        paint(up > 0.12, "a5b4b8", 1)
        paint((up > 0.51) & (y < 20), "99988b", 10)
        paint((rise < 2.1) & (y > 18) & (y < 31) & (abs(up) < 0.33), "e0bd83", 5)
        paint((up < -0.11) & (y > 31), "495457", 1)
    elif key == 1810105325:
        paint((up > 0.22) | (rise < 1.6), "e3e1d4", 11)
        paint((up < -0.33) & (rise > 2.2), "71838a", 1)
    elif key == 1103127344:
        # The antennae are separate from the surveyed office roof.
        paint((up > 0.21) & (y > 88), "758e9e", 2)
        paint((rise < 1.1) & (abs(up) < 0.72), "a6bec7", 1)
        paint(y > 311, "cad5da", 5)
    elif key == 1103126797:
        paint((~vertical) & (y > 270.0), "b79469", 1)
        paint(y > 314.0, "d8c58e", 5)
        paint((y > 345.0) & (y < 357.0), "60afce", 5)
        paint((y > 367.0) & (y < 376.0), "bd7861", 5)
    elif key == 1103122766:
        paint((y > 373.0) & (~vertical), "bfc6c4", 1)
        paint((y > 399.0) & (rise < 15.0), "c2e2ed", 5)
    elif key == 1103123390:
        paint(y > 299.0, "74a5b6", 5)
    elif key == 1108242547:
        paint((y > 454.0) & vertical, "acc2c8", 2)
        paint((y > 484.0) & (rise < 5.0), "b9d4d8", 5)
    else:
        paint((abs(up) < 0.12) & (rise < 1.8), "a8aba4", 1)
    # Do not allocate a separate material for recesses or lit windows.
    tones *= np.clip(0.78 + 0.16 * np.maximum(up, 0.0) + 0.16 * np.minimum(y / 67.0, 1.0), 0.65, 1.0)[:, None]
    return np.column_stack((tones, kinds))


def indexed(tri, n, rgba):
    count = len(n)
    # Metre-scale facade mapping, with the same vertical phase across
    # terraces. Project the major tangent instead of stretching a diagonal.
    alt = np.where(abs(n[:, 0:1]) > abs(n[:, 2:3]), tri[:, :, 2], tri[:, :, 0])
    uv = np.stack((alt, tri[:, :, 1]), axis=-1)
    attrs = np.column_stack(
        (tri.reshape(-1, 3), np.repeat(n, 3, axis=0), uv.reshape(-1, 2), np.repeat(rgba, 3, axis=0))
    ).astype(np.float32)
    attrs[attrs == 0.0] = 0.0
    _, unique, ix = np.unique(attrs.view("V48"), return_index=True, return_inverse=True)
    row = attrs[unique]
    return dict(
        p=row[:, :3], n=row[:, 3:6], uv=row[:, 6:8], c=row[:, 8:12], i=ix.reshape(count, 3).astype(np.int32)
    )


def compile_anchors(folder, buildings, near):
    layers = []
    report = []
    index = {b.key: b for b in buildings if b.key in ANCHORS}
    if set(index) != set(BUDGET) or set(index) & near:
        raise ValueError("Missing or duplicate anchor site")
    for key, (sheet, model) in ANCHORS.items():
        b = index[key]
        with np.load(folder / f"{key}.npz", allow_pickle=False) as src:
            p, i, digest = src["p"], src["i"], str(src["sha256"])
            revision = int(src["revision"])
            if str(src["model"]) != model:
                raise ValueError(f"Wrong model for {key}")
        pitch, _, _ = BUDGET[key]
        tri, n = reduce(p, i, pitch)
        plan = np.array(b.footprint.centroid.coords[0])
        middle = (p.max(axis=0) + p.min(axis=0))[[0, 2]] * 0.5
        miss = np.linalg.norm(plan - middle)
        top = p[:, 1].max()
        actual = float(tri[:, :, 1].max())
        if miss > 28.0 or abs(b.top - top) > 65.0 or abs(actual - top) > 2.0:
            raise ValueError(f"Incorrect horizontal or vertical fit on site {key}, {actual} vs {top}")
        paint = assign(key, tri, n)
        first_face = sum(len(layer["i"]) for layer in layers)
        layers.append(indexed(tri, n, paint))
        # Low plinth closes the gap below a model in a podium, or in a
        # venue whose foundations are above a decimated harbour elevation.
        floor = float(tri[:, :, 1].min()) + 1.0
        if key == 1108243405:
            # Harbourfront Horizon has a few shafts below the real podium.
            # Support the main wings at the registered base of 13.4 mPD.
            floor = max(floor, b.base + 1.0)
        if floor > 3.0:
            low = shape(b)
            low = plan + (low - plan) * 0.975
            layers.append(shell(low, 0.38, floor, "817f74", 10))
        report.append(
            dict(
                key=key,
                name=b.name,
                model=model,
                sheet=sheet,
                sha256=digest,
                first_face=first_face,
                revision_ms=revision,
                raw=len(i),
                triangles=len(tri),
                source_top_mpd=round(top, 3),
                baked_top_mpd=round(actual, 3),
                plan_offset_m=round(miss, 2),
            )
        )
    return layers, report
