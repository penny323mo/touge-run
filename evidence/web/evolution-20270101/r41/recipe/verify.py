"""Recheck the archived R41 frames or the full capture directory before encoding."""
import argparse
import json
from pathlib import Path
import sys

HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE.parents[1]/"r40"/"recipe"))
from check_captures import stills,film


def verify(root,before,after,archive):
    plan=json.loads((HERE/"locations.json").read_bytes())
    assert plan["editions"]==["R40","R41"] and len(plan["sections"])==7
    assert list(map(len,plan["motion"].values()))==[4,3]
    assert before!=after and len(plan["stills"]["day-clear-fwd"])>=7
    assert {92,130,220,1410,4340,4380,4413}<=set(plan["stills"]["day-clear-fwd"])
    versions = before,after
    return dict(before=before,after=after,stills=stills(root,versions,plan["stills"]),
                motion=film(root,versions,archive,plan["motion"]))


if __name__=="__main__":
    cli=argparse.ArgumentParser(description=__doc__)
    cli.add_argument("root",type=Path)
    cli.add_argument("before")
    cli.add_argument("after")
    cli.add_argument("--archived",action="store_true")
    args=cli.parse_args()
    print(json.dumps(verify(args.root,args.before,args.after,args.archived),indent=2))
