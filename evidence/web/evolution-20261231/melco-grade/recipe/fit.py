"""Recompute the offline crossfall in melco_corner.gd (NumPy and SciPy).

Run from the repository root. The 13 cm inside-kerb return from the
original collision survey sets the design width. The rendered road
continues another 2 cm under the barrier. Validate the interpolated
triangles separately with tests/integration/check_guia_melco.gd.
"""
import json
import re
from pathlib import Path
import numpy as np
from scipy.optimize import lsq_linear

SOURCE = Path('game/scripts/core/melco_corner.gd').read_text()


def array(key):
    body = re.search(r'const ' + key + r' := \[([^]]+)\]', SOURCE).group(1)
    return np.array([float(item) for item in body.split(',') if item.strip()])


samples = np.array(json.loads(Path('game/resources/guia.json').read_text())['samples'])
stations = np.arange(2282, 2315)
centre = samples[stations, :3]
half_width = samples[stations, 3]
angle = samples[stations, 4]
right = np.column_stack((np.cos(angle), np.zeros(len(angle)), -np.sin(angle)))
inside = half_width + .13 + array('EXTRA')[stations - 2271]
outside = half_width + .13
grade = np.diff(centre[:, 1]) / np.linalg.norm(np.diff(centre[:, [0, 2]], axis=0), axis=1)
reference = np.column_stack((np.sin(angle), np.cos(angle)))[:-1] * grade[:, None]


def residual(bank):
    axis = right.copy()
    axis[:, 1] = bank
    left = centre - axis * outside[:, None]
    inner = centre + axis * inside[:, None]
    a, b, c, d = left[:-1], inner[:-1], left[1:], inner[1:]
    normals = np.stack([np.cross(c-a, d-a), np.cross(d-a, b-a)], axis=1).reshape(-1, 3)
    slope = normals[:, [0, 2]] / normals[:, 1:2]
    return np.concatenate((
        .65 * (slope - reference.repeat(2, axis=0)).ravel(),
        .85 * np.diff(slope, axis=0).ravel(),
        1.5 * np.diff(bank),
        1.1 * bank,
    ))


# Three level sections at each end pin the join to the existing street.
rest = residual(np.zeros(len(centre)))
basis = np.pad(np.eye(len(centre)-6), ((0, 0), (3, 3)))
matrix = np.stack([residual(x)-rest for x in basis], axis=1)
limit = .115 / inside[3:-3]
result = lsq_linear(matrix, -rest, bounds=(-limit, limit))
assert result.success
assert np.max(abs(result.x - array('BANK'))) < .000000051
print("Matched", len(result.x), "crossfalls. Peak rise per metre", abs(result.x).max())
