"""Project the actual Muk Min Ha envelopes into a captured native game view."""
from pathlib import Path
import csv
import json
import re
import math
import sys


def show(pose, survey):
    width, height = map(int, re.findall(r"\d+",pose["size"]))
    focal = height / 2 / math.tan(math.radians(pose["fov"]) / 2)
    axis = [list(map(float,x.split(","))) for x in re.findall(r"\(([-0-9., ]+)\)",pose["camera"])]
    assert len(axis)==4
    result = {}
    for row in survey:
        if row['buildingid'] not in {"1100004223","1100004253","1100004244","1100004239"}:
            continue
        vertices = re.findall(r"(\d+\.\d+)\s+(\d+\.\d+)",row["wkt_2326"])
        bounds = []
        for e,n in vertices[:-1]:
            for tag in ("base_mPD","roof_mPD"):
                world=(float(e)-830452.067, float(row[tag]), 826301.741-float(n))
                delta=[p-q for p,q in zip(world,axis[-1])]
                x,y,z=[sum(a*b for a,b in zip(delta,unit)) for unit in axis[:3]]
                if z>=0:continue
                bounds.append((width/2-x*focal/z,height/2+y*focal/z,-z))
        if bounds:
            result[row["buildingid"]]=dict(zip(["x","y","depth_m"],
                [[round(min(c),1),round(max(c),1)] for c in zip(*bounds)]))
    return result


if __name__=="__main__":
    with Path(sys.argv[1]).open() as stream:
        survey=list(csv.DictReader(stream))
    results={}
    for file in sys.argv[2:]:
        pose=json.loads(Path(file).read_bytes())
        results[Path(file).stem]=show(pose,survey)
    print(json.dumps(results,indent=2))
