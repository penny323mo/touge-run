"""Evaluate triangle-to-triangle clearance. Pass the terrain NPZ path."""
import sys
from pathlib import Path
import numpy as np
import shapely as sh

def planes(tri,idx,xz):
    # Independent barycentric interpolation in the XZ plane.
    a,b,c=tri[idx].transpose(1,0,2)
    e=b-a
    f=c-a
    q=xz-a[:,[0,2]]
    det=e[:,0]*f[:,2]-e[:,2]*f[:,0]
    assert np.min(abs(det))>1e-9
    w=(q[:,0]*f[:,2]-q[:,1]*f[:,0])/det
    v=(q[:,1]*e[:,0]-q[:,0]*e[:,2])/det
    return a[:,1]+w*e[:,1]+v*f[:,1]

def compute(road,paint):
    # Pair intersections remove ambiguity at a deck vertex or crease.
    road=road.astype('f4').astype('f8')
    paint=paint.astype('f4').astype('f8')
    box=paint[:,:,[0,2]]
    xy=road[:,:,[0,2]]
    ready=((xy.max(1)>=box.min((0,1)))&(xy.min(1)<=box.max((0,1)))).all(1)
    road=road[ready]
    g=sh.polygons(sh.linearrings(xy[ready]))
    h=sh.polygons(sh.linearrings(box))
    i,j=sh.STRtree(g).query(h,predicate='intersects')
    overlaps=sh.intersection(h[i],g[j])
    p,k=sh.get_coordinates(overlaps,return_index=True)
    offset=planes(paint,i[k],p)-planes(road,j[k],p)
    size=sh.area(h)
    delta=size-np.bincount(i,weights=sh.area(overlaps),minlength=len(paint))
    return dict(checks=len(offset),area=size.sum(),missing=np.maximum(0.,delta).sum(),duplicate=np.maximum(0.,-delta).sum(),gap_min=offset.min(),gap_max=offset.max(),error=np.max(abs(offset-.018)),uncovered=(delta>1e-7).sum(),max_missing=delta.max(),gap_bad=(abs(offset-.018)>.0001).sum(),min_area=size.min(),paint=len(paint))

def report(stats):
    print('PAINT %d faces %.6f m2, checked %d plane intersection vertices, lift %.4f..%.4f mm, error %.5f mm; missing %.8f m2 on %d faces, duplicate %.8f m2, min face %.8g m2'%(
        stats['paint'],stats['area'],stats['checks'],1000*stats['gap_min'],1000*stats['gap_max'],1000*stats['error'],stats['missing'],stats['uncovered'],stats['duplicate'],stats['min_area']))

def check(stats):
    assert stats['error']<.0001,stats
    assert stats['missing']<.0002,stats
    assert stats['duplicate']<.0002,stats
    assert stats['min_area']>8.e-7,stats

def array(f):
    with np.load(f) as pack:
        p,c,i=pack['p'],pack['c'],pack['i']
        kinds=c[i[:,0],3]
        tri=p[i]
        assert np.isfinite(tri).all()
        print('terrain',str(Path(f).name),'kind counts',np.unique(kinds,return_counts=True))
        return tri,kinds

if __name__=='__main__':
    tri,kinds=array(sys.argv[1])
    out=compute(tri[kinds==5],tri[kinds==8])
    report(out)
    check(out)
    print('PASS actual terrain paint')
