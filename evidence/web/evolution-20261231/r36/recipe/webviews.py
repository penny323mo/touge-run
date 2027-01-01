"""Export unretouched native comparison frames and preserve their provenance."""
import hashlib
import json
from pathlib import Path
import shutil
import sys

from PIL import Image

from check import showroom, motion

root = Path.cwd()
sys.path.insert(0, str(root / "tools"))
from package_concept import ROAD, SHOWROOM, checked_pair

studio, races, output = map(Path, sys.argv[1:])
showroom(studio/"before", studio/"after")
motion(races/"before", races/"after")
output.mkdir(parents=True,exist_ok=False)
versions = {}
pairs = {}
for v in ["before","after"]:
    area = output / v
    area.mkdir()
    shutil.copyfile(studio / v / "views.json", area / "views.json")
    for route in ["macau","city","shuto"]:
        run = races / v / route / "run.json"
        build = json.loads(run.read_bytes())["build"]
        assert not build["dirty"] and build["mode"] == "release"
        versions.setdefault(v,build["commit"])
        assert versions[v] == build["commit"]
        shutil.copyfile(run, area / (route+".json"))
    for name in ("full-bay-0-000","full-bay-0-180","full-street-0-142"):
        shutil.copyfile(studio / v / (name+".png"), area / (name+".png"))

for name in (*SHOWROOM,*ROAD):
    raw, fields = checked_pair(name, output, versions)
    encoded = []
    for v,sha in zip(versions,raw):
        if name in SHOWROOM:
            path = studio / v / (SHOWROOM[name]+".png")
        else:
            route,index = ROAD[name][:2]
            path = races / v / route / ("%04d.png" % index)
        assert hashlib.sha256(path.read_bytes()).hexdigest() == sha
        dest = output / v / (name+".webp")
        shutil.copyfile(path, output / v / (name+".png"))
        with Image.open(path) as img:
            assert list(img.size)==fields["size"]
            img.save(dest,format="WEBP",quality=94,method=5)
        with Image.open(dest) as check:
            assert check.format=="WEBP" and list(check.size)==fields["size"]
        encoded.append(hashlib.sha256(dest.read_bytes()).hexdigest())
    pairs[name] = dict(raw=raw,webp=encoded)

(output/"selection.json").write_text(json.dumps(dict(versions=versions,pairs=pairs),indent=2)+"\n")
print(len(pairs),"matched GT views",sum(f.stat().st_size for f in output.glob("*/*.webp")),"bytes")
