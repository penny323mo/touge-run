"""Same viewpoint 1584x732. Sides in a 756-pixel preview, converted before reading."""
from PIL import Image
from pathlib import Path
import numpy as np
import sys, json
PATCH = {
  25:((357,157,401,181),(598,158,673,175)),
  481:((354,168,371,198),(635,173,712,193)),
  729:((321,158,374,171),(606,165,700,180)),
  171:((320,190,351,209),(663,218,703,228))
}
def examine(folder):
    stats={}
    for s,rois in PATCH.items():
        rgb=np.array(Image.open(folder/f"TRK-16-day-clear-fwd-{s}.png").convert("RGB"))
        assert rgb.shape==(732,1584,3)
        luma=rgb@np.array([.2126,.7152,.0722])
        sections=[]
        for box in rois:
            x,y,x1,y1=[int(round(t*1584/756)) for t in box]
            values=luma[y:y1,x:x1]
            sections.append(dict(bounds=[x,y,x1,y1],p10_p50_p90=np.round(np.percentile(values,[10,50,90]),2).tolist(),pixels=int(values.size)))
        v=round(sections[1]["p10_p50_p90"][1]/sections[0]["p10_p50_p90"][1],3)
        stats[str(s)]=dict(course=sections[0],side=sections[1],ratio=v,
            gate="shade" if s==171 else ("PASS" if .76<=v<=1.22 else "FAIL"))
        print(folder.name,s,[c["p10_p50_p90"] for c in sections],v,stats[str(s)]["gate"])
    return stats
if __name__=="__main__":
    target, *dirs = map(Path,sys.argv[1:])
    samples={d.name:examine(d) for d in dirs}
    target.write_text(json.dumps(samples,indent=2)+"\n")
    sys.exit(int(any(row["gate"]=="FAIL" for row in samples[dirs[-1].name].values())))
