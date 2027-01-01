"""Measure frame regions, not individual leaves. Rain and wind phases vary."""
import json
from pathlib import Path
import hashlib
import sys
from PIL import Image
import numpy as np

# 1584 × 732. Avoid sky, edge boards and the car where possible.
regions = {
    'fwd-481': {'trees':(1310,177,1542,241),'lower_area':(1420,249,1500,320),
                'road':(530,379,711,425),'sky':(830,24,1084,102)},
    'fwd-729': {'trees':(1351,197,1412,235),'lower_area':(1305,243,1366,334),
                'road':(531,373,695,436),'sky':(937,14,1132,94)},
    'rev-685': {'trees':(62,158,322,213),'lower_area':(24,222,201,296),
                'road':(886,377,1042,423),'sky':(100,27,283,93)}
}


def get(folder, ident):
    shot=folder/('TRK-16-night-rain-'+ident)
    meta=json.loads(shot.with_suffix('.json').read_bytes())
    image=shot.with_suffix('.png')
    assert meta['hash']==hashlib.sha256(image.read_bytes()).hexdigest()
    assert meta['msaa']==2 and meta['scale']==1
    rgb=np.asarray(Image.open(image).convert('RGB'))
    assert rgb.shape==(732,1584,3)
    return meta, rgb


def measure(a,b):
    report={}
    for pos,boxes in regions.items():
        (old,x),(new,y)=[get(root,pos) for root in (a,b)]
        for name in ('camera','car','reverse','road_m','sample','msaa','scale','fov'):
            assert old[name]==new[name],(pos,name)
        results=report[pos]={'before':old['hash'],'after':new['hash'],'patches':{}}
        for name,rect in boxes.items():
            u,v,r,t=rect
            lhs,rhs=[frame[v:t,u:r]@np.array([.2126,.7152,.0722]) for frame in (x,y)]
            patch=results['patches'][name]=dict(xyxy=rect, pixels=lhs.size)
            for tag, luminance in [('before',lhs),('after',rhs)]:
                patch[tag]={'p10_median_p90':[round(float(z),2) for z in np.quantile(luminance,[.1,.5,.9])],
                            'under6':int((luminance<6).sum())}
            patch['under6_to_at_least12']=int(((lhs<6)&(rhs>=12)).sum())
            patch['median_abs_change']=round(float(np.median(abs(rhs-lhs))),3)
            print(pos, name, *(patch[k]['p10_median_p90'][1] for k in ('before','after')),
                  patch['under6_to_at_least12'], patch['median_abs_change'])
    return report


if __name__=='__main__':
    a,b,out=map(Path,sys.argv[1:])
    result=measure(a,b)
    with out.open('x') as f:
        f.write(json.dumps(result,indent=2)+'\n')
