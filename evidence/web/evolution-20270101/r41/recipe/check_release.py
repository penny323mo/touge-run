"""Verify the candidate's driving criteria without suppressing control failures.

Run the full recipe first. A pace miss in either build remains a miss in
paired.json. This separate test asks only whether the candidate qualifies.
"""
import argparse
from pathlib import Path
import json
import sys

from idle import check as preflight
from host_windows import collect
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/"r40/recipe"))
from paired import check as compare
from stalls import inspect
from startup import stages
sys.path.insert(0,str(Path(__file__).resolve().parents[3]/"evolution-20261231/r37/recipe"))
from web_pairs import check as recompute


def verify(root):
    def read(name):
        return json.loads((root/name).read_bytes())
    laps = recompute(root,"twisk","twiskWet")
    assert laps == read('laps.json')
    assert preflight(root) == read('preflight.json')
    assert collect(root) == read('host_windows.json')
    start,boots,events = read('start.json'),read('startup.json'),read('stalls.json')
    quality = compare(root)
    assert quality == read("paired.json")
    control, blocked = [], []
    for browser in ('webkit','chromium'):
        target = "twisk.json" if browser == "webkit" else "twiskWet.json"
        for label in quality[browser]['order']:
            plan = browser+'/'+label
            path = root/plan/target
            data = {}
            assert inspect(path,data) == events[plan]
            data["quality_held"] = laps[browser][label]["quality_held"]
            assert data==start[plan] and stages(path)==boots[plan]
            if label.startswith("b"):
                assert not data["compile_at"] and not data["link_at"]
        for label,reason in quality[browser]["investigate"]:
            bucket = control if isinstance(label,str) and label.startswith("a") else blocked
            bucket.append([browser,label,reason])
    return dict(control_flags=control, candidate_flags=blocked)


if __name__=="__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('root',type=Path)
    result = verify(cli.parse_args().root)
    print(json.dumps(result,indent=2))
    if result['candidate_flags']:
        raise SystemExit("Candidate flags require investigation")
