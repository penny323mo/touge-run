"""Recreate the compact Route Twisk roadside register from archived CSDI JSON pages.

© Hong Kong SAR Government, Highways Department, via CSDI.
Dataset https://portal.csdi.gov.hk/csdi-webpage/dataset/hyd_rcd_1632210213867_60179
Terms https://portal.csdi.gov.hk/csdi-webpage/doc/TNC
MapServer/0/query, EPSG:2326 envelope 828551.694,826265.022,830473.067,832465.811.
where=1=1, esriSpatialRelIntersects, returnGeometry=false, orderByFields=OBJECTID ASC,
outFields=OBJECTID,EASTING,NORTHING,HEIGHT,SPREAD,DBH,SPEC_TYPE,ROAD_NAME,TR_LEVEL.
Raw response offsets 0 and 3000, resultRecordCount=3000. Only the snapshot below
is used for reproducing the game. The live register and its object IDs can change.
"""
import argparse
import csv
import json
from pathlib import Path

from geo import Road, digest, local

ARCHIVE = {
    "hyd-count.json":"2ae01dc6c648a47da5fdf55b9c8d3f5a15ddcdb31188d034720ad93cfc75d323",
    "hyd-0.json":"b6292a60d801d2b29272c48a4bb0443c84346943644c7ba893f35300a3355a5c",
    "hyd-3000.json":"0449a0691259a1ce6afe14e170307b8b785c569df5af47baf84fe53b5c78f412",
}


def reduce_trees(source, road_path, out):
    for name,expected in ARCHIVE.items():
        if digest(source/name)!=expected:
            raise ValueError("Unexpected HyD snapshot: "+name)
    count = json.loads((source/"hyd-count.json").read_bytes())["count"]
    records = [f["attributes"] for i in range(0,count,3000)
               for f in json.loads((source/f"hyd-{i}.json").read_bytes())["features"]]
    if len(records)!=count or len({r["OBJECTID"] for r in records})!=count:
        raise ValueError("Missing or duplicate HyD records")
    candidates = [r for r in records if r["ROAD_NAME"]=="ROUTE TWISK"]
    xy = local([(r["EASTING"],r["NORTHING"]) for r in candidates])
    _,offset = Road(road_path).closest(xy)
    keys = "OBJECTID EASTING NORTHING HEIGHT SPREAD TR_LEVEL".split()
    with out.open("x",newline="",encoding="ascii") as stream:
        writer = csv.writer(stream,lineterminator="\n")
        writer.writerow(keys)
        for row,side in zip(candidates,offset,strict=True):
            if abs(side)<=18.:
                writer.writerow([row[key] for key in keys])


if __name__=="__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ("source","road","out"):
        cli.add_argument(arg,type=Path)
    args = cli.parse_args()
    reduce_trees(args.source,args.road,args.out)
