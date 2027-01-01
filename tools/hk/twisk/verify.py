"""Independent checks against the published float32 mesh and actual race CSV."""
import argparse
import json
from pathlib import Path

import numpy as np
import shapely as sh

from earthworks import CUTS, keyed_edge
from geo import Road, rows
from landscape import Ground


LAYERS = ("terrain","hills","district","landmarks")


def require(condition, message):
    if not condition:
        raise ValueError(message)


def inspect_layer(path, terrain):
    with np.load(path,allow_pickle=False) as data:
        require(set(data.files)=={"p","i","n","uv","c"},f"{path.name} unexpected arrays")
        p,i,n,uv,c = (data[k] for k in ("p","i","n","uv","c"))
    for a,size in ((p,3),(n,3),(uv,2),(c,4)):
        require(a.shape==(len(p),size) and a.dtype==np.float32 and np.isfinite(a).all(),
                f"{path.name} bad vertex layout")
    require(i.ndim==2 and i.shape[1]==3 and i.dtype==np.int32 and i.min()>=0 and i.max()<len(p),
            f"{path.name} invalid indices")
    require(np.max(abs(np.linalg.norm(n,axis=1)-1))<2e-5, f"{path.name} non-unit normals")
    allowed = set(range(8 if terrain else 13))
    if path.name=="landmarks.npz":
        allowed.add(17)
    if path.name=="district.npz" and not terrain:
        allowed.update(range(22,33))
    require(np.all((c[:,:3]>=0)&(c[:,:3]<=1)) and set(np.unique(c[:,3]))<=allowed,
            f"{path.name} bad colour or material")
    require(np.all(c[i,3]==c[i[:,0],3,None]),f"{path.name} triangles crossing material codes")
    q = p[i].astype(float)
    a,b,d = q.transpose(1,0,2)
    cross = np.cross(b-a,d-a)
    alignment = np.einsum("ijk,ik->ij",n[i],cross)
    require(np.all(alignment<0),f"{path.name} clockwise winding or zero area failure")
    if terrain:
        require(np.all(cross[:,1]<0),f"{path.name} overhanging or inverted ground")
    mat,cnt = np.unique(c[i[:,0],3],return_counts=True)
    stats = {"vertices":len(p),"triangles":len(i),
             "materials":{str(int(k)):int(v) for k,v in zip(mat,cnt)},
             "min_normal_alignment":round(float(np.min(-alignment/np.linalg.norm(cross,axis=1)[:,None])),5)}
    return q,stats


def terrain_join(near,far,road):
    """Check TIN connectivity across material and visibility splits in exported coordinates."""
    q = np.concatenate([near,far])
    xyzs,index = np.unique(q.reshape(-1,3),axis=0,return_inverse=True)
    require(len(np.unique(xyzs[:,[0,2]],axis=0))==len(xyzs), "Multiple heights at same plan vertex")
    i = index.reshape(-1,3)
    edges = np.sort(np.vstack([i[:,[0,1]],i[:,[1,2]],i[:,[2,0]]]),axis=1)
    edges,times = np.unique(edges,axis=0,return_counts=True)
    rim = edges[times==1]
    require(np.max(times)==2 and len(xyzs)-len(edges)+len(i)==1,"Non-manifold edge or internal hole")
    require(np.all(np.unique(rim,return_counts=True)[1]==2),"Boundary edge degree failure")
    boundary = xyzs[np.unique(rim)][:,[0,2]]
    _,off = road.closest(boundary)
    require(abs(off).min()>4800.,"Gap in near terrain or near/far seam")
    ground = Ground(xyzs,i)
    require(sh.coverage_is_valid(ground.tree.geometries),"Invalid or overlapping triangles")
    return ground,{"unique_vertices":len(xyzs),"edges":len(edges),"boundary_edges":len(rim),
                   "min_rim_distance_m":round(float(abs(off).min()),2),"coverage_valid":True}


def heights(q,points):
    a,b,c = q.transpose(1,0,2)
    n = np.cross(b-a,c-a)
    return a[:,1] - np.sum((points-a[:,[0,2]])*n[:,[0,2]],axis=1)/n[:,1]


def exact_clearance(ground,road,extra):
    # On every overlap polygon the two heights differ by an affine function.
    # Its extrema occur at vertices, covering the interiors and seams, not just samples.
    ribbon = road.panels(extra)
    faces = sh.polygons(ribbon[:,:,[0,2]])
    r,t = ground.tree.query(faces,predicate="intersects")
    require(len(np.unique(r))==len(faces),"Uncovered course station")
    overlaps = sh.intersection(faces[r],ground.tree.geometries[t])
    xy,group = sh.get_coordinates(overlaps,return_index=True)
    road_y = heights(ribbon[r[group]],xy)
    top_y = heights(ground.p[ground.i[t[group]]].astype(float),xy)
    delta = road_y-top_y
    station = road.closest(xy[[delta.argmin(),delta.argmax()]])[0]
    error = abs(sh.area(overlaps).sum()-sh.area(faces).sum())
    require(error<1e-4,"Mismatch in clipped surface area")
    stats = {"extra_m":extra,"road_triangles":len(faces),"intersection_vertices":len(xy),
             "min_m":round(float(delta.min()),5),"max_m":round(float(delta.max()),5),
             "nearest_station":round(float(station[0]),3),"deepest_station":round(float(station[1]),3)}
    require(delta.min()>=.20 and delta.max()<=.40,f"Grading outside range {stats}")
    return stats


def check_objects(tris,ribbon):
    # Vertical wall projections collapse to line segments. Convex hulls retain these.
    plans = sh.convex_hull(sh.multipoints(tris[:,:,[0,2]]))
    _,distances = ribbon.query_nearest(plans,all_matches=False,return_distance=True)
    require(len(distances)==len(tris) and np.min(distances)>0,
            f"Solid crosses w + 0.75 m envelope ({np.sum(distances<=0)} faces)")
    return round(float(distances.min()),5)


def wall_faces(path,road):
    """Code 17 is exclusive to the two broad surfaces on each retaining panel."""
    with np.load(path,allow_pickle=False) as data:
        i,c = data["i"],data["c"]
        selected = i[c[i[:,0],3]==17]
        actual = data["p"][selected].astype(float)
        uv = data["uv"][selected]
    expected = []
    panels = 0
    for a,b,side in CUTS:
        f = road.frame(np.linspace(a,b,round((b-a)/2.62)+1))
        toe,lip,back = [f.at(side*(f.w+w)) for w in (1.43,1.81,2.74)]
        panels += len(f.s)-1
        for lo,hi in ((toe,lip),(lip,back)):
            expected.extend(np.stack([lo[:-1],lo[1:],hi[1:]],axis=1))
            expected.extend(np.stack([lo[:-1],hi[1:],hi[:-1]],axis=1))
    # The original strip winding is allowed to reverse after float32 rounding.
    def project(tris):
        return sorted(tuple(sorted(tuple(q) for q in tri)) for tri in tris)
    require(project(actual[:,:,[0,2]])==project(np.asarray(expected,dtype=np.float32)),
            "Material 17 outside the retaining faces or missing from coping")
    shared = np.unique(actual.reshape(-1,3),axis=0)
    pairs = np.column_stack([actual.reshape(-1,3),uv.reshape(-1,2)])
    require(len(shared)==len(np.unique(pairs,axis=0)),"Discontinuous metric UV on a retaining cut")
    return actual,panels


def check_banks(landmarks,ground,road):
    """Recover toe, front lip and buried back lip from the published float32 panels."""
    values = {}
    for x,y,z in landmarks.reshape(-1,3):
        values.setdefault((x,z),set()).add(y)
    min_depth = np.inf
    tested = 0
    for a,b,side in CUTS:
        frame = road.frame(np.linspace(a,b,round((b-a)/2.62)+1))
        for gap,depth in ((1.43,.075),(1.81,-.061),(2.74,.075)):
            plan = frame.at(side*(frame.w+gap)).astype(np.float32).astype(float)
            levels = [values.get(tuple(k)) for k in plan]
            require(all(levels),f"Missing earthwork edge at {a} m")
            height = np.array([(min if depth>0 else max)(v) for v in levels])
            fit = keyed_edge(ground,plan,height,depth)
            require(np.max(abs(fit-height))<1e-4,f"Unkeyed wall, station {a} m at gap {gap} m")
            margin = abs(ground.sample(plan)-height)
            min_depth = min(min_depth,margin.min())
            tested += len(plan)-1
    return {"cuts":len(CUTS),"edges_checked":tested,"min_vertex_overlap_or_lip_m":round(float(min_depth),5)}


def check_trees(path,ground,ribbon,road=None,limits=(7000,10000)):
    q = np.genfromtxt(path,delimiter=",",names=True)
    require(q.dtype.names==tuple("x y z height width turn r g b".split()),"Unknown tree layout")
    require(all(np.isfinite(q[k]).all() for k in q.dtype.names),"Non-finite tree field")
    require(all(np.all((q[k]>=0)&(q[k]<=1)) for k in ("r","g","b")),"Tree colour outside gamut")
    require(limits[0]<=len(q)<=limits[1] and np.min(q["width"])>0 and np.min(q["height"])>0,
            "Tree count or dimensions outside expected range")
    xz = np.column_stack([q["x"],q["z"]])
    roots = abs(ground.sample(xz)-q["y"])
    require(roots.max()<.001,"Tree root does not meet the real mesh")
    _,distance = ribbon.query_nearest(sh.points(xz),all_matches=False,return_distance=True)
    stats = {"trees":len(q),"max_root_error_m":round(float(roots.max()),7)}
    if road is None:
        margin = distance-q["width"]*.61
        require(margin.min()>0,"Understory intersects the race envelope")
        stats["min_shrub_clearance_m"] = round(float(margin.min()),5)
    else:
        # Upright native broadleaf, with a conservative extra margin for wind.
        # Up to 15 percent of its height the tree is only the basal trunk.
        radius = q["width"]*.615
        ceiling = road.crown_ceiling(xz,radius)
        high = np.isfinite(ceiling)
        under = q["y"][high] + .15*q["height"][high] - ceiling[high]
        require(np.all(under>5.3),"Low branches meet the race envelope")
        margin = distance - np.where(high,q["width"]*.135,radius)
        require(margin.min()>0,"Tree or basal trunk meets the race envelope")
        stats.update(overhead_crowns=int(np.sum(high)),
                     min_overhead_height_m=round(float(under.min()),5) if high.any() else None,
                     min_low_clearance_m=round(float(margin.min()),5))
    return stats


def sightlines(ground, road, study):
    checks = {}
    for row in rows(study/"survey/sight.csv"):
        a,b = float(row["start_s"]),float(row["end_s"])
        lateral = -float(row["left_m"])
        frames = road.frame([a,b])
        p,q = frames.at(lateral)
        t = np.linspace(0,1,int(np.ceil(np.linalg.norm(p-q)*4))+1)
        line = p+(q-p)*t[:,None]
        y = frames.y+[float(row["eye_m"]),float(row["target_m"])]
        terrain = ground.sample(line)
        s,off = road.closest(line)
        f = road.frame(s)
        surface = np.where(abs(off)<f.w,f.y,terrain)
        gap = np.min(y[0]+(y[1]-y[0])*t-surface)
        expected = float(row["terrain_clearance_m"])
        name = f"{a:g}-{b:g}"
        info = checks.setdefault(name,{"profiles":0,"matching_sign":0})
        info["profiles"] += 1
        info["matching_sign"] += int(np.sign(gap)==np.sign(expected))
        if lateral==0 and float(row["eye_m"])==1.2:
            info.update(model_gap_m=round(float(gap),2),field_reference_gap_m=round(expected,2))
    return checks


def check(study,road_path,out):
    road = Road(road_path)
    parts,stats = {},{}
    for name in LAYERS:
        parts[name],stats[name] = inspect_layer(out/(name+".npz"),name in ("terrain","hills"))
    total = sum(len(t) for t in parts.values())
    require(total<340000,"Scene triangle budget exceeded")
    g,topology = terrain_join(parts["terrain"],parts["hills"],road)
    sweep = [exact_clearance(g,road,extra) for extra in (0.,.75)]
    envelope = sh.STRtree(sh.polygons(road.panels(.75)[:,:,[0,2]]))
    objects = {name:check_objects(parts[name],envelope) for name in ("district","landmarks")}
    walls,panels = wall_faces(out/"landmarks.npz",road)
    contacts = check_banks(walls,g,road)
    contacts.update(panels=panels,material_17_faces=len(walls))
    groves = check_trees(out/"trees.csv",g,envelope,road)
    shrubs = check_trees(out/"understory.csv",g,envelope,limits=(5000,14000))
    sight = sightlines(g,road,study)
    require(sum(v["profiles"] for v in sight.values())==117 and
            all(v["profiles"]==v["matching_sign"] for v in sight.values()),
            "Visible/obstructed classification differs from the terrain survey")
    return {"triangle_total":total,"layers":stats,"topology":topology,"road_clearance":sweep,
            "solid_to_envelope_min_m":objects,"wall_contacts":contacts,"trees":groves,"understory":shrubs,"terrain_sightlines":sight}


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for arg in ("study","road","out"):
        parser.add_argument("--"+arg,type=Path,required=True)
    args = parser.parse_args()
    print(json.dumps(check(args.study,args.road,args.out),indent=2))
