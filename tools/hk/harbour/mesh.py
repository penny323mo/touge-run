"""Small hard-edge architectural mesh writer. XZ profiles are counter-clockwise."""
from functools import lru_cache
import math

import numpy as np
import shapely as sh

from survey import parts

MATTE, METAL, GLASS, WARM, COOL, LIGHT, HIGH, OFFICE, FLATS, VENT, STONE, TILE, SIGN = range(13)


@lru_cache(maxsize=256)
def rgb(code):
    return tuple(x / 255 for x in bytes.fromhex(code))


def tint(colour, value=1.):
    colour = rgb(colour) if isinstance(colour, str) else colour
    return tuple(min(1., c * value) for c in colour)


class Surface:
    """Regular panels share corners. Split at changes in normal, colour and UV."""

    def __init__(self):
        self.panels = []
        self.blocks = []
        self.count = 0

    def quad(self, q, colour, material=MATTE, uv=None, bottom=1.):
        self.panels.append((q, rgb(colour) if isinstance(colour, str) else colour, material, uv, bottom))
        self.count += 2

    def triangles(self, points, colours, materials, uv=None):
        """Take front-clockwise triangle soup, computing normals after float conversion."""
        if not len(points):
            return
        xyz = np.asarray(points, dtype=np.float32)
        uv = xyz[:, :, (0, 2)] if uv is None else np.asarray(uv, dtype=np.float32)
        cols = rgb(colours) if isinstance(colours, str) else colours
        col = np.empty((len(xyz), 3, 4), np.float32)
        col[:, :, :3] = np.broadcast_to(cols, (len(xyz), 3))[:, None]
        col[:, :, 3] = np.broadcast_to(materials, (len(xyz),))[:, None]
        self.blocks.append((xyz, uv, col))
        self.count += len(xyz)

    def cap(self, geometry, y, colour, material=MATTE, underside=False):
        triangles = sh.get_parts(sh.constrained_delaunay_triangles(geometry))
        if not len(triangles):
            return
        xz = sh.get_coordinates(triangles).reshape(-1, 4, 2)[:, :3]
        v = np.empty((len(xz), 3, 3))
        v[:, :, (0, 2)] = xz
        v[:, :, 1] = y
        flip = np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0])[:, 1] > 0
        if underside:
            flip = ~flip
        v[flip] = v[flip, ::-1]
        self.triangles(v, colour, material)

    def solid(self, footprint, base, roof, colour, material, top_colour=None, bottom=False):
        for poly in parts(footprint):
            for wall in walls(self, poly):
                wall.face(0, wall.length, base, roof, 0, colour, material, bottom=.82)
            self.cap(poly, roof, top_colour or colour, MATTE)
            if bottom:
                self.cap(poly, base, tint(colour, .66), MATTE, underside=True)

    def arrays(self):
        if self.panels:
            xyz = np.array([p[0] for p in self.panels], np.float32)
            col = np.empty((len(xyz), 4, 4), np.float32)
            col[:, :, :3] = np.array([p[1] for p in self.panels])[:, None]
            col[:, :2, :3] *= np.array([p[4] for p in self.panels])[:, None, None]
            col[:, :, 3] = np.array([p[2] for p in self.panels])[:, None]
            uv = np.zeros((len(xyz), 4, 2), np.float32)
            uv[:, 1:3, 0] = np.linalg.norm(xyz[:, 1] - xyz[:, 0], axis=1)[:, None]
            uv[:, 2:, 1] = np.linalg.norm(xyz[:, 3] - xyz[:, 0], axis=1)[:, None]
            for i, panel in enumerate(self.panels):
                if panel[3] is not None:
                    uv[i] = panel[3]
            self.blocks.append(tuple(a[:, (0, 1, 2, 0, 2, 3)].reshape(-1, 3, a.shape[2]) for a in (xyz, uv, col)))
            self.panels.clear()
        positions, uv, colours = [np.concatenate(x) for x in zip(*self.blocks)]
        cross = np.cross(positions[:, 2] - positions[:, 0], positions[:, 1] - positions[:, 0])
        length = np.linalg.norm(cross, axis=1)
        valid = length > 1.e-4
        self.slivers = int(np.count_nonzero(~valid))
        self.repeats = 0
        # Some survey components repeat a triangle with the same orientation.
        # Keep distinct opposing faces (party walls) and drop coplanar duplicates.
        positions[positions == 0] = 0
        _, point = np.unique(positions.view("V12"), return_inverse=True)
        face = point.reshape(-1, 3)
        rot = np.argmin(face, axis=1)[:, None]
        canonical = np.take_along_axis(face, (rot + (0, 1, 2)) % 3, axis=1)
        _, first = np.unique(canonical.view("V24"), return_index=True)
        keep = np.zeros(len(face), dtype=bool)
        keep[first] = True
        self.repeats = int(np.count_nonzero(valid & ~keep))
        valid &= keep
        # The indexer can share coplanar quads, never an edge across two materials.
        normal = (cross[valid] / length[valid, None]).round(5)
        buffer = np.concatenate((positions[valid], np.broadcast_to(normal[:, None], (len(normal), 3, 3)),
                                 uv[valid], colours[valid]), axis=2).reshape(-1, 12)
        buffer[buffer == 0] = 0
        _, start, mapping = np.unique(buffer.view("V48"), return_index=True, return_inverse=True)
        order = np.argsort(start)
        data = buffer[start[order]]
        indices = np.argsort(order)[mapping.ravel()].reshape(-1, 3).astype(np.int32)
        return dict(p=data[:, :3], n=data[:, 3:6], uv=data[:, 6:8], c=data[:, 8:], i=indices)


def walls(surface, poly):
    oriented = sh.orient_polygons(poly)
    for ring in (oriented.exterior, *oriented.interiors):
        seq = ring.coords[:]
        for a, b in zip(seq, seq[1:]):
            if math.dist(a, b) > .005:
                yield Wall(surface, a, b)


class Wall:
    """Coordinates along the street face, up in mPD and outward from the building."""

    def __init__(self, surface, a, b):
        self.mesh = surface
        self.a, self.b = a, b
        self.length = math.dist(a, b)
        self.dx = (b[0] - a[0]) / self.length
        self.dz = (b[1] - a[1]) / self.length

    def point(self, u, y, d=0.):
        return (self.a[0] + u * self.dx + d * self.dz, y, self.a[1] + u * self.dz - d * self.dx)

    def xz(self, u, d=0.):
        x, _, z = self.point(u, 0., d)
        return x, z

    def face(self, u, v, lo, hi, d, colour, material=MATTE, bottom=1., uv=None):
        p = self.point
        self.mesh.quad((p(u, lo, d), p(v, lo, d), p(v, hi, d), p(u, hi, d)),
                       colour, material, uv, bottom)

    def box(self, u, v, lo, hi, back, front, colour, material=MATTE, *, rear=False, caps=True, top=True):
        """Solid projecting feature. Omit concealed back and embedded end faces."""
        p = self.point
        a, b, c, d = p(u, lo, front), p(v, lo, front), p(v, hi, front), p(u, hi, front)
        e, f, g, h = p(u, lo, back), p(v, lo, back), p(v, hi, back), p(u, hi, back)
        quad = self.mesh.quad
        quad((a, b, c, d), colour, material, bottom=.91)
        shade = tint(colour, .8)
        if caps:
            quad((e, a, d, h), shade, material)
            quad((b, f, g, c), shade, material)
        if top:
            quad((d, c, g, h), colour, material)
        quad((e, f, b, a), tint(colour, .58), material)
        if rear:
            quad((f, e, h, g), shade, material)
