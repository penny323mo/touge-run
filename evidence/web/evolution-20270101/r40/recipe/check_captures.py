"""Check real rendered pairs, including every sampled pose and frame digest.

During capture the folders also include the PNG sequences. The public receipt
keeps the two sets of stills, the combined film, run.json for both sides and
a matched source pair per cut. Use --archived only on the archived material.
"""
import argparse
import hashlib
import json
import struct
from pathlib import Path

STATIONS = {
    "day-clear-fwd":[12,51,92,130,220,1410,2885,2920,4250,4340,4380,6150,6483,6511,7330,7650,8582,8642,8920,10850],
    "night-rain-fwd":[55,2885,4413,6511,7648,8630],
    "dusk-clear-rev":[110,2852,4413,6188,6523,7450,8640,10116],
    "day-clear-rev":[131,113,2895,4441,6300,6578,7409,8591,10861],
    "dawn-clear-fwd":[12,51,6511,8642],
    "night-clear-fwd":[12,51,2885,6511,8642],
}
CUTS = {"clear":[15,2833,6450,8581], "rain":[16,6470,8586]}
WIDTH, HEIGHT = 1584, 732


def png(file, digest):
    data = file.read_bytes()
    assert data[:8] == b"\x89PNG\r\n\x1a\n" and struct.unpack(">II",data[16:24])==(WIDTH,HEIGHT)
    assert hashlib.sha256(data).hexdigest()==digest,file


def check_meta(meta, sha):
    assert meta["track"]=="TRK-17" and meta["msaa"]==2 and meta["size"]=="(1584, 732)"
    scene=meta["scene"]
    assert len(sha)==40 and scene["commit"]==sha and scene["dirty"] is False
    assert scene["mode"]=="release" and scene["godot"].startswith("4.7.2")


def stills(root, versions, stations_by_view=STATIONS):
    result={}
    names=set()
    for group,stations in stations_by_view.items():
        time,weather,direction=group.split("-")
        for station in stations:
            stem=f"TRK-17-{group}-{station}"
            names.add(stem)
            pair=[]
            for label,revision in zip(["before","after"],versions):
                path=root/label/stem
                meta=json.loads(path.with_suffix(".json").read_bytes())
                check_meta(meta,revision)
                assert meta["scale"]==1. and meta["time"]==time and meta["weather"]==weather
                assert meta["reverse"]==(direction=="rev") and meta["fov"]==58.
                png(path.with_suffix(".png"),meta["hash"])
                pair.append(meta)
            a,b=pair
            assert a.keys()==b.keys() and a["hash"]!=b["hash"],stem
            for k in a.keys()-{"hash","scene"}:
                assert a[k]==b[k],(stem,k,a[k],b[k])
            result[stem]=[a["hash"],b["hash"]]
    assert len(result)==sum(map(len,stations_by_view.values()))
    if stations_by_view is STATIONS:
        assert len(result)==52
    for label in ["before","after"]:
        assert {f.stem for f in (root/label).glob("*.png")}==names
    return result


def film(root,versions,archived,cuts_by_weather=CUTS):
    result=[]
    for weather,cuts in cuts_by_weather.items():
        pair=[]
        for label,revision in zip("ab",versions):
            folder=root/"film"/(weather+"-"+label)
            meta=json.loads((folder/"run.json").read_bytes())
            check_meta(meta,revision)
            assert meta["car"]=="gt" and meta["paint"]==0 and meta["control"]==[5,5]
            assert meta["weather"]==("" if weather=="clear" else "rain")
            assert meta["time"]==("day" if weather=="clear" else "night")
            assert meta["render_scale"]==1. and meta["physics_hz"]==60 and meta["fps"]==30
            assert meta["hits"]==meta["resets"]==0
            assert meta["fields"]==["frame","tick","cut","progress_m","kmh","vehicle","camera","fov","brake","body","sha256"]
            rows=meta["samples"]
            assert len(rows)==135*len(cuts) and len(set(x[-1] for x in rows))==len(rows)
            for i,row in enumerate(rows):
                assert row[0]==i and int(row[2])==cuts[i//135]
                assert i%135==0 or row[1]==rows[i-1][1]+2
                if not archived or i%135==67:
                    png(folder/("%04d.png"%i),row[-1])
            pair.append(rows)
        for i,(old,new) in enumerate(zip(*pair)):
            assert old[:-1]==new[:-1] and old[-1]!=new[-1],(weather,i)
        for i,cut in enumerate(cuts):
            group=pair[0][i*135:(i+1)*135]
            result.append(dict(weather=weather,cut=cut,m=[round(row[3],2) for row in [group[0],group[-1]]],
                 range_kmh=[round(fn(row[4] for row in group),2) for fn in (min,max)],matched=len(group)))
    assert sum(row["matched"] for row in result)==945
    return result


def check(root,versions,archived):
    assert versions[0]!=versions[1]
    return dict(before=versions[0],after=versions[1],stills=stills(root,versions),
                motion=film(root,versions,archived))


if __name__=="__main__":
    args=argparse.ArgumentParser(description=__doc__)
    args.add_argument("root",type=Path)
    args.add_argument("before")
    args.add_argument("after")
    args.add_argument("--archived",action="store_true")
    opt=args.parse_args()
    summary=check(opt.root,(opt.before,opt.after),opt.archived)
    print(json.dumps(summary,indent=2))
