"""Add only verified GT camera pairs to the optional Pages gallery."""
import hashlib
from pathlib import Path

from build_comparison import read, require
from package_studies import render

PROOF = Path(__file__).resolve().parents[1] / "evidence/web/evolution-20261231/r36"
SHOWROOM = {
    "nose": "bay-0-000",
    "lip": "bay-0-298",
    "tail": "bay-0-180",
    "wing": "street-0-142",
}
# The two Macau images bracket the same brake application.
ROAD = {
    "straight": ("macau", 33, "TRK-15", "day", "", 0, False),
    "brake": ("macau", 48, "TRK-15", "day", "", 0, True),
    "harbour": ("city", 45, "TRK-16", "dusk", "", 2, True),
    "c1": ("shuto", 31, "TRK-18", "night", "rain", 3, False),
}


def checked_pair(name, root, versions):
    if name in SHOWROOM:
        pose = SHOWROOM[name]
        rows = [read(root / v / "views.json")[pose] for v in versions]
        require(all(row["paint"] == 0 and row["size"] == "(1558, 720)" for row in rows),
                "Unexpected studio frame")
        cameras = [{k: val for k, val in row.items() if k not in ("sha", "full")} for row in rows]
        require(cameras[0] == cameras[1], "Unmatched GT studio camera or finish")
        return [r["sha"] for r in rows], dict(query="garage=gt", kmh=None, size=[1558,720])

    route, index, track, time, weather, paint, brake = ROAD[name]
    runs = [read(root / v / (route + ".json")) for v in versions]
    frames = []
    for run, commit in zip(runs, versions.values()):
        require(run["build"]["commit"] == commit and run["track"] == track and run["car"] == "gt"
                and run["time"] == time and run["weather"] == weather and run["paint"] == paint
                and run["control"] == [5, 0] and run["stride"] == 2 and run["physics_hz"] == 60
                and run["size"] == "(1584, 732)" and run["msaa"] == 2 and run["scale"] == 1
                and not run["hits"] and not run["resets"], "Incorrect GT race conditions")
        row = dict(zip(run["fields"], run["frames"][index]))
        require(row["step"] == index*2 and row["lit"] is brake and row["bound"]
                and (row["power"] > 1.6) == brake, "Incorrect GT lamp state")
        frames.append(row)
    comparable = ("step","ms","road_m","kmh","car","camera","fov","brake","lit","power")
    require(all(frames[0][k] == frames[1][k] for k in comparable), "Unmatched GT race frames")
    query = "track=" + track + "&car=gt&time=" + time + "&weather=" + (weather or "clear")
    return [f["sha256"] for f in frames], dict(query=query, kmh=round(frames[0]["kmh"], 1), size=[1584,732])


def publish(stage, old, new):
    folder = stage / "concept"
    folder.mkdir()
    data = read(PROOF / "views/selection.json")
    versions = {"before": old["commit"], "after": new["commit"]}
    require(data["versions"] == versions and old["commit"] != new["commit"], "Different GT game builds")
    records, added = [], {"concept.html"}
    total = 0
    for name in (*SHOWROOM, *ROAD):
        hashes, fields = checked_pair(name, PROOF / "views", versions)
        require(hashes == data["pairs"][name]["raw"] and len(set(hashes)) == 2, "GT source changed")
        urls = []
        for v, expected in zip(versions, data["pairs"][name]["webp"]):
            source = PROOF / "views" / v / (name + ".webp")
            require(not source.is_symlink(), "Unexpected symlink in GT views")
            content = source.read_bytes()
            digest = hashlib.sha256(content).hexdigest()
            require(content[:4] == b"RIFF" and content[8:12] == b"WEBP" and digest == expected,
                    "Invalid GT comparison photo")
            url = "concept/" + digest[:20] + ".webp"
            (stage / url).write_bytes(content)
            urls.append(url)
            added.add(url)
            total += len(content)
        records.append(dict(id=name, images=urls, **fields))
    require(len(added) == 17 and total <= 6_000_000, "Duplicate or excessive GT assets")
    render(stage, "concept", "__GT_VIEWS__", records)
    return added
