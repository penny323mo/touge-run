"""Compare matched laps without discarding individual cold-start or pacing failures."""
import argparse
import hashlib
import json
from pathlib import Path
from statistics import median


def read(path):
    return json.loads(path.read_bytes())


def check(folder):
    laps = read(folder/"laps.json")
    starts = read(folder/"start.json")
    stamps = read(folder/"builds.json")
    times = read(folder/"startup.json")
    result = {}
    for engine,clip in (("webkit","twisk"),("chromium","twiskWet")):
        rows = laps[engine]
        sequence = sorted(rows,key=lambda label:read(folder/engine/label/(clip+".json"))["startedUtcMs"])
        assert sequence[:4]==(["a1","b1","b2","a2"] if engine=="webkit" else ["b1","a1","a2","b2"])
        flags = []
        events = {}
        for label in sequence:
            version = label[0]
            route = folder/engine/label/(clip+".json")
            lap = read(route)
            summary = rows[label]
            key = engine+"/"+label
            start = starts[key]
            assert hashlib.sha256(route.read_bytes()).hexdigest()==summary["raw_sha256"]
            assert lap["engine"]==engine and lap["track"]=="TRK-17"
            assert "auto=1" in lap["query"] and "ghost=0" in lap["query"]
            assert ("time=night&weather=rain" if clip=="twiskWet" else "time=day&weather=clear") in lap["query"]
            assert lap["build"]==stamps[version][2]==start["build"]==times[key]["build"]
            assert lap["race"]["progress"]==1 and lap["race"]["phase"]=="FINISHED"
            assert not lap["errors"] and not lap["race"]["valid"] and not lap["wallHits"]
            assert summary["first"]["render_scale"]==1 and summary["first"]["msaa"]==2 and summary["first"]["fx"]
            if not summary["quality_held"]:
                flags.append([label,"scale or effects changed"])
            if not summary["pacing_gate"]:
                flags.append([label,"pacing outside budget"])
            if version=="b" and (start["link_at"] or start["compile_at"]):
                flags.append([label,"driving shader work"])
            events[label]=[dict(clock_ms=round(t,2),dt_ms=round(d,2),progress=p)
                           for t,d,p in lap["stalls"]]
            assert len(events[label])==summary["over50"]
        pair_ids = [key[1:] for key in sequence if key.startswith("a") and rows[key]["same_quality_pair"]]
        assert len(pair_ids)>=2
        pairs = {}
        for i in pair_ids:
            a,b = rows["a"+i],rows["b"+i]
            assert a["quality_held"] and b["quality_held"]
            pairs[i] = dict(p95_ms=round(b["p95"]-a["p95"],3),p99_ms=round(b["p99"]-a["p99"],3),
                       low1_percent=round(100*(b["low1"]/a["low1"]-1),3),
                       navigation_ms=round(b["go"]-a["go"],2))
        for name in ("p95_ms","p99_ms","low1_percent"):
            worse = [i for i,d in pairs.items() if (d[name]<-10 if name=="low1_percent" else d[name]>2)]
            if len(worse)>=2:
                flags.append([worse,"repeated "+name])
        # Examine large stalls at the same place in multiple candidate runs.
        # This is an investigation flag, never grounds for excluding a trace.
        repeats = []
        # A downgrade on either side rules out comparing deltas, but it
        # must not conceal a repeated stall in candidate gameplay.
        candidates = [key[1:] for key in sequence if key.startswith("b")]
        for j,i in enumerate(candidates):
            for a in events["b"+i]:
                for k in candidates[j+1:]:
                    for b in events["b"+k]:
                        if abs(b["progress"]-a["progress"])<=.005:
                            repeats.append(["b"+i,a,"b"+k,b])
        if repeats:
            flags.append(["b","repeated stall near one point"])
        medians={}
        for version in "ab":
            sample=[rows[version+i] for i in pair_ids]
            medians[version]={k:round(median(v[k] for v in sample),3) for k in
                      ("go","avg","low1","p95","p99","host_busy_mean_pct")}
        result[engine]=dict(order=sequence,medians=medians,matched_deltas=pairs,
                            stalls_over_50ms=events,nearby_in_separate_runs=repeats,investigate=flags)
    return result


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("road",type=Path)
    cli.add_argument("output",type=Path)
    args=cli.parse_args()
    data=check(args.road)
    with args.output.open("x") as out:
        out.write(json.dumps(data,indent=2)+"\n")
    print(json.dumps({k:(v["medians"],v["investigate"]) for k,v in data.items()},indent=2))
    if any(v["investigate"] for v in data.values()):
        raise SystemExit("Manual investigation required. Preserve original traces.")
