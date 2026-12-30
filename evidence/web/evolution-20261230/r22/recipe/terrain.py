"""Compare a whole lap with equal conditions, including the finish and long frames."""
import json
from pathlib import Path
from statistics import median
import sys

root = Path(__file__).resolve().parents[1]


def summary(run):
    rows=[s[4] for s in run["stats"] if s[4]["draw_calls"]>0]
    assert len(rows) >= 175
    assert run["race"]["phase"]=="FINISHED" and run["wallHits"]==0 and not run["errors"]
    assert run["first"]==run["final"] and run["first"]["render_scale"]==1
    assert all(s[1]==run["first"] for s in run["scales"])
    assert all(s[5]==run["first"] for s in run["stats"])
    return dict(primitives=int(median(r["primitives"] for r in rows)),
                draws=median(r["draw_calls"] for r in rows), n=len(rows),
                go_ms=run["goMs"], worst=run["measure"]["max"],
                low=run["measure"]["low1FPS"], long_frames=run["measure"]["over50"])


def compare(prev,new,event):
    before,after=[json.loads((root/version/(event+".json")).read_text()) for version in (prev,new)]
    for key in ["track","car","canvas","engine","browser","query","first","final"]:
        assert before[key]==after[key],key
    a,b=summary(before),summary(after)
    print(event,prev,a)
    print(event,new,b)
    change=b["draws"]-a["draws"]
    ratio=1-b["primitives"]/a["primitives"]
    print(f"Median primitive reduction {ratio*100:.2f}%  median draw call delta {change:+.1f}")
    return ratio >= .10 and change <= 20


if __name__=="__main__":
    outcomes=[compare(sys.argv[1],sys.argv[2],event) for event in ("macau","guiaWet")]
    if not all(outcomes):
        raise SystemExit("Geometry gate missed")
