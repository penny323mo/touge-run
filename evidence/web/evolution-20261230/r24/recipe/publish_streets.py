#!/usr/bin/env python3
"""Build a fresh local Pages tree. This recipe never contacts GitHub.

Run in a new external scratch directory with cwebp 1.6, ffmpeg and ffprobe
on PATH. First attach the evidence to the existing R24 Pages snapshot.

  publish_streets.py --previous R24_SITE --out WITH_STREETS

For a later clean game export, carry the complete published galleries,
their icon URLs and the runtime used by open tabs into the next tree.

  publish_streets.py --previous WITH_STREETS --game RAW_EXPORT --out NEXT

The second command needs neither a codec nor the original captures.
"""
import argparse
import json
from pathlib import Path
import re
import shutil
import sys
from tempfile import TemporaryDirectory

RECIPE = Path(__file__).resolve()
EVIDENCE = RECIPE.parents[1]
sys.path.insert(0, str(RECIPE.parents[5]/"tools"))
from build_comparison import require
from package_pages import active_runtime, inventory, verify
from package_streets import ELEVATIONS, STREETS, export, manifest_digest, package_streets, release_tag


def archive(site, rows):
    """Preserve linked resources even if their runtime has been retired."""
    historical = {"compare.jpg", "macau-gt.mp4", "macau-gt.jpg", "macau-streets.mp4", "macau-streets.jpg"}
    pages = {"compare", "drive", "garage", "guia", "hong-kong", "lap", "mandarin", "pass", "streets", "sunset"}
    for page in pages:
        name = page+".html"
        historical.add(name)
        historical.update(re.findall(r"g_[a-f0-9]+_\d+\.(?:apple-touch-)?icon\.png", (site/name).read_text()))
    # These direct links predate the interactive gallery.
    historical.update("guia-"+k+".png" for k in (
        "night-star", "day-star", "day-pj", "night-pj", "day-dropoff", "day-pj-wide", "night-ground", "day-court"))
    require(historical <= {row["path"] for row in rows}, "Missing archive, preview or icon")
    return [r for r in rows if r["path"] in historical or
            r["path"].startswith(("guia/", "hk/", "sunset/", "passes/", "views/", "streets/"))]


def check_new_media(site, old, rows):
    names = {r["path"] for r in rows} - {r["path"] for r in old["files"]}
    photos = {r["path"] for r in rows if re.fullmatch(r"streets/[0-9a-f]{20}\.webp", r["path"])
              and r["path"] == "streets/"+r["sha256"][:20]+".webp"}
    expected = 2*(len(STREETS)+len(ELEVATIONS))
    require(len(photos) == expected and names == photos | {"streets.html", "macau-streets.jpg", "macau-streets.mp4"},
            "Missing or unexpected additions")
    require(photos == set(re.findall(r"streets/[0-9a-f]{20}\.webp", (site/"streets.html").read_text())),
            "Gallery image references do not match the published files")


def promote(previous, old, game_dir, stage):
    game = export(verify(game_dir))
    require("game_sha256" not in game and "previous_runtime" not in game, "Expected a raw game export")
    previous_tag, fallback = active_runtime(previous, old)
    require(previous_tag != release_tag(game), "Runtime tags must rotate when promoting a new build")
    assets = archive(previous, old["files"])
    require(manifest_digest(assets) == old["r24_gallery"]["archive_sha256"], "The evidence archive has changed")
    shutil.copytree(game_dir, stage)
    (stage/"vercel.json").unlink()
    (stage/".nojekyll").touch()
    _, _, core = inventory(stage)
    # The active icons can also be referenced by historical pages.
    for path, row in {r["path"]: r for r in assets+fallback}.items():
        target = stage/path
        # An unchanged launch image can have the same content address.
        if target.exists():
            require(row in game["files"], f"Release path collision at {path}")
            continue
        target.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(previous/path, target)
    keep = assets + fallback + [r for r in game["files"] if r["path"] != "vercel.json"]
    return dict(game, game_sha256=core, previous_runtime=previous_tag, archive_sha256=old["archive_sha256"],
                r24_gallery=old["r24_gallery"]), keep


def assemble(args):
    require(not args.out.exists() and not args.out.is_symlink(), "Choose a fresh destination")
    for src in (args.previous, args.game, args.before, args.after, args.film):
        if src:
            require(src.resolve() not in args.out.resolve().parents, "Keep output outside all inputs")
    old = export(verify(args.previous))
    require("game_sha256" in old and (args.previous/".nojekyll").is_file(), "Expected a Pages snapshot")
    attached = "r24_gallery" in old
    require(attached == bool(args.game),
            "Attach once without --game. For subsequent builds pass the assembled gallery and --game")
    args.out.parent.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory(prefix="streets-", dir=args.out.parent) as scratch:
        stage = Path(scratch)/"site"
        if attached:
            current, keep = promote(args.previous, old, args.game, stage)
        else:
            current, keep = old.copy(), old["files"]
            shutil.copytree(args.previous, stage)
            package_streets(stage, args.before, args.after, args.film)
        rows, sums, digest = inventory(stage)
        by_name = {r["path"]: r for r in rows}
        require(all(by_name.get(r["path"]) == r for r in keep), "Game, archive or fallback bytes changed")
        preserved = manifest_digest(archive(stage, rows))
        if attached:
            require(preserved == old["r24_gallery"]["archive_sha256"], "Historical gallery changed")
        else:
            check_new_media(stage, old, rows)
            current["r24_gallery"] = dict(commit=old["commit"], game_sha256=old["game_sha256"],
                                           archive_sha256=preserved)
        total = sum(row["bytes"] for row in rows)
        current.update(files=rows, build_sha256=digest, historical_gallery_sha256=old["build_sha256"], total_bytes=total)
        (stage/"SHA256SUMS").write_bytes(sums)
        manifest = stage/"BUILD_MANIFEST.json"
        manifest.write_text(json.dumps(current, indent=2)+"\n")
        require(total + len(sums) + manifest.stat().st_size < 1_000_000_000, "Site exceeds its Pages budget")
        require(verify(stage) == current and active_runtime(stage, current)[0] == release_tag(current),
                "Staged Pages or runtime verification failed")
        stage.rename(args.out)
        print("PAGES_OK", digest, len(rows), total, "R24", current["r24_gallery"]["commit"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--previous", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--game", type=Path, help="Only after attaching the gallery")
    parser.add_argument("--before", type=Path, default=EVIDENCE/"before")
    parser.add_argument("--after", type=Path, default=EVIDENCE/"final")
    parser.add_argument("--film", type=Path, default=EVIDENCE/"film")
    assemble(parser.parse_args())
