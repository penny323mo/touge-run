"""Compile and verify the Route Twisk scenery from local survey files, entirely offline."""
import argparse
import json
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
import shapely as sh

from geo import Road, digest, rows
from landscape import ground_mesh, terrain_arrays
from layout import Sites
from markers import junctions
from model import Mesh, save_arrays
from pavilions import pavilions
from roadside import roadside
from stops import bus_bays
from verify import LAYERS, check, require
from villages import villages
from woodland import trees, understory, bench_scrub, contact_shade, root_flares, save_trees, verge_plants


WIDE_SHA256 = "785718f462ae6de3c9e1fed2bf9fe5affe1c1d739c0a969fd62cf3680b4b33ab"


def check_sources(study, wide):
    # SHA256SUMS also names unrelated research and source scripts. Only read the
    # inputs of this compiler. In particular, no saved server metadata or URLs.
    manifest = study/"survey/SHA256SUMS"
    hashes = {name:sha for sha,name in (line.strip().split(maxsplit=1)
                                       for line in manifest.read_text().splitlines() if line.strip())}
    inputs = ["survey/"+x for x in ("buildings.csv","dtm_sources.csv","kmb51.json",
                                    "landmarks.csv","nearby.csv","sight.csv")]
    tiles = rows(study/"survey/dtm_sources.csv")
    for rec in tiles:
        name = rec["sheet"]+".zip"
        require(hashes[name]==rec["sha256"],"Inconsistent CEDD source table")
    inputs += [name for name in sorted(hashes) if name.startswith("ib1000/") and name.endswith(".zip")]
    for name in inputs:
        require(digest(study/name)==hashes[name],f"Source hash mismatch for {name}")
    require(digest(wide)==WIDE_SHA256,"Unexpected LandsD whole-HK 5 m raster")
    return {"survey_manifest_sha256":digest(manifest),"whole_hk_dtm_sha256":WIDE_SHA256,
            "dtm_tiles":len(tiles),"ib1000_tiles":len(inputs)-6}


def compile_scene(study,wide,road_path,out):
    out.mkdir(parents=True,exist_ok=True)
    sources = check_sources(study,wide)
    road = Road(road_path)
    sites = Sites(study,road)
    print("Verified survey sources. Triangulating terrain.",flush=True)
    ground,s,off,terrain = ground_mesh(road,sites,study,wide)
    print("Generating occupied buildings, shelters, junctions and verges.",flush=True)
    district,buildings = villages(study,road,sites,ground)
    markers = Mesh()
    details = roadside(markers,study,road,ground,sites)
    details["pavilions"] = pavilions(markers,study,road,ground)
    junctions(markers,road,ground,sites)
    bus_bays(markers,road,sites,ground)
    details["stops"] = len(sites.stops)
    details["shelters"] = sum(stop.shelter for stop in sites.stops)
    details["verge_clumps"] = verge_plants(markers,road,ground,sites)
    require(buildings["near_ids"]==buildings["survey_ids"]==349 and
            buildings["paired_heights"]==204,"Changed building selection or missing measured heights")
    require(len(details["pavilions"])==4 and details["stops"]==27 and details["shelters"]==11,
            "Incomplete pavilion or stop inventory")
    # Preserve the original candidate order outside the small rock cut.
    # Even one rejected hillside seed shifts every subsequent RNG choice.
    # Plant on the survey resolution, then seat roots on the final triangles.
    planting,_,_,_ = ground_mesh(road,sites,study,wide,refine=False)
    groves,plants = trees(road,planting,sites,study)
    shrubs = understory(road,planting,sites,groves)
    for field in (groves,shrubs):
        field[:,1] = ground.sample(field[:,[0,2]])
    shrubs,brush = bench_scrub(road,ground,sites,groves,shrubs)
    plants["understory"] = brush
    details["root_flares"] = root_flares(markers,road,ground,groves)
    details["triangles_by_type"] = dict(markers.counts)
    metadata = {"crs":"EPSG:2326","origin_e_n":[830452.067,826301.741],"height":"mPD",
                "source":sources,"road_sha256":digest(road_path),"numpy":np.__version__,
                "shapely":sh.__version__,"geos":sh.geos_version_string,
                "terrain":terrain,"buildings":buildings,"details":details,"plants":plants}
    files = [layer+".npz" for layer in LAYERS]+["trees.csv","understory.csv"]
    with TemporaryDirectory(dir=out,prefix=".compile-") as temp:
        stage = Path(temp)
        for name,arrays in terrain_arrays(ground,road,sites,s,off):
            if name=="terrain":
                contact_shade(arrays,np.vstack([groves,shrubs]))
            save_arrays(stage/(name+".npz"),arrays)
        save_arrays(stage/"district.npz",district.arrays())
        save_arrays(stage/"landmarks.npz",markers.arrays())
        save_trees(stage/"trees.csv",groves)
        save_trees(stage/"understory.csv",shrubs)
        print("Checking the actual saved meshes, race envelope, trees and sightlines.",flush=True)
        metadata["checks"] = check(study,road_path,stage)
        metadata["sha256"] = {name:digest(stage/name) for name in files}
        report = "twisk.json"
        (stage/report).write_text(json.dumps(metadata,indent=2,ensure_ascii=False)+"\n",encoding="utf-8")
        for name in files+[report]:
            (stage/name).replace(out/name)
    print(f'Verified {metadata["checks"]["triangle_total"]:,} triangles and {len(groves):,} trees.',flush=True)
    return metadata


if __name__=="__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ("study","wide","road","out"):
        cli.add_argument("--"+arg,type=Path,required=True)
    args = cli.parse_args()
    compile_scene(args.study,args.wide,args.road,args.out)
