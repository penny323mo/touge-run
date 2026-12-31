"""Screen constraints from two reference photos with frozen R27 camera fits.
Distances in model metres. These are comparisons, not triangulated distances.
"""
import json
from pathlib import Path
import sys
import numpy as np
ROOT=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(ROOT.parent/'r27/registration'))
import camera_fit as c
import wide_fit as w

VIEWS={
    "02":(c.camera(c.SHOTS['fit4']),c.HOTEL[:,3:5]),
    "04":(c.camera(w.SHOTS['wide']),w.frame(w.UV)),
    "04_without_tower":(c.camera(w.SHOTS['podium']),w.frame(w.UV))
}
WEST,EAST=c.HOTEL[:2,0]


def trial(west,east,dz,dy):
    pos=c.HOTEL[:,:3].copy()
    pos[:3,0]+=west+(east-west)*(pos[:3,0]-WEST)/(EAST-WEST)
    pos[:3,2]+=dz
    pos[3:6,1]+=dy
    return pos


def evaluate(pos):
    rows={}
    for name,(camera,control) in VIEWS.items():
        p=c.project(camera,pos)
        def rms(a,b):
            return round(float(np.linalg.norm((p-control)[a:b])/np.sqrt(b-a)),3)
        rows[name]=dict(errors=(p-control).round(3).tolist(),spans=c.spans(p),
             reference=c.spans(control),rms=rms(0,9),roof=rms(0,3),coping=rms(3,6),
             base=rms(6,9),east_height_ratio=c.spans(p)['podium_over_roof_to_soffit_dy'])
    return rows


def report(tests):
    return {name:dict(displacement=list(a),controls=trial(*a).round(4).tolist(),
                      views=evaluate(trial(*a))) for name,a in tests.items()}


if __name__=='__main__':
    data=report({'baseline':(0,0,0,0),'forward':(0,0,3.,0),'recess':(0,0,-2.,0),
                 'selected':(-.5,2.5,0,0),'centred':(-1.75,1.75,0,0),'east':(-.65,2.75,0,0),
                 'east_lower':(-.65,2.75,0,-.95),'east_recess':(-.65,2.75,-.8,-.95)})
    for name,trial_result in data.items():
        def describe(view):
            return '%5.2f / %5.2f, %.3f, %.3f'%(view['rms'],view['roof'],
                 view['spans']['roof_over_coping_dx'],view['east_height_ratio'])
        print(name,*[describe(r) for r in trial_result['views'].values()])
    (ROOT/'test/projections.json').write_text(json.dumps(data,indent=2)+'\n')
