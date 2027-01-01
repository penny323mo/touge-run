"""Audit GT menu and direct showroom probes. Keep readbacks out of the timing sample."""
import json
from pathlib import Path
from statistics import median
import sys

ORDER = ("a1", "b1", "b2", "a2")


def read(path):
    return json.loads(path.read_bytes())


def inspect(path, stamp, capture):
    data = read(path)
    frames = data["frames"]
    taps = data["taps"]
    markers = data["markers"]
    assert path.stem == data["engine"] + "-" + data["action"]
    assert data["capture"] == capture and not data["errors"] and not data["problems"]
    assert [data[k] for k in ("hash", "commit", "build")] == stamp
    assert data["viewport"] == {"width": 844, "height": 390}
    assert all(status == 200 for _, status in data["packs"])
    assert all(left <= right for left, right in zip(frames, frames[1:]))
    if data["action"] == "menu-gt":
        assert taps["open"] >= taps["mode"] + 900 and taps["mode"] >= data["loaded"]
    else:
        assert data["action"] == "direct-gt" and taps == {"open": 0}
    start = taps["open"]
    assert frames[-1] > max(data["loaded"], start) + 1000
    output = {}
    if not capture:
        output["launch_ui_gone"] = round(data["loaded"], 2)
    floor = markers["floor"]
    assert floor["width"] > 64 and floor["height"] > 64
    for key in ("floor", "coachwork", "paint", "glass") if capture else ("floor", "coachwork"):
        m = markers[key]
        assert m["count"] > 0
        assert (m["width"], m["height"]) == (floor["width"], floor["height"])
        assert start <= m["submitted"] <= m["taskEnded"] < m["callback"]
        assert m["callback"] == next(f for f in frames if f > m["taskEnded"])
        if capture:
            image = path.with_name(path.stem + "-" + m["picture"] + ".png")
            assert image.stat().st_size > 10000
            output[key] = image.name
        else:
            output[key] = round(m["submitted"] - start, 2)
            output[key + "_callback"] = round(m["callback"] - start, 2)
    if not capture:
        gaps = [right - left for left, right in zip(frames, frames[1:]) if right >= max(data["loaded"], start)]
        output["largest_interval_from_open_ui"] = round(max(gaps), 2)
        output["over50_from_open_ui"] = sum(g > 50 for g in gaps)
    return data["version"], output


def compare(root):
    stamps = read(root/"builds.json")
    assert stamps["a"][1] != stamps["b"][1]
    results = {}
    for engine in ("webkit", "chromium"):
        for action in ("menu-gt", "direct-gt"):
            case = engine + "-" + action
            versions, photos, runs = set(), {}, {}
            for label, dest, legs in (("time", runs, ORDER), ("capture", photos, ORDER[:2])):
                for leg in legs:
                    version, dest[leg] = inspect(root/label/leg/(case+".json"), stamps[leg[0]], label == "capture")
                    versions.add(version)
            assert len(versions) == 1
            medians = {arm: {k: round(median(r[k] for leg, r in runs.items() if leg[0] == arm), 2)
                             for k in runs["a1"]} for arm in "ab"}
            results[case] = dict(version=versions.pop(), images=photos, ms=runs, medians=medians)
            print(case, *(f"{k} {medians['a'][k]} / {medians['b'][k]}" for k in
                          ("launch_ui_gone", "coachwork", "coachwork_callback", "largest_interval_from_open_ui")))
    return results


if __name__ == "__main__":
    root = Path(sys.argv[1])
    output = compare(root)
    if len(sys.argv) > 2:
        Path(sys.argv[2]).write_text(json.dumps(output, indent=2, allow_nan=False) + "\n")
    else:
        assert output == read(root/"entry.json")
