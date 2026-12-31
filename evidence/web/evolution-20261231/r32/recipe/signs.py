"""Read linear-light percentiles from unchanged native screenshot pixels."""
from pathlib import Path
import sys
import json
import numpy as np
from PIL import Image


def read(path, box):
    meta = json.loads(path.with_suffix('.json').read_bytes())
    assert meta['size']=='(1584, 732)' and meta['msaa']==2 and meta['scale']==1
    x,y,r,b=box
    rgb=np.asarray(Image.open(path))[y:b,x:r,:3].astype(float)/255.
    rgb=np.where(rgb<=.04045,rgb/12.92,((rgb+.055)/1.055)**2.4)
    luma=rgb@np.array([.2126,.7152,.0722])
    lo,mid,hi,peak=[round(float(s),5) for s in np.percentile(luma,[10,50,90,99])]
    return {'view':meta['camera'],'p10':lo,'p50':mid,'p90':hi,'p99':peak,
            'ratio':round((hi+.05)/(lo+.05),3),'build':meta['scene']['build_id']}


reports={}
for station,box in [(8844,(745,187,840,213)), (12590,(730,205,816,229))]:
    frame=None
    for case in ('day-clear','night-rain'):
        name=f'TRK-18-{case}-fwd-{station}'
        series=[]
        for folder in sys.argv[1:]:
            data=read(Path(folder)/(name+'.png'),box)
            if frame is not None:
                assert frame==data['view']
            frame=data['view']
            series.append(data)
        reports[name]=dict(rect=box,readings=series)
print(json.dumps(reports,indent=2))
