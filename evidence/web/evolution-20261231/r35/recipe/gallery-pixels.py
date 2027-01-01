"""Compare actual full-canvas screenshots. Studio re-entry must remain exact."""
from pathlib import Path
import json
import sys

from PIL import Image, ImageChops, ImageStat


def compare(a, b):
    with Image.open(a) as before, Image.open(b) as after:
        assert before.size == after.size
        delta = ImageChops.difference(before.convert("RGB"), after.convert("RGB"))
        pixels = before.width * before.height
        channels = delta.split()
        maximum = ImageChops.lighter(ImageChops.lighter(channels[0], channels[1]), channels[2])
        hist = maximum.histogram()
        return dict(size=list(before.size), changed=pixels - hist[0], over8=sum(hist[9:]),
                    max=maximum.getextrema()[1], mean=round(sum(ImageStat.Stat(delta).mean) / 3, 6))


def main():
    before, after, out = map(Path, sys.argv[1:])
    assets = [json.loads((folder / 'results.json').read_text()) for folder in (before, after)]
    assert all(not row["errors"] for row in assets)
    ids = ["gt","coupe","tofu","grandprix"]
    for row in assets:
        assert [x["id"] for x in row["checks"]] == ids
    for old, new in zip(*(row["checks"] for row in assets)):
        def packs(test):
            return [Path(x).name for x in test["seen"] if "/packs/" in x]
        assert packs(old) == packs(new)
    def files(folder):
        return sorted(f.name for f in folder.iterdir() if f.suffix in [".png", ".jpg"])
    expected = files(before)
    assert expected == files(after)
    result = {name: compare(before / name, after / name) for name in expected}
    for name, item in result.items():
        if item['changed']:
            print(name, item['changed'], item['over8'], item["max"], item["mean"])
    out.write_text(json.dumps(result,indent=2) + "\n")
    for car in ids:
        for pose in ("bay", "back"):
            name = car+"-"+pose+".png"
            assert result[name]["changed"] == 0, (name, result[name])
    print(len(result), "images,", sum(not x["changed"] for x in result.values()), "identical")


if __name__ == '__main__':
    main()
