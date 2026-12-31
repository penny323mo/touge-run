"""Download a bounded, attributed subset of the public LandsD Building service.

The scenery compiler runs offline. No API or basemap is accessed by the game.
"""

import argparse
import hashlib
import json
from pathlib import Path
import time

import requests

DATASET = "landsd_rcd_1637211194312_35158"
SERVICE = "https://portal.csdi.gov.hk/server/rest/services/common/" + DATASET + "/MapServer/0/query"
ATTRIBUTION = (
    "Source and intellectual property © HKSAR Government, Lands Department and "
    "the relevant organisations, via CSDI Portal. Derived data."
)
BBOX = (831600, 813200, 841900, 820315)
SELECT = (
    "Status='Active' AND TopHeight > BaseHeight + 15 AND (Shape_Area > 140 OR TopHeight > BaseHeight + 58)"
)
FIELDS = "OBJECTID,BuildingID,BuildingBlockType,BuildingNameEN,BuildingNameTC,BaseHeight,TopHeight,DateStamp"


def query(session, **values):
    params = dict(
        f="json",
        where=SELECT,
        inSR=2326,
        outSR=2326,
        geometry=",".join(map(str, BBOX)),
        geometryType="esriGeometryEnvelope",
    )
    for retry in range(4):
        try:
            response = session.get(SERVICE, params={**params, **values}, timeout=(10, 80))
            if response.status_code == 429:
                raise RuntimeError("Rate limited. Stop and retry later.")
            response.raise_for_status()
            data = response.json()
            if "error" in data:
                raise RuntimeError(str(data["error"]))
            return data
        except (requests.RequestException, ValueError):
            if retry == 3:
                raise
            time.sleep(2**retry)


def fetch(target):
    if target.exists():
        raise FileExistsError(target)
    target.parent.mkdir(parents=True, exist_ok=True)
    with requests.Session() as session:
        expected = query(session, returnCountOnly="true")["count"]
        if not 5000 <= expected <= 20000:
            raise ValueError(f"Unexpected record count {expected}")
        features = []
        while len(features) < expected:
            page = query(
                session,
                returnGeometry="true",
                outFields=FIELDS,
                orderByFields="OBJECTID ASC",
                resultOffset=len(features),
                resultRecordCount=500,
                geometryPrecision=2,
                maxAllowableOffset=0.12,
            )
            crs = page["spatialReference"]
            if crs.get("latestWkid", crs["wkid"]) != 2326 or not page["features"]:
                raise ValueError("Empty or misprojected response")
            features.extend(page["features"])
            print(f"{len(features)} / {expected}", flush=True)
            time.sleep(0.55)
    ids = [feature["attributes"]["OBJECTID"] for feature in features]
    if len(ids) != expected or ids != sorted(set(ids)):
        raise ValueError("Inconsistent pagination")
    bundle = dict(
        attribution=ATTRIBUTION, dataset=DATASET, bounds=BBOX, srid=2326, selection=SELECT, features=features
    )
    payload = json.dumps(bundle, ensure_ascii=False, separators=(",", ":"), sort_keys=True).encode()
    target.write_bytes(payload)
    print(hashlib.sha256(payload).hexdigest(), target.name)


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("buildings", type=Path)
    fetch(cli.parse_args().buildings)
