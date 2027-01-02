"""Local release starts in both engines. A moving subject may differ in phase."""
from pathlib import Path
import json,sys,hashlib,struct,os
root=Path(sys.argv[1])
original,candidate=sys.argv[2:]
assert len(original)==len(candidate)==40 and original!=candidate
report={}
spec=Path(os.environ.get('HARBOUR_PLAN',Path(__file__).with_name('locations.json')))
views=json.loads(spec.read_bytes())['views']
slots=list(views)
assert len(slots)==8
for engine in ("webkit","chromium"):
    for key in slots:
        course=views[key][0]
        assert course in (15,16)
        pair=[]
        for label,rev in (("before",original),("after",candidate)):
            base=root/engine/label/key
            obj=json.loads(base.with_suffix(".json").read_bytes())
            assert obj["engine"]==engine and obj["key"]==key and obj["role"]==label
            assert obj["packs"]==[[f"course_trk{course}.pck",200]] and not obj["errors"] and "failure" not in obj
            frame=obj["frame"]
            assert frame["revision"]==rev and frame["track"]==f"TRK-{course}" and frame["car"]=="gt"
            assert frame["race"]["phase"]=="RUNNING" and not frame["race"]["valid"]
            assert frame["telemetry"]["speed_kmh"]<1. and not frame["telemetry"]["wall_hits"]
            assert frame["quality"]["render_scale"]==1 and frame["quality"]["msaa"]==2 and frame["quality"]["fx"]
            img=base.with_suffix(".png").read_bytes()
            w,h=struct.unpack(">II",img[16:24])
            assert img[:8]==b"\x89PNG\r\n\x1a\n" and obj['viewport']==dict(width=w,height=h)
            invariants=dict(query=obj["query"],version=obj["version"],viewport=obj["viewport"],
                            telemetry_position=frame['telemetry']['pos'],reverse=frame["reverse"],
                            place=frame["place"],quality=frame['quality'],size=frame['size'])
            pair.append((invariants,hashlib.sha256(img).hexdigest(),frame['race']['time_ms']))
        assert pair[0][0]==pair[1][0], (key, pair)
        report[engine+"/"+key]=dict(pair[0][0], before=pair[0][1],after=pair[1][1],
                                        sampled_at_ms=[v[2] for v in pair])
print(json.dumps(report,indent=2,ensure_ascii=False))
