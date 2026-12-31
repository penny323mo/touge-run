"""Build the two offline Hong Kong harbour background layers."""

import argparse
from hashlib import sha256
import json
from pathlib import Path

import numpy as np

from tools.hk.horizon.far_city import EYE_MIN, EYE_MAX, neighbourhoods, parcels, road_neighbours, select
from tools.hk.horizon.landmarks import compile_anchors
from tools.hk.horizon.ridges import WHOLE_HK, terrain
from tools.hk.horizon.survey import ATTRIBUTION
from tools.hk.horizon.verify import check


def merge(layers):
    offsets = np.cumsum([0] + [len(m["p"]) for m in layers[:-1]], dtype=np.int32)
    result = {key: np.vstack([m[key] for m in layers]) for key in ("p", "n", "uv", "c")}
    result["i"] = np.vstack([m["i"] + k for k, m in zip(offsets, layers)])
    return result


def build(args):
    args.output.mkdir(parents=True, exist_ok=True)
    road = np.loadtxt(args.road, delimiter=",", skiprows=1)
    if (road[:, 1:4].min(axis=0) < EYE_MIN + 12.0).any() or (road[:, 1:4].max(axis=0) > EYE_MAX - 12.0).any():
        raise ValueError("Camera path moved outside the horizon support volume")
    buildings = list(parcels(args.buildings))
    near = road_neighbours(args.near)
    selected = select(buildings, road, near)
    towers, anchors = compile_anchors(args.roofs, buildings, near)
    for anchor in anchors:
        wall = next(b for b in buildings if b.key == anchor["key"])
        anchor["centre_xz"] = np.round(wall.footprint.centroid.coords[0], 3).tolist()
    remaining = 49980 - sum(len(m["i"]) for m in towers)
    if remaining < 14800:
        raise ValueError("Insufficient triangles left after roof reduction")
    blocks, frames, counts = neighbourhoods(selected, remaining)
    np.savez(args.output / "skyline.npz", **merge(towers + blocks))
    np.savez(args.output / "hills.npz", **terrain(args.dtm))
    checks = check(args.output, road, anchors, args.roofs)
    files = {f.name: sha256(f.read_bytes()).hexdigest() for f in (args.road, args.buildings, args.near)}
    report = dict(
        credit=ATTRIBUTION,
        sources=files,
        dtm_sha256=WHOLE_HK,
        anchors=anchors,
        selected_towers=len(frames),
        distance_bands=counts,
        selection_sha256=sha256(json.dumps(frames).encode()).hexdigest(),
        checks=checks,
    )
    (args.output / "horizon.json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print("Street", checks["skyline"])
    print("Terrain", checks["hills"])
    print("Selected", len(frames), "landmarks", len(anchors), "roof delta", checks["top_delta_m"])


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ("road", "near", "buildings", "roofs", "dtm", "output"):
        cli.add_argument(name, type=Path)
    build(cli.parse_args())
