"""Batched indexed scene construction. Clockwise triangle winding in game XYZ."""
from collections import Counter

import numpy as np
from circuit import field, right, unit

UP = np.array([0., 1., 0.])
CONCRETE, GRASS, STONE, PAVING, WATER, ASPHALT, PAINT, EARTH = range(8)


def xyz(xz, h=0.):
    p = field(xz)
    height = np.broadcast_to(h, p.shape[:-1])
    return np.stack((p[..., 0], height, p[..., 1]), axis=-1)


class Mesh:
    def __init__(self):
        self.faces = []
        self.count = Counter()
        self.stage = 'base'
        self.skipped = 0

    def section(self, name):
        self.stage = name

    def triangles(self, pts, colour, material, normal=UP, uv=None):
        p = np.asarray(pts, dtype=np.float32).reshape(-1, 3, 3)
        if not len(p):
            return
        cross = np.cross(p[:, 1]-p[:, 0], p[:, 2]-p[:, 0])
        norm = np.linalg.norm(cross, axis=1)
        valid = (norm > .0008) & np.all(np.isfinite(p), axis=(1, 2))
        if not np.isfinite(p).all():
            raise ValueError(f'Non-finite vertex in {self.stage}')
        self.skipped += int((~valid).sum())
        if not valid.any():
            return
        n = -unit(cross)
        flip = np.sum(n*field(normal), axis=1) < 0
        n[flip] *= -1
        if uv is None:
            # Triplanar metre UVs. Wall V is up, ground U/V are east/south.
            uv = p[:, :, [0, 2]].copy()
            wall = abs(n[:, 1]) < .52
            if wall.any():
                uv[wall, :, 0] = (p[wall, :, 0]*n[wall, 2, None] -
                                  p[wall, :, 2]*n[wall, 0, None])
                uv[wall, :, 1] = p[wall, :, 1]
        rgb = np.asarray(colour)
        if rgb.ndim == 2:
            rgb = rgb[:, None, :]
        tint = np.empty((len(p), 3, 4), dtype=np.float32)
        tint[:, :, :3] = rgb
        tint[:, :, 3] = np.broadcast_to(material, (len(p),))[:, None]
        v = np.concatenate([p[valid], np.broadcast_to(n[valid, None], p[valid].shape),
                            np.asarray(uv)[valid], tint[valid]], axis=2)
        f = flip[valid]
        v[f] = v[f][:, [0, 2, 1]]
        self.faces.append(v.astype(np.float32, copy=False))
        self.count[self.stage] += len(v)

    def quads(self, a, b, c, d, colour, material=CONCRETE, normal=UP, uv=None):
        p = np.stack((a, b, c, d), axis=-2).reshape(-1, 4, 3)
        if len(p) == 0:
            return
        k = [0, 1, 2, 0, 2, 3]
        for_vertices = np.asarray(colour)
        if for_vertices.ndim == 3:
            rgb = for_vertices[:, k].reshape(-1, 3, 3)
        elif for_vertices.ndim == 2:
            rgb = np.repeat(for_vertices, 2, axis=0)
        else:
            rgb = for_vertices
        if field(normal).ndim == 2:
            normal = np.repeat(normal, 2, axis=0)
        if np.ndim(material):
            material = np.repeat(material, 2)
        if uv is not None:
            uv = uv[:, k].reshape(-1, 3, 2)
        self.triangles(p[:, k].reshape(-1, 3, 3), rgb, material, normal, uv)

    def boxes(self, a, b, width, bottom, top, colour, material=CONCRETE,
              *, cap_top=True, cap_bottom=True, sides=True, ends=True):
        """Horizontal plan segments, optionally graded using Nx2 top and bottom levels."""
        a, b = field(a).reshape(-1, 2), field(b).reshape(-1, 2)
        if not len(a):
            return
        w = np.broadcast_to(width, (len(a),))
        v = unit(b-a)
        t = right(v)
        half = t * (.5*w)[:, None]

        def corners(h):
            h = field(h)
            h0, h1 = h.T if h.ndim == 2 else (h, h)
            return xyz(a-half, h0), xyz(b-half, h1), xyz(b+half, h1), xyz(a+half, h0)

        l0, l1, l2, l3 = corners(bottom)
        h0, h1, h2, h3 = corners(top)
        c = field(colour)
        if cap_top:
            self.quads(h0, h1, h2, h3, c, material)
        if cap_bottom:
            self.quads(l0, l1, l2, l3, c*.77, material, -UP)
        if sides:
            self.quads(l0, h0, h1, l1, c*.96, material, xyz(-t))
            self.quads(l3, h3, h2, l2, c*.96, material, xyz(t))
        if ends:
            self.quads(l0, h0, h3, l3, c*.89, material, xyz(-v))
            self.quads(l1, h1, h2, l2, c*.89, material, xyz(v))

    def save(self, path):
        v = np.concatenate(self.faces).reshape(-1, 12)
        # Share smooth spans only. Coincident material boundaries, hard
        # edges and different UVs still have independent vertex records.
        v = np.ascontiguousarray(v, dtype='<f4')
        k = v.copy()
        k[:, 3:6] = np.rint(k[:, 3:6]*6.)+0.
        _, first, inverse = np.unique(k.view(np.dtype('V48')).ravel(),
                                      return_index=True, return_inverse=True)
        normals = np.column_stack([np.bincount(inverse, weights=v[:, axis])
                                   for axis in (3, 4, 5)])
        v = v[first]
        v[:, 3:6] = unit(normals)
        i = inverse.reshape(-1, 3).astype('<i4')
        np.savez(path, p=v[:, :3], n=v[:, 3:6], uv=v[:, 6:8], c=v[:, 8:12], i=i)
        return {'vertices': len(v), 'triangles': len(i), 'skipped_slivers': self.skipped,
                    'groups': dict(self.count)}
