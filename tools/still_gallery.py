"""Inventory and verify the stills archive, independent of Godot web exports."""
from pathlib import Path
import re

from build_comparison import require
from package_streets import manifest_digest

PAGES = {f"{p}.html" for p in (
    "compare", "drive", "garage", "guia", "hong-kong", "lap", "light",
    "mandarin", "pass", "reflections", "streets", "sunset")}
ICONS = {"gallery.icon.png", "gallery.apple-touch-icon.png"}
STATIC = PAGES | ICONS
GARAGE = re.compile(r"garage/[a-f0-9]{20}\.webp")
CONCEPT = re.compile(r"concept/[a-f0-9]{20}\.webp")
TOKYO = re.compile(r"tokyo/[a-f0-9]{20}\.png")
STILL = re.compile(
    r"(?:guia/[\da-f]{20}|guia-(?:day-(?:court|dropoff|pj|pj-wide|star)|night-(?:ground|pj|star)))\.png"
    r"|(?:light|reflections|streets)/[\da-f]{20}\.webp"
    r"|(?:(?:views|passes|sunset)/[\da-f]{20}|compare|macau-(?:gt|reflections|streets))\.jpg"
    r"|hk/(?:\d+-\d+-\d+\.png|sources\.json|landsdlogo\.jpg)"
)


def gallery_rows(rows):
    """Only fixed-name stills and gallery pages; no runtime files or covers."""
    return [r for r in rows if r["path"] in STATIC or STILL.fullmatch(r["path"])
            or GARAGE.fullmatch(r["path"]) or r["path"] == "tokyo.html" or TOKYO.fullmatch(r["path"])
            or r["path"] == "concept.html" or CONCEPT.fullmatch(r["path"])]


def verify_gallery(site, manifest):
    """Check after package_sunset.verify. Fail closed on missing or altered media."""
    rows = gallery_rows(manifest["files"])
    names = {r["path"] for r in rows}
    digest = manifest_digest(rows)
    require(STATIC <= names and len(names) == len(rows) and manifest["archive_sha256"] == digest
            and manifest["r28_gallery"] == {"count": len(rows), "archive_sha256": digest},
            "Changed or incomplete stills archive")
    require(not any(r["path"].lower().endswith((".mp4", ".webm", ".mov")) for r in manifest["files"]),
            "Movie files cannot be retained on the stills site")
    garage = {p for p in names if GARAGE.fullmatch(p)}
    require(len(garage) in (0, 18), "Incomplete garage comparison")
    tokyo = {p for p in names if TOKYO.fullmatch(p)}
    require(("tokyo.html" not in names and not tokyo) or ("tokyo.html" in names and len(tokyo) in (14,28)),
            "Incomplete C1 comparison")
    concept = {p for p in names if CONCEPT.fullmatch(p)}
    require(("concept.html" not in names and not concept) or
            ("concept.html" in names and len(concept) == 16 and len(garage) == 18), "Incomplete GT comparison")
    for page in PAGES | ({"tokyo.html", "concept.html"} & names):
        html = (Path(site) / page).read_text()
        require(not re.search(r"\.(?:mp4|webm|mov)\b|<video\b|\bMP4\b|\bg_[a-f0-9]+_\d+\.", html, re.I),
                "Legacy runtime or movie reference in " + page)
        for local in re.findall(r'''(?:href|src)=["']([a-zA-Z0-9._/-]+)(?:[?#"'])''', html):
            require(local == "./" or local in names, f"Dangling link in {page}: {local}")
        media = re.findall(r'''["']((?:[a-z0-9-]+/)?[a-zA-Z0-9.-]+\.(?:webp|jpg|png))["']''', html)
        require(set(media) <= names, f"Missing image in {page}: {set(media)-names}")
        if page == "garage.html":
            require({p for p in media if GARAGE.fullmatch(p)} == garage, "Changed car photo references")
            require(('"concept":"concept.html"' in html) == bool(concept), "Missing or stale garage comparison link")
        if page == "concept.html":
            photos = [p for p in media if CONCEPT.fullmatch(p)]
            require(set(photos) == concept and len(photos) == 16, "Unpaired GT views")
        if page=="tokyo.html":
            # The original seven-pair page predates the explicit pair count.
            counts = re.findall(r'data-pairs="(\d+)"', html)
            require(counts == [str(len(tokyo)//2)] or
                    ("data-pairs" not in html and len(tokyo)==14), "Incomplete C1 comparison")
            require(set(media)==tokyo and len(media)==len(tokyo), "Changed C1 comparison references")
    return rows
