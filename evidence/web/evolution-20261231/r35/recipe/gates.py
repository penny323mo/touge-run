"""Verify the normal-entry budget and retain outliers for the other paths."""
from pathlib import Path
from statistics import median
import json
import sys


def read(path):
    return json.loads(path.read_bytes())


def review(base):
    builds = read(base/"builds.json")
    scan = read(base/"entry-review.json")
    evidence = {}
    for test, nlegs in [("sets",40), ("quiet",24), ("even",24), ("coast",24), ("first",12), ("entry",24)]:
        status = read(base/test/"exit.json")
        assert status["exit_status"] == 0 and status["finished_legs"] == nlegs
        if test in ("first","entry"):
            continue
        for case, pair in read(base/test/"result.json").items():
            a, b = [pair["medians"][arm] for arm in "ab"]
            assert set(pair["runs"]) == {"a1","b1","b2","a2"}
            normal = case.endswith("-menu")
            host = scan["load"][test][case]
            assert list(host) == ["a1","b1","b2","a2"]
            med = {}
            for leg, trial in pair["runs"].items():
                assert trial["build"] == builds[leg[0]][0]
                assert trial["again_links"] == 0
            for arm in "ab":
                legs = [host[leg] for leg in host if leg.startswith(arm)]
                med[arm] = dict(busy=[run["busy_mean"] for run in legs],
                                busy_90_samples=sum(run["over90"] for run in legs),
                                swapouts=sum(run["swap_pages_out"] for run in legs),
                                visible_wait=round(median(run["wait_from_launch"] for run in legs),2))
            row = dict(normal_entry=normal, medians=pair["medians"], windows=med)
            row["less_total_excess"] = b["excess_ms"] < a["excess_ms"]
            row["shorter_peak"] = b["worst"] < a["worst"]
            if normal:
                row["primary"] = {key: b[key] <= min(83., .70*a[key]) for key in ["first","open"]}
                assert all(row["primary"].values()), (test,case,row)
                assert row["less_total_excess"] and row["shorter_peak"]
            evidence[test+"/"+case] = row
    for case, row in scan["entry"].items():
        a, b = [row["medians"][arm] for arm in "ab"]
        assert all(b[m] < a[m] for m in ["coachwork", "coachwork_callback", "mode_to_vehicle_callback", "worst", "excess"])
        assert all(v["glass"] == v["paint"] == v["coachwork"] for v in row["frames"].values())
    pixel = read(base/"pixels.json")
    assert len(pixel) == 45
    names = [f"{car}-{side}.png" for car in ["gt","coupe","grandprix","tofu"] for side in ["bay","back"]]
    assert all(pixel[name]["changed"] == 0 for name in names)
    for slug,num in [("tokyo",18),("harbour",16),("twisk",17),("macau",15)]:
        a = read(base/"local"/"special_launch"/(slug+".json"))
        b = read(base/"local"/"touch"/(slug+".json"))
        assert a["sha"] == builds["b"][0]
        assert a["sample"]["game"] == b["info"]["build"]["built_utc"] == builds["b"][2]
        assert a["sample"]["track"] == b["info"]["id"] == "TRK-"+str(num)
        assert a["sample"]["valid"] and a["sample"]["speed"] >= 42.
        assert not a["errors"] and not b["errors"] and len(b["log"]) == 6
    (base/"review.json").write_text(json.dumps(evidence, indent=2, allow_nan=False)+"\n")


if __name__ == "__main__":
    review(Path(sys.argv[1]))
