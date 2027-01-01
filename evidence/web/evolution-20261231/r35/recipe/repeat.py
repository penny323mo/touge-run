"""Compare the same vehicle and camera across versions and within each version."""
import importlib.util
import json
from pathlib import Path
import sys

p = Path(__file__).with_name("gallery-pixels.py")
spec = importlib.util.spec_from_file_location("studio_pixels", p)
tool = importlib.util.module_from_spec(spec)
spec.loader.exec_module(tool)


def main(base):
    root = base / "draw"
    stamps = json.loads((root/"builds.json").read_text())
    inputs = {"A":base/"before", "B":root/"photos", "A2":root/"repeat"/"a", "B2":root/"repeat"/"b"}
    for name,folder in inputs.items():
        info = json.loads((folder/"results.json").read_text())
        assert not info["errors"] and info["hash"] == stamps[name[0].lower()][0]
        checks = [r["id"] for r in info["checks"]]
        assert {"gt","tofu"}.issubset(checks)
    files = [set(p.name for p in inputs[k].iterdir() if p.suffix in (".jpg",".png")) for k in ("A2","B2")]
    assert files[0] == files[1] and "gt-road.png" in files[0] and "tofu-road.png" in files[0]
    results = {}
    for name in sorted(files[0]):
        rows = {}
        for a, b in [("A","A2"), ("B","B2"), ("A","B"), ("A2","B2")]:
            rows[a+"-"+b] = tool.compare(inputs[a]/name,inputs[b]/name)
        results[name] = rows
        if name.endswith(("-bay.png","-back.png","-road.png")):
            print(name, {k:round(d["mean"],3) for k,d in rows.items()})
    (root/"repeat"/"results.json").write_text(json.dumps(results,indent=2)+"\n")


if __name__ == "__main__":
    main(Path(sys.argv[1]))
