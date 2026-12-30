"""Publish matched R23/R24 race views with a separately timed, uncut sunset lap."""
import hashlib
import json
import math
from pathlib import Path
import re
import shutil
from struct import unpack
import subprocess

from build_comparison import read, require
from package_lap import validate as validate_lap

ROOT = Path(__file__).resolve().parents[1]
# Practice links keep the actual query station even when viewed in reverse.
# The inset and film instead follow the forward racing line through the car.
STREETS = (
    ("waldo909", 909, "day", "華都酒店", "Waldo Hotel",
     "右邊金色招牌下方，留意深色玻璃同入口兩邊嘅柱列。",
     "Look right, below the gold sign, for dark glazing and columns framing the entrance."),
    ("police1124", 1124, "day", "世界貿易中心", "World Trade Center",
     "望左邊紅色高樓，入口退入兩排玻璃後面，門前有一排花盆。",
     "Look left for the inset glass entrance below the red tower and the row of planters by the drive."),
    ("police1204", 1204, "day", "司警局前地", "Judiciary Police",
     "右邊白車泊喺護欄後面。轉去地面視角，睇清楚車道同大堂相隔幾遠。",
     "Look right behind the barrier for parked vans. Switch to street level to see the drive up to the lobby."),
    ("policeBlue", 1204, "night", "司警局夜景", "Police forecourt at night",
     "同一個車位轉到夜晚，睇右邊街燈照到幾遠，簷底有幾深。",
     "At the same starting position after dark, compare the streetlights with the recessed entrance on the right."),
    ("policeBack", 4878, "reverse", "司警局反向", "Police forecourt in reverse",
     "反方向望返去，泊車位喺左邊。黃昏影片會沿正賽方向經過。",
     "Facing the other way, the parked vans are now on the left. The sunset lap follows the race direction."),
    ("twin", 1308, "day", "宋玉生廣場雙橋", "Alameda flyovers",
     "沿直路望前，睇兩道橋嘅高度同橋底落喺路面嘅影。",
     "Look down the straight at the height of each flyover and the shadows beneath them."),
    ("parkHo1387", 1387, "day", "何賢公園", "Ho Yin Garden",
     "右邊白色入口藏喺樹冠後面，再向前就見到橫跨路面嘅天橋。",
     "Look right for the white entrance behind the trees, then ahead at the bridge across the road."),
    ("nightLand", 1440, "rain", "置地雨夜", "Landmark in the rain",
     "沿右邊門廊燈光，望返落濕路面嘅倒影。",
     "Follow the portico lights on the right down to the wet road."),
    ("land1462", 1462, "day", "置地酒店", "Landmark Hotel",
     "右邊紅色招牌下面係入口，招牌上方嘅金色直條分隔兩翼。",
     "On the right, look below the red sign for the entrance and above it for the gold fins."),
    ("portico", 1555, "day", "星際酒店", "StarWorld Hotel",
     "左邊藍綠色玻璃沿轉角摺入去，棕櫚樹後面係門廊。",
     "On the left, blue-green glass wraps around the corner above the palm-lined entrance."),
    ("starPodMoon", 1558, "night", "星際夜景", "StarWorld at night",
     "留意左邊藍色燈幕同金字。切換地面視角可以睇埋樓頂。",
     "Find the blue screen and gold lettering on the left. Switch to street level to see the skyline too."),
    ("rotate", 1849, "day", "葡京彎", "Lisboa Bend",
     "沿紅白護欄望出去，葡京酒店嘅弧形外牆喺彎外。",
     "Follow the red and white barrier around to the curved hotel frontage on the outside of the turn."),
    ("wards", 2464, "day", "山頂醫院", "Hilltop hospital",
     "左邊嘅有蓋通道沿斜路轉彎，前面兩旁樹冠收窄。",
     "The covered walk on the left follows the bend as the trees draw in over the climb."),
    ("brow", 2681, "day", "松山路口", "Guia hillside",
     "東望洋酒店同黃色洋樓之間有條上山支路，賽道沿護欄向右轉。",
     "A side street climbs between Hotel Guia and the yellow villa. The circuit bends right."),
    ("one", 3155, "day", "松山山腰", "Guia mid-slope",
     "左邊住宅貼住斜路，右邊圍網後面係山坡。",
     "The apartments run close to the road. The hillside rises beyond the fence on the right."),
    ("terracesB", 3622, "day", "碧瑤閣", "Baguio Court",
     "左邊住宅循山勢排列，右邊越過護欄就望到水塘。",
     "The residential blocks follow the hillside on the left. The reservoir opens up on the right."),
    ("fork", 3814, "day", "海景花園", "Cacilhas descent",
     "沿左邊住宅落斜，望右邊水塘馬路嘅分岔同高低差。",
     "Follow the flats downhill and look across to the split levels of Reservoir Road on the right."),
    ("hoikok", 3886, "day", "濠江中學", "Hou Kong Middle School",
     "出彎見到校舍側翼，留意左邊粉紅牆身、走廊同白色窗框。",
     "The school comes into view on the left. Look for the pink walls, corridors and white window frames."),
    ("mosqueGate3984", 3984, "day", "清真寺入口", "Mosque entrance",
     "右邊樹下有一道綠門，對面係沿斜路排開嘅住宅。",
     "A green gate sits under the trees on the right, across the road from the apartments."),
    ("postOffice", 4416, "day", "螺絲山往髮夾彎", "Towards the Melco hairpin",
     "臨近髮夾彎，右邊樓宇貼近護欄，左邊變成擋土牆。",
     "Before the hairpin, the buildings close in on the right and a retaining wall runs along the left."),
)

# Ground photographs are paired by the actual rig, not the nearby car.
# Each link is a separate place to try in the game, never a free camera.
ELEVATIONS = (
    ("day-waldo", "waldo909", "華都立面", "Waldo frontage",
     "大堂入口退入金字招牌下面，右邊外牆有一列凸起嘅金屬飾面。",
     "Below the gold sign, compare the recessed entrance and the raised metal panels on the right."),
    ("day-wtc", "police1124", "世貿正門", "World Trade Center entrance",
     "由馬路對面沿住正門向上望，留意紅色主樓同玻璃窗嘅比例。",
     "Look up from across the street at the proportions of the red tower and its glazing."),
    ("day-pj", "police1204", "司警局正門", "Judiciary Police entrance",
     "由護欄望入去，先見到停車場，再過車道同簷下柱廊，最後先到大堂。",
     "Behind the barrier are parking bays, a driveway, a covered colonnade and then the lobby."),
    ("night-pj", "policeBlue", "司警局簷燈", "Police portico lights",
     "同一機位轉到夜晚，泊車位、簷燈同大堂玻璃分成三層。",
     "The same view by night separates the parked vans, ceiling lights and glass lobby."),
    ("day-dropoff", "police1204", "司警局簷下", "Inside the portico",
     "舊版同一個機位落喺外牆入面。新版由柱廊向前望，左邊見到停車場，右邊係大堂梯級。",
     "This camera was inside the old wall. In the new portico, parking is on the left and lobby steps on the right."),
    ("day-land", "land1462", "置地雙翼", "Landmark wings",
     "由街角仰望兩翼，留意垂直金色飾板同入口上面嘅玻璃。",
     "Look up from the corner at the upright gold panels and the glass above the entrance."),
    ("day-star", "portico", "星際塔樓", "StarWorld towers",
     "由低座向上望，銅色外牆之上有兩組錯開嘅玻璃塔樓。",
     "Above the copper-coloured podium, compare the staggered glass towers."),
    ("night-star", "starPodMoon", "星際燈幕", "StarWorld lighting",
     "沿街角藍色燈幕向上望，睇暖色橫帶去到邊一層收結。",
     "Follow the blue screen up from the corner to where the warm bands end."),
    ("day-lisboa", "rotate", "葡京外彎", "Hotel Lisboa",
     "沿護欄望向圓弧客房塔，留意窗框同底層簷篷。",
     "Look past the barrier at the rounded hotel tower, window surrounds and canopy."),
)


CHAPTERS_EN = ("Start", "Mandarin", "Lisboa", "Guia climb", "Hillside", "Hairpin", "Reservoir", "Finish")


def source(folder, name):
    path = folder/name
    require(path.is_file() and not path.is_symlink(), f"Missing or indirect input {name}")
    return path


def manifest_digest(rows):
    sums = "".join(f"{r['sha256']}  {r['path']}\n" for r in rows)
    return hashlib.sha256(sums.encode()).hexdigest()


def export(manifest):
    require(manifest["export_mode"] == "release"
            and manifest["dirty_tracked_files"] == manifest["untracked_input_files"] == 0
            and manifest_digest(manifest["files"]) == manifest["build_sha256"]
            and sum(row["bytes"] for row in manifest["files"]) == manifest["total_bytes"],
            "Use a clean release export with its complete file manifest")
    return manifest


def release_tag(build):
    # Pages also keeps the last runtime for tabs that were already open.
    tags = [r["path"][:-5] for r in build["files"] if r["path"].endswith(".wasm")]
    if "previous_runtime" in build:
        require(build["previous_runtime"] in tags, "Missing tab fallback")
        tags.remove(build["previous_runtime"])
    require(len(tags) == 1 and re.fullmatch(r"g_[a-f0-9]+_\d+", tags[0]), "Ambiguous game runtime")
    return tags[0]


def game_rows(build):
    """Recover the exact game-only Pages inventory from either form of R24."""
    rows = build["files"]
    if "game_sha256" not in build:
        clean = [r for r in rows if r["path"] not in ("vercel.json", ".nojekyll")]
        return [dict(path=".nojekyll", sha256=hashlib.sha256(b"").hexdigest(), bytes=0)] + clean
    tag = release_tag(build)
    static = {".nojekyll", "CREDITS.txt", "guia.json", "index.html", "touge_shell.css", "touge_shell.js"}
    base = [r for r in rows if r["path"] in static or r["path"].startswith((tag+".", "packs/"+tag+"/"))]
    # A retained runtime can have a different launch cover.
    for cover in rows:
        if re.fullmatch(r"showroom_[0-9a-f]{16}\.jpg", cover["path"]):
            items = sorted(base+[cover], key=lambda r: r["path"])
            if manifest_digest(items) == build["game_sha256"]:
                return items
    raise ValueError("Cannot verify the R24 game independently of the Pages archive")


def same_game(a, b):
    return all(a[k] == b[k] for k in ("commit", "built_utc", "godot", "preset")) and game_rows(a) == game_rows(b)


def recording(folder, game):
    run = read(source(folder, "telemetry.json"))
    chapters = read(source(folder, "chapters.json"))
    recorded = export(read(source(folder, "capture-build.json")))
    # A Pages build has a different site digest. Its current game files
    # must still be the ones in the newly captured raw release.
    require(run["sha"] == recorded["build_sha256"] and same_game(recorded, game),
            "Film recorded on another game")
    validate_lap(run, recorded, chapters)
    probe = read(source(folder, "media.json"))
    require(probe["source"]["over50"] == 0 and probe["source"]["p99"] <= 25,
            "Use the smooth source recording")
    clip = source(folder, "guia.mp4")
    size = clip.stat().st_size
    require(size == probe["guia.mp4"]["bytes"] and 0 < size < 100_000_000, "Web video size")
    with clip.open("rb") as stream:
        digest = hashlib.sha256()
        for chunk in iter(lambda: stream.read(1024*1024), b""):
            digest.update(chunk)
    sha = digest.hexdigest()
    require(sha == probe["guia.mp4"]["sha256"], "Film hash mismatch")
    info = json.loads(subprocess.check_output([
        "ffprobe", "-v", "error", "-show_entries",
        "stream=codec_name,width,height,channels,r_frame_rate,duration:format=duration", "-of", "json", clip]))
    video, audio = info["streams"]
    duration = float(info["format"]["duration"])
    require([video["codec_name"], video["width"], video["height"], video["r_frame_rate"]]
            == ["h264", 1920, 1080, "30/1"] and audio["codec_name"] == "aac" and audio["channels"] == 2
            and abs(float(video["duration"]) - float(audio["duration"])) <= .18
            and abs(duration - run["duration"]/1000) < .2, "Incorrect film format or length")
    minutes, rest = divmod(run["race"]["final_ms"], 60000)
    markers = [dict(at=row["at"], name=[row["title"], text]) for row, text in zip(chapters, CHAPTERS_EN)]
    return run["trace"], dict(chapters=markers, duration=duration, sha=sha, bytes=size,
                              lap=f"{minutes}:{rest/1000:06.3f}")


def rgba_hash(data):
    """Check decoded RGBA, including details under transparency."""
    return subprocess.check_output([
        "ffmpeg", "-v", "error", "-nostdin", "-threads", "1", "-i", "pipe:0",
        "-frames:v", "1", "-c:v", "rawvideo", "-pix_fmt", "rgba", "-f", "hash", "-hash", "sha256", "-"
    ], input=data)


def photo(site, folder, name, dimensions, digest=None):
    # cwebp 1.6.0. Neither the picture dimensions nor the pixels change.
    # Both mobile and desktop load the exact same lossless bitstream.
    data = source(folder, name).read_bytes()
    require(data.startswith(b"\x89PNG\r\n\x1a\n") and unpack(">II", data[16:24]) == dimensions,
            f"Wrong PNG size in {name}")
    if digest is not None:
        require(hashlib.sha256(data).hexdigest() == digest, f"Capture hash mismatch in {name}")
    encoded = subprocess.check_output([
        "cwebp", "-lossless", "-q", "67", "-m", "4", "-exact", "-metadata", "icc",
        "-quiet", "-o", "-", "--", "-"
    ], input=data)
    require(encoded[8:12] == b"WEBP" and rgba_hash(data) == rgba_hash(encoded),
            f"WebP changed the pixels in {name}")
    relative = "streets/" + hashlib.sha256(encoded).hexdigest()[:20] + ".webp"
    with (site/relative).open("xb") as file:
        file.write(encoded)
    return relative


def route():
    data = read(ROOT/"web/guia.json")
    # Inverse of the course's XZ rotation. North is up on the inset.
    c, s = data["rotation"]
    line = [(c*x+s*z, c*z-s*x) for x, y, z, *_ in data["samples"]]
    left = min(x for x, y in line)
    top = min(y for x, y in line)
    scale = 180/(max(x for x, y in line)-left)

    def project(point):
        x, _, z = point[:3]
        return [round(9+(c*x+s*z-left)*scale, 1), round(9+(c*z-s*x-top)*scale, 1)]

    points = [project(p) for p in data["samples"][::6]]
    return project, dict(height=math.ceil(9+max(p[1] for p in points)),
                         points=" ".join(f"{x},{y}" for x, y in points))


def view(site, folders, builds, trace, project, spec):
    key, station, mode, zh, en, note, english = spec
    hour = "night" if mode in ("rain", "night") else "day"
    weather = "rain" if mode == "rain" else "clear"
    reverse = mode == "reverse"
    query = f"?lang=zh&track=TRK-15&car=gt&s={station}&time={hour}&weather={weather}&ghost=0"
    if reverse:
        query += "&dir=rev"
    samples = []
    for folder, build, msaa in zip(folders, builds, (2, 4)):
        record = read(source(folder, key+".json"))
        a, b = record["a"], record["b"]
        require(not record["errors"] and record["sha"] == build["build_sha256"]
                and a["build"] == b["build"] == build["built_utc"]
                and record["query"] == query, f"Wrong build, query or errors in {key}")
        require(a["track"] == b["track"] == "TRK-15" and a["car"] == b["car"] == "gt"
                and a["canvas"] == b["canvas"] == [2532, 1170] and a["speed"] == b["speed"] == 0
                and a["pos"] == b["pos"] and a["q"] == b["q"] and a["q"]["render_scale"] == 1
                and a["transparency"] == b["transparency"] and a["gl"]["samples"] == b["gl"]["samples"],
                f"Unstable practice capture {key}")
        # Quality reports a Godot enum. The real sample count comes from
        # the full-size colour (RGB10_A2) and depth/stencil buffers.
        buffers = [r for r in a["gl"]["samples"] if [r["w"], r["h"]] == a["canvas"]]
        quality = a["q"].copy()
        require(quality.pop("msaa") == {2: 1, 4: 2}[msaa]
                and {r["format"] for r in buffers} == {32857, 35056}
                and all(r["request"] == r["actual"] == msaa for r in buffers),
                f"Unexpected WebGL multisampling at {key}")
        samples.append((record["engine"], a["pos"], quality, a["transparency"]))
    require(samples[0] == samples[1], f"Different camera, quality or engine at {key}")
    engine, position, *_ = samples[0]
    require(re.fullmatch(r"[0-9]+(?:\.[0-9]+)*", engine), "Invalid engine")
    # The forward lap includes a 62 m run-out beyond the timed line.
    metres = round(6097.0062-station) if reverse else station
    closest = min(trace, key=lambda row: math.dist(position, row["position"]))
    require(math.dist(position, closest["position"]) < 14
            and abs(closest["s"]*(6097.0062+62)-metres) < 15, f"No corresponding film location for {key}")
    photos = [photo(site, d, key+".png", (2532, 1170)) for d in folders]
    return dict(key=key, metres=metres, name=[zh, en], note=[note, english], query=query,
                at=round(closest["wall"]/1000-1.65, 3), point=project(position),
                photos=photos, engine=engine, hour=hour, reverse=reverse)


def elevation(site, folders, builds, views, spec):
    key, anchor, zh, en, note, english = spec
    nearby = next(view for view in views if view["key"] == anchor)
    hour = key.split("-")[0]
    rigs = []
    photos = []
    for folder, build in zip(folders, builds):
        shot = read(source(folder, key+".json"))
        require(shot["scene_commit"] == build["commit"] and shot["scene_dirty"] is False
                and re.fullmatch("[0-9a-f]{64}", shot["sha256"])
                and shot["track"] == "TRK-15" and shot["weather"] == "clear"
                and shot["hour"] == hour and shot["msaa"] == 4 and shot["scale"] == 1
                and shot["width"] == shot["height"] == 1280
                and shot["engine"].startswith(build["godot"].split(".stable")[0])
                and len(shot["eye"]) == len(shot["target"]) == 3
                and all(math.isfinite(x) for x in shot["eye"]+shot["target"])
                and 0 < shot["fov"] < 180, f"Invalid ground-level capture at {key}")
        rigs.append([shot[k] for k in ("eye", "target", "fov", "engine")])
        photos.append(photo(site, folder, key+".png", (1280, 1280), shot["sha256"]))
    require(rigs[0] == rigs[1], f"Different ground-level camera at {key}")
    return dict(key=key, anchor=anchor, name=[zh, en], note=[note, english], hour=hour,
                at=nearby["at"], point=nearby["point"], query=nearby["query"], metres=nearby["metres"],
                photos=photos, fov=rigs[0][2])


def package_streets(site: Path, before: Path, after: Path, film: Path):
    """Add the new gallery only. Previous film, studies and galleries stay intact."""
    require(shutil.which("cwebp"), "Put the libwebp cwebp encoder on PATH for the lossless gallery")
    for name in ("streets", "streets.html", "macau-streets.mp4", "macau-streets.jpg"):
        require(not (site/name).exists() and not (site/name).is_symlink(), f"Unexpected existing {name}")
    folders = (before, after)
    builds = [export(read(source(folder, "BUILD_MANIFEST.json"))) for folder in folders]
    old, game = builds
    staged = export(read(source(site, "BUILD_MANIFEST.json")))
    require(same_game(game, staged) and old["godot"] == game["godot"]
            and old["preset"] == game["preset"] and not same_game(old, game),
            "Wrong before, after or staged version")
    # Fail before running any encoders if one view is still outstanding.
    ground = (before.parent/"angles-baseline", after.parent/"look-final")
    for dirs, specs in ((folders, STREETS), (ground, ELEVATIONS)):
        for folder in dirs:
            for key, *_ in specs:
                source(folder, key+".json")
                source(folder, key+".png")
    trace, movie = recording(film, game)
    (site/"streets").mkdir()
    project, outline = route()
    views = [view(site, folders, builds, trace, project, item) for item in STREETS]
    require(len({item["engine"] for item in views}) == 1, "Mixed browser captures")
    angles = [elevation(site, ground, builds, views, item) for item in ELEVATIONS]
    require(sum(p.stat().st_size for p in (site/"streets").iterdir()) <= 160_000_000,
            "Street photos exceed their Pages budget")
    prefix = release_tag(game)
    payload = dict(views=views, angles=angles, movie=movie, route=outline,
                   builds=[m["build_sha256"][:12] for m in builds])
    template = (ROOT/"web/streets.template.html").read_text()
    require(template.count("__STREETS__") == 1, "Street data placeholder")
    data = json.dumps(payload, ensure_ascii=False, allow_nan=False, separators=(",", ":")).replace("<", r"\u003c")
    html = template.replace("__GAME__", prefix).replace("__SIZE__", f"{movie['bytes']/1e6:.1f}")
    # The poster is a frame of this drive at Lisboa, not a different race.
    clip = source(film, "guia.mp4")
    moment = next(v["at"] for v in views if v["key"] == "rotate") + 1.65
    subprocess.run(["ffmpeg", "-v", "error", "-nostdin", "-ss", str(moment), "-i", clip,
                    "-frames:v", "1", "-q:v", "2", site/"macau-streets.jpg"], check=True)
    shutil.copyfile(clip, site/"macau-streets.mp4")
    (site/"streets.html").write_text(html.replace("__STREETS__", data), encoding="utf-8")
