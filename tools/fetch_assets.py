#!/usr/bin/env python3
"""Fetch CC0 source assets from Poly Haven (https://polyhaven.com/license — CC0 1.0).
Sources go to ../_toolchain/assets_src/ (outside the repo, re-downloadable); only the files the
game actually ships are copied into game/assets/. Writes licenses/polyhaven_manifest.json.
Usage: python3 tools/fetch_assets.py
"""
import hashlib, json, os, shutil, subprocess, sys, urllib.request

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SRC = os.path.join(ROOT, "..", "_toolchain", "assets_src")
TEX_OUT = os.path.join(ROOT, "game", "assets", "textures", "ph")
UA = {"User-Agent": "asset-fetch/1.0"}

TEXTURES = {  # asset: (resolution, maps)
    "asphalt_02": ("1k", ["Diffuse", "nor_gl", "Rough"]),
    "forrest_ground_01": ("1k", ["Diffuse"]),
    "leafy_grass": ("1k", ["Diffuse"]),
}
MODELS = ["jacaranda_tree", "island_tree_02"]   # impostor sources only; never shipped
HDRI = "kloofendal_48d_partly_cloudy_puresky"


def get_json(url):
    with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=60) as r:
        return json.load(r)


def download(url, dest, size=None):
    os.makedirs(os.path.dirname(dest), exist_ok=True)
    if os.path.exists(dest) and (size is None or os.path.getsize(dest) == size):
        return
    subprocess.run(["curl", "-sSL", "--fail", "-A", UA["User-Agent"], "-o", dest, url], check=True)


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def main():
    manifest = {"source": "https://polyhaven.com", "license": "CC0 1.0 (https://polyhaven.com/license)", "shipped": [], "bake_sources": []}
    os.makedirs(TEX_OUT, exist_ok=True)
    for asset, (res, maps) in TEXTURES.items():
        files = get_json(f"https://api.polyhaven.com/files/{asset}")
        for m in maps:
            entry = files[m][res]["jpg"]
            name = f"{asset}_{m.lower()}_{res}.jpg"
            src = os.path.join(SRC, "textures", name)
            download(entry["url"], src, entry["size"])
            shutil.copy2(src, os.path.join(TEX_OUT, name))
            manifest["shipped"].append({"asset": asset, "page": f"https://polyhaven.com/a/{asset}", "file": f"game/assets/textures/ph/{name}", "url": entry["url"], "sha256": sha256(src)})
            print("texture", name, entry["size"])
    # HDRI: ship a 4096x2048 JPG made from the tonemapped panorama (LDR sky + reflections).
    files = get_json(f"https://api.polyhaven.com/files/{HDRI}")
    big = os.path.join(SRC, "hdri", HDRI + "_tonemapped.jpg")
    download(files["tonemapped"]["url"], big, files["tonemapped"]["size"])
    sky = os.path.join(TEX_OUT, "sky_4k.jpg")
    subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "82", "-z", "2048", "4096", big, "--out", sky], check=True, stdout=subprocess.DEVNULL)
    manifest["shipped"].append({"asset": HDRI, "page": f"https://polyhaven.com/a/{HDRI}", "file": "game/assets/textures/ph/sky_4k.jpg", "url": files["tonemapped"]["url"], "derived": "downscaled to 4096x2048 JPEG q82 with sips", "sha256": sha256(sky)})
    print("sky", os.path.getsize(sky))
    for asset in MODELS:
        files = get_json(f"https://api.polyhaven.com/files/{asset}")
        g = files["gltf"]["1k"]["gltf"]
        base = os.path.join(SRC, "models", asset)
        download(g["url"], os.path.join(base, asset + ".gltf"), g["size"])
        total = g["size"]
        for rel, inc in g["include"].items():
            download(inc["url"], os.path.join(base, rel), inc["size"])
            total += inc["size"]
        manifest["bake_sources"].append({"asset": asset, "page": f"https://polyhaven.com/a/{asset}", "use": "rendered to impostor card textures by tools/bake_impostors.gd; model itself is not shipped", "bytes": total})
        print("model", asset, round(total / 1e6, 1), "MB")
    with open(os.path.join(ROOT, "licenses", "polyhaven_manifest.json"), "w") as f:
        json.dump(manifest, f, indent=2)


if __name__ == "__main__":
    sys.exit(main())
