"""Optional source re-extraction, separate from profile generation.

Usage, dependency versions and attributions are in docs/specs/shuto/ELEVATION.md.
Only the listed C1 source files are accessed, and only with --fetch.
"""
import argparse
import csv
import hashlib
import io
import json
import sys
import tempfile
import xml.etree.ElementTree as ET
import zipfile
from collections import defaultdict
from pathlib import Path

import laspy
import numpy as np
import pyproj
import requests
import shapely as sh
from PIL import Image
from scipy.spatial import cKDTree

from profile_c1 import ALIGNMENT, DATA, read_rows

sys.path.insert(0, str(DATA.parents[1]/"alignment"))
from plateau import entries, fetch

LP_URL = "https://gic-tokyo.s3.ap-northeast-1.amazonaws.com/2024/dig/lp/"
TERRAIN_URL = "https://gbank.gsj.jp/seamless/elev2/tokyo/17/"


def check(data, expected):
    if hashlib.sha256(data).hexdigest() != expected:
        raise ValueError("The published survey has changed. Review it before reusing station masks.")


def collect_cloud(work, xy, s, download):
    """Read one compressed LAS at a time and retain only a 32.2 m ribbon."""
    folder = work/"lp"
    folder.mkdir(exist_ok=True)
    tree = cKDTree(xy)
    vectors = np.gradient(xy, axis=0)
    vectors /= np.linalg.norm(vectors, axis=1)[:, None]
    paths = []
    for record in read_rows(DATA/"archive_hashes.csv"):
        mesh = record["mesh"]
        path = folder/(mesh+".npz")
        meta = path.with_suffix(".json")
        paths.append(path)
        if path.is_file() and meta.is_file():
            if json.loads(meta.read_text())["zip_sha256"] != record["zip_sha256"]:
                raise ValueError(f"Mismatched source for {mesh}")
            continue
        if not download:
            raise FileNotFoundError(path)
        print("Tokyo laser", mesh, flush=True)
        with tempfile.TemporaryFile(dir=work) as archive:
            digest = hashlib.sha256()
            with requests.get(LP_URL+mesh+".zip", stream=True, timeout=60) as r:
                r.raise_for_status()
                for chunk in r.iter_content(524288):
                    digest.update(chunk)
                    archive.write(chunk)
            if digest.hexdigest() != record["zip_sha256"] or archive.tell() != int(record["bytes"]):
                raise ValueError(f"Changed or truncated source archive {mesh}")
            keep = []
            with zipfile.ZipFile(archive) as z, z.open(mesh+".las") as member:
                with laspy.open(member, closefd=False, read_evlrs=False) as reader:
                    if reader.header.point_count != int(record["point_count"]):
                        raise ValueError(f"Unexpected laser return count for {mesh}")
                    for chunk in reader.chunk_iterator(160000):
                        coords = np.stack((chunk.x, chunk.y), 1)
                        dist, index = tree.query(coords, distance_upper_bound=16.1)
                        hit = dist < 16.1
                        if not hit.any():
                            continue
                        i = index[hit]
                        delta, tangent = coords[hit]-xy[i], vectors[i]
                        chain = (s[i] + np.einsum("ij,ij->i", delta, tangent)) % s[-1]
                        lateral = np.einsum("ij,ij->i", delta, tangent[:, ::-1]*[1., -1.])
                        keep.append((chain, lateral, np.asarray(chunk.z)[hit]))
        st, side, z = [np.concatenate(x) for x in zip(*keep)]
        np.savez_compressed(path, s=np.rint(st*100).astype("int32"),
                            l=np.rint(side*100).astype("int16"), z=np.rint(z*100).astype("int32"))
        meta.write_text(json.dumps(record), encoding="utf8")
    return paths


def terrain(work, xy, download):
    """Ground and water under a deck, or surface above a tunnel. Never a driving height."""
    folder = work/"dem"
    folder.mkdir(exist_ok=True)
    project = pyproj.Transformer.from_crs(6677, 3857, always_xy=True)
    x, y = project.transform(*xy.T)
    u = 65536*(1. + x/20037508.342789244)
    v = 65536*(1. - y/20037508.342789244)
    ground = np.full(len(x), np.nan)
    for tile in read_rows(DATA/"terrain_hashes.csv"):
        path = folder/tile["name"]
        a, b = map(int, path.stem.split("_"))
        mask = (u.astype(int) == a) & (v.astype(int) == b)
        if not mask.any():
            continue
        if download and not path.is_file():
            r = requests.get(f"{TERRAIN_URL}{a}/{b}.webp", timeout=25)
            r.raise_for_status()
            check(r.content, tile["sha256"])
            path.write_bytes(r.content)
        raw = path.read_bytes()
        check(raw, tile["sha256"])
        rgb = np.asarray(Image.open(io.BytesIO(raw))).astype(int)
        z = rgb[:, :, 0]*65536 + rgb[:, :, 1]*256 + rgb[:, :, 2]
        z[z > 2**23] -= 2**24
        ground[mask] = z[(v[mask]*512).astype(int)%512, (u[mask]*512).astype(int)%512] / 100.
    if not np.isfinite(ground).all() or np.any(ground == 2**23/100.):
        raise ValueError("DEM missing in the selected corridor")
    return ground


def bridges(work, xy, download):
    """Only triangular top and soffit surfaces from the bridge model support a vertical ray."""
    folder = work/"bridges"
    folder.mkdir(exist_ok=True)
    catalogue, seen, faces = {}, set(), defaultdict(list)
    for record in read_rows(DATA/"bridge_hashes.csv"):
        path = folder/record["name"]
        if download and not path.is_file():
            ward, member = path.name.split("-", 1)
            if ward not in catalogue:
                catalogue[ward] = entries(ward, work/"index")
            entry = catalogue[ward]["udx/brid/"+member]
            data = fetch(ward, entry)
            check(data, record["sha256"])
            path.write_bytes(data)
        data = path.read_bytes()
        check(data, record["sha256"])
        for bridge in ET.fromstring(data).findall(".//{*}Bridge"):
            key = bridge.attrib["{http://www.opengis.net/gml}id"]
            if key in seen:
                continue
            seen.add(key)
            for kind in ("OuterFloorSurface", "OuterCeilingSurface"):
                for face in bridge.findall(".//{*}"+kind):
                    for ring in face.findall(".//{*}posList"):
                        coords = np.fromstring(ring.text, sep=" ").reshape(-1, 3)
                        if len(coords) == 4:
                            faces[kind].append(coords[:3])
    project = pyproj.Transformer.from_crs(6668, 6677, always_xy=True)
    layers = [defaultdict(set), defaultdict(set)]
    for k, kind in enumerate(("OuterFloorSurface", "OuterCeilingSurface")):
        tri = np.array(faces[kind])
        tri[:, :, :2] = np.stack(project.transform(tri[:, :, 1], tri[:, :, 0]), 2)
        tree = sh.STRtree(sh.polygons(tri[:, :, :2]))
        i, j = tree.query(sh.points(xy), predicate="intersects")
        t = tri[j]
        n = np.cross(t[:, 1]-t[:, 0], t[:, 2]-t[:, 0])
        h = t[:, 0, 2] - np.sum((xy[i]-t[:, 0, :2])*n[:, :2], 1)/n[:, 2]
        for idx, y in zip(i, h):
            layers[k][idx].add(mm(y))
    return layers


# Laser returns at the map point can lie on another structure. Mask those
# spans before the targeted lower-level fit. Never use the fitting band as a
# height observation if the survey has no returns near the searched layer.
MASKS = ((1436, 3107), (3755, 4535), (4803, 6012), (6485, 6643),
         (6717, 6736), (9933, 12390), (12937, 12946), (13098, 13106), (13512, 13541))
OVERHEAD = ((1445, 3105), (4803, 4845), (6717, 6735), (9933, 11952),
            (12220, 12389), (12938, 12946), (13098, 13106), (13513, 13540))


def mm(y):
    return str(round(1000*y)) if np.isfinite(y) else ""


def fit_plane(q):
    """Find the densest 24 cm band and reject returns off its local plane."""
    empty = np.full(5, np.nan)
    if len(q) < 16:
        return empty
    z = np.sort(q[:, 2])
    end = z.searchsorted(z+.24)
    i = (end-np.arange(len(z))).argmax()
    valid = abs(q[:, 2]-np.median(z[i:end[i]])) < .28
    X = np.column_stack([np.ones(len(q)), q[:, :2]])
    for _ in range(3):
        if valid.sum() < 12:
            return empty
        plane = np.linalg.lstsq(X[valid], q[valid, 2], rcond=None)[0]
        valid = abs(q[:, 2]-X@plane) < .115
    if not valid.any():
        return empty
    return np.array([*plane, valid.sum(), np.ptp(q[valid, 1])])


def samples(paths, limit, period):
    parts = []
    for path in paths:
        with np.load(path) as p:
            mask = abs(p["l"]) <= limit
            parts.append(np.stack([p[k][mask] for k in ("s", "l", "z")], 1))
    cloud = np.vstack(parts)
    del parts
    cloud = cloud[cloud[:, 0].argsort()]
    if period:
        offset = np.array([period*100, 0., 0.])
        cloud = np.concatenate([cloud[cloud[:, 0] >= period*100-260]-offset,
                                cloud, cloud[cloud[:, 0] <= 260]+offset])
    # Match the original dense-strip and lower-strip centimetre conversions.
    # Changing rounding at band edges breaks ties between equal-sized modes.
    return cloud*.01 if period else cloud/100.


def reduce_laser(paths, s):
    direct = samples(paths, 310, s[-1])
    low = direct[:, 0].searchsorted(s-2.25)
    high = direct[:, 0].searchsorted(s+2.25)
    fits = []
    for st, a, b in zip(s, low, high):
        q = direct[a:b].copy()
        q[:, 0] -= st
        fits.append(fit_plane(q))
    del direct
    fit = np.stack(fits)
    top = fit[:, 0].copy()
    layer = np.full(len(s), "TOP", dtype="<U3")
    for lo, hi in MASKS:
        fit[(s >= lo) & (s <= hi)] = np.nan

    bands = defaultdict(list)
    for row in read_rows(DATA/"layer_bands.csv"):
        bands[row["band"]].append((float(row["s_m"]), float(row["search_centre_m"])))
    broad = samples(paths, 410, None)
    stations = broad[:, 0].copy()
    for band in bands.values():
        axis, guide = np.array(band).T
        for i in np.flatnonzero((s >= axis[0]) & (s <= axis[-1])):
            st = s[i]
            target = np.interp(st, axis, guide)
            span = 4.25 if st < 3140 else 2.4
            a, b = stations.searchsorted([st-span, st+span])
            q = broad[a:b].copy()
            q[:, 0] -= st
            q = q[(abs(q[:, 1]) <= (4.10 if st < 3140 else 3.6)) & (abs(q[:, 2]-target) <= .72)]
            result = fit_plane(q)
            if result[3] < 30 or abs(result[0]-target) > .75:
                result[:] = np.nan
            fit[i] = result
            if not np.isfinite(top[i]) or abs(result[0]-top[i]) > 1:
                layer[i] = "LOW"
    # At the Tanimachi edge the narrow strip can also fit the parapet.
    bad = ((abs(fit[:, 1]) > .10) | (abs(fit[:, 2]) > .105) |
           (fit[:, 4] < 1.45) | (fit[:, 3] < 25) | ((s > 2995) & (s < 3016)))
    fit[bad] = np.nan
    layer[~np.isfinite(fit[:, 0])] = ""
    return fit[:, 0], layer, top


def acquire(centre, work, download):
    check(centre.read_bytes(), ALIGNMENT)
    work.mkdir(parents=True, exist_ok=True)
    line = np.genfromtxt(centre, names=True, delimiter=",")
    xy = np.stack((line["e"], line["n"]), 1)
    s = line["s_m"]
    paths = collect_cloud(work, xy, s, download)
    ground = terrain(work, xy, download)
    deck, underside = bridges(work, xy, download)
    surface, layer, top = reduce_laser(paths, s)
    output = work/"survey.csv"
    with output.open("w", newline="", encoding="utf8") as stream:
        out = csv.writer(stream, lineterminator="\n")
        out.writerow(("i", "lp_mm", "layer", "terrain_mm", "floor_mm", "soffit_mm", "upper_mm"))
        for i, st in enumerate(s[:-1]):
            upper = mm(top[i]) if any(a <= st <= b for a, b in OVERHEAD) else ""
            out.writerow([i, mm(surface[i]), layer[i], mm(ground[i]),
                          "|".join(sorted(deck[i])), "|".join(sorted(underside[i])), upper])
    return output


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("centre", type=Path)
    ap.add_argument("work", type=Path)
    ap.add_argument("--fetch", action="store_true", help="Fetch missing public tiles, about 4.8 GB")
    args = ap.parse_args()
    path = acquire(args.centre, args.work, args.fetch)
    print(path, hashlib.sha256(path.read_bytes()).hexdigest())
    if path.read_bytes() != (DATA/"observations.csv").read_bytes():
        raise ValueError("Survey differs from committed observations. Compare source layers before replacing.")
