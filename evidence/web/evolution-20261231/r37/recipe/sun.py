"""Compare at the same two corners of the moving view, in 8-bit display space.
Regions fixed using reverse9, before the solar correction was rendered.
"""
import json, hashlib, sys
from pathlib import Path
import numpy as np
from PIL import Image

# A trapezoid wholly within the asphalt, a strip around distant lamps and
# the sun itself. Exclude the HUD, car, fences, near poles and sky from road.
windows = {
    30: ((302,418,720,754,609,940),(701,251,772,284),(677,120,723,164)),
    34: ((306,418,771,811,601,974),(755,256,826,289),(738,140,784,184)),
}

def stats(pix):
    lum = pix @ np.array([.2126,.7152,.0722])
    return {'pixels':int(lum.size),'median':round(float(np.median(lum)),2),
            'p99':round(float(np.percentile(lum,99)),2),'above220':int(np.count_nonzero(lum > 220.)),
            'white':int(np.all(pix>247,axis=-1).sum())}

def regions(path,no):
    with Image.open(path) as photo:
        assert photo.size == (1584,732)
        rgb = np.asarray(photo.convert('RGB'),dtype=float)
    (ya,yb,la,ra,lb,rb),lamp,sun=windows[no]
    l,r = [np.rint(np.linspace(a,b,yb-ya)).astype(int) for a,b in ((la,lb),(ra,rb))]
    rows=[rgb[y,x:z,:] for y,x,z in zip(range(ya,yb),l,r)]
    def box(b):
        x,y,w,h=b
        return rgb[y:h,x:w,:]
    return {'road':stats(np.vstack(rows)),'lamps':stats(box(lamp)),'sun':stats(box(sun)),
            'sha256':hashlib.sha256(path.read_bytes()).hexdigest()}

def check(left,right):
    a,b=[json.loads((root/'run.json').read_bytes()) for root in (left,right)]
    for k in ('car','track','paint','reverse','weather','time','msaa','scale','size','stride','start','physics_hz','fields'):
        assert a[k]==b[k],k
    assert a['reverse'] and a['time']=='dusk' and a['track']=='TRK-15'
    assert not any(o['hits'] or o['resets'] for o in [a,b])
    count=min(len(a['frames']),len(b['frames']))
    assert count>max(windows)
    for i in range(count):
        assert a['frames'][i][:-1]==b['frames'][i][:-1],i
    results={'identical_motion_frames':count,'regions':{}}
    for i in windows:
        sample={'window':windows[i],'speed':a['frames'][i][3],'station':a['frames'][i][2]}
        for tag,root in [('before',left),('after',right)]:
            sample[tag]=regions(root/f'{i:04}.png',i)
        print(i,[(k,sample['before'][k]['above220'],sample['after'][k]['above220'])for k in ('road','lamps','sun')])
        results['regions'][str(i)] = sample
    return results

if __name__=='__main__':
    left,right,dest=map(Path,sys.argv[1:])
    dest.write_text(json.dumps(check(left,right),indent=2,allow_nan=False)+'\n')
