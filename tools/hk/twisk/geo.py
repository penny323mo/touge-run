"""Route Twisk metric coordinates, road projection and terrain raster readers."""
import csv
from dataclasses import dataclass
from hashlib import sha256
from pathlib import Path
import struct
from zipfile import ZipFile

import numpy as np
import shapely as sh


ORIGIN = np.array([830452.067, 826301.741])


def local(points):
    """HK80 E,N -> game X,Z, with Y dealt with separately."""
    return (np.asarray(points) - ORIGIN) * [1., -1.]


def rows(path):
    with open(path, newline="", encoding="utf-8-sig") as stream:
        return list(csv.DictReader(stream))


def digest(path):
    with open(path, "rb") as stream:
        return sha256(stream.read()).hexdigest()


def smooth(v, a=0., b=1.):
    v = np.clip((v - a) / (b - a), 0., 1.)
    return v * v * (3. - 2. * v)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def xyz(xz, y):
    xz = np.asarray(xz)
    return np.stack(np.broadcast_arrays(xz[..., 0], y, xz[..., 1]), axis=-1)


@dataclass
class Frame:
    s: np.ndarray
    xz: np.ndarray
    y: np.ndarray
    w: np.ndarray
    right: np.ndarray

    @property
    def forward(self):
        return np.stack([self.right[..., 1], -self.right[..., 0]], axis=-1)

    def at(self, offset):
        return self.xz + self.right * np.asarray(offset)[..., None]


class Road:
    """Use the actual race mesh stations and the surveyed game heading convention."""
    def __init__(self, path):
        r = np.genfromtxt(path, names=True, delimiter=",")
        if not all(k in r.dtype.names and np.all(np.isfinite(r[k])) for k in ("s", "x", "y", "z", "h", "w", "d")):
            raise ValueError("Need finite s,x,y,z,h,w,d road columns")
        self.s = r["s"]
        self.xy = np.column_stack([r["x"], r["z"]])
        self.w = r["w"]
        self.y = r["y"]
        self.h = np.unwrap(r["h"])
        self.length = self.s[-1]
        self.delta = np.diff(self.xy, axis=0)
        self.len2 = np.sum(self.delta**2, axis=1)
        if (abs(self.length - 11436.279) > 2 or abs(self.s[0]) > 1e-4 or
                not (np.diff(self.s) > 0).all() or np.min(self.len2) < 1e-9):
            raise ValueError("Unexpected Route Twisk direction, length or duplicate station")
        self.line = sh.LineString(self.xy)
        segments = sh.linestrings(np.stack([self.xy[:-1], self.xy[1:]], axis=1))
        self.tree = sh.STRtree(segments)

    def frame(self, s):
        s = np.asarray(s)
        h = np.interp(s, self.s, self.h)
        right = np.stack([np.cos(h), -np.sin(h)], axis=-1)
        xz = np.stack([np.interp(s, self.s, a) for a in self.xy.T], axis=-1)
        return Frame(s, xz, np.interp(s, self.s, self.y), np.interp(s, self.s, self.w), right)

    def closest(self, xz):
        """Project points to their closest *segment*, including the opposite arm of a bend."""
        xz = np.asarray(xz)
        j = self.tree.nearest(sh.points(xz))
        v = self.delta[j]
        r = xz - self.xy[j]
        f = np.clip(np.sum(r * v, axis=-1) / self.len2[j], 0, 1)
        point = self.xy[j] + v * f[..., None]
        station = self.s[j] + f * (self.s[j+1] - self.s[j])
        vec = xz - point
        sign = np.where(vec[..., 1]*v[..., 0] - vec[..., 0]*v[..., 1] >= 0, 1, -1)
        return station, np.linalg.norm(vec, axis=-1) * sign

    def panels(self, beyond):
        """Two 3-D triangles per station interval with the exact race headings."""
        f = self.frame(self.s)
        left,right = (xyz(f.at(k*(f.w+beyond)),f.y) for k in (-1,1))
        return np.concatenate([np.stack([left[:-1],right[:-1],right[1:]],axis=1),
                               np.stack([left[:-1],right[1:],left[1:]],axis=1)])

    def crown_ceiling(self, xz, radius):
        """Conservative maximum deck height under *all* touched road triangles."""
        panels = self.panels(.75)
        tree = sh.STRtree(sh.polygons(panels[:,:,[0,2]]))
        q,t = tree.query(sh.points(xz),predicate="dwithin",distance=radius)
        highest = np.full(len(xz),-np.inf)
        np.maximum.at(highest,q,panels[t,:,1].max(axis=1))
        return highest

    def corridor(self, beyond):
        frame = self.frame(self.s)
        ribbon = np.concatenate([frame.at(frame.w + beyond), frame.at(-frame.w - beyond)[::-1]])
        return sh.make_valid(sh.Polygon(ribbon))


class Sheet:
    """Decode the uncompressed Float32 tiles in CEDD's 2020 DTM GeoTIFFs only."""
    def __init__(self, path):
        with ZipFile(path) as z:
            names = z.namelist()
            if len(names) != 1 or not names[0].lower().endswith(".tif"):
                raise ValueError(f"Unexpected archive layout {path.name}")
            raw = z.read(names[0])
        if raw[:4] != b"II*\x00":
            raise ValueError("Expected a little-endian GeoTIFF")
        ifd = struct.unpack_from("<I", raw, 4)[0]
        tags = {}
        for j in range(struct.unpack_from("<H", raw, ifd)[0]):
            pos = ifd + 2 + j * 12
            tag, dtype, count, addr = struct.unpack_from("<HHII", raw, pos)
            if dtype not in (3, 4, 12):
                continue
            fmt = np.dtype({3:"<u2", 4:"<u4", 12:"<f8"}[dtype])
            offset = addr if count * fmt.itemsize > 4 else pos + 8
            tags[tag] = np.frombuffer(raw, dtype=fmt, count=count, offset=offset)
        expected = {256:1500, 257:1200, 258:32, 259:1, 277:1, 322:128, 323:128, 339:3}
        if not (all(tags[k][0] == v for k,v in expected.items()) and
                np.array_equal(tags[33550], [.5,.5,0]) and (tags[33922][:3] == 0).all() and
                len(tags[324]) == 120 and (tags[325] == 65536).all()):
            raise ValueError("Unsupported raster dimensions, compression or pixel model")
        self.east, self.north = tags[33922][3:5].tolist()
        tiles = [np.frombuffer(raw, "<f4", count=128*128, offset=int(addr)) for addr in tags[324]]
        grid = np.array(tiles).reshape(10, 12, 128, 128).transpose(0, 2, 1, 3)
        self.grid = grid.reshape(1280, 1536)[:1200, :1500].copy()

    def overlay(self, en, output):
        # Linear sampling about pixel centres. Blend back into the wider 5 m
        # terrain only along the *outside* of the 19-sheet survey.
        col = (en[:, 0] - self.east) * 2
        row = (self.north - en[:, 1]) * 2
        idx = np.where((col >= 0) & (row >= 0) & (col < 1500) & (row < 1200))[0]
        col = np.clip(col[idx] - .5, 0, 1498.99999)
        row = np.clip(row[idx] - .5, 0, 1198.99999)
        i, j = col.astype(int), row.astype(int)
        dx, dy = col - i, row - j
        a,b,c,d = (self.grid[j + dj, i + di] for dj,di in ((0,0),(0,1),(1,0),(1,1)))
        ok = np.minimum.reduce([a,b,c,d]) > -100
        v = (a*(1-dx) + b*dx)*(1-dy) + (c*(1-dx) + d*dx)*dy
        output[idx[ok]] = v[ok]


def wide_heights(archive, en):
    """Sample select cells only. No full-size unzipped Hong Kong raster is written."""
    xy = (en - [800000.,848000.]) * [.2, -.2]
    i, j = np.floor(xy).astype(int).T
    if min(np.min(i), np.min(j)) < 0 or np.max(i) >= 12750 or np.max(j) >= 9600:
        raise ValueError("Outside the 5 m LandsD model")
    lookup = {}
    for k in (0,1):
        order = np.argsort(j, kind="stable")
        splits = np.where(np.diff(j[order]) != 0)[0] + 1
        for group in np.split(order, splits):
            lookup.setdefault(j[group[0]] + k, []).append((group,k))
    samples = np.full((len(en), 2, 2), np.nan)
    with ZipFile(archive) as z, z.open("Whole_HK_DTM_5m.asc") as stream:
        header = {a.decode():float(b) for a,b in (stream.readline().split() for _ in range(6))}
        if header != dict(ncols=12751,nrows=9601,xllcorner=799997.5,yllcorner=799997.5,
                          cellsize=5,NODATA_value=-9999):
            raise ValueError("Unexpected 5 m LandsD grid")
        for n,row in enumerate(stream):
            if n not in lookup:
                continue
            values = row.split()
            for group, k in lookup[n]:
                for dx in (0,1):
                    samples[group,k,dx] = [float(values[x]) for x in i[group]+dx]
    if not np.isfinite(samples).all() or (samples <= -9999).any():
        raise ValueError("Unsampled cells or NoData in wide terrain")
    u,v = (xy - np.floor(xy)).T
    return ((samples[:,0,0]*(1-u) + samples[:,0,1]*u) * (1-v) +
            (samples[:,1,0]*(1-u) + samples[:,1,1]*u) * v)


def ground_heights(study, wide, xz, distance):
    en = ORIGIN + xz * [1.,-1.]
    fine = np.full(len(xz), np.nan)
    coverage = []
    for rec in rows(Path(study) / "survey/dtm_sources.csv"):
        path = Path(study) / (rec["sheet"] + ".zip")
        if digest(path) != rec["sha256"]:
            raise ValueError(f"Wrong source raster {path.name}")
        sheet = Sheet(path)
        sheet.overlay(en, fine)
        coverage.append(sh.box(sheet.east, sheet.north-600, sheet.east+750, sheet.north))
    if len(coverage) != 19:
        raise ValueError("Expected all nineteen 2020 DTM tiles")
    fraction = np.zeros(len(xz))
    ok = np.isfinite(fine)
    boundary = sh.union_all(coverage).boundary
    edge = sh.distance(sh.points(en[ok]), boundary)
    fraction[ok] = np.maximum(smooth(edge, 0, 24), 1 - smooth(distance[ok], 8, 30))
    coarse = fraction < 1
    out = np.nan_to_num(fine) * fraction
    out[coarse] += wide_heights(wide, en[coarse]) * (1 - fraction[coarse])
    return out, {"tiles":len(coverage), "fine_samples":int(ok.sum()),
                 "wide_samples":int(coarse.sum()), "blended":int((ok & coarse).sum())}
