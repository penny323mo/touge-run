"""Validate matched GT36 captures and raw chase telemetry before encoding."""
import hashlib
import json
from pathlib import Path
import sys

DETAILS = {
    "macau": ("TRK-15", "day", "", 0, 6.8),
    "city": ("TRK-16", "dusk", "", 2, 2.9),
    "shuto": ("TRK-18", "night", "rain", 3, 1.9),
}


def read(p):
    return json.loads(p.read_text())


def check(p, digest):
    assert hashlib.sha256(p.read_bytes()).hexdigest() == digest, p


def showroom(before, after):
    data = [read(folder / "views.json") for folder in (before,after)]
    assert len(data[0]) == 31 and data[0].keys() == data[1].keys()
    for name in data[0]:
        views = []
        for i, folder in enumerate((before,after)):
            row = data[i][name].copy()
            check(folder / (name + ".png"), row.pop("sha"))
            if "full" in row:
                check(folder / ("full-" + name + ".png"), row.pop("full"))
            views.append(row)
        assert views[0] == views[1], name
    print("Matched",len(data[0]),"poses with paint, camera, render scale and AA locked")


def motion(before, after, count=120, stride=2):
    for name, target in DETAILS.items():
        folders = [d / name for d in (before,after)]
        pair = [read(d / 'run.json') for d in folders]
        for d,run in zip(folders,pair):
            assert tuple(run[f] for f in ("track","time","weather","paint","start")) == target
            assert run["car"] == "gt" and run["physics_hz"] == 60 and run["stride"] == stride
            assert run["hits"] == run["resets"] == 0
            assert run["transitions"] == [[72,True],[118,False]]
            assert len(run["frames"]) == count
            for i,row in enumerate(run["frames"]):
                assert row[0] == i*stride and row[9] == (72 <= row[0] < 118)
                assert (row[10] > 1.6) == row[9] and row[11] is True
                source = d / ("%04d.png" % i)
                check(source, row[-1])
        keys = set(pair[0]) - {"frames", "build"}
        assert all(pair[0][k] == pair[1][k] for k in keys)
        old, new = [r["frames"] for r in pair]
        for i, (a,b) in enumerate(zip(old,new)):
            # Suspension travel changes body pitch and roll, not the chassis
            # or chase camera. Compare all other fields, including the lamp.
            assert a[:5] + a[6:-1] == b[:5] + b[6:-1], (name,i,a,b)
            assert a[5].split("O: ")[1] == b[5].split("O: ")[1], (name,i,a[5],b[5])
            assert a[-1] != b[-1], (name,i)
        speeds = [row[3] for row in old]
        print(name,len(old),"frames",round(min(speeds),1),round(max(speeds),1),"km/h",pair[0]["transitions"])


if __name__ == '__main__':
    command, a, b, *other = sys.argv[1:]
    if command == 'showroom':
        showroom(Path(a), Path(b))
    elif command == 'motion':
        motion(Path(a), Path(b), *map(int,other))
    else:
        raise SystemExit('use showroom or motion')
