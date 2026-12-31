#!/usr/bin/env python3
"""Publish a new single-thread Web release plus the previous runtime and stills."""
import argparse
import json
from pathlib import Path
import re
import shutil
import tempfile

from build_comparison import read, require
from package_pages import active_runtime, inventory, verify
from package_streets import export, game_rows, manifest_digest, release_tag
from still_gallery import verify_gallery


SHELL = {".nojekyll", "CREDITS.txt", "guia.json", "index.html", "touge_shell.css", "touge_shell.js"}
PARTS = ("js", "wasm", "pck", "png", "icon.png", "apple-touch-icon.png",
         "audio.position.worklet.js", "audio.worklet.js")


def names(rows):
    return {item["path"] for item in rows}


def runtime(root, tag, rows):
    prefix = f"packs/{tag}/"
    sizes = read(root / prefix / "packs.json")
    require(sizes and all(re.fullmatch(r"[a-z0-9_]+", k) and type(v) is int and v > 0
                          for k, v in sizes.items()), "Invalid split pack list")
    expected = {prefix + "packs.json"} | {tag + "." + f for f in PARTS}
    data = {row["path"]: row["bytes"] for row in rows}
    for key, size in sizes.items():
        name = prefix + key + ".pck"
        require(data.get(name) == size, "Missing or truncated pack " + name)
        expected.add(name)
    require(all(data.get(k, 0) > 0 for k in expected), "Missing runtime " + tag)
    return expected


def inspect(root, published):
    """Check the active game separately. Never promote the old fallback."""
    build = export(verify(root))
    require(published == ("previous_runtime" in build) == ("game_sha256" in build),
            "Expected a Pages site followed by a raw Godot release")
    tag, active = active_runtime(root, build)
    require(tag == release_tag(build), "Game and launcher disagree")
    rows = build["files"]
    current = runtime(root, tag, rows)
    require(current < names(active) and len(active) == len(current) + 1, "Unexpected active runtime")
    expected = SHELL | names(active)
    require(expected == names(game_rows(build)), "Unexpected game files")
    if published:
        gallery = verify_gallery(root, build)
        require(build["archive_sha256"] == manifest_digest(gallery), "Wrong gallery digest")
        old = build["previous_runtime"]
        require(old != tag and re.fullmatch(r"g_[a-f0-9]+_\d+", old), "Expected one older version")
        expected |= names(gallery) | runtime(root, old, rows)
        # The old index may have a different showroom cover.
        covers = names(rows) - expected
        require(len(covers) <= 1 and all(re.fullmatch(r"showroom_[0-9a-f]{16}\.jpg", p)
                for p in covers), "Foreign files in the published site")
        return build, gallery, active
    require(names(rows) == expected - {".nojekyll"} | {"vercel.json"}, "Foreign files in game")
    return build


def assemble(previous, game, target):
    require(not (target.exists() or target.is_symlink()), "Refusing to overwrite output")
    require(not any(source.resolve() in target.resolve().parents for source in (previous, game)),
            "Place the output directory outside both inputs")
    old, gallery, fallback = inspect(previous, True)
    new = inspect(game, False)
    tag = release_tag(old)
    require(tag != release_tag(new) and new["built_utc"] > old["built_utc"],
            "Expected a newer release and a new runtime tag")
    with tempfile.TemporaryDirectory(dir=target.parent) as tmp:
        stage = Path(tmp) / "site"
        shutil.copytree(game, stage)
        (stage / "vercel.json").unlink()
        (stage / ".nojekyll").touch()
        core = game_rows(new)
        for row in gallery + fallback:
            dest = stage / row["path"]
            if dest.exists():
                require(row in core, "Version collision at " + row["path"])
            else:
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(previous / row["path"], dest)
        rows, sums, digest = inventory(stage)
        by_path = {r["path"]: r for r in rows}
        require(all(by_path.get(r["path"]) == r for r in core + gallery + fallback), "Copy mismatch")
        payload = dict(new, files=rows, build_sha256=digest, total_bytes=sum(r["bytes"] for r in rows),
                       game_sha256=manifest_digest(core), previous_runtime=tag,
                       archive_sha256=old["archive_sha256"], r28_gallery=old["r28_gallery"])
        (stage / "SHA256SUMS").write_bytes(sums)
        (stage / "BUILD_MANIFEST.json").write_text(json.dumps(payload, indent=2) + "\n")
        sizes = [p.stat().st_size for p in stage.rglob("*") if p.is_file()]
        require(sum(sizes) < 1_000_000_000 and max(sizes) < 100_000_000, "Pages budget exceeded")
        require(inspect(stage, True)[0] == payload, "Final verification failed")
        stage.rename(target)
        print(release_tag(new), "fallback", tag, "bytes", sum(sizes), digest)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("previous", "game", "target"):
        parser.add_argument(arg, type=Path)
    args = parser.parse_args()
    assemble(args.previous, args.game, args.target)
