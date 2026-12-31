"""Build the offline Tsim Sha Tsui architectural layers, or audit existing output."""
import argparse
from collections import Counter
import csv
import json
from pathlib import Path
import platform
from tempfile import TemporaryDirectory

import fast_simplification
import numpy as np
import shapely

import district
import landmarks
import planetarium
import trees
import verify
from mesh import Surface
from survey import Course, Models, digest

CREDIT = ("Source and intellectual property © Government of the Hong Kong Special Administrative Region, "
          "Lands Department, Highways Department, Transport Department and relevant organisations. "
          "Data via CSDI Portal and DATA.GOV.HK. Independent, non-official derived geometry and styling.")
TERMS = ("https://portal.csdi.gov.hk/csdi-webpage/doc/TNC", "https://data.gov.hk/en/terms-and-conditions")
INPUTS = ("buildings.geojson", "canopies.geojson", "points.geojson", "pavement_hyd.geojson",
          "pedestrian_lines.geojson", "shore.geojson", "model_index.csv", "named_buildings.csv",
          "nt_sources.csv", "nt_geometry.csv", "engineering_meshes.csv", "footbridges.csv")
OUTPUTS = ("district.npz", "landmarks.npz", "trees.csv", "architecture_sources.csv", "architecture.json")


def save(surface, path):
    arrays = surface.arrays()
    filters = {"slivers_removed": surface.slivers, "repeated_triangles_removed": surface.repeats}
    if path.stem == "landmarks":
        filters["dome_normals"] = planetarium.smooth(arrays)
    np.savez(path, **arrays)
    return filters


def source_table(path, models):
    with path.open("w", encoding="utf-8", newline="") as handle:
        table = csv.writer(handle, lineterminator="\n")
        table.writerow(("ib1000", "model", "sheet", "treatment"))
        for i, (model, label, _) in sorted({**landmarks.MODELS, "1108244035": landmarks.MASTERPIECE}.items()):
            table.writerow((i, model, models.used[model], label))
        for identity, model in sorted(models.crowns.items()):
            table.writerow((identity, model, models.used[model], "upper roof projection"))


def run(study, road, dest, check):
    course = Course(road)
    stats = Counter()
    buildings, index, cuts = district.outlines(study, course, stats)
    audit = {"credit": CREDIT, "terms": TERMS, "route_sha256": digest(road),
             "route_mode": "guide" if course.preview else "game",
             "inputs": {key: digest(study / "survey" / key) for key in INPUTS},
             "versions": {"python": platform.python_version(), "numpy": np.__version__,
                          "shapely": shapely.__version__, "geos": shapely.geos_version_string,
                          "fast_simplification": fast_simplification.__version__}}
    footprints = {b.id: b.footprint for b in buildings}
    models = Models(study)
    if check:
        saved = json.loads((dest / "architecture.json").read_text(encoding="utf-8"))
        for field in ("inputs", "route_sha256", "route_mode"):
            verify.require(audit[field] == saved[field], f"Different source or route in {field}")
        canopies = district.canopy_network(study, course, Surface(), stats)
        result = verify.inspect(study, dest, course, buildings, canopies)
        verify.require(result == saved["verification"], "Readback differs from compiled assets")
        verify.require(saved["source_table_sha256"] == digest(dest / "architecture_sources.csv"),
                       "Source manifest has changed")
        verify.require(saved["projection_checks"] == verify.inspect_sources(models, buildings),
                       "Survey shell check differs")
        return result
    dest.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=dest, prefix=".harbour-") as temp:
        stage = Path(temp)
        surface = Surface()
        audit["landmarks"] = landmarks.build(surface, footprints, models)
        audit["landmarks_filter"] = save(surface, stage / "landmarks.npz")
        surface = Surface()
        district.build(surface, buildings, index, course, models, stats)
        canopies = district.canopy_network(study, course, surface, stats)
        audit["district_filter"] = save(surface, stage / "district.npz")
        audit["district"] = dict(stats)
        audit["footprint_setbacks"] = cuts
        audit["trees"] = trees.generate(study, course, list(footprints.values()), canopies, stage / "trees.csv")
        audit["verification"] = verify.inspect(study, stage, course, buildings, canopies)
        audit["projection_checks"] = verify.inspect_sources(models, buildings)
        audit["models_read"] = len(models.used)
        audit["roof_sources"] = len(models.crowns)
        source_table(stage / "architecture_sources.csv", models)
        audit["source_table_sha256"] = digest(stage / "architecture_sources.csv")
        (stage / "architecture.json").write_text(json.dumps(audit, ensure_ascii=False, sort_keys=True, indent=2,
                                                            allow_nan=False) + "\n", encoding="utf-8")
        # No partial NPZ files are exposed to a concurrently reading packer.
        for filename in OUTPUTS:
            (stage / filename).replace(dest / filename)
    return audit["verification"]


if __name__ == "__main__":
    arg = argparse.ArgumentParser(description=__doc__)
    arg.add_argument("--study", type=Path, required=True, help="Survey root containing survey/ and nt/")
    arg.add_argument("--road", type=Path, required=True, help="trk16.csv, or the explicit preview guide.csv")
    arg.add_argument("--out", type=Path, required=True, help="Separate asset output folder")
    arg.add_argument("--verify-only", action="store_true", help="Reopen the outputs and compare to their manifest")
    args = arg.parse_args()
    if args.out.resolve().is_relative_to(args.study.resolve()):
        arg.error("Choose an output folder outside the input survey")
    result = run(args.study, args.road, args.out, args.verify_only)
    print(json.dumps(result, ensure_ascii=False, indent=2, allow_nan=False))
