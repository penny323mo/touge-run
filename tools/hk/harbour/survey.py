"""Offline reader for the LandsD geometry-only survey and the local race line."""
from collections import defaultdict
import csv
from functools import lru_cache
import hashlib
import io
import json
from pathlib import Path
import struct
import zipfile
import zlib

import numpy as np
import shapely as sh
from shapely.geometry import shape

E0, N0 = 835805.1062, 817313.5588


def rows(path):
    with path.open(encoding="utf-8-sig", newline="") as handle:
        return list(csv.DictReader(handle))


def digest(path):
    with path.open("rb") as handle:
        return hashlib.file_digest(handle, "sha256").hexdigest()


def features(study, name):
    raw = json.loads((study / "survey" / f"{name}.geojson").read_text(encoding="utf-8"))
    if not raw["crs"]["properties"]["name"].endswith("2326"):
        raise ValueError("Expected Hong Kong 1980 Grid")
    for feature in raw["features"]:
        footprint = sh.transform(shape(feature["geometry"]), lambda a: (a - (E0, N0)) * (1., -1.))
        yield feature["properties"], footprint


def parts(geometry):
    if geometry.is_empty:
        return
    if geometry.geom_type == "Polygon":
        yield geometry
    for member in getattr(geometry, "geoms", ()):
        yield from parts(member)


class Course:
    """Conservative swept width, including segment interiors and closed-loop join."""

    def __init__(self, path):
        data = rows(path)
        self.preview = "mid_e" in data[0]
        if self.preview:
            route = [(float(q["mid_e"]) - E0, N0 - float(q["mid_n"]), float(q["s_m"]),
                      float(q["z_smooth_mPD"]), float(q["span_m"]) / 2) for q in data]
        else:
            route = [[float(q[k]) for k in ("x", "z", "s", "y", "w")] for q in data]
        self.samples = samples = np.asarray(route)
        if not np.isfinite(samples).all() or np.min(samples[:, 4]) <= 0 or len(samples) < 100:
            raise ValueError("Invalid road CSV")
        xy = samples[:, :2]
        if np.linalg.norm(xy[-1] - xy[0]) > 12:
            raise ValueError("Expected a closed course")
        self.line = sh.LineString(np.vstack((xy, xy[0])))
        self.points = sh.STRtree(sh.points(xy))
        self.pairs = np.stack((xy, np.roll(xy, -1, axis=0)), axis=1)
        self.segments = sh.linestrings(self.pairs)
        self.widths = np.maximum(samples[:, 4], np.roll(samples[:, 4], -1))
        self.index = sh.STRtree(self.segments)
        # A circumscribed buffer, with extra headroom for float32 export. Keep all
        # architecture outside this area, including overhangs above the car.
        guard = sh.buffer(self.segments, (self.widths + .80) / np.cos(np.pi / 32), quad_segs=8)
        self.clear = sh.union_all(guard)
        self.setback = self.clear.buffer(.42)
        sh.prepare(self.clear)
        sh.prepare(self.setback)

    def nearest(self, xz):
        return self.samples[self.points.nearest(sh.Point(xz))]

    def level(self, xz):
        x, z, station, height, _ = self.nearest(xz)
        distance = np.hypot(x - xz[0], z - xz[1])
        if 128 <= station <= 461 or (90 < station < 500 and height < 3.5):
            height = np.interp(station, (128, 235, 364, 461), (3.75, 4.13, 4.64, 4.45))
        return (height + .06) if distance <= 26 else np.clip(height + .06, 4., 5.)


def decode_gltf(doc, binary):
    """Read positions only. Apply glTF node matrices before localizing in float64."""
    def read(index):
        a = doc["accessors"][index]
        v = doc["bufferViews"][a["bufferView"]]
        if v.get("buffer", 0) != 0 or "sparse" in a:
            raise ValueError("Unexpected accessor")
        n = {"VEC3": 3, "SCALAR": 1}[a["type"]]
        t = np.dtype({5121: "u1", 5123: "<u2", 5125: "<u4", 5126: "<f4"}[a["componentType"]])
        return np.ndarray((a["count"], n), dtype=t, buffer=binary,
                          offset=a.get("byteOffset", 0) + v.get("byteOffset", 0),
                          strides=(v.get("byteStride", n * t.itemsize), t.itemsize))

    vertices, faces = [], []

    def walk(index, parent):
        node = doc["nodes"][index]
        if set(node).intersection(("rotation", "translation", "scale")):
            raise ValueError("This export expects matrix transforms")
        transform = parent @ np.array(node.get("matrix", np.eye(4))).reshape(4, 4, order="F")
        if "mesh" in node:
            for primitive in doc["meshes"][node["mesh"]]["primitives"]:
                if primitive.get("mode", 4) != 4:
                    raise ValueError("Expected triangles")
                xyz = read(primitive["attributes"]["POSITION"])
                offset = transform[:3, 3] - (E0, 0., -N0)
                indices = read(primitive["indices"]) if "indices" in primitive else np.arange(len(xyz))
                faces.append(indices.astype(np.int32).reshape(-1, 3) + sum(map(len, vertices)))
                vertices.append(xyz @ transform[:3, :3].T + offset)
        for child in node.get("children", []):
            walk(child, transform)

    for node in doc["scenes"][doc.get("scene", 0)]["nodes"]:
        walk(node, np.eye(4))
    return np.vstack(vertices), np.vstack(faces)


class Models:
    """Read CRC-checked glTF members from the study's local partial ZIP cache."""

    def __init__(self, study):
        self.folder = study / "nt"
        records = rows(study / "survey" / "model_index.csv")
        self.index = {r["model"]: r for r in records if r["class"] == "BUILDING"}
        self.used = {}
        self.crowns = {}
        self.chunks = defaultdict(list)
        self.directory = {}
        for q in rows(study / "survey" / "nt_geometry.csv"):
            filename = q["file"]
            if Path(filename).name != filename or not filename.endswith(".slice"):
                raise ValueError("Unexpected local cache name")
            lo, hi = map(int, Path(filename).stem.rsplit("-", 2)[1:])
            self.chunks[q["sheet"]].append((lo, hi, filename, q["sha256"]))
        self.sheet_hash = {q["sheet"]: q["directory_sha256"] for q in rows(study / "survey" / "nt_sources.csv")}

    @lru_cache(maxsize=4)
    def chunk(self, name, expected):
        data = (self.folder / name).read_bytes()
        if hashlib.sha256(data).hexdigest() != expected:
            raise ValueError(f"Source digest mismatch for {name}")
        return data

    def entries(self, sheet):
        if sheet not in self.directory:
            central = (self.folder / f"{sheet}.central").read_bytes()
            if hashlib.sha256(central).hexdigest() != self.sheet_hash[sheet]:
                raise ValueError(f"Directory digest mismatch for {sheet}")
            tail = (self.folder / f"{sheet}.eocd").read_bytes()
            offset = struct.unpack_from("<I", tail, 16)[0]
            with zipfile.ZipFile(io.BytesIO(central + tail)) as archive:
                self.directory[sheet] = {Path(e.filename).name: (e, e.header_offset + offset)
                                         for e in archive.infolist() if e.filename.startswith("BUILDING/")}
        return self.directory[sheet]

    def member(self, sheet, name):
        entry, pos = self.entries(sheet)[name]
        start, _, filename, expected = next(q for q in self.chunks[sheet] if q[0] <= pos <= q[1])
        data = self.chunk(filename, expected)
        k = pos - start
        name_len, extra = struct.unpack_from("<HH", data, k + 26)
        if data[k:k + 4] != b"PK\x03\x04" or data[k + 30:k + 30 + name_len].decode() != entry.filename:
            raise ValueError(f"ZIP header mismatch for {name}")
        begin = k + 30 + name_len + extra
        body = data[begin:begin + entry.compress_size]
        if entry.compress_type == zipfile.ZIP_DEFLATED:
            body = zlib.decompress(body, -15)
        if len(body) != entry.file_size or zlib.crc32(body) != entry.CRC:
            raise ValueError(f"ZIP member checksum mismatch for {name}")
        return body

    def load(self, identifier):
        record = self.index[identifier]
        sheet = record["sheet"]
        doc = json.loads(self.member(sheet, identifier + ".gltf"))
        vertices, triangles = decode_gltf(doc, self.member(sheet, identifier + ".bin"))
        if len(triangles) != int(record["faces"]) or not np.isfinite(vertices).all():
            raise ValueError(f"Unexpected model data for {identifier}")
        self.used[identifier] = sheet
        return vertices, triangles
