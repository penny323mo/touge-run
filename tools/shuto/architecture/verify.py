"""Audit the exported C1 arrays and the entire exposed carriageway in plan."""
import argparse
from pathlib import Path
import json
import numpy as np
import shapely as sh

from build import digest, LAYERS
from finishes import FACADE
from prepare import Course
from scan import road

CELL_SIZE = {'district':220, 'landmarks':255, 'skyline':650}


def lane_faces(centre, route):
    # Use the surveyed full width and normal at both ends of every sample.
    # Include either end of a tunnel transition where a player can see out.
    points, xz, _, _ = road(centre)
    tangent = np.roll(xz,-1,axis=0)-np.roll(xz,1,axis=0)
    tangent[[0,-1]]=xz[1]-xz[-2]
    r = tangent[:,::-1]*[-1.,1.]
    r /= np.linalg.norm(r,axis=1)[:,None]
    delta = r*(points[:,4,None]*.5+.75)
    left, right = xz-delta, xz+delta
    faces = np.stack([left[:-1], right[:-1], right[1:], left[1:]],axis=1)
    stations = np.flatnonzero(route.open[:-1] | route.open[1:])
    return stations, sh.STRtree(sh.polygons(faces[stations]))


def clearance(triangles, stations, tree, route):
    # Collision-free in XZ guarantees the entire 5.3 m prism is clear even
    # where the surveyed deck camber or a story height is approximate.
    # The convex hull covers the full projection, also for vertical walls.
    hits = 0
    nearest = None
    for j in range(0,len(triangles),20000):
        xz = triangles[j:j+20000, :, :][:,:,[0,2]]
        plans = sh.convex_hull(sh.linestrings(xz))
        a,b = tree.query(plans,predicate='dwithin',distance=3.)
        if not len(a):
            continue
        distances = sh.distance(plans[a], tree.geometries[b])
        hits += int((distances==0).sum())
        k = int(np.argmin(distances))
        candidate = (float(distances[k]), int(j+a[k]), int(stations[b[k]]))
        if nearest is None or candidate<nearest:
            nearest = candidate
    if hits:
        raise ValueError(('C1 road prism', hits, float(route.s[nearest[2]]),
                          triangles[nearest[1]].round(2).tolist()))
    return dict(overlaps=hits, extra_horizontal_m=round(nearest[0],4) if nearest else '>3',
                nearest_station_m=float(route.s[nearest[2]]) if nearest else None)


def audit(folder, route, stations, tree, layer, expected):
    path = folder/(layer+'.npz')
    assert digest(path)==expected['sha256']
    with np.load(path,allow_pickle=False) as data:
        assert set(data)=={'p','n','c','uv','i'}
        p,n,uv,col,i=[data[k] for k in ('p','n','uv','c','i')]
    assert n.shape==p.shape==(expected['vertices'],3)
    assert uv.shape==(len(p),2) and col.shape==(len(p),4)
    assert i.dtype==np.int32 and i.shape==(expected['faces'],3)
    assert all(arr.dtype==np.float32 and np.isfinite(arr).all() for arr in (p,n,col,uv))
    assert 0<=i.min()<=i.max()<len(p)
    assert 0<=col.min() and col[:,:3].max()<=1
    assert set(np.unique(col[:,3])).issubset(set(range(13)) | FACADE.keys())
    assert np.all(np.ptp(col[i,3],axis=1)==0)
    assert np.max(abs(np.linalg.norm(n,axis=1)-1.)) < 2.e-5
    corners=p[i]
    cross = np.cross(corners[:,1]-corners[:,0],corners[:,2]-corners[:,0])
    area2 = np.linalg.norm(cross,axis=1)
    assert np.min(area2)>1.e-4
    dot = np.einsum('ij,ikj->ik',cross/area2[:,None],n[i])
    assert dot.max() < -.9999
    size = CELL_SIZE[layer]
    key = np.floor(corners.mean(axis=1)[:,[0,2]]/size).astype(int)
    keys, counts = np.unique(key,axis=0,return_counts=True)
    # Estimate batches intersecting a 500 m circle at the start. This is an
    # uncropped diagnostic independent of the game's per-layer draw ranges.
    delta = np.maximum(0,abs((keys+.5)*size-route.xz[0])-size*.5)
    near = np.linalg.norm(delta,axis=1)<=500.
    result = dict(vertices=len(p),faces=len(i),min_area_m2=float(area2.min()*.5),
        max_normal_dot=float(dot.max()),material_faces=np.bincount(col[i[:,0],3].astype(int),minlength=28).tolist(),
        cell_size_m=size,cells=len(keys),heaviest_cell=int(counts.max()),
        start_500m_cells=int(near.sum()),start_500m_faces=int(counts[near].sum()),
        clearance=clearance(corners,stations,tree,route))
    print(layer,result,flush=True)
    return result


def check(centre, profile, folder):
    build = json.loads((folder/'architecture.json').read_bytes())
    assert digest(centre)==build['centre'] and digest(profile)==build['elevation']
    route = Course(centre,profile)
    stations, tree = lane_faces(centre,route)
    layers = {name:audit(folder,route,stations,tree,name,build['layers'][name])
              for name in LAYERS.values()}
    assert sum(r['faces'] for r in layers.values())==build['faces']
    assert 300000<=build['faces']<=440000
    for layer in ('district','skyline'):
        rows = build['layers'][layer]
        families = {int(k):v for k,v in rows['facade_families'].items()}
        assert set(families)==set(FACADE) and sum(families.values())==rows['buildings']
        assert all(layers[layer]['material_faces'][i]>0 for i in FACADE)
    tower = next(site for site in build['sites'] if site['id']=='7aff4a51')
    assert abs(tower['height_m']-333.)<.05
    result = dict(layers=layers,exposed_intervals=len(stations),all_intervals=len(route.s)-1,
                  lane_margin_m=.75,clearance_height_m=5.3,
                  start_500m_faces=sum(r['start_500m_faces'] for r in layers.values()))
    (folder/'architecture_check.json').write_text(json.dumps(result,indent=2,sort_keys=True)+'\n')
    print('clear intervals',len(stations),'of',len(route.s)-1)


if __name__=='__main__':
    if not __debug__:
        raise RuntimeError('Run validation without -O')
    p = argparse.ArgumentParser(description=__doc__)
    for k in ('centre','profile','folder'):
        p.add_argument(k,type=Path)
    check(**vars(p.parse_args()))
