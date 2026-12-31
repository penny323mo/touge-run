"""Local horizontal axes are [east, south]. Height is kept separate until mesh export."""
import hashlib
import sys
from pathlib import Path

import numpy as np
import shapely as sh
from scipy.spatial import cKDTree

SHUTO = Path(__file__).resolve().parents[1]
sys.path.append(str(SHUTO/'elevation'))
import profile_c1

PROFILE_HASH = 'fe265270013180c0dbd902692a368d15b5063d8eebfcdff222733268f47ac459'


def right(v):
    return v[..., ::-1] * [-1., 1.]


def unit(v):
    return v / np.maximum(1.e-10, np.linalg.norm(v, axis=-1, keepdims=True))


def spans(active):
    edges = np.flatnonzero(np.diff(np.r_[False, active, False]))
    return [np.arange(a, b) for a, b in edges.reshape(-1, 2)]


def field(x):
    return np.asarray(x, float)


class Circuit:
    """The final row closes the line. Use measured station values throughout."""
    def __init__(self, centre, profile):
        for path, digest in [(centre, profile_c1.ALIGNMENT), (profile, PROFILE_HASH)]:
            if hashlib.sha256(path.read_bytes()).hexdigest() != digest:
                raise ValueError(f'Review the C1 structure placements before using {path.name}')
        c, r = [np.genfromtxt(p, names=True, delimiter=',', dtype=None, encoding='utf8')
                for p in (centre, profile)]
        if not np.array_equal(c['s_m'], r['s_m']):
            raise ValueError('Road and profile chainages differ')
        self.origin = np.array([c['e'][0], c['n'][0]])
        self.s = c['s_m']
        self.period = self.s[-1]
        self.xy = self.local(c['e'], c['n'])
        self.y = r['y_m']
        self.half = c['w_m'] * .5
        self.kind = r['kind']
        self.cover = r['cover']
        self.upper = r['upper_y_m']
        self.ground = r['terrain_m']
        t = self.xy[:-1]
        derivative = unit(np.roll(t, -1, axis=0)-np.roll(t, 1, axis=0))
        self.dir = np.vstack([derivative, derivative[0]])
        self.right = right(self.dir)
        self.line = sh.LineString(self.xy)
        self.tree = cKDTree(t)

    def local(self, e, n):
        return (np.stack((e, n), axis=-1) - self.origin) * [1., -1.]

    def sample(self, s, values):
        if values.ndim == 2:
            return np.stack([self.sample(s, v) for v in values.T], axis=-1)
        return np.interp(field(s) % self.period, self.s, values)

    def position(self, s, side=0.):
        return self.sample(s, self.xy) + field(side)[..., None]*self.sample(s, self.right)

    def project(self, xy):
        _, i = self.tree.query(xy)
        delta = xy-self.xy[i]
        st = (self.s[i] + (delta*self.dir[i]).sum(axis=-1)) % self.period
        side = (delta*self.right[i]).sum(axis=-1)
        return st, side, i

    def corridor(self, extra):
        width = (self.half + extra)[:, None]
        a, b = self.xy - self.right*width, self.xy + self.right*width
        return sh.Polygon(a, [b])
