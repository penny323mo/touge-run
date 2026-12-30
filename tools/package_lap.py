"""Publish one uninterrupted drive. Keep bulk master files and raw telemetry off Pages."""
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

from build_comparison import read, require

ROOT = Path(__file__).resolve().parents[1]
STATIONS = [0, 850, 1640, 2390, 3420, 4430, 5570, 6010]
LABELS = ["起步", "東方彎", "葡京彎", "松山上坡", "山腰連彎", "髮夾彎", "水塘", "衝線"]


def validate(run, game, chapters):
    race, trace = run["race"], run["trace"]
    require(run["build"] == game["built_utc"] and run["track"] == "TRK-15" and run["car"] == "gt"
            and run["weather"]["time"] == "dusk" and not run["weather"]["rain"]
            and run["query"] == "?lang=zh&track=TRK-15&car=gt&time=dusk&weather=clear&auto=1&ghost=0&quality=high"
            and not run["failed"] and not run["errors"] and run["audio"] == "running", "Wrong recording")
    require(race["phase"] == "FINISHED" and not race["valid"] and race["progress"] == 1
            and race["penalty_ms"] == 0 and sum(race["sectors"]["times"]) == race["final_ms"]
            and trace[0]["phase"] == "COUNTDOWN" and trace[0]["count"] == 3
            and trace[-1]["phase"] == "FINISHED" and trace[-1]["ms"] == race["final_ms"]
            and {row["count"] for row in trace} == {3, 2, 1, 0}
            and all(not r["hits"] and r["resets"] == trace[0]["resets"] for r in trace),
            "Countdown, contacts, recovery or lap incomplete")
    require(all(0 < b["wall"] - a["wall"] < 550 and a["progress"] <= b["progress"]
                and 0 <= b["ms"] - a["ms"] < 550 for a, b in zip(trace, trace[1:]))
            and 6500 <= run["duration"] - race["final_ms"] <= 8500, "Discontinuous drive")
    require(len(chapters) == len(STATIONS), "Incomplete chapters")
    for row, metres, name in zip(chapters, STATIONS, LABELS):
        ref = next(r for r in trace if r["s"] * (6097.0062 + 62) >= metres)
        expected = {"title": name, "at": ref["wall"]/1000 if metres else 0, "near": metres,
                    "kmh": ref["speed"], "lap": ref["ms"]}
        require(row == expected, "Chapter drift")


def package_lap(folder, stage, game, *, studies=False):
    def source(name):
        file = folder/name
        require(file.is_file() and file.resolve() == folder.resolve()/name, "Invalid film input")
        return file

    run = read(source("telemetry.json"))
    chapters = read(source("chapters.json"))
    # The downloadable film stays available when a later revision of
    # the game ships. Attribute it to the exact export it was captured on.
    recorded = read(source("capture-build.json"))
    require(recorded["build_sha256"] == run["sha"] and recorded["export_mode"] == "release"
            and recorded["dirty_tracked_files"] == recorded["untracked_input_files"] == 0
            and recorded["godot"] == game["godot"]
            and len(run["sha"]) == 64, "Wrong recording build")
    validate(run, recorded, chapters)
    probe = read(source("media.json"))
    require(probe["source"]["over50"] == 0 and probe["source"]["p99"] <= 25,
            "Use the smooth source recording")
    clip = source("guia.mp4")
    info = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_entries",
        "stream=codec_name,width,height,channels,r_frame_rate,duration:format=duration",
        "-of", "json", clip]))
    video, audio = info["streams"]
    require([video["codec_name"], video["width"], video["height"], video["r_frame_rate"]] ==
            ["h264", 1920, 1080, "30/1"] and audio["codec_name"] == "aac" and audio["channels"] == 2
            and abs(float(video["duration"]) - float(audio["duration"])) <= .18
            and abs(float(info["format"]["duration"]) - run["duration"]/1000) < .2,
            "Incorrect picture, audio, or playback time")
    size = clip.stat().st_size
    sha = hashlib.sha256(clip.read_bytes()).hexdigest()
    require(sha == probe["guia.mp4"]["sha256"] and size < 100_000_000, "Wrong web film")
    shutil.copyfile(clip, stage/"macau-gt.mp4")
    subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-ss", str(chapters[1]["at"]+2),
                    "-i", clip, "-frames:v", "1", "-q:v", "2", stage/"macau-gt.jpg"], check=True)
    mins, rest = divmod(run["race"]["final_ms"], 60000)
    doc = (ROOT/"web/lap.template.html").read_text().replace("__SIZE__", f"{size/1e6:.1f}")
    doc = doc.replace("__HASH__", sha[:12]).replace("__TIME__", f"{mins}:{rest/1000:06.3f}")
    doc = doc.replace("__CHAPTERS__", json.dumps(chapters, ensure_ascii=False))
    nav = '<a href="mandarin.html">東方彎改動前後　↗</a>'
    if studies:
        nav += '<a href="hong-kong.html">香港實景選線　↗</a><a href="garage.html">車庫實測　↗</a>'
    doc = doc.replace("__NAV__", nav)
    (stage/"lap.html").write_text(doc)
    gallery = stage/"mandarin.html"
    text = gallery.read_text()
    require(text.count('<section id="watch">') == 1, "Missing film section")
    gallery.write_text(text.replace('<section id="watch">', '<div class="row"><a href="lap.html">'
                                     '晴天黃昏完整一圈 · 連原聲下載　↗</a></div><section id="watch">'))
