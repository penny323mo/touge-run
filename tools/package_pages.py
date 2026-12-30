#!/usr/bin/env python3
"""Prepare a Pages tree from a verified web build and matched street-circuit captures.

Only an explicit set of game shots, films and old galleries enter the site.
This command has no network access or publication step.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
import shutil
from struct import unpack
from tempfile import TemporaryDirectory
from urllib.parse import parse_qs

from build_comparison import read, require
from package_comparison import inventory
from package_lap import package_lap
from package_studies import package_studies
from package_sunset import media_info, verify

ROOT = Path(__file__).resolve().parents[1]
VIEWS = (
    ("turn", "葡京彎入口", "右手邊係弧形玻璃、商舖同柱廊。左手邊可以見到橙色遮篷下嘅鋼架同觀眾。"),
    ("apex", "葡京彎心", "沿住紅白路肩望返出彎方向，留意彎心積膠、外牆接縫同輪胎擦痕。"),
    ("start", "起終點", "起步格塗喺瀝青上面。左邊維修站投下嘅陰影、右側看台同路面共用同一個太陽方向。"),
    ("wet", "髮夾前落斜", "舊版右邊有樹枝穿過護欄。新版修短咗伸入路面嘅枝葉，距離牌會高過彎頂圍網。"),
    ("dusk", "葡京彎黃昏", "睇左側看台受光，右側幕牆映出嘅天色同車尾玻璃點樣變化。"),
    ("rain", "夜雨剎車區", "睇吓路燈照到嘅樹冠底部，車窗同濕地會反映街道兩邊嘅樓高。"),
    ("hairpin", "髮夾彎", "轉入狹窄街段，睇下兩邊樓影點樣遮住尾窗反光。"),
    ("rev", "反向入彎", "由另一面駛返去，招牌、門廊同玻璃沿住同一個轉角延伸。"),
)
MANDARIN_VIEWS = (
    ("sunset", "東方彎黃昏", "夕陽照到左邊雅辰嘅米色外牆，右邊係華都嘅轉角浮雕同石柱。前方紅色大樓係世貿中心。"),
    ("sweep", "酒店街口", "留意左右兩邊嘅建築輪廓。GT 尾窗保留雲層倒影，日光反射唔再蓋住成幅玻璃。"),
    ("arrival", "雅辰入口", "左邊圍網後面有石門牌、樹籬同車道。再望遠啲可以見到門廊同棕櫚。"),
    ("mandarin", "南方大廈", "右邊住宅裙樓嘅窗台同商舖簷篷沿街轉向，地下入口退入柱廊。"),
    ("bend", "入彎視線", "順住護欄望向右彎，世貿中心嘅紅色窗框喺左邊街角上方。"),
    ("teahouse", "華都夜景", "右邊轉角有兩面招牌。夜間窗格分開亮燈，外牆同樓板保持暗色。"),
    ("rain", "酒店夜雨", "留意車頭燈掠過兩邊低層時，柱廊、門框同店內燈光有咩分別。"),
    ("lookingBack", "反向出彎", "從反方向接近酒店街，住宅嘅低座轉角同簷篷會喺左邊出現。"),
)
CHAPTERS = {
    "guia": ("東望洋街道賽", "R21", "R22", VIEWS,
             ["grid", "corner", "melco", "night"], ["日間起步", "葡京彎", "雨中髮夾", "夜雨剎車"]),
    "mandarin": ("東方彎 · 友誼大馬路", "R22", "R23", MANDARIN_VIEWS,
                 ["avenue", "hotels", "sunset", "night"], ["日間直路", "駛過酒店", "日落入彎", "雨夜行車"]),
}
GUIA_MEDIA = re.compile(r"guia/([a-f0-9]{20})\.(?:png|mp4)")
OLD_PAGES = ("compare.html", "drive.html", "sunset.html", "pass.html")
ARCHIVE = re.compile(r"compare\.jpg|(?:views|sunset|passes)/[a-f0-9]{20}\.(?:jpg|mp4)")


def checked_path(folder, name):
    path = folder / name
    require(path.resolve() == folder.resolve()/name and path.is_file(), f"Invalid input {name}")
    return path


def promote(folder, name, stage):
    src = checked_path(folder, name)
    data = src.read_bytes()
    if src.suffix == ".png":
        require(data.startswith(b"\x89PNG\r\n\x1a\n") and unpack(">II", data[16:24]) == (2532, 1170),
                f"Not a full-resolution capture {name}")
    else:
        require(src.suffix == ".mp4" and data[4:8] == b"ftyp", "Invalid film")
    target = "guia/" + hashlib.sha256(data).hexdigest()[:20] + src.suffix
    require(not (stage/target).exists(), "Duplicate shot or film")
    (stage/target).write_bytes(data)
    return target


def comparison(stage, folders, builds, prefix, chapter):
    title, before, after, scenes, segments, captions = CHAPTERS[chapter]
    (stage/"guia").mkdir(exist_ok=True)
    views = []
    for key, name, note in scenes:
        pair = []
        for folder, build in zip(folders, builds):
            info = read(checked_path(folder, key+".json"))
            a, b = info["a"], info["b"]
            require(not info["errors"] and info["sha"] == build["build_sha256"] and
                    a["build"] == b["build"] == build["built_utc"], f"Wrong build or capture error in {key}")
            require(a["speed"] == b["speed"] == 0 and a["canvas"] == b["canvas"] == [2532, 1170]
                    and a["track"] == b["track"] == "TRK-15" and a["car"] == b["car"] == "gt"
                    and a["pos"] == b["pos"] and a["q"] == b["q"] and a["q"]["render_scale"] == 1,
                    f"Unstable or mismatched view {key}")
            pair.append((info["query"], info["engine"], a["q"], a["pos"], a["transparency"], a["gl"]["samples"]))
        require(pair[0] == pair[1], f"Different settings, camera or engine in {key}")
        query = pair[0][0]
        params = parse_qs(query.lstrip("?"))
        require(re.fullmatch(r"\?lang=zh&track=TRK-15&car=gt&s=\d+&time=(day|dusk|night)&weather=(rain|clear)&ghost=0(&dir=rev)?", query),
                f"Not a local practice link {key}")
        images = [promote(d, key+".png", stage) for d in folders]
        views.append(dict(key=key, name=name, note=note, images=images, query=query, metres=int(params["s"][0])))
    films = []
    for folder, build in zip(folders, builds):
        takes = read(checked_path(folder, "drive.mp4.json"))
        require([t["name"] for t in takes] == segments
                and all(t["sha"] == build["build_sha256"] and t["stats"]["build"] == build["built_utc"]
                        and t["stats"]["track"] == "TRK-15" and t["stats"]["kmh"] > 5 for t in takes),
                "Missing or wrong film")
        codec, duration = media_info(checked_path(folder, "drive.mp4"))
        require(codec == "h264" and 37.9 <= duration <= 38.5, "Incomplete drive or unsupported codec")
        films.append(([(t["query"], t["stats"]["quality"]) for t in takes],
                      promote(folder, "drive.mp4", stage), duration))
    require(films[0][0] == films[1][0] and abs(films[0][2]-films[1][2]) <= .08, "Unmatched films")
    require(re.fullmatch(r"[0-9]+(?:[.][0-9]+)*", pair[0][1]), "Invalid browser version")
    meta = dict(views=views, films=[film[1] for film in films], engine=pair[0][1],
                builds=[m["build_sha256"][:12] for m in builds])
    template = ROOT/"web/guia.template.html"
    html = template.read_text().replace("__GAME__",prefix).replace("__VIEWS__",json.dumps(meta,ensure_ascii=False))
    html = html.replace("__FROM__",before).replace("__TO__",after).replace("__TITLE__",title)
    html = html.replace("__CHAPTERS__", "".join("<button>"+c+"</button>" for c in captions))
    link = ""
    if chapter == "mandarin":
        link = chapter_link("guia", "葡京彎、髮夾彎同起步區 · R21 → R22")
    (stage/(chapter+".html")).write_text(html.replace("__MORE__",link))


def chapter_link(page, title):
    return ('<p class="muted">試跑會進入最新遊戲版本。　<a href="'+page+'.html">'+title+'　↗</a></p>')


def retain_guia(previous, manifest):
    # Keep the earlier player's gallery available even after retiring the
    # older game binary. Only hash-named originals referenced by it qualify.
    archive = (previous/"guia.html").read_text()
    names = set(re.findall(r'guia/[a-f0-9]{20}\.(?:png|mp4)', archive))
    rows = [r for r in manifest["files"] if r["path"] in names]
    require(len(rows) == len(names) == 18 and sum(n.endswith(".mp4") for n in names) == 2,
            "Previous Guia gallery incomplete")
    for row in rows:
        match = GUIA_MEDIA.fullmatch(row["path"])
        require(match and row["sha256"].startswith(match[1]), "Previous gallery hash mismatch")
    return rows


def active_runtime(previous, manifest):
    # Cached index.html and open tabs can still request the previous game.
    # Keep just the version named by that index, never its own fallback.
    entry = (previous/"index.html").read_text()
    tags = re.findall(r'"executable":"(g_[0-9a-f]+_\d+)"', entry)
    require(len(tags) == 1, "Unknown previous web entry")
    tag = tags[0]
    engine = {tag+"."+suffix for suffix in (
        "js", "wasm", "pck", "png", "icon.png", "apple-touch-icon.png",
        "audio.position.worklet.js", "audio.worklet.js")}
    folder = f"packs/{tag}/"
    index = read(previous/folder/"packs.json")
    require(index and all(re.fullmatch(r"[a-z0-9_]+", name) for name in index), "Invalid pack inventory")
    # The inline launch CSS may outlive a change to the showroom image.
    covers = set(re.findall(r"showroom_[0-9a-f]{16}\.jpg", entry))
    require(len(covers) == 1, "Unknown previous launch image")
    paths = engine | covers | {folder+"packs.json"} | {folder+name+".pck" for name in index}
    rows = [row for row in manifest["files"] if row["path"] in paths]
    require(len(rows) == len(paths), "Missing files for an open game")
    return tag, rows


def assemble(args):
    require(bool(args.lap) == (args.chapter == "mandarin"),
            "The Mandarin release must retain the public lap page and film using --lap")
    old, game = verify(args.previous), verify(args.game)
    require(old["godot"] == game["godot"] and old["preset"] == game["preset"], "Different web engines")
    require(game["export_mode"] == "release", "A release export is required")
    require(not args.out.exists() and not args.out.is_symlink(), "Use a fresh output path")
    prefix = next(args.game.glob("g_*.wasm")).stem
    require(re.fullmatch(r"g_[a-f0-9]+_\d+", prefix), "Invalid game prefix")
    with TemporaryDirectory(dir=args.out.parent) as tmp:
        stage = Path(tmp)/"pages"
        shutil.copytree(args.game, stage)
        (stage/"vercel.json").unlink()
        (stage/".nojekyll").touch()
        _, _, game_sha = inventory(stage)
        media = [x for x in old["files"] if ARCHIVE.fullmatch(x["path"])]
        require(len(media) == 77, "Historical gallery inventory changed")
        pages = OLD_PAGES
        if args.chapter == "mandarin":
            media += retain_guia(args.previous, old)
            pages += ("guia.html",)
        fallback, retained = active_runtime(args.previous, old)
        require(fallback != prefix, "Previous and new web tags coincide")
        for item in media + retained:
            path = item["path"]
            (stage/path).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(args.previous/path, stage/path)
        for name in pages:
            text = (args.previous/name).read_text()
            html, count = re.subn(r"g_[a-f0-9]+_\d+(?=\.(?:apple-touch-icon|icon)\.png)",prefix,text)
            require(count == (2 if name in (*OLD_PAGES[:2], "guia.html") else 1), f"Icon change in {name}")
            if name == "guia.html":
                require(html.count("<footer>") == 1, "Previous Guia footer changed")
                html = html.replace("<footer>",chapter_link("mandarin", "東方彎同酒店街 · R22 → R23")+"<footer>")
            (stage/name).write_text(html)
        comparison(stage, [args.before,args.after], [old,game], prefix, args.chapter)
        if args.lap:
            package_lap(args.lap, stage, game, studies=bool(args.studies))
        if args.studies:
            require(args.lap, "Research pages require the lap and poster")
            package_studies(args.studies, stage)
        files, sums, digest = inventory(stage)
        require(all(f in files for f in media + retained + game["files"] if f["path"] != "vercel.json"), "Game or gallery mismatch")
        manifest = dict(game,files=files,build_sha256=digest,game_sha256=game_sha,
                        archive_sha256=old["archive_sha256"],historical_gallery_sha256=old["build_sha256"],
                        previous_runtime=fallback,
                        total_bytes=sum(f["bytes"] for f in files))
        (stage/"BUILD_MANIFEST.json").write_text(json.dumps(manifest,indent=2)+"\n")
        (stage/"SHA256SUMS").write_bytes(sums)
        require(verify(stage) == manifest, "Staged files changed")
        stage.rename(args.out)
        print("PAGES_OK",digest,len(files),manifest["total_bytes"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--studies", type=Path, help="Verified Lands Department map tiles for research pages")
    parser.add_argument("--lap", type=Path, help="Verified full drive and matching telemetry")
    parser.add_argument("--chapter", choices=CHAPTERS, default="guia")
    for folder in ["previous", "game", "before", "after", "out"]:
        parser.add_argument("--"+folder,type=Path,required=True)
    assemble(parser.parse_args())
