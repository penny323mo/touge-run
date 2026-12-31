"""Adaptive coastal relief from the 5 m LandsD Terrain Model.

The flight grid represents Hong Kong Principal Datum. It is not a street mesh:
the urban survey owns the local road, ramps, quay and water surface.
"""

from hashlib import sha256
from zipfile import ZipFile

import numpy as np
import shapely as sh

from tools.hk.harbour.survey import E0, N0


WHOLE_HK = "785718f462ae6de3c9e1fed2bf9fe5affe1c1d739c0a969fd62cf3680b4b33ab"
# Even multiples of the 5 m raster pitch.
X0, N_TOP, WIDTH, ROWS = 829500, 823600, 2624, 2512
TIDE = 1.27


def crop(archive):
    """Stream only the relevant rows. Do not extract a full raster to disk."""
    if sha256(archive.read_bytes()).hexdigest() != WHOLE_HK:
        raise ValueError("Unverified LandsD DTM edition")
    lo, col = (848000 - N_TOP) // 5, (X0 - 800000) // 5
    dem = np.zeros((ROWS, WIDTH), np.float32)
    with ZipFile(archive) as f, f.open("Whole_HK_DTM_5m.asc") as stream:
        header = {a.decode(): float(b) for a, b in (stream.readline().split() for _ in range(6))}
        if header != dict(
            ncols=12751, nrows=9601, xllcorner=799997.5, yllcorner=799997.5, cellsize=5, NODATA_value=-9999
        ):
            raise ValueError("Unknown DTM grid")
        for n, row in enumerate(stream):
            if n < lo:
                continue
            if n >= lo + ROWS:
                break
            dem[n - lo] = np.fromstring(row, dtype=np.float32, sep=" ", count=col + WIDTH)[col:]
    if n < lo + ROWS or np.min(dem) <= -9999 or np.max(dem) < 500:
        raise ValueError("Terrain missing around Victoria Harbour")
    return np.maximum(dem, 0.0)


def positions(dem):
    """More samples at coves and peaks. Avoid over-resolving the far flats."""
    # 120 m base. Additional samples near the ridge lines where a small
    # change in camera height reveals another silhouette behind the first.
    y, x = np.mgrid[2 : ROWS - 3 : 24, 2 : WIDTH - 3 : 24]
    key = [np.c_[x.ravel(), y.ravel()]]
    # Preserve local summits of each block, not just the nearest grid point.
    blocks = dem[:2496, :2592].reshape(52, 48, 54, 48).transpose(0, 2, 1, 3).reshape(52, 54, -1)
    i, j = np.nonzero(blocks.max(axis=2) > 110.0)
    offsets = blocks[i, j].argmax(axis=1)
    key.append(np.c_[j * 48 + offsets % 48, i * 48 + offsets // 48])
    y, x = np.mgrid[11 : ROWS - 11 : 13, 11 : WIDTH - 11 : 13]
    centre = dem[y, x]
    gradient = abs(dem[y - 9, x] + dem[y + 9, x] + dem[y, x - 9] + dem[y, x + 9] - 4.0 * centre)
    keep = (centre > 42.0) & (gradient > 19.0)
    key.append(np.c_[x[keep], y[keep]])
    y, x = np.mgrid[9 : ROWS - 9 : 6, 9 : WIDTH - 9 : 6]
    sea = dem < TIDE
    edge = (sea[y - 6, x] != sea[y + 6, x]) | (sea[y, x - 6] != sea[y, x + 6])
    key.append(np.c_[x[edge], y[edge]])
    x, y = np.unique(np.vstack(key), axis=0).T
    X, Z = X0 - E0 + x * 5.0, N0 - N_TOP + y * 5.0
    # A small overlap below pavement level avoids a visible perimeter at
    # the edge of the local detail. Do not span the two ramp openings.
    distance = np.maximum.reduce([-1200.0 - X, X - 1500.0, -1700.0 - Z, Z - 220.0])
    h = np.median(
        [
            dem[np.clip(y + dy, 0, ROWS - 1), np.clip(x + dx, 0, WIDTH - 1)]
            for dy, dx in ((-2, 0), (2, 0), (0, 0), (0, -2), (0, 2))
        ],
        axis=0,
    )
    h = np.minimum(h, np.maximum(0.0, distance + 26.0) * 0.33)
    save = np.hypot(X - 340.0, Z + 330.0) < 6420.0
    return np.c_[X, h, Z][save]


def terrain(archive):
    p = positions(crop(archive))
    faces = sh.get_parts(sh.delaunay_triangles(sh.multipoints(p[:, [0, 2]])))
    xz = sh.get_coordinates(faces).reshape(-1, 4, 2)[:, :3]
    keys = {tuple(value): n for n, value in enumerate(p[:, [0, 2]])}
    i = np.array([keys[tuple(v)] for v in xz.reshape(-1, 2)], dtype=np.int32).reshape(-1, 3)
    i = i[p[i, 1].max(axis=1) > TIDE]
    p = p.astype(np.float32)
    q = p[i]
    area = np.cross(q[:, 2] - q[:, 0], q[:, 1] - q[:, 0])
    reverse = area[:, 1] < 0
    i[reverse] = i[reverse, ::-1]
    area[reverse] *= -1
    idx, back = np.unique(i.ravel(), return_inverse=True)
    p, i = p[idx], back.reshape(-1, 3).astype(np.int32)
    if area[:, 1].min() <= 0:
        raise ValueError("Degenerate coastal cell")
    # Area-weighted derivatives soften the ridges. If one steep edge faces
    # away from the mean, flatten only its three vertex normals towards up.
    n = np.zeros_like(p)
    for j in i.T:
        np.add.at(n, j, area)
    n /= np.linalg.norm(n, axis=1)[:, None]
    dot = (n[i] * area[:, None]).sum(axis=2)
    n[i[dot <= 0.0]] = [0.0, 1.0, 0.0]
    # Scale with elevation, local aspect and 2D terrain zone. This remains
    # low frequency under distant atmospheric scattering on the phone.
    x, h, z = p.T
    boundary = np.clip((h - 18.0) / 77.0, 0.0, 1.0)
    dapple = 0.5 + 0.25 * np.sin(x * 0.007 + z * 0.012) + 0.25 * np.sin(z * 0.004 - x * 0.022)
    crest = np.clip((h - 285.0) / 225.0, 0.0, 1.0)
    base = np.array([0.263, 0.258, 0.23]) * (1.0 - boundary[:, None])
    green = np.column_stack((0.126 + 0.053 * dapple, 0.208 + 0.086 * dapple, 0.156 + 0.039 * dapple))
    paint = base + boundary[:, None] * green
    paint *= 0.88 + 0.08 * crest[:, None] + 0.075 * n[:, 1:2]
    # No alpha blend or colour discontinuity at the 3D shoreline.
    c = np.c_[paint, np.ones(len(p))].astype(np.float32)
    result = dict(p=p, n=n, uv=p[:, [0, 2]], c=c, i=i)
    return result
