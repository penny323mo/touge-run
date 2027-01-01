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



FLEET = ROOT/"evidence/web/evolution-20261231/r33"
IDS = ("gt", "sprint", "roadster", "apex", "vector", "kart", "formula", "grandprix", "moto")


def publish_garage(stage, *, link_concept=False):
    """Keep the twelve original trials and append two measured runs per car."""
    folder = stage/"garage"
    if link_concept:
        require(folder.is_dir() and not folder.is_symlink(), "Missing original garage shots")
    else:
        folder.mkdir()
    pictures = read(FLEET/"gallery/photos.json")
    groups = read(FLEET/"test/laps.json")
    report = garage()
    if link_concept:
        report["concept"] = "concept.html"
    current = report["current"] = {}
    added = set()
    for car in IDS:
        item = current[car] = {}
        shots = pictures[car]
        for key in ("tick", "m", "kmh", "vehicle", "controls"):
            require(shots["trackside"][key] == shots["chase"][key], "Unmatched views of " + car)
        item["at"] = round(shots["chase"]["m"])
        item["speed"] = round(shots["chase"]["kmh"], 1)
        for view in ("trackside", "chase"):
            shot = shots[view]
            data = (FLEET/"gallery"/f"{car}-{view}.webp").read_bytes()
            digest = hashlib.sha256(data).hexdigest()
            require(digest == shot["sha256"] and shot["id"] == car and shot["track"] == "TRK-15"
                    and shot["time"] == "day" and shot["weather"] == "clear" and shot["controls"] == [5, 5]
                    and data[:4] == b"RIFF" and data[8:12] == b"WEBP", "Bad garage image " + car)
            url = item[view] = f"garage/{digest[:20]}.webp"
            added.add(url)
            if link_concept:
                require((stage/url).read_bytes() == data, "Changed historical garage shot")
            else:
                (stage/url).write_bytes(data)
        for mode, group, level in (("paced", "e7guia", 5), ("flat", "e7flat", 10)):
            lap, = (r for r in groups[group] if r["id"] == car and r["track"] == "TRK-15"
                    and r["steer"] == r["brake"] == level and not r["reverse"]
                    and r["weather"] == "clear" and r["time"] == "dusk" and r["input"] == mode)
            suffix = "-flat" if mode == "flat" else ""
            file = FLEET/"drive"/group/f"{car}-TRK-15-fwd-{level}-{level}-clear{suffix}.json"
            require(hashlib.sha256(file.read_bytes()).hexdigest() == lap["sha256"]
                    and lap["finish"] and lap["valid"] and not lap["issues"] and not lap["hits"]
                    and not lap["resets"], "Invalid Macau run " + car)
            entry = lap["straights"][1]
            item[mode] = dict(peak=round(lap["max_kmh"], 1), start=round(lap["t100"], 2),
                              brake=entry["brake_m"], gain=entry["gain_kmh"], ms=lap["ms"])
    require(len(added) == 2 * len(IDS), "Duplicate car photographs")
    render(stage, "garage", "__STUDY__", report)
    return added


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
    publish_garage(stage)
