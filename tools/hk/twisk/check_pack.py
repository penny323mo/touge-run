"""Read the current Web export. Match the Twisk resources back to their source bytes."""
import json
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0,str(ROOT/"tools"))
from split_pck import read


def check(web):
    base, = web.glob("g_*.pck")
    packs = web/"packs"/base.stem
    course = packs/"course_trk17.pck"
    sizes = json.loads((packs/"packs.json").read_bytes())
    assert course.stat().st_size == sizes[course.stem] < 64*1024**2
    assets = ROOT/"game/assets/models"
    expected = {f.relative_to(ROOT).as_posix() for f in assets.glob("trk17_*.res")}
    for name in ("district","frontage","skyline"):
        assert f"game/assets/models/trk17_{name}.res" in expected, name
    seen = set()
    for pck in [base,*sorted(packs.glob("*.pck"))]:
        for entry in read(pck)[1]:
            name = entry["path"]
            if name.startswith("game/assets/models/trk17_"):
                assert pck==course and name in expected and name not in seen,(pck.name,name)
                assert (ROOT/name).read_bytes()==entry["data"],name
                seen.add(name)
    assert seen==expected, expected-seen
    print(f"{course.name} {course.stat().st_size} bytes, {len(seen)} Twisk resources byte-identical and exclusive")


if __name__=="__main__":
    check(Path(sys.argv[1]))
