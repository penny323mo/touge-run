"""Read the current Web export. Match the Twisk or harbour resources back to their source bytes."""
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools"))
from split_pck import read


def check(web, harbour=False):
    key = "trk16" if harbour else "trk17"
    required = ("sightseeing", "standing_shadow") if harbour else ("district","frontage","skyline")
    base, = web.glob("g_*.pck")
    packs = web/"packs"/base.stem
    course = packs/f"course_{key}.pck"
    sizes = json.loads((packs/"packs.json").read_bytes())
    assert course.stat().st_size == sizes[course.stem] < 64*1024**2
    assets = ROOT/"game/assets/models"
    expected = {f.relative_to(ROOT).as_posix() for f in assets.glob(f"{key}_*.res")}
    for name in required:
        assert f"game/assets/models/{key}_{name}.res" in expected, name
    seen = set()
    for pck in [base,*sorted(packs.glob("*.pck"))]:
        for entry in read(pck)[1]:
            name = entry["path"]
            if name.startswith(f"game/assets/models/{key}_"):
                assert pck==course and name in expected and name not in seen,(pck.name,name)
                assert (ROOT/name).read_bytes()==entry["data"],name
                seen.add(name)
    assert seen==expected, expected-seen
    print(f"{course.name} {course.stat().st_size} bytes, {len(seen)} {key} resources byte-identical and exclusive")


if __name__=="__main__":
    check(Path(sys.argv[1]), "--harbour" in sys.argv[2:])
