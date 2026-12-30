"""Stage the optional map and performance notebooks from recorded study inputs."""
import hashlib
import json
from pathlib import Path

from build_comparison import read, require

ROOT = Path(__file__).resolve().parents[1]
HK = ROOT/"docs/specs/hong-kong"
GARAGE = ROOT/"evidence/web/evolution-20261230/garage"


def render(stage, page, token, data):
    text = (ROOT/"web"/(page+".template.html")).read_text()
    require(text.count(token) == 1, "Invalid data placeholder")
    safe = json.dumps(data, ensure_ascii=False, allow_nan=False, separators=(",", ":")).replace("<", r"\u003c")
    (stage/(page+".html")).write_text(text.replace(token, safe), encoding="utf-8")


def garage():
    summary = read(GARAGE/"summary.json")
    tests = read(GARAGE/"exploration.json")["laps"]
    require(len(summary["fleet"]) == 8 and len(summary["alternatives"]) == len(tests) == 12,
            "Incomplete powertrain study")
    traces = []
    for lap, row in zip(tests, summary["alternatives"]):
        require([lap[k] for k in ("model","steer","brake","wet")] == row["setup"]
                and lap["valid"] and lap["finish"] and not lap["hits"] and not lap["resets"]
                and row["lap_ms"] == lap["ms"], "Mismatched garage telemetry")
        points = [sample[1:3] for sample in lap["samples"]]
        require(points[0][0] <= 274 and points[-1][0] >= 1824
                and all(a[0] <= b[0] for a, b in zip(points,points[1:])), "Incomplete approach")
        traces.append(points)
    return dict(summary=summary,traces=traces)


def package_studies(tiles, stage):
    atlas = read(HK/"atlas.json")
    source = read(HK/"data/imagery-sources.json")
    names = {"landsdlogo.jpg"}
    for zone in atlas["zones"].values():
        for x, y in zone["tiles"]:
            names.add("%d-%d-%d.png" % (zone["z"], x, y))
    require(names == set(source["sha256"]) and len(atlas["routes"]) == 8, "Unexpected imagery coverage")
    folder = stage/"hk"
    folder.mkdir()
    for name in sorted(names):
        file = tiles/name
        require(file.is_file() and not file.is_symlink(), "Missing study imagery")
        data = file.read_bytes()
        require(hashlib.sha256(data).hexdigest() == source["sha256"][name], "Changed study imagery")
        (folder/name).write_bytes(data)
    (folder/"sources.json").write_bytes((HK/"data/imagery-sources.json").read_bytes())
    render(stage, "hong-kong", "__ROUTES__", atlas)
    render(stage, "garage", "__STUDY__", garage())
