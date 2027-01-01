"""Observe host counters before each run. This never discards a lap."""
from pathlib import Path
from statistics import mean
from time import monotonic
import csv
import json
import subprocess
import sys


def quiet(rows):
    rows = rows[-30:]
    return len(rows) == 30 and mean(100-float(s["idle_pct"]) for s in rows) <= 65 \
        and sum(float(s["idle_pct"]) < 10 for s in rows) <= 2 \
        and max(int(s["swapouts"]) for s in rows) < 1024


def record(exe, log):
    log.parent.mkdir(parents=True, exist_ok=True)
    start = monotonic()
    rows = []
    with log.open("x", newline="") as out, subprocess.Popen(
            [str(exe)], stdout=subprocess.PIPE, text=True) as monitor:
        try:
            reader = csv.DictReader(monitor.stdout)
            writer = csv.DictWriter(out, reader.fieldnames)
            writer.writeheader()
            for row in reader:
                rows.append(row)
                writer.writerow(row)
                if quiet(rows) or monotonic()-start >= 180:
                    break
            else:
                raise OSError("No host samples")
        finally:
            monitor.terminate()
    data = dict(quiet=quiet(rows), seconds=round(monotonic()-start, 2), samples=len(rows))
    with log.with_suffix(".json").open("x") as out:
        out.write(json.dumps(data)+"\n")
    print("Host before start", data)


def check(folder):
    pairs = json.loads((folder/"laps.json").read_bytes())
    report = {}
    for engine, group in pairs.items():
        for key, lap in group.items():
            name = engine+"/"+key
            stem = folder/"preflight"/name
            with stem.with_suffix(".csv").open() as f:
                samples = list(csv.DictReader(f))
            data = json.loads(stem.with_suffix(".json").read_bytes())
            assert len(samples) == data["samples"] and data["quiet"] == quiet(samples)
            assert data["quiet"] or data["seconds"] >= 180
            assert all(not quiet(samples[:k]) for k in range(30,len(samples)))
            with (folder/name/"system.csv").open() as f:
                history = list(csv.DictReader(f))
            src = folder/name/("twisk.json" if engine == "webkit" else "twiskWet.json")
            raw = json.loads(src.read_bytes())
            t0 = raw["startedUtcMs"]
            assert int(samples[-1]["utc_ms"]) <= int(history[0]["utc_ms"]) <= t0
            t1 = t0 + sum(raw["dt"])
            frames = [s for s in history if t0 <= int(s["utc_ms"]) <= t1]
            assert len(frames) == lap["host_samples"] and len(frames) >= 350
            busy = sum(float(s["idle_pct"]) < 10 for s in frames)
            swap = sum(int(s["swapouts"]) >= 1024 for s in frames)
            other = group[("a" if key[0] == "b" else "b")+key[1:]]
            diff = abs(lap["host_busy_mean_pct"]-other["host_busy_mean_pct"])
            report[name] = dict(preflight=data, busy_over_90=busy, swapout_1024=swap,
                host_pressure=busy*10 > len(frames) or swap > 0,
                host_busy_gap_points=round(diff, 2), load_gap=diff > 20,
                same_quality=lap["same_quality_pair"], pacing_gate=lap["pacing_gate"])
    return report


if __name__ == "__main__":
    if sys.argv[1] == "observe":
        record(Path(sys.argv[2]), Path(sys.argv[3]))
    elif sys.argv[1] == "summarize":
        folder = Path(sys.argv[2])
        payload = check(folder)
        with (folder/"preflight.json").open("x") as out:
            out.write(json.dumps(payload, indent=2)+"\n")
        for name, flags in payload.items():
            print(name, "pressure", flags["host_pressure"], "load gap", flags["load_gap"])
    else:
        raise ValueError("observe or summarize")
