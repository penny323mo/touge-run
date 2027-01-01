"""Require same inputs and same chassis, lamps, viewpoint and time at every frame."""
import hashlib
import json
from pathlib import Path
import sys


def read(path):
    return json.loads(path.read_bytes())


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def matched(before, after, versions, verify_images=True):
    a,b = [read(folder/"run.json") for folder in (before,after)]
    for run,tag in zip((a,b),versions):
        assert run["build"]["commit"] == tag and not run["build"]["dirty"]
        assert run["build"]["mode"] == "release" and len(tag) == 40
        assert run["car"] == "gt" and run["control"] == [5,5] and run["paint"] == 0
        assert not run["hits"] and not run["resets"]
        assert run["size"] == "(1584, 732)" and run["physics_hz"] == 60
        assert run["msaa"] == 2 and run["scale"] == 1.
        assert run["fields"] == ["step","ms","road_m","kmh","car","body","camera","fov",
                                 "brake","lit","power","bound","sha256"]
        assert len(run["frames"]) > 1
    assert versions[0]!=versions[1]
    assert a.keys() == b.keys()
    for name in a.keys()-{"frames","build"}:
        assert a[name]==b[name],(name,b[name])
    assert len(a["frames"])==len(b["frames"])
    if verify_images:
        assert all(len(list(folder.glob("*.png")))==len(a["frames"]) for folder in (before,after))
    changed=[]
    for i,(l,r) in enumerate(zip(a["frames"],b["frames"])):
        assert l[:-1]==r[:-1],(before.name,i)
        assert l[0]==i*a["stride"] and l[-2] is True
        if verify_images:
            for frame,folder in ((l,before),(r,after)):
                assert sha(folder/("%04d.png"%i))==frame[-1],(folder.name,i)
        if l[-1]!=r[-1]:
            changed.append(i)
    assert changed, "Sequence identical, confirm planned scope"
    frames=a["frames"]
    return dict(track=a["track"],time=a["time"],weather=a["weather"],reverse=a["reverse"],
                seconds=a["start"],stride=a["stride"],matched=len(frames),
                first_m=round(frames[0][2],2),last_m=round(frames[-1][2],2),
                speed_kmh=[round(fn(row[3] for row in frames),2) for fn in (min,max)],
                different=len(changed),images_checked=verify_images)


if __name__=="__main__":
    # Each row specifies one paired capture, e.g. grid-old:grid-new.
    base,out,va,vb,*pairs=sys.argv[1:]
    report=dict(before=va,after=vb,comparisons={})
    for item in pairs:
        old,new=item.split(":")
        results=matched(Path(base)/old,Path(base)/new,(va,vb))
        report["comparisons"][item]=results
        print(item,results)
    assert len(report["comparisons"])==len(pairs)>0
    with Path(out).open("x") as dest:
        dest.write(json.dumps(report,indent=2)+"\n")
