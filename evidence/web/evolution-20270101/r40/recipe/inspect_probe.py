"""Summarise the separate callback probes. These are not full-lap frame statistics."""
import hashlib
import json
from pathlib import Path
import sys


def analyse(path,builds):
    data = json.loads(path.read_bytes())
    version = path.stem[0]
    assert data["build"] == builds[version][1] and not data["errors"]
    assert data["track"]=="TRK-17" and data["car"]=="gt"
    assert not data["race"]["valid"]
    flag = data["flag"]
    closing = bool(flag)
    assert closing == ("&s=11050" in data["query"])
    assert data["race"]["phase"] == ("FINISHED" if closing else "RUNNING")
    ticks = data["ticks"]
    assert ticks and not any(tick[4] for tick in ticks)
    log = data["log"]
    callbacks = log["frames"]
    if closing:
        start,end = flag-600,flag+300
    else:
        start = next(t[0] for t in ticks if t[1]>=17500)
        end = next(t[0] for t in ticks if t[1]>=19900)
    frames = [frame for frame in callbacks if start<=frame["wall"]<=end]
    calls = [call for call in log["calls"] if start<=call[0]<=end]
    transitions = [event for event in data["flow"] if start<=event[0]<=end]
    intervals = [(t[0]-prev[0],prev[0],t[0],t[1],t[2]) for prev,t in zip(ticks,ticks[1:]) if start<=t[0]<=end]
    assert frames and intervals
    peak = max(intervals)
    long_frame = max(frames,key=lambda f:f["dt"])
    # Progress from the web telemetry is the most recent published position.
    # It is not a hardware timestamp, nor necessarily a fresh physics sample.
    uploads = [dict(t_ms=c[0],duration_ms=c[1],op=c[3],dimensions=c[4][3:5],
                    relative_to_flag_ms=(c[0]-flag if closing else None))
               for c in calls if c[3] in ("texImage2D","texSubImage2D")]
    return dict(revision=data["build"],query=data["query"],mode=data["mode"],
                sha256=hashlib.sha256(path.read_bytes()).hexdigest(),version=data["version"],
                window_ms=[start,end],flag_ms=flag or None,changes=transitions,
                peak_ms=peak[0],peak_interval=peak[1:3],progress=peak[4],
                over50=[list(d) for d in intervals if d[0]>50],slowest_callback=long_frame,
                calls_at_least_3ms=[call for call in calls if call[1]>=3],uploads=uploads,
                first_draw=log["firstDraw"],compiles=log["compiles"])


if __name__=="__main__":
    root,manifest,target=map(Path,sys.argv[1:])
    builds=json.loads(manifest.read_bytes())
    report={}
    for label in ("open","calls","flag","end"):
        for version in "ab":
            name=version+"-"+label
            entry=analyse(root/(name+".json"),builds)
            assert entry["mode"]==("calls" if label in ("calls","end") else "callbacks")
            assert bool(entry["flag_ms"])==(label in ("flag","end"))
            report[name]=entry
            call=entry["slowest_callback"]
            print(name,"longest interval / callback / GL API in that callback",
                entry["peak_ms"],call["dt"],call["glMs"],"uploads",
                [(u["dimensions"],u["duration_ms"]) for u in entry["uploads"]],
                "flow",[(s[1],s[3].get("clean")) for s in entry["changes"]])
        for key in ("version","mode","query"):
            assert report["a-"+label][key]==report["b-"+label][key]
    with target.open("x") as out:
        json.dump(report,out,indent=2)
        out.write("\n")
