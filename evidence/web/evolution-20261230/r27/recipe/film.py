"""Make two same-speed pairs from captured gameplay. Full frame plus an unscaled detail. No interpolation, grading or new game sound."""
from pathlib import Path
import hashlib
import json
import os
import subprocess
import sys

work, out = map(Path, sys.argv[1:])
base = Path(__file__).resolve().parents[1]
batch = Path(os.environ["TMPDIR"]).resolve()
assert "/agent-tmp/TougeRun/" in str(batch) and all(d.resolve().is_relative_to(batch) for d in (work,out))
out.mkdir(parents=True,exist_ok=True)
evidence = base/"movie"
evidence.mkdir(exist_ok=True)


def run(*args):
    return subprocess.check_output([str(v) for v in args],text=True)


def digest(file):
    h=hashlib.sha256()
    with file.open("rb") as f:
        for chunk in iter(lambda:f.read(2**20), b""):
            h.update(chunk)
    return h.hexdigest()


def inspect(file,start,period):
    info=json.loads(run("ffprobe","-v","error","-show_entries",
        "stream=codec_name,width,height,channels,start_time,duration:format=duration","-of","json",file))
    assert len(info["streams"])==2
    v=next(s for s in info["streams"] if "width" in s)
    a=next(s for s in info["streams"] if "channels" in s)
    assert v["codec_name"]=="h264" and a["codec_name"]=="aac"
    assert [v["width"],v["height"],a["channels"]]==[1920,1080,2]
    frames=sorted(float(line.split(",")[0]) for line in run("ffprobe","-v","error","-select_streams","v",
        "-show_entries","packet=pts_time","-of","csv=p=0",file).splitlines() if line.strip())
    subset=[p for p in frames if start<=p<start+period]
    ms=sorted(round(1000*(b-a),3) for a,b in zip(subset,subset[1:]))
    info.update(sha256=digest(file),bytes=file.stat().st_size,n=len(frames),first=frames[0],last=frames[-1],
        selected=len(subset),p99_ms=ms[int(.99*len(ms))],maximum_ms=ms[-1],over50=sum(d>50 for d in ms))
    print(file.name,info["selected"],info["p99_ms"],info["maximum_ms"],info["over50"],flush=True)
    assert frames[0]<.12 and subset[-1]>start+period-.10
    assert len(subset)>=period*28 and info["p99_ms"]<55 and info["maximum_ms"]<=84
    return info


cmd=["ffmpeg","-nostdin","-v","error","-filter_complex_threads","3"]
cuts=[]
length=0
report=dict(builds=[json.loads((base/d/"manifest.json").read_bytes())["build_sha256"] for d in ("base","release")],
            parts={},context=[928,522],crop=[960,0,952,464],fps=30,audio="R27 native game bus, music off",media={})
for i,hour in enumerate(("day","night")):
    pair=json.loads((evidence/(hour+".json")).read_text())
    assert [pair[k]["sha"] for k in ("before","after")]==report["builds"]
    assert pair["max_estimated_skew_ms"]<=60 and pair["max_kmh_difference"]<2 and pair["max_lateral_difference_m"]<.3
    count=int(pair["duration_ms"]*.03)
    period=count/30
    length+=period
    start=[v/1000 for v in pair["starts_ms"]]
    srcs=[]
    for side,key in enumerate(("before","after")):
        film=work/(key+"-"+hour+".mp4")
        meta=film.with_suffix(".json")
        assert digest(meta)==pair[key]["telemetry_sha256"] and ("time="+hour) in pair[key]["query"]
        data=json.loads(meta.read_text())
        testing=inspect(film,start[side],period)
        assert abs(testing["last"]-data["duration"]/1000)<.5
        srcs.append(testing)
        cmd.extend(["-i",film])
        # The first visible frame is selected by its capture timestamp.
        # Both recordings retain the native rate. Trim to complete frame pairs.
        cuts.append(f"[{3*i+side}:v]trim=start={start[side]}:duration={period+.09},setpts=PTS-STARTPTS,"
                    f"fps=30,trim=end_frame={count},split=2[c{i}{side}][z{i}{side}]")
        # Upper half: complete 16:9 camera. Lower half: the corresponding
        # right pavement from the same raw frame at one-to-one resolution.
        cuts.extend([f"[c{i}{side}]scale=928:522:flags=lanczos,pad=952:536:12:4:color=0x10151a,"
                     f"setsar=1,format=yuv420p[wide{i}{side}]",
                     f"[z{i}{side}]crop=952:464:960:0,setsar=1,format=yuv420p[street{i}{side}]",
                     f"[wide{i}{side}][street{i}{side}]vstack=shortest=1[v{i}{side}]"])
    report["parts"][hour]=dict(length=period,frames=count,sources=srcs,starts=start)
    cmd.extend(["-loop","1","-framerate","30","-i",work/(hour+"-label.png")])
    cuts.extend([f"[v{i}0]pad=968:1000:0:0:color=0x10151a[pad{i}]",
        f"[pad{i}][v{i}1]hstack=shortest=1[drive{i}]",
        f"[{3*i+2}:v]trim=end_frame={count},setsar=1,format=yuv420p[label{i}]",
        f"[label{i}][drive{i}]vstack=shortest=1[p{i}]",
        f"[{3*i+1}:a]atrim=start={start[1]}:duration={period},asetpts=PTS-STARTPTS,"
        f"afade=t=in:d=0.025,afade=t=out:st={period-.035}:d=0.03[a{i}]"])
cuts.append("[p0][a0][p1][a1]concat=n=2:v=1:a=1[v][a]")
movie=out/"macau-seng-vo.mp4"
poster=out/"macau-seng-vo.jpg"
assert not movie.exists() and not poster.exists()
cmd.extend(["-filter_complex",";".join(cuts),"-map","[v]","-map","[a]","-c:v","libx264",
            "-pix_fmt","yuv420p","-threads","5","-preset","medium","-crf","17","-maxrate","9600k",
            "-bufsize","13M","-g","45","-c:a","aac","-b:a","192k","-movflags","+faststart",movie])
run(*cmd)
render=inspect(movie,0,length)
assert abs(render["n"]-round(length*30))<=1 and movie.stat().st_size<22_000_000
assert abs(float(render["streams"][0]["duration"])-float(render["streams"][1]["duration"]))<.09
assert render["maximum_ms"]<34 and render["over50"]==0
with movie.open("rb") as f:
    head=f.read(65536)
    assert 0<head.index(b"moov")<512
t=report["parts"]["day"]["length"]*.55
run("ffmpeg","-v","error","-nostdin","-ss",t,"-i",movie,"-frames:v","1","-q:v","3",poster)
report.update(output=render,media={f.name:digest(f) for f in (movie,poster)})
(evidence/"film.json").write_text(json.dumps(report,indent=2)+"\n")
