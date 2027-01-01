"""Build original street fittings on the Hong Kong road and survey coordinates.
See data/README.md for CSDI data rights. Decoration is separate from collision.
"""
import argparse
import json
from pathlib import Path
import struct

import numpy as np
import shapely as sh

from streets import Street, Batch, UP, unit, features


def bars(batch, runs, paint, handrail=False):
    """Extruded handrail, posts and thin two-sided intermediate slats."""
    if not runs:
        return 0.
    a,b = (np.concatenate([line[sl] for line in runs]) for sl in (slice(None,-1),slice(1,None)))
    gap = np.linalg.norm(b-a,axis=1)
    keep = gap>.035
    a,b,gap = a[keep],b[keep],gap[keep]
    top = 1.17 if handrail else 1.12
    feet = np.vstack((a,[line[-1] for line in runs]))
    batch.beam(feet-UP*.56,feet+UP*top,.078,.075,paint,1)
    batch.beam(a+UP*top,b+UP*top,.088,.071,'adb9b3',1)
    # The secondary rails are seen through the upright gaps. Keep them
    # two-sided to leave room for the open harbour and the mountain below.
    for h in ([.28,.55,.82] if handrail else [.23,.98]):
        h1,h2 = h-.022,h+.022
        batch.faces(np.stack([a+UP*h1,b+UP*h1,b+UP*h2,a+UP*h1,b+UP*h2,a+UP*h2],1),paint,1)
    if not handrail:
        count = np.maximum(1,np.floor(gap/.242)).astype(int)
        idx = np.repeat(np.arange(len(count)),count)
        pos = np.arange(len(idx))-np.repeat(np.cumsum(count)-count,count)
        q = a[idx]+(b-a)[idx]*((pos+.5)/count[idx])[:,None]
        v = unit((b-a)[idx])*.013
        ends = np.stack((q-v+UP*.23,q+v+UP*.23,q+v+UP*.98,q-v+UP*.98),1)
        batch.faces(ends[:,[0,1,2,2,3,0]],paint,1)
    return round(float(gap.sum()),2)


def harbour_edge(t,b):
    """Follow the straight sea wall with a raised cap and a setback rail."""
    parts = [g for _,obj in features(t.src/'shore.geojson') for g in sh.get_parts(obj)]
    coast = max((part for part in parts if part.bounds[0]>450), key=lambda x:x.length)
    pts = np.array(coast.simplify(.43).segmentize(3.15).coords)
    if pts[0,0]>pts[-1,0]:
        pts = pts[::-1]
    normal = unit(np.gradient(pts,axis=0))[:,::-1]*[1.,-1.]
    y = t.paving_height(pts)+.135
    def row(shift):
        x,z = (pts+normal*shift).T
        return np.c_[x,y,z]
    a,c = row(.12),row(1.02)
    b.strip(a-UP*.76,a,'605e56',10)
    b.strip(a,c,'bab6ac',10,UP)
    b.strip(c,c-UP*.52,'898580',10)
    length = bars(b,[row(.62)],'44656a',True)
    # Low stainless promenade lamps and harbour-facing seats. These are
    # art-directed within the walkway, separate from the mapped road lamps.
    for i in range(4,len(y)-2,8):
        p = row(3.9)[i]
        n = np.array([normal[i,0],0.,normal[i,1]])
        u = np.cross(n,UP)
        b.beam(p-UP*.47,p+UP*4.7,.12,.12,'48605e',1)
        b.beam(p+UP*4.66,p+UP*4.92,.53,.53,'acac91',5)
        b.beam(p+UP*4.92,p+UP*5.03,.72,.72,'394d52',1)
        b.beam(p+UP*4.52,p+UP*4.66,.4,.4,'5b6867',1)
        at = p+u*2.9
        b.beam(at-u*1.2+UP*.36,at+u*1.2+UP*.36,.51,.13,'7b5843',0)
        b.beam(at-u*1.2+UP*.68+n*.25,at+u*1.2+UP*.68+n*.25,.108,.34,'8c6f55',0)
        for sign in (-1,1):
            j = at+u*sign*.82
            b.beam(j-UP*.47,j+UP*.36,.21,.31,'394b49',1)
    return length


def railings(t,b,protected):
    runs = []
    capture = t.fwd.buffer(21.).difference(protected)
    for p,line in features(t.src/'barriers.geojson'):
        if p.get('class')!='railing' or p['dist_m']>30 or p['level'] not in (0,None):
            continue
        if not p.get('LINETYPE','').startswith(('CRAIL','HCAIL','AMT')):
            continue
        for part in sh.get_parts(line.intersection(capture)):
            if part.length<1.19: continue
            xz = sh.get_coordinates(part.simplify(.12).segmentize(2.38))
            runs.append(np.c_[xz[:,0],t.paving_height(xz)+.512,xz[:,1]])
    return bars(b,runs,'6e7776')


def signals(t,b,protected):
    # Amber sleeves and ribbed sunshades remain when normal traffic signals
    # are switched off for a race. No green/red command competes with the grid.
    posts,faces = [],[]
    occupied = set()
    for p,g in features(t.src/'signals_signs.geojson'):
        if p['class']!='signals' or p['dist_m']>23 or protected.intersects(g):
            continue
        k = (round(g.x,1),round(g.y,1))
        if k in occupied:
            continue
        occupied.add(k)
        posts.append([g.x,t.paving_height(np.array([[g.x,g.y]]))[0]+.45,g.y])
        a = np.deg2rad(p['ANGLE'])
        faces.append([np.cos(a),0.,-np.sin(a)])
    foot = np.array(posts)
    n = np.array(faces)
    u = np.cross(n,UP)
    b.beam(foot-UP*.65,foot+UP*3.81,.115,.115,'3c4543',1)
    b.beam(foot+UP*.18,foot+UP*.66,.205,.205,'272d2b')
    b.beam(foot+UP*.77,foot+UP*1.07,.132,.132,'ceae36')
    b.beam(foot+UP*2.05,foot+UP*2.22,.14,.14,'bfaa4a')
    mid = foot+UP*3.21
    b.beam(mid-u*.235,mid+u*.235,.192,1.256,'c8c7be')
    panel = mid+n*.065
    b.beam(panel-u*.207,panel+u*.207,.199,1.147,'1b2022')
    b.beam(mid+UP*.696-u*.148,mid+UP*.696+u*.148,.21,.151,'333b3a',1)
    # Curved cowls and inset glass, independent of the local street heading.
    angle = np.linspace(0,np.pi,7)
    arc = u[:,None,:]*np.cos(angle)[None,:,None]+UP*np.sin(angle)[None,:,None]
    for h,glass in [(.359,'46211f'),(0.,'3b3021'),(-.359,'183331')]:
        pivot = panel+n*.108+UP*h
        hood = pivot[:,None,:]+.149*arc
        nose = hood+n[:,None,:]*.147
        b.faces(np.stack([hood[:,:-1],nose[:,:-1],nose[:,1:],hood[:,:-1],nose[:,1:],hood[:,1:]],2),'252b2c',0)
        v = np.concatenate([arc[:,:-1],-arc],axis=1)*.127+pivot[:,None,:]
        b.faces(np.stack((np.broadcast_to(pivot[:,None,:],v[:,:-1].shape),v[:,:-1],v[:,1:]),2),glass,1)
    return len(posts)


def mountain(road,work):
    row = np.loadtxt(road/'trk17.csv',delimiter=',',skiprows=1)
    with (work/'hk17/markings.hkm').open('rb') as source:
        magic,w,h,c = struct.unpack('<4sIII',source.read(16))
        assert magic==b'HKP1' and (w,h,c)==(1024,288,4)
        table = np.frombuffer(source.read(),dtype='u1').reshape(-1,4)
    station = np.floor(row[:,6]).astype(int)
    runs = []
    for side,shift in [(-1,0),(1,2)]:
        form = (table[station,1]>>shift)&3
        sel = np.where(form==3)[0]
        for a in np.split(sel,np.flatnonzero(np.diff(sel)>1)+1):
            if len(a)<2: continue
            _,x,y,z,width,angle,_ = row[a].T
            side_m = side*(width+.84)
            pos = np.c_[x+np.cos(angle)*side_m,y+.033,z-np.sin(angle)*side_m]
            runs.append(pos)
    b = Batch()
    total = bars(b,runs,'747d74')
    b.save(work/'street17/street.npz')
    return dict(railing_m=total,runs=len(runs))


def harbour(road,source,work):
    t = Street(road/'trk16.csv',source)
    b = Batch()
    reserve = t.clearance(1.32)
    stats = dict(sea_rail_m=harbour_edge(t,b),kerb_rail_m=railings(t,b,reserve),
                 signals=signals(t,b,reserve))
    b.save(work/'streets/street.npz')
    return stats


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    for key in ('road','harbour','out'):
        cli.add_argument(key,type=Path)
    args = cli.parse_args()
    for key in ('streets','street17'):
        (args.out/key).mkdir(exist_ok=True,parents=True)
    data = dict(harbour=harbour(args.road,args.harbour,args.out),twisk=mountain(args.road,args.out))
    print(data)
    (args.out/'furniture.json').write_text(json.dumps(data,indent=2)+'\n')
