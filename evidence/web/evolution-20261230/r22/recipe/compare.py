"""Summarise unmodified screenshots, camera settings and game-only pack deltas."""
from hashlib import sha256
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parents[3]/"tools"))
from package_sunset import verify
from split_pck import read

SCENES = ("turn apex start wet dusk rain hairpin rev second tofu lowGuia puddles "
          "pits ramp crest harbour reverseWet forest street night ice").split()


def digest(path):
    return sha256(path.read_bytes()).hexdigest()


def packs(manifest):
    rows = [f for f in manifest["files"] if f["path"].startswith("packs/") and f["path"].endswith(".pck")]
    assert len(rows) == 31
    return {Path(f["path"]).name:f for f in rows}


def main(archive, game, after):
    old, new = verify(archive), verify(game)
    assert old["godot"] == new["godot"] and old["preset"] == new["preset"]
    assert new["dirty_tracked_files"] == new["untracked_input_files"] == 0
    a,b = packs(old),packs(new)
    course = "course_trk15.pck"
    assert a.keys() == b.keys() and [name for name in a if a[name]["sha256"] != b[name]["sha256"]] == [course]
    sizes, entries = [], []
    for folder, table in ((archive,a),(game,b)):
        pck = next(folder.glob("g_*.pck"))
        sizes.append(pck.stat().st_size)
        assert not any("trk15_light.res" in r["path"] for r in read(pck)[1])
        entries.append({r["path"]:r["data"] for r in read(folder/table[course]["path"])[1]})
    src,dst = entries
    changed = sorted(name for name in src.keys()|dst.keys() if src.get(name)!=dst.get(name))
    assert changed == ["game/assets/models/trk15_"+n+".res" for n in ("district","light","terrain","woods")]
    light_size = len(dst["game/assets/models/trk15_light.res"])
    terrain = "game/assets/models/trk15_terrain.res"
    terrain_delta = len(dst[terrain]) - len(src[terrain])
    assert terrain_delta < 200*1024
    assert light_size < 2*1024*1024
    report = dict(before=old["build_sha256"], after=new["build_sha256"], source=new["commit"],
                  other_packs_unchanged=len(a)-1, base_bytes=sizes, asset_paths=changed,
                  course_bytes=[a[course]["bytes"],b[course]["bytes"]], light_bytes=light_size, terrain_delta=terrain_delta, views={})
    for scene in SCENES:
        images = []
        settings = []
        for folder,manifest in ((ROOT/"baseline",old),(after,new)):
            data = json.loads((folder/(scene+".json")).read_text())
            assert data["sha"] == manifest["build_sha256"] and not data["errors"]
            for shot in (data["a"],data["b"]):
                assert shot["build"] == manifest["built_utc"] and shot["speed"] == 0
                assert shot["canvas"] == [2532,1170]
                samples = shot["gl"]["samples"]
                if scene != "lowGuia":
                    assert shot["q"]["render_scale"] == 1 and shot["q"]["msaa"] == 1
                    assert any(s["actual"]==2 and [s["w"],s["h"]]==shot["canvas"] for s in samples)
                settings.append(dict(query=data["query"],engine=data["engine"],q=shot["q"],
                                     pos=shot["pos"],car=shot["car"],track=shot["track"],
                                     transparency=shot["transparency"]))
            images.append(dict(sha256=digest(folder/(scene+".png")),
                               phone_sha256=digest(folder/(scene+"-phone.png")),
                               ms=[data[k]["ms"] for k in ("a","b")]))
        assert all(row==settings[0] for row in settings), (scene,settings)
        report["views"][scene] = dict(settings[0], images=images)
    print(json.dumps(report,indent=2))


if __name__ == "__main__":
    main(*map(Path,sys.argv[1:]))
