"""Bind the measured track library to the delivered Godot pack. Read-only."""
import hashlib
import json
from pathlib import Path
import sys

sys.path.insert(0,str(Path(__file__).resolve().parents[5]/"tools"))
from split_pck import read


def digest(raw):
    return hashlib.sha256(raw).hexdigest()


def inspect(root,track):
    manifest = json.loads((root/"BUILD_MANIFEST.json").read_bytes())
    assert manifest["untracked_input_files"] == manifest["dirty_tracked_files"] == 0
    assert manifest["export_mode"] == "release"
    version = manifest["commit"]
    pack, = root.glob("g_"+version[:8]+"*.pck")
    cars = root/"packs"/pack.stem
    course = cars/(f"course_trk{track}.pck")
    table = {r["path"]:r for r in manifest["files"]}
    def item(p):
        ref = table[p.relative_to(root).as_posix()]
        raw = p.read_bytes()
        assert digest(raw) == ref["sha256"] and len(raw) == ref["bytes"]
        return dict(bytes=len(raw),sha256=ref["sha256"])
    main = item(pack)
    main_entries = read(pack)[1]
    font, = [r["data"] for r in main_entries if "ui_tc.ttf-" in r["path"] and r["path"].endswith(".fontdata")]
    assert font
    data = read(course)[1]
    models = {r["path"]:dict(bytes=len(r["data"]),sha256=digest(r["data"])) for r in data}
    assert len(models) == len(data)
    others = {p.name:item(p)["sha256"] for p in sorted(cars.glob("*.pck")) if p != course}
    return dict(commit=version,pack=pack.stem,previous=manifest["previous_runtime"],generated=manifest["built_utc"],
                font=dict(sha256=digest(font),bytes=len(font)),main=main,course=item(course),
                models=models,other_packs=others)


def verify(before,after,track,source,grid=None):
    a,b = [inspect(p,track) for p in (before,after)]
    assert a["pack"] == b["previous"] and a["commit"] != b["commit"]
    assert a["font"] == b["font"]
    assert a["other_packs"] == b["other_packs"]
    for name,m in b["models"].items():
        assert not Path(name).is_absolute() and '..' not in Path(name).parts
        assert digest((source/name).read_bytes()) == m["sha256"],name
    changed = [key for key in b["models"] if a["models"].get(key)!=b["models"][key]]
    assert changed and not a["models"].keys()-b["models"].keys()
    if grid is not None:
        evidence=json.loads(grid.read_bytes())
        assert track=="15" and evidence["status"]=="PASS"
        assert evidence["district_sha256"]==b["models"]["game/assets/models/trk15_district.res"]["sha256"]
        assert digest((source/"web/guia.json").read_bytes())==evidence["survey_sha256"]
    return dict(track=track, before=a,after=b,changed=changed,other_packs_same=len(b["other_packs"]),
                extra_bytes={item:b[item]["bytes"]-a[item]["bytes"] for item in ("main","course")})


if __name__=="__main__":
    old,new,track,source,destination,*extra=sys.argv[1:]
    info=verify(Path(old),Path(new),track,Path(source),Path(extra[0]) if extra else None)
    print(info["extra_bytes"],len(info["changed"]),"changed models,",info["other_packs_same"],"unchanged packs")
    with Path(destination).open("x") as fp:
        fp.write(json.dumps(info,indent=2)+"\n")
