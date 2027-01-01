"""Recompute a full WebKit or Chromium lap and host load over exactly the same driving interval."""
from pathlib import Path
import csv, json, math, statistics, sys
def measure(p):
    data = json.loads(p.read_bytes())
    d = data["dt"]
    dt = sorted(d)
    n = len(dt)
    assert n > 5000 and data["race"]["phase"] == "FINISHED"
    t0 = data["startedUtcMs"]
    t1 = t0+sum(d)
    host = list(csv.DictReader((p.parent/"system.csv").open()))
    samples = [s for s in host if t0 <= int(s["utc_ms"]) <= t1]
    busy = sorted(100-float(s["idle_pct"]) for s in samples)
    result = dict(game=data["build"], query=data["query"], engine=data["engine"], version=data["browser"],
                  canvas=data["canvas"], steps=data["scales"], first=data["first"], last=data["final"],
                  go=data["goMs"], finish=data["race"]["final_ms"], rendered_ms=sum(dt), frames=n,
                  avg=round(1000*n/sum(dt),2),
                  low1=round(1000/statistics.mean(dt[-math.ceil(n*.01):]),2),
                  p95=dt[math.ceil(n*.95)-1],p99=dt[math.ceil(n*.99)-1],max=max(dt),
                  over25=sum(f>25 for f in d),over50=sum(f>50 for f in d),
                  shader_links=len(data["trace"]["linkProgram"]),wall_hits=data["wallHits"],
                  errors=data["errors"],host_samples=len(samples),
                  host_busy_mean_pct=round(statistics.mean(busy),2),host_busy_p95_pct=round(busy[math.ceil(len(busy)*.95)-1],2),
                  busy_over90=sum(x>90 for x in busy),swap_in_pages=sum(int(s["swapins"]) for s in samples),
                  swap_out_pages=sum(int(s["swapouts"]) for s in samples))
    # laps.cjs emits metrics rounded to hundredths. Preserve every raw dt
    # above, including fractional browser timestamps, for threshold decisions.
    reported = data["measure"]
    assert reported["frames"] == n and reported["over50"] == result["over50"]
    for key, field in (("avg", "avgFPS"), ("low1", "low1FPS"), ("max", "max"), ("p95", "p95"), ("p99", "p99")):
        rounded = math.floor(result[key]*100 + 0.5)/100.
        assert rounded == reported[field], (field, result[key], rounded, reported[field])
    result["pacing_gate"] = result["avg"] >= 57 and result["low1"] >= 40 and result["p95"] <= 21 and result["p99"] <= 25
    # Prior collectors added a "steps" row only at render-scale changes.
    # Cross-check all one-second snapshots for MSAA and effects as well.
    result["quality_held"] = (result["first"] == result["last"] and len(result["steps"]) == 1
                              and all(s[5] == result["first"] for s in data["stats"]))
    stalls = []
    for off,ms,where in data["stalls"]:
        # Host counters are deltas for the second before the sample.
        at=t0+off
        hits=[s for s in host if at-ms <= int(s["utc_ms"]) <= at+1015]
        stalls.append([off,ms,where,any(float(s["idle_pct"])<10 for s in hits),
                       any(int(s["swapouts"])>=1024 for s in hits)])
    result["stalls_during_busy_or_swapout"] = sum(b or sw for _,_,_,b,sw in stalls)
    result["stalls_in_other_intervals"] = sum(not (b or sw) for _,_,_,b,sw in stalls)
    result["swapout_mib"] = round(result["swap_out_pages"]*16/1024,2)  # 16 KiB per page on the test Mac
    assert sum([result["stalls_during_busy_or_swapout"],result["stalls_in_other_intervals"]])==result["over50"]
    return result
if __name__ == "__main__":
    for path in map(Path,sys.argv[1:]):
        m=measure(path)
        (path.parent/"summary.json").write_text(json.dumps(m,indent=2)+"\n")
        print(path.parent.name,*[str(k)+"="+str(m[k]) for k in ["avg","low1","p95","p99","max","over50","host_busy_mean_pct","busy_over90","swap_out_pages","quality_held","pacing_gate"]])
