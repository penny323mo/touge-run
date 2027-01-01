"""Offline audit for the separate garage-entry.cjs runs. Do not mix screenshots with times."""
import csv
from datetime import datetime
import json
from pathlib import Path
import statistics
import sys

ABBA = ("a1", "b1", "b2", "a2")
CASES = [engine + "-" + action for action in ("quick", "early", "menu") for engine in ("webkit", "chromium")]


def read(p):
    return json.loads(p.read_bytes())


def inspect(path, pictures, stamp):
    data = read(path)
    frames, markers, taps = data["frames"], data["markers"], data["taps"]
    assert data["engine"]+"-"+data["action"] == path.stem
    assert data["capture"] == pictures and not (data["errors"] or data["problems"])
    assert data["viewport"] == {"width": 844, "height": 390}
    assert [data[name] for name in ("hash", "commit", "build")] == stamp
    assert taps["open"] >= taps["mode"] >= data["loaded"]
    if data["action"] != "early":
        assert taps["open"] >= taps["coupe"] >= taps["mode"]
        assert "car_coupe.pck" in {k for k, status in data["packs"] if status == 200}
    else:
        assert "coupe" not in taps
    assert frames[-1] > taps["open"] + 1000
    assert all(a <= b for a, b in zip(frames, frames[1:]))
    floor = markers["floor"]
    assert floor["height"] > 64 and floor["width"] > 64
    # The next JS rendering opportunity is an upper observation point for
    # this draw, not a measurement of the screen's presentation time.
    out = {}
    for key in ["floor", "coachwork"] + (["paint", "glass"] if pictures else []):
        r = markers[key]
        assert r["count"] > 0
        assert (r["width"], r["height"]) == (floor["width"], floor["height"])
        assert taps["open"] <= r["submitted"] <= r["taskEnded"] < r["callback"]
        assert r["callback"] == next(t for t in frames if t > r["taskEnded"])
        if pictures:
            image = path.with_name(path.stem+"-"+r["picture"]+".png")
            assert image.stat().st_size > 10000
            out[key] = image.name
        else:
            out[key] = round(r["submitted"] - taps["open"], 2)
            out[key+"_callback"] = round(r["callback"] - taps["open"], 2)
    if not pictures:
        out["mode_to_vehicle_callback"] = round(markers["coachwork"]["callback"]-taps["mode"], 2)
        deltas = [b-a for a,b in zip(frames, frames[1:]) if b >= data["loaded"]]
        out["worst"] = round(max(deltas), 2)
        out["excess"] = round(sum(max(dt - 33.34, 0) for dt in deltas), 2)
        out["over50"] = sum(dt > 50 for dt in deltas)
    return out


def load_windows(folder):
    with (folder/"machine.csv").open() as f:
        samples = list(csv.DictReader(f))
    runs = {}
    for line in (folder/"times.txt").read_text().splitlines():
        if not line.startswith(("BEGIN ", "END ")):
            continue
        kind, leg, case, when = line.split()[:4]
        start = int(datetime.strptime(when, "%Y-%m-%dT%H:%M:%S%z").timestamp() * 1000)
        row = runs.setdefault(case, {}).setdefault(leg, {})
        if kind == "BEGIN":
            row["start"] = start
            continue
        rows = [s for s in samples if row["start"] <= int(s["utc_ms"]) < start]
        assert rows
        busy = [100.-float(r["idle_pct"]) for r in rows]
        row.update(end=start, samples=len(rows), busy_mean=round(statistics.mean(busy), 2),
                   over90=sum(x > 90. for x in busy), swap_pages_out=sum(int(s["swapouts"]) for s in rows))
    return runs


def compare(folder, stamps):
    images, times = folder/"first", folder/"entry"
    result = {}
    for case in CASES:
        photos = {k:inspect(images/k/(case+".json"), True, stamps[k[0]]) for k in ("b1","a1")}
        rows = {k:inspect(times/k/(case+".json"), False, stamps[k[0]]) for k in ABBA}
        versions = {read(d/k/(case+".json"))["version"] for d in (times,images) for k in photos}
        versions.update(read(times/k/(case+".json"))["version"] for k in ABBA)
        assert len(versions) == 1
        medians = {arm:{m:round(statistics.median(v[m] for k,v in rows.items() if k[0] == arm),2)
                        for m in rows["a1"]} for arm in "ab"}
        result[case] = dict(version=versions.pop(), frames=photos, ms=rows, medians=medians)
        print(case, [(k,medians["a"][k],medians["b"][k])
                     for k in ("floor", "coachwork", "coachwork_callback", "mode_to_vehicle_callback", "worst", "excess")])
    return result


def main(root):
    builds = read(root/"builds.json")
    assert builds["a"] != builds["b"]
    data = {"entry": compare(root,builds), "load": {}}
    for name in ["sets","quiet","entry","even","coast"]:
        data["load"][name] = load_windows(root/name)
        for case, runs in data["load"][name].items():
            assert list(runs) == list(ABBA)
            for leg, run in runs.items():
                row = read(root/name/leg/(case+".json"))
                assert row["hash"] == builds[leg[0]][0]
                if name == "entry":
                    continue
                frames = row["frames"]
                launch = row["launch"]
                first = row["runs"][0]["t"]
                # Report the complete interval as well as its menu-visible part.
                window = [(before,after) for before,after in zip(frames,frames[1:]) if launch <= after < first]
                run["wait_including_boundary"] = round(max((b-a for a,b in window),default=0.),2)
                run["wait_from_launch"] = round(max((b-max(a, launch) for a,b in window),default=0.),2)
    (root/"entry-review.json").write_text(json.dumps(data,indent=2,allow_nan=False)+"\n")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
