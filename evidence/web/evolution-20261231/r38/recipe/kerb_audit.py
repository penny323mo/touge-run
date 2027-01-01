"""Top and buried toe clearance against triangulated terrain."""
from mesh_audit import compute,planes,array,sh,np
import sys

def evaluate(road,concrete):
    concrete=concrete.astype('f4').astype('f8')
    road=road.astype('f4').astype('f8')
    n=np.cross(concrete[:,2]-concrete[:,0],concrete[:,1]-concrete[:,0])
    ny=n[:,1]/np.linalg.norm(n,axis=1)
    top=concrete[ny>.96]
    data=compute(road,top)
    p=concrete.reshape(-1,3)
    xy=p[:,[0,2]]
    uniq,k=np.unique(xy,axis=0,return_inverse=True)
    hi=np.full(len(uniq),-np.inf)
    lo=np.full(len(uniq),np.inf)
    np.maximum.at(hi,k,p[:,1])
    np.minimum.at(lo,k,p[:,1])
    low=((hi[k]-lo[k]>.16)&(p[:,1]==lo[k])).reshape(-1,3)
    edges=np.stack((k.reshape(-1,3),np.roll(k.reshape(-1,3),-1,axis=1)),axis=2)[low&np.roll(low,-1,axis=1)]
    edges=np.unique(np.sort(edges,axis=1),axis=0)
    xy=uniq[edges]
    path=sh.linestrings(xy)
    h=road[:,:,[0,2]]
    sel=((h.max(1)>=xy.min((0,1)))&(h.min(1)<=xy.max((0,1)))).all(1)
    road=road[sel]
    ground=sh.polygons(sh.linearrings(h[sel]))
    i,j=sh.STRtree(ground).query(path,predicate='intersects')
    parts=sh.intersection(path[i],ground[j])
    q,idx=sh.get_coordinates(parts,return_index=True)
    a=xy[i[idx],0]
    d=xy[i[idx],1]-a
    u=((q-a)*d).sum(1)/(d*d).sum(1)
    v=lo[edges[i[idx]]]
    dy=v[:,0]+(v[:,1]-v[:,0])*u-planes(road,j[idx],q)
    loss=sh.length(path)-np.bincount(i,weights=sh.length(parts),minlength=len(path))
    print('KERB top %d faces %.2f..%.2f mm, missing %.7f m2, toe %d edges %.2f..%.2f mm, missing %.7f m'%(len(top),data['gap_min']*1000,data['gap_max']*1000,data['missing'],len(edges),dy.min()*1000,dy.max()*1000,np.maximum(loss,0).sum()))
    return data,dy,loss

def check(result):
    data,dy,loss=result
    assert data['missing']<2.e-4 and np.maximum(loss,0).sum()<2.e-4
    assert data['gap_min']>.025 and dy.max()<0.

if __name__=='__main__':
    tri,kinds=array(sys.argv[1])
    check(evaluate(tri[np.isin(kinds,[5,3,1,0])],tri[kinds==9]))
    print('PASS actual terrain kerb')
