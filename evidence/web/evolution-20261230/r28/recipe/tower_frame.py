"""Repeat the R27 photo survey on the two *rendered* views after rebuilding.
Construct the search quadrilateral only from the known camera, front arris,
and podium edge. Then count the light and dark runs in the game PNG itself.
"""
from pathlib import Path
import hashlib
import json
import sys

import numpy as np
from proportion import VIEWS, ROOT, c
sys.path.insert(0,str(ROOT/'measure'))
from facade import frame_scan, image, letters, PICKS


def points(view,old=False):
    x=VIEWS[view][0]
    def project(w,y,z):
        dx=np.array([-w,w])
        xyz=np.column_stack([(-494.41625 if old else -493.41625)+dx*.99999139+z*.00414957,
                             np.full(2,y),-308.68-.00414957*dx+z*.99999139])
        return c.project(x,xyz)*(5/3)
    cap=project(18.2431 if old else 19.7431,79.9,0.)
    w=17.77 if old else 19.24
    wtop=project(w,71.45 if old else 68.15,-.86)
    wbase=project(w,22.15,-.86)
    # The podium hides some of the lowest rooms. Test the visible extent,
    # including the west edge and the east edge, not the full model height.
    a,b=c.project(x,c.HOTEL[3:5])*(5/3)
    for k,(s,t) in enumerate(zip(wtop,wbase)):
        frac=np.linalg.solve(np.column_stack([t-s,a-b]),a-s)[0]
        wbase[k]=s+frac*(t-s)
    return np.vstack([wtop,wbase]),cap


def analyse(path, view, is_old=False):
    data=json.loads(path.with_suffix('.json').read_bytes())
    assert data['sha256']==hashlib.sha256(path.read_bytes()).hexdigest()
    assert (data['width'],data['height'],data['scale'],data['msaa'])==(1600,1200,1,4)
    assert np.max(np.abs(c.camera([data[k] for k in ['eye','target','fov','roll']])-VIEWS[view][0]))<.0001
    q,cap=points(view,is_old)
    a=image(path)
    out=dict(sha256=data['sha256'],window_quad=q.round(2).tolist(),cap=cap.round(2).tolist(),
          crown=((q[:2,1]-cap[:,1])/(q[2:,1]-cap[:,1])).round(4).tolist(),
          scan=frame_scan(a,q,True,False),letters=letters(a,np.vstack([cap,q[:2]]),True))
    print(view,path.parent.name,'crown',out['crown'],'bays',out['scan']['window_columns'],
          'bands',out['scan']['main_bands'],'letters',out['letters']['150'])
    return out


if __name__=='__main__':
    report={}
    for folder in sys.argv[1:]:
        old=folder=='baseline'
        p=ROOT.parent/'r27/final' if old else ROOT/folder
        shots={}
        for view,key in [('02','day-plaza'),('04','day-wide')]:
            shots[view]=analyse(p/(key+'.png'),view,old)
        report[folder]=shots
    if len(sys.argv)==3 and sys.argv[1]=='baseline':
        if sys.argv[2]=='final':
            for view,frame in report['final'].items():
                assert [frame['scan'][k] for k in ('window_columns','main_bands')]==[11,5]
                assert frame['scan']['threshold_minus_plus_8_columns_bands']==[[11,5],[11,5]]
                assert all(.175<x<.22 for x in frame['crown'])
                assert all(x>y for x,y in zip(frame['crown'],report['baseline'][view]['crown']))
        out=ROOT/'test'/('tower-'+sys.argv[2]+'.json')
        out.write_text(json.dumps(report,indent=2)+'\n')
