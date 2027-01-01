"""World-space checks against TRK-16's checked-in survey and Godot meshes."""
from __future__ import annotations

import json
from collections import Counter, defaultdict
from math import cos, floor, hypot, sin
from pathlib import Path

from readmesh import tree_points, triangles

CELL = 8.0
EDGE_RANGE = 3.5
OBJECT_RANGE = 2.5


def bounds(a, b, c):
    return (min(a[0], b[0], c[0]), max(a[0], b[0], c[0]),
            min(a[2], b[2], c[2]), max(a[2], b[2], c[2]))


def key(x, z):
    return floor(x / CELL), floor(z / CELL)


def cells(box, pad=0.):
    x0, x1, z0, z1 = box
    i0, j0 = key(x0 - pad, z0 - pad)
    i1, j1 = key(x1 + pad, z1 + pad)
    for i in range(i0, i1 + 1):
        for j in range(j0, j1 + 1):
            yield i, j


def height(x, z, triangle):
    """Interpolate inside a projected triangle, ignoring vertical or degenerate faces."""
    a, b, c = triangle
    bx, bz = b[0] - a[0], b[2] - a[2]
    cx, cz = c[0] - a[0], c[2] - a[2]
    area = bx * cz - bz * cx
    if abs(area) < 1e-9:
        return None
    dx, dz = x - a[0], z - a[2]
    u = (dx * cz - dz * cx) / area
    v = (dz * bx - dx * bz) / area
    if min(u, v, 1. - u - v) < -1e-7:
        return None
    return a[1] + u * (b[1] - a[1]) + v * (c[1] - a[1])


def line_dist(x, z, a, b):
    dx, dz = b[0] - a[0], b[2] - a[2]
    size = dx * dx + dz * dz
    t = ((x - a[0]) * dx + (z - a[2]) * dz) / size if size else 0.
    t = max(0., min(1., t))
    return hypot(x - a[0] - dx * t, z - a[2] - dz * t)


def triangle_dist(x, z, triangle):
    if height(x, z, triangle) is not None:
        return 0.
    a, b, c = triangle
    return min(line_dist(x, z, a, b), line_dist(x, z, b, c), line_dist(x, z, c, a))


class Survey:
    def __init__(self, paths):
        with Path("game/resources/trk16.json").open() as stream:
            self.track = json.load(stream)
        self.samples = self.track["samples"]
        # Limit indexing to the actual walking lines plus the longest shadow.
        self.near = {cell for p in paths.values()
                     for cell in cells(bounds(p[0], p[-1], p[-1]), 1.1)}
        heights = [p[1] for route in paths.values() for p in route]
        self.low, self.high = min(heights) - .1, max(heights) + 2.4
        self.deck = defaultdict(list)
        self.edges = defaultdict(list)
        self.objects = defaultdict(list)
        self._terrain()

    def xz(self, i, lateral):
        x, _, z, _, heading, _ = self.samples[i]
        return x + lateral * cos(heading), z - lateral * sin(heading)

    def _nearby(self, box, pad=0.):
        # A few background faces span kilometres. Visit only the queried cells.
        x0, x1, z0, z1 = box
        if x1 - x0 > 100 or z1 - z0 > 100:
            i0, j0 = key(x0 - pad, z0 - pad)
            i1, j1 = key(x1 + pad, z1 + pad)
            return ((i, j) for i, j in self.near if i0 <= i <= i1 and j0 <= j <= j1)
        return (cell for cell in cells(box, pad) if cell in self.near)

    def _edge(self, a, b, kind):
        for cell in self._nearby(bounds(a, b, b), EDGE_RANGE):
            self.edges[cell].append((kind, a, b))

    def _terrain(self):
        counts = Counter()
        for kind, a, b, c in triangles("terrain"):
            if kind == 9:  # Raised concrete median kerbs
                self._face("kerb", a, b, c)
            if kind not in (0, 1, 3, 5):
                continue
            for cell in self._nearby(bounds(a, b, c)):
                self.deck[cell].append((kind, (a, b, c)))
            if kind in (0, 3):
                for p, q in ((a, b), (b, c), (c, a)):
                    counts[kind, min(p, q), max(p, q)] += 1
        # Split and non-manifold edges are conservatively counted as boundaries.
        for (kind, p, q), count in counts.items():
            if count != 2:
                self._edge(p, q, kind)
        for side in (-1, 1):
            edge = []
            for i, sample in enumerate(self.samples):
                x, z = self.xz(i, sample[3] * side)
                edge.append((x, 0., z))
            for p, q in zip(edge, edge[1:]):
                self._edge(p, q, "course")

    def foot(self, x, z):
        for kind, face in self.deck[key(x, z)]:
            y = height(x, z, face)
            if y is not None:
                return kind, y
        raise ValueError(f"No supporting terrain at ({x:.5f}, {z:.5f})")

    def margins(self, x, z, kind):
        pavement = road = EDGE_RANGE
        for label, p, q in self.edges[key(x, z)]:
            if label == kind:
                pavement = min(pavement, line_dist(x, z, p, q))
            elif label == "course":
                road = min(road, line_dist(x, z, p, q))
        return pavement, road

    def _face(self, name, a, b, c):
        low, high = min(a[1], b[1], c[1]), max(a[1], b[1], c[1])
        if low <= self.high and high >= self.low:
            box = bounds(a, b, c)
            for cell in self._nearby(box, OBJECT_RANGE):
                self.objects[cell].append((box, low, high, name, (a, b, c)))

    def _post(self, x, z, radius, name):
        box = (x - radius, x + radius, z - radius, z + radius)
        for cell in self._nearby(box, OBJECT_RANGE):
            self.objects[cell].append((box, self.low, self.high, name, None))

    def index_obstacles(self):
        for name in ("street", "structures", "tunnel", "viaduct", "district", "landmarks", "skyline"):
            for _, a, b, c in triangles(name):
                self._face(name, a, b, c)
        for x, _, z in tree_points():
            self._post(x, z, .50, "tree")
        for i, lateral in self.track["lamps"]:
            self._post(*self.xz(i, lateral), .14, "lamp")
        # TrackBuilder uses a 22 m grid and two splits on this closed one-lap
        # course. Include both possible leg offsets when a split overlaps a sign.
        length = self.track["length"]
        last = len(self.samples) - 1
        for split in range(3):
            i = round((22. + split * length / 3.) * last / length)
            for index in (i, last - i):
                leg = max(4.9, self.samples[index][3] + .55)
                for offset in {leg, max(leg, 6.2) if split else leg}:
                    for side in (-1, 1):
                        self._post(*self.xz(index, offset * side), .34, "gantry")

    def room(self, x, y, z):
        nearest = OBJECT_RANGE
        limiter = None
        for (x0, x1, z0, z1), low, high, name, face in self.objects[key(x, z)]:
            if low > y + 2.30 or high < y - .08:
                continue
            distance = hypot(max(x0 - x, x - x1, 0.), max(z0 - z, z - z1, 0.))
            if distance < nearest and face:
                distance = triangle_dist(x, z, face)
            if distance < nearest:
                nearest, limiter = distance, name
        return nearest, limiter
