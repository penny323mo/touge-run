"""Keep first, reserved follow-up and all-lap results distinct. Never omit a run."""
from pathlib import Path
import json
import sys

from paired import check, read


def gate(root,first):
    # The original reports are immutable and the same raw traces are checked
    # again after the follow-up. A failed trial still fails in the full set.
    all_laps = read(root/"laps.json")
    full = check(root)
    assert full == read(root/"paired.json")
    previous = read(first/"laps.json")
    original = read(first/"paired.json")
    starts = read(root/"start.json")
    result = {}
    for engine in ("webkit","chromium"):
        rows = all_laps[engine]
        aggregate = full[engine]
        sequence = aggregate["order"]
        reference = original[engine]
        first_four = ["a1","b1","b2","a2"] if engine=="webkit" else ["b1","a1","a2","b2"]
        assert sequence[:4]==reference["order"]==first_four
        assert set(previous[engine])==set(first_four)
        for label in first_four:
            assert rows[label]==previous[engine][label]
        reserved = [leg[0]+str(int(leg[1])+2) for leg in first_four]
        expected = reserved if reference["investigate"] else []
        assert sequence[4:]==expected,(engine,sequence,expected)
        for part in ("startup.json","start.json","stalls.json"):
            prior = read(first/part)
            final = read(root/part)
            for sample in first_four:
                key = engine+"/"+sample
                assert prior[key]==final[key]
        trial = {}
        for leg in expected:
            row = rows[leg]
            start = starts[engine+"/"+leg]
            trial[leg]=dict(correct_quality=row["same_quality_pair"] and row["quality_held"],
                            meets_budget=row["pacing_gate"],
                            no_shader_work=not (start["compile_at"] or start["link_at"]),
                            clean=not (row["wall_hits"] or row["errors"]))
        pairs = aggregate["matched_deltas"]
        failed = []
        if expected:
            for label,checks in trial.items():
                for name,ok in checks.items():
                    if not ok and (label.startswith("b") or name!="meets_budget"):
                        failed.append([label,name])
            # A mid-lap quality drop makes both legs incomparable. Retain
            # the failure above and emit a report, not a missing-key error.
            deltas = [pairs[k] for k in ("3","4") if k in pairs]
            if len(deltas)!=2:
                failed.append(["matched pairs","missing same-quality follow-up"])
            for key in ("p95_ms","p99_ms","low1_percent"):
                if len(deltas)==2 and all((row[key]<-10 if key=="low1_percent" else row[key]>2) for row in deltas):
                    failed.append([key,"repeated delta in follow-up"])
            for l,a,r,b in aggregate["nearby_in_separate_runs"]:
                if l in expected or r in expected:
                    failed.append([l,r,"repeated >50 ms in or across follow-up",a["progress"],b["progress"]])
        else:
            assert not aggregate["investigate"]
        result[engine] = dict(initial="FAIL" if reference["investigate"] else "PASS",
            initial_findings=reference["investigate"],reserved_order=expected,checks=trial,
            reserved_pass=(not failed if expected else None),reserved_findings=failed,
            whole_set_findings=aggregate["investigate"],whole_set_pass=not aggregate["investigate"])
    return result


if __name__=="__main__":
    folder,first,target = map(Path,sys.argv[1:])
    report = gate(folder,first)
    with target.open("x") as f:
        f.write(json.dumps(report,indent=2)+"\n")
    for name,entry in report.items():
        print(name,"first",entry["initial"],"follow-up",entry["reserved_pass"],
              "all",entry["whole_set_pass"],entry["reserved_findings"])
    if any(entry["reserved_findings"] for entry in report.values()):
        raise SystemExit("Follow-up outside budget or requires investigation")
