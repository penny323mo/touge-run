"""Keep each complete frame trace. Flag coincident host or upload events, not a cause."""
from pathlib import Path
from bisect import bisect_left
from itertools import accumulate
import csv
import json
import sys


def inspect(path,starts=None):
    a=json.loads(path.read_bytes())
    # First callback has no predecessor. scales[0] records its offset
    # from t0. The stall and WebGL timestamps already include that offset.
    first=a["scales"][0][0]
    elapsed=[first+t for t in accumulate(a["dt"])]
    dt=a["dt"]
    t0=a["startedUtcMs"]
    with (path.parent/"system.csv").open() as f:
        host=list(csv.DictReader(f))
    samples=[int(h["utc_ms"])-t0 for h in host]
    assert elapsed and len(dt)==a["measure"]["frames"]
    possible=[]
    for end,ms,location in a["stalls"]:
        j=bisect_left(elapsed,end-.01)
        assert j<len(elapsed) and abs(elapsed[j]-end)<.01 and abs(ms-dt[j])<.01
        observed=host[bisect_left(samples,end-ms):bisect_left(samples,end+1015.001)]
        slow=any(float(x["idle_pct"])<10 or int(x["swapouts"])>=1024 for x in observed)
        neighbours={k:[round(t-end,3) for t in v if end-ms-250<=t<=end+250]
                    for k,v in a["trace"].items() if type(v)==list}
        possible.append(dict(ms=round(ms,3),end_ms=round(end,3),progress=location,
                             approx_metres=round(11384.38085*location,1),
                             relative_to_end_ms=round(end-elapsed[-1],3),
                             nearby_gl_events_ms=neighbours,coincident_host_pressure=slow,
                             host=[dict(relative_ms=round(int(s["utc_ms"])-t0-end,1),
                                        idle_pct=float(s["idle_pct"]),swapout_pages=int(s["swapouts"]))
                                   for s in observed]))
    if starts is not None:
        # Do not shift WebGL observations by the first callback offset.
        # They, the host samples and interval ends now share the same origin.
        trace=a["trace"]
        links=trace["linkProgram"]
        compiles=trace["compileShader"]
        frames=list(zip(elapsed,dt))
        def closest(end,ms):
            sample=min(host,key=lambda s:abs(int(s["utc_ms"])-t0-end))
            return dict(at=round(end,2),interval=round(ms,2),
                        host_nearest_ms=round(int(sample["utc_ms"])-t0-end,2),
                        idle=float(sample["idle_pct"]),swapout=int(sample["swapouts"]))
        near=[closest(t,d) for t,d in frames if any(t-d-20<=link<=t+20 for link in links)]
        starts.update(build=a["build"],browser=a["browser"],engine=a["engine"],scene=path.stem,query=a["query"],
                      go=a["goMs"],time_ms=a["race"]["final_ms"],frames=len(frames),
                      first_callback_ms=first,compile_at=compiles,link_at=links,near_links=near,
                      first_10s_max_ms=round(max(d for t,d in frames if t<10000),2),
                      longest_ms=round(max(dt),2),over50=[closest(t,d) for t,d in frames if d>50])
    opening=dt[bisect_left(elapsed,17500):bisect_left(elapsed,19900)]
    if not opening:
        # A freeze can cross the whole observation window with no callback.
        # Count the full covering frame, never substitute a zero or omit the lap.
        j=bisect_left(elapsed,19900)
        assert j<len(dt) and elapsed[j]-dt[j]<=17500 and elapsed[j]>=19900
        opening=[dt[j]]
    flag=dt[bisect_left(elapsed,elapsed[-1]-750):]
    assert len(possible)==a["measure"]["over50"] and opening and flag and a["after"]
    return dict(go_ms=a["goMs"],game_ms=a["race"]["time_ms"],render_ms=round(sum(dt),2),first_callback_ms=first,
                approach_17500_19900_max_ms=round(max(opening),3),final_750_max_ms=round(max(flag),3),
                after_ms=round(sum(a["after"]),2),after_max_ms=round(max(a["after"]),3),
                after_more_50ms=sum(d>50 for d in a["after"]),over50=possible)


if __name__=="__main__":
    folder,destination,*extra=map(Path,sys.argv[1:])
    assert len(extra)<=1
    result,starts={},{}
    for source in sorted(folder.glob("*/*/twisk*.json")):
        leg=source.parent.relative_to(folder).as_posix()
        starts[leg]={}
        sample=inspect(source,starts[leg])
        summary=json.loads((source.parent/"summary.json").read_bytes())
        assert sum(s["coincident_host_pressure"] for s in sample["over50"])==summary["stalls_during_busy_or_swapout"]
        assert len(starts[leg]["link_at"])==summary["shader_links"]
        starts[leg]["quality_held"]=summary["quality_held"]
        result[leg]=sample
        print(leg,sample["approach_17500_19900_max_ms"],sample["final_750_max_ms"],sample["after_max_ms"],
              summary["stalls_during_busy_or_swapout"],"/",len(sample["over50"]))
    assert result
    with destination.open("x") as f:
        f.write(json.dumps(result,indent=2)+"\n")
    if extra:
        with extra[0].open("x") as f:
            f.write(json.dumps(starts,indent=2)+"\n")
        if any((v["link_at"] or v["compile_at"]) for k,v in starts.items() if "/b" in k):
            raise SystemExit("Shader work during the drive")
