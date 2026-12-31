"""R28 only. Migrate the audited, video-bearing Pages tree to still galleries.

Use --tools PATH to point at the repository's tools when staged elsewhere.
Rotating a subsequent game only requires still_gallery.verify_gallery.
"""
import argparse
import json
from pathlib import Path
import re
import shutil
import sys
from tempfile import TemporaryDirectory


SOURCE = "276b93a53bef43cccce9b8bb394172876e614ca041726ec5bc40a633a59324c2"
OLD_ICON = re.compile(r"g_[a-f0-9]+_\d+\.(?:apple-touch-)?icon\.png")


def cut(html, start, end, insert=""):
    """Consume a marked block up to, but excluding, its next fixed boundary."""
    i = html.index(start)
    return html[:i] + insert + html[html.index(end, i+len(start)):]


def data(html, prefix, key):
    i = html.index(prefix) + len(prefix)
    record, end = json.JSONDecoder().raw_decode(html, i)
    for entry in record if isinstance(record, list) else [record]:
        for field in key.split():
            del entry[field]
    return html[:i] + json.dumps(record, ensure_ascii=False, separators=(",", ":")) + html[end:]


def drive(t):
    t = data(t, "const source = ", "src bytes seconds")
    t = cut(t, '<video id="clip"', '</div>', '<img id="clip" width="844" height="784" alt="">\n   ')
    t = cut(t, '<button id="restart"', '</div>')
    t = cut(t, '<p class="note">', '</section>', '<p class="note">選擇車款，再到車房查看現行版本。</p>\n  ')
    t = cut(t, 'let pending = null', 'const pickIndex')
    t = cut(t, 'if (v.hasAttribute', '\n')
    t = cut(t, 'if (!v.hasAttribute', ' if (location.protocol',
            "v.alt = car.title+' · 上格改動前，下格升級後'\n v.src = car.poster\n")
    t = cut(t, 'function failed()', '</script>', """window.addEventListener('hashchange', () => show(pickIndex()))
show(pickIndex())
""")
    return (t.replace("video {", ".screen img {").replace("七車行駛實錄", "七車對照")
            .replace("R10 行駛實錄", "R10 七車對照")
            .replace("下格　升級後連原聲", "下格　升級後").replace("揀車睇行駛片段", "揀車睇相")
            .replace("揀車及播放", "揀車").replace("'片段 '", "'車款 '"))


def lap(t):
    def start(hour, weather="clear", near=0):
        return ("./?lang=zh&amp;track=TRK-15&amp;car=gt&amp;time=" + hour +
                "&amp;weather=" + weather + (f"&amp;s={near}&amp;ghost=0" if near else ""))

    chapters = json.JSONDecoder().raw_decode(t.partition("chapters=")[2])[0]
    links = "".join(f'<a href="{start("dusk",near=c["near"])}"><small>{c["near"]} m</small>{c["title"]}</a>\n'
                    for c in chapters)
    t = cut(t, '<a class="get"', '</main>', f'''<a class="get" href="{start("day")}">晴天全圈　↗</a></header>
<div class="intro"><div><span class="k">MACAU　/　GUIA CIRCUIT　　6.097 KM</span><h1>東望洋・賽道選段</h1></div>
<div class="weather"><a href="{start("dusk")}">黃昏全圈　↗</a><a href="{start("night", "rain")}">夜雨全圈　↗</a></div></div>
<img width="1920" height="1080" src="macau-gt.jpg" alt="R23 東望洋黃昏實拍">
<nav aria-label="黃昏練習起點">{links}</nav>
<p>圖為 R23 遊戲實拍。由起步格可跑完整一圈，其餘起點只供黃昏分段練習，唔計入紀錄。</p>
<footer><a href="streets.html">街景對照　↗</a><a href="mandarin.html">東方彎改動前後　↗</a><a href="hong-kong.html">香港實景選線　↗</a><a href="garage.html">車庫實測　↗</a></footer>
''')
    t = cut(t, "<script>", "</html>")
    t = cut(t, "button{", "p,footer", """.weather{display:flex;gap:16px}
nav a,.weather a{padding:9px 4px;border-top:2px solid #46474a;min-height:44px}
nav small{display:block}nav a:hover,.weather a:hover{border-color:#ffbc4f;color:#ffbc4f}
""")
    return (t.replace("晴天黃昏一圈", "賽道選段").replace("video", "img").replace("img{width:100%", "img{height:auto;width:100%")
            .replace("button{", "nav a{").replace(",button:focus-visible", "")
            .replace("</style>", "@media(max-width:355px){nav{grid-template-columns:repeat(3,1fr)}}\n</style>"))


def bend(t):
    t = data(t, "const {views,films,engine,builds} = ", "films")
    t = cut(t, '<section id="watch">', '<p class="muted">試跑會進入')
    t = cut(t, "document.querySelectorAll('[data-film]')", "byId('build').textContent")
    return (t.replace("views,films,", "views,").replace(", video = document.querySelector('video')", "")
            .replace(", movie = 1, position = 0, resume = false", "")
            .replace("    video.poster = data.images[movie]\n", "")
            .replace("晴天黃昏完整一圈 · 連原聲下載", "揀天氣跑全圈或分段練習"))


def lighting(t, reflection):
    t = (t.replace("macau-streets.mp4", "lap.html").replace("R24 黃昏全圈影片", "全圈及分段練習")
         .replace("R24 sunset lap · MP4", "Full laps and practice"))
    if reflection:
        t = data(t, '<script type="application/json" id="data">', "movie")
        t = cut(t, '<a id="watch"', '</div>')
        t = cut(t, '<section id="movie"', '<footer')
        t = cut(t, 'if(movie){', 'function setValue', """$('views').hidden=false
$('full').onclick=()=>setLens(false)
$('crop').onclick=()=>setLens(true)
""")
        t = cut(t, "  if(movie){", "  select.replaceChildren", """  $('full').textContent=t('全畫面','Full view')
  $('crop').textContent=t('車身特寫','Car detail')
  $('archive').href='light.html?lang='+t('zh','en')
  $('archive').textContent=t('R25 門廊光影','R25 street lighting')
""")
        t = t.replace('builds,movie}', 'builds}').replace('let zoom=!!movie', 'let zoom=true')
    return t


def streets(t):
    t = data(t, '<script id="street-data" type="application/json">', 'movie')
    t = cut(t, '<a id="watchTop"', '\n  </div>', '<a class="get" href="lap.html" data-en="Choose a lap ↗">揀天氣試跑 ↗</a>')
    t = cut(t, '<button id="jump"', '\n')
    t = cut(t, '<div class="playhead">', '<div id="links">')
    t = cut(t, 'const video=', 'statusBox=', 'const ')
    t = cut(t, 'const clock=', '\n')
    t = cut(t, "byId('lap').textContent", "byId('builds').textContent")
    t = cut(t, "+'　MP4 '", "\n")
    t = cut(t, "  const stamp=byId('jump')", "  pin.setAttribute")
    t = cut(t, '  phrase(video,', "  byId('drive').href")
    t = cut(t, '  nav.replaceChildren(...movie.', '  divider(Number')
    t = cut(t, 'function seek()', "byId('locale').onclick")
    return (t.replace("views,angles,movie,", "views,angles,").replace(", pending=null", "")
            .replace("Previous full lap ↗", "Full laps and practice ↗").replace("上版全圈影片 ↗", "全圈及分段練習 ↗"))


def sunset(t):
    t = data(t, "const data = ", "film")
    t = cut(t, '<button id="toggle"', '\n')
    t = cut(t, '<video id="movie"', '\n')
    t = cut(t, '<a id="motion"', '\n')
    t = cut(t, 'function showVideo(on)', 'function imageReady')
    t = cut(t, "el('toggle').onclick=", '\n')
    t = cut(t, 'video.onerror=', '\n')
    return (t.replace(" showVideo(false)\n", "").replace(", video = el('movie')", "")
            .replace(", playing = false", "").replace("聽 R12 車流聲畫對照", "睇 R12 車流對照")
            .replace("七車行駛實錄", "七車試駕相片").replace("R10 實錄", "R10 實拍")
            .replace('class="start" id="race"', 'class="start" style="margin-left:auto" id="race"'))


def traffic(t):
    t = data(t, "const scenes=", "movie")
    t = cut(t, '<video id="film"', '\n')
    t = cut(t, '<button id="play"', '\n  </div>')
    t = cut(t, '<p id="error"', '\n')
    t = cut(t, '<div class="audio">', '<div id="time">')
    t = cut(t, '<a href="./" id="download"', '</div>')
    t = cut(t, 'function photo(side)', 'function select(row)')
    t = cut(t, "  if(video.hasAttribute('src'))", "  picks.forEach")
    t = cut(t, 'function failure()', "el('retry').onclick")
    t = cut(t, 'play.onclick=start', 'function fromHash()')
    return (t.replace("const video=el('film'), play=el('play'), pair=", "const pair=")
            .replace(", ticket=0", "").replace("&&video.hidden", "").replace("if(video.hidden)showStill()", "showStill()")
            .replace("  el('error').hidden=true\n", "").replace("  photo(1)", "  mark(1)")
            .replace("  el('download').href=row.movie\n", "").replace("()=>choose(", "()=>mark(")
            .replace("車流實錄 · 聲畫對照", "車流對照").replace("車流實錄", "車流對照")
            .replace("聽住左邊嘅胎聲，過晒車身先會聽到一下短促嘅洩氣聲。", "")
            .replace("右邊嘅車同你並排嗰刻，聽胎聲由近變遠。", "留意右邊並排嘅車。")
            .replace("四段都用紅色 CONCEPT GT 自動行駛，關掉音樂錄低原有聲效。", "四組實拍都用紅色 CONCEPT GT。")
            .replace("歷代實錄", "歷代對照").replace("選擇路段及播放實錄", "選擇路段"))


def migrate(page, t):
    t = re.sub(r"g_[a-f0-9]+_\d+(?=\.(?:apple-touch-)?icon\.png)", "gallery", t)
    t = (t.replace("全圈影片用內置自動車手", "原版全圈測試用內置自動車手")
         .replace("黃昏影片會沿正賽方向經過。", "").replace(" The sunset lap follows the race direction.", "")
         .replace("澳門全圈影片", "澳門全圈及分段練習").replace("<b>▶</b> 睇東望洋全圈", "跑東望洋全圈 ↗")
         .replace("R10 實錄 · 睇新版", "R10 實拍 · 睇新版").replace("▶ 行駛實錄", "七車對照 ↗"))
    handlers = {"drive": drive, "lap": lap, "guia": bend, "mandarin": bend, "sunset": sunset,
                "pass": traffic, "streets": streets, "reflections": lambda s: lighting(s, True),
                "light": lambda s: lighting(s, False)}
    return handlers.get(Path(page).stem, lambda html: html)(t)


def assemble(src, out):
    from build_comparison import require
    from package_pages import inventory, verify, active_runtime
    from package_streets import export, manifest_digest, release_tag, game_rows
    from still_gallery import PAGES, ICONS, gallery_rows, verify_gallery
    require(not out.exists() and not out.is_symlink() and src.resolve() not in out.resolve().parents,
            "Use a fresh destination outside the input")
    original = export(verify(src))
    require(original["build_sha256"] == SOURCE, "Use the audited R28 Pages candidate")
    tag, current = active_runtime(src, original)
    fallback = original["previous_runtime"]
    require(tag == release_tag(original), "Wrong active release")
    base = game_rows(original)
    require(all(r in base for r in current), "Incomplete current release")
    movies = [r for r in original["files"] if r["path"].endswith(".mp4")]
    require(len(movies) == 14 and sum(r["bytes"] for r in movies) == 366763730, "Unexpected movies")
    out.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(dir=out.parent) as temp:
        stage = Path(temp) / "site"
        stage.mkdir()
        keep = []
        for row in original["files"]:
            name = row["path"]
            if row in movies:
                continue
            if OLD_ICON.fullmatch(name) and not name.startswith((tag+".", fallback+".")):
                continue
            target = stage / name
            if name in PAGES:
                target.write_text(migrate(name, (src/name).read_text()))
            else:
                target.parent.mkdir(exist_ok=True, parents=True)
                shutil.copyfile(src/name, target)
                keep.append(row)
        for name in ICONS:
            shutil.copyfile(src/name.replace("gallery", tag), stage/name)
        files, sums, digest = inventory(stage)
        by_name = {r["path"]: r for r in files}
        require(all(by_name.get(r["path"]) == r for r in keep), "Original still or game files differ")
        gallery = gallery_rows(files)
        archive = manifest_digest(gallery)
        manifest = {k: v for k, v in original.items() if k not in {
            "historical_gallery_sha256", "r24_gallery", "r25_light", "r26_glass"}}
        manifest.update(files=files, total_bytes=sum(r["bytes"] for r in files), build_sha256=digest,
                        archive_sha256=archive, r28_gallery=dict(count=len(gallery), archive_sha256=archive))
        (stage/"BUILD_MANIFEST.json").write_text(json.dumps(manifest, indent=2)+"\n")
        (stage/"SHA256SUMS").write_bytes(sums)
        require(export(verify(stage)) == manifest and game_rows(manifest) == base
                and active_runtime(stage, manifest) == (tag, current), "Invalid output")
        require(verify_gallery(stage, manifest) == gallery and len(files) == 427, "Unexpected release inventory")
        require(all(r in gallery or r in base or r["path"].startswith((fallback+".", "packs/"+fallback+"/"))
                    for r in files), "Unrecognised file or runtime")
        size = sum(f.stat().st_size for f in stage.rglob("*") if f.is_file())
        require(size < 635000000, "Unexpected site size")
        stage.rename(out)
        print(json.dumps(dict(files=len(files), site_bytes=size, game=tag, fallback=fallback, build_sha256=digest,
                              archive_sha256=archive, gallery_count=len(gallery)), indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("previous", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("--tools", type=Path, default=Path(__file__).resolve().parents[5]/"tools")
    args = parser.parse_args()
    sys.path.insert(0, str(args.tools))
    assemble(args.previous, args.out)
