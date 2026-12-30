"""Guia R23. Compare the active runtime inside R22 Pages with a clean game export.
The image windows describe local brightness. They are not quality scores.
"""
import json
from pathlib import Path
import subprocess
import sys
from statistics import median

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT.parent / "r22" / "recipe"))
from compare import digest, read, verify
from package_pages import active_runtime
from terrain import summary

VIEWS = ("arrival sweep mandarin bend lookingBack sunset rain mist grand exit early "
         "east start turn hairpin pilot nightOut tofu wtc roof teahouse side golden "
         "midpoint forest street night ice waldo entrance pitNight shoreNight apexNight "
         "slopeNight hairpinNight schoolNight").split()


def pack_diff(folders, builds):
    tables, sizes, contents = [], [], []
    for folder, manifest in zip(folders, builds):
        tag, files = active_runtime(folder, manifest)
        before = {Path(f["path"]).name:f for f in files
                  if f["path"].startswith("packs/") and f["path"].endswith(".pck")}
        assert len(before) == 31
        tables.append(before)
        base = folder / (tag+".pck")
        sizes.append(base.stat().st_size)
        assert not any("trk15_light.res" in r["path"] for r in read(base)[1])
        package = folder / before["course_trk15.pck"]["path"]
        contents.append({e["path"]:e["data"] for e in read(package)[1]})
    a,b = tables
    assert a.keys()==b.keys()
    assert [n for n in a if a[n]["sha256"]!=b[n]["sha256"]] == ["course_trk15.pck"]
    x,y = contents
    changed = sorted(k for k in x.keys()|y.keys() if x.get(k)!=y.get(k))
    assert changed == ["game/assets/models/trk15_"+k+".res" for k in ("district","light","woods")]
    course = [t["course_trk15.pck"]["bytes"] for t in tables]
    assert course[1]-course[0] <= 1536*1024
    return dict(base_bytes=sizes, course_bytes=course, paths=changed, unchanged_optional=len(a)-1)


def observe(frame, rect):
    rgb = subprocess.check_output(["ffmpeg","-nostdin","-loglevel","error","-i",str(frame),
                                   "-pix_fmt","rgb24","-f","rawvideo","pipe:1"])
    assert len(rgb)==844*390*3
    x,y,w,h = rect
    values = []
    for row in range(y,y+h):
        for column in range(x,x+w):
            start = (row*844+column)*3
            values.append(min(rgb[start:start+3]))
    return {"rect_xywh":rect,"pixels":len(values),"all_channels_at_least_180":sum(v>=180 for v in values),
            "max_min_channel":max(values),"mean_min_channel":round(sum(values)/len(values),2)}


def cameras(previous,game,after):
    builds = [verify(previous),verify(game)]
    old,new = builds
    assert old["godot"]==new["godot"] and old["preset"]==new["preset"]
    assert new["dirty_tracked_files"] == new["untracked_input_files"] == 0
    report = dict(source=new["commit"], builds=[v["build_sha256"] for v in builds],
                  packs=pack_diff([previous,game],builds),views={},exposure={})
    folders = [ROOT/"published",after]
    for key in VIEWS:
        rows, settings = [], []
        for base,manifest in zip(folders,builds):
            row = json.loads((base/(key+".json")).read_text())
            assert row["sha"] == manifest["build_sha256"] and not row["errors"]
            for shot in [row["a"],row["b"]]:
                assert shot["build"] == manifest["built_utc"] and shot["speed"] == 0
                assert shot["canvas"]==[2532,1170]
                if key != "pilot":
                    assert shot["q"]["render_scale"]==1 and shot["q"]["msaa"]==1
                    assert any(s["actual"]==2 and [s["w"],s["h"]]==shot["canvas"]
                               for s in shot["gl"]["samples"])
                settings.append(dict(query=row["query"],engine=row["engine"],
                                     **{k:shot[k] for k in ("q","pos","track","car","transparency")}))
            rows.append(dict(full=digest(base/(key+".png")),phone=digest(base/(key+"-phone.png")),
                             ms=[row[k]["ms"] for k in ("a","b")]))
        assert all(info==settings[0] for info in settings),key
        report["views"][key] = dict(settings[0],captures=rows)
    for key,name,rect in (("sweep","glass",(390,254,59,21)),("bend","exit_glass",(390,254,59,21)),
                          ("rain","hotel",(157,50,163,91)),("rain","apartments",(496,40,114,108))):
        report["exposure"][name] = [observe(f/(key+"-phone.png"),rect) for f in folders]
    return report


def race(after):
    results = {}
    for key in ("macau","guiaWet"):
        a,b = [json.loads((folder/(key+".json")).read_text()) for folder in
               (ROOT.parent/"r22"/"release",after)]
        for k in ("track","car","canvas","engine","browser","query","first","final"):
            assert a[k]==b[k],k
        stats = []
        for run in [a,b]:
            wide = summary(run)
            near = [s[4]["primitives"] for s in run["stats"] if 810<=s[1]*6097.0062<=1120]
            assert len(near)>=5
            stats.append(dict(wide,build=run["build"],local_count=len(near),
                              local_median=median(near),local_peak=max(near)))
        delta = stats[1]["primitives"]/stats[0]["primitives"]-1
        results[key] = dict(paired=stats, median_growth_percent=round(delta*100,2),within_budget=delta<=.05)
    return results


if __name__ == "__main__":
    args = [Path(t) for t in sys.argv[1:]]
    if len(args)==1:
        result = race(*args)
        print(json.dumps(result,indent=2))
        assert all(v["within_budget"] for v in result.values()),"Whole-course geometry budget missed"
    else:
        print(json.dumps(cameras(*args),indent=2))
