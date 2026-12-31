"""Read unchanged Godot PNGs with SHA-256 and camera checks. No image output."""
import hashlib
import json
from pathlib import Path
import numpy as np
from PIL import Image

views = Path(__file__).resolve().parents[1]/'views'
output = {'images':{},'checks':[]}
for file in sorted(views.glob('*/*.png')):
    meta=json.loads(file.with_suffix('.json').read_bytes())
    assert meta['hash']==hashlib.sha256(file.read_bytes()).hexdigest()
    assert meta['size']=='(1584, 732)' and meta['msaa']==2 and meta['scale']==1
    assert meta['scene']['build_id'].startswith('C1-'+file.parent.name+'-')
    output['images'][file.relative_to(views).as_posix()]=meta['hash']

# Box or polygon, in unchanged 1584x732 screen pixels. Polygon edges
# follow the convergence of the strips. These include some bolts and shadow.
regions = [
    ('day-clear',9290,'g2 g3 g4', [(0,399),(274,355),(274,411),(0,526)]),
    ('day-clear',12020,'g2 g3 g4',[(2,420),(286,326),(286,364),(2,553)]),
    ('day-clear',13460,'g2 g3 g4',[(0,441),(280,349),(280,422),(0,553)]),
    ('day-clear',8844,'g3 g4',[(296,22),(538,152),(538,314),(296,416)]),
    ('night-rain',6390,'g1 g3 g4',[(1264,79),(1557,65),(1557,197),(1264,197)]),
    ('night-rain',835,'g1 g3 g4',[(1301,268),(1543,223),(1543,316),(1301,307)])]
for time,station,stages,poly in regions:
    key='TRK-18-{}-fwd-{}'.format(time,station)
    x0,y0=min(x for x,y in poly),min(y for x,y in poly)
    x1,y1=max(x for x,y in poly),max(y for x,y in poly)
    yy,xx=np.mgrid[y0:y1,x0:x1]
    inside=np.logical_and.reduce([(xx-x)*(v-y)<=(yy-y)*(u-x)
                                  for (x,y),(u,v) in zip(poly,poly[1:]+poly[:1])])
    assert inside.sum()>3000
    measurements = {}
    for i,stage in enumerate(stages.split()):
        file=views/stage/(key+'.png')
        meta=json.loads(file.with_suffix('.json').read_bytes())
        if not i:
            base = meta
        else:
            assert all(meta[k]==base[k] for k in ('camera','car','scale','time','weather','road_m','fov'))
        rgb=np.asarray(Image.open(file))[y0:y1,x0:x1,:3][inside].astype(float)
        if not i:
            first=rgb
        y=rgb@np.array([.2126,.7152,.0722])
        def frac(a):
            return round(float(np.mean(a)),5)
        measurements[stage]={'p10_p50_p90':[round(float(p),2) for p in np.percentile(y,[10,50,90])],
                             'near_white':frac(rgb.min(axis=1)>=235),'near_black':frac(y<=6),
                             'red':frac((rgb[:,0]-rgb[:,1]>48)&(rgb[:,0]>100)),
                             'changed_12_levels':frac(np.max(np.abs(rgb-first),axis=1)>=12)}
    output['checks'].append(dict(frame=key,polygon=poly,pixels=int(inside.sum()),sRGB_8bit=measurements))
checks=[r['sRGB_8bit'] for r in output['checks']]
for ix in [0,1]:
    a=checks[ix]
    assert a['g4']['near_white']<.05 and a['g4']['near_white']<a['g2']['near_white']
    assert a['g4']['red']>.13 and a['g4']['red']>=a['g2']['red']*.85
for ix in [1,2]:
    assert checks[ix]['g4']['p10_p50_p90'][2]>120
    assert checks[ix]['g4']['p10_p50_p90'][2]>checks[ix]['g3']['p10_p50_p90'][2]
assert checks[3]['g4']['changed_12_levels']>.5
for ix in [4,5]:
    assert checks[ix]['g4']['near_black']<.1<checks[ix]['g1']['near_black']
print(json.dumps(output,indent=2))
