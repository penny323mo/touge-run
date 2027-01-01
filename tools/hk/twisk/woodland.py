"""Deterministic broadleaf groves and light gaps. All roots land on exported faces."""
from collections import defaultdict
import csv

import numpy as np
import shapely as sh

import cuttings
from forest_edge import registered_edge
from geo import local, rows, smooth, unit
from landscape import waves


def grove_cover(s):
    # Deliberate contrast between terraced villages, woodland, the saddle and Shek Kong.
    return np.interp(s,
        [0,280,630,1090,1380,1690,1880,2300,2670,3000,3340,4060,4270,4490,4680,
         5100,5700,6010,6180,6380,6500,6565,6680,7000,7350,7440,7590,8270,8880,
         9390,9680,10000,10500,11060,11437],
        [.14,.24,.73,.52,.72,.84,.49,.56,.79,.62,.97,.87,.54,.21,.45,
         .83,.98,.92,.6,.43,.69,.51,.78,.92,.83,.64,.94,.87,.94,
         .83,.43,.68,.72,.4,.22])


def trees(road, ground, sites, study):
    rng = np.random.default_rng(460124)
    # Draw groves first, then individual trees around each parent position.
    # A second, wider stratum follows the descending banks into the valley.
    centres = 5550
    parent = np.repeat(np.arange(centres),rng.integers(4,11,centres))
    count = len(parent)
    seed_s = rng.uniform(0.,road.length,centres)[parent]+rng.normal(0,5.15,count)
    side = rng.choice([-1,1],centres)[parent]
    f = road.frame(seed_s)
    stratum = rng.choice([0,1,2],centres,p=[.664,.204,.132])
    band = np.choose(stratum,[rng.uniform(4.1,11.8,centres),rng.uniform(11.8,24.,centres),
                              rng.uniform(24.,60.,centres)])
    gap = np.maximum(2.8,band[parent]+rng.normal(0,2.9,count))
    q = f.at(side*(f.w+gap))
    s,off = road.closest(q)
    f = road.frame(s)
    gap = abs(off) - f.w
    y,n = ground.sample(q,normals=True)
    x,z = q.T
    patch = waves(x*.41,z*.41)
    detail = waves(2.9*x,2.9*z)
    brush = (gap < 5.2) & (rng.random(count) < .24)
    # At least a narrow strip of sky must remain over the cutting at the crest.
    saddle = smooth(s,6320,6500)*(1-smooth(s,6600,6750))
    rise = y-f.y
    broad = rng.uniform(.72,1.15,centres)[parent]
    tall = (rng.uniform(6.5,14.7,count) + patch*2.2 + detail*1.15 -
            2.1*saddle - 1.4*smooth(rise,5,21) + 1.9*smooth(-rise,3,17))
    h = np.where(brush,rng.uniform(3.,5.8,count),np.clip(tall,4.4,17.4))
    width = h*broad*rng.uniform(.79,1.15,count)*(1.+.25*brush)
    # On an uphill ledge the lowest limbs can be above the entire road
    # envelope. Test every nearby road triangle, including the next hairpin.
    # Re-use the crown mesh proportions from tools/art/grove/stand.cpp.
    reach = np.minimum(np.maximum(width*1.18,h*.99),16.7)
    ceiling = road.crown_ceiling(q,reach*.635+.07)
    high = ((rise>2.)&(gap>3.8)&(grove_cover(s)>.36)&(saddle<.61)&
            (y+.15*h>ceiling+5.58)&np.isfinite(ceiling))
    width = np.where(high,reach,np.minimum.reduce([width*1.08,(gap-.89)*1.60,np.full(count,15.4)]))
    h = np.minimum(h, width*rng.uniform(1.10,1.68,count))
    # Cover also thins out on exposed rock faces. No plantations over gully mouths.
    density = (grove_cover(s)**.71)*(.98+.31*patch+.24*detail)
    density *= (.72+.28*smooth(n[:,1],.45,.74))
    ok = ((rng.random(count)<density+.23*high) & (width>2.1) & (h>2.7) & (n[:,1]>.37) &
          (rise > -32.) & (rise < 39.) & (s>9.) & (s < road.length-8.))
    # Buildings, paths, bus roofs, pavilion sightlines and mapped lamp poles all
    # reserve room before the variable-radius crown spacing pass.
    lamps = [local([float(r["e"]),float(r["n"])]) for r in rows(study/"survey/nearby.csv")
             if r["type"]=="LPO"]
    # The crown can extend over a low retaining wall from a high root, but
    # keep both strata clear of the marker, bus shelters and stop entrances.
    reserved = [p for p in sites.clear if not any(p is c for c in sites.retaining)]
    exclusion = sh.STRtree(reserved+list(sh.points(np.asarray(lamps))))
    indices = np.where(ok)[0]
    points = sh.points(q[indices])
    nearest = exclusion.nearest(points)
    free = sh.distance(points,exclusion.geometries[nearest])
    indices = indices[free > (width[indices]*.51 + .22)]
    # Replenish foreground gaps before the valley/backdrop pass. Skip stems
    # on the actual face of the retaining wall on either side.
    walls = sh.STRtree(sites.retaining)
    pts = sh.points(q[indices])
    wall_distance = sh.distance(pts,walls.geometries[walls.nearest(pts)])
    indices = indices[wall_distance > .51]
    priority = rng.uniform(0,1,len(indices))-.32*high[indices]-.18*(gap[indices]<12)
    indices = indices[np.argsort(priority,kind="stable")]
    cells = defaultdict(list)
    chosen = []
    for k in indices:
        ix,iz = int(np.floor(x[k]/10)),int(np.floor(z[k]/10))
        neighbours = (j for a in range(ix-1,ix+2) for b in range(iz-1,iz+2)
                      for j in cells.get((a,b),()))
        # Overlap the edges of neighbouring crowns without collapsing tree trunks together.
        if any((x[j]-x[k])**2 + (z[j]-z[k])**2 < (.165*(width[j]+width[k])+.46)**2
               for j in neighbours):
            continue
        cells[ix,iz].append(k)
        chosen.append(k)
    selected = np.array(chosen[:9620],dtype=int)
    # The outlook retains a small grove immediately behind the pavilion. Keep
    # the approach open and lift the far crowns above the crest of the bank.
    border = np.array([[7402,27.5,13.4,7.2],[7405,31.,14.7,8.1],[7408.5,28.5,10.8,6.3],
                       [7411.8,32.,12.4,7.7],[7414.8,27.9,9.45,6.7],[7417.5,30.4,11.65,6.9],
                       [7420.6,28.6,13.9,7.4],[7423.5,31.5,14.6,7.9],[7425.4,28.2,12.1,6.1]])
    fringe = road.frame(border[:,0]).at(-border[:,1])
    for a,diameter in zip(fringe,border[:,3]):
        delta = np.linalg.norm(q[selected]-a,axis=1)
        selected = selected[delta>.32*(diameter+width[selected])+.48]
    idx = selected
    hue = np.clip(.51+.3*patch+.24*detail+rng.normal(0,.13,count)+.075*brush,0,1)
    value = rng.uniform(.77,1.,centres)[parent]-.044*smooth(y,180,540)
    rgb = value[:,None]*np.column_stack([.753+.27*hue, .906+.104*hue, .918-.28*hue])
    out = np.column_stack([x,y,z,h,width,rng.uniform(0,2*np.pi,count),np.clip(rgb,0,1)])[idx]
    planted = np.column_stack([fringe[:,0],ground.sample(fringe),fringe[:,1],border[:,2:],
                               rng.uniform(0,2*np.pi,len(border)),
                               rng.uniform([.74,.82,.59],[.94,.978,.83],(len(border),3))])
    out = np.vstack([out,planted])
    # The longitudinal scatter stops at the timing lines. Continue woodland behind
    # the two feeder streets, filtering the same roofs and pavement as on-course.
    reserved = sh.STRtree(sites.clear+[sh.Point(p).buffer(w*.35)
                                       for p,w in zip(out[:,[0,2]],out[:,4])])
    nursery = []
    for end in (road.frame(0),road.frame(road.length)):
        sign = -1 if end.s==0 else 1
        for side_pos in np.arange(-90,90,8.3):
            for extension in np.arange(9,87,8.3):
                if rng.random()>.49:
                    continue
                coord = end.at(side_pos+rng.uniform(-2.,2.))
                coord += end.forward*sign*(extension+rng.uniform(-2.,2.))
                h0 = rng.uniform(5.4,12.2)
                w0 = rng.uniform(.49,.72)*h0
                site = sh.Point(coord)
                if reserved.geometries[reserved.nearest(site)].distance(site) < w0*.54+.42:
                    continue
                at,delta = road.closest(coord)
                if abs(delta)<np.interp(at,road.s,road.w)+w0*.63+1.35:
                    continue
                grade,normal = ground.sample(coord,normals=True)
                if normal[1]>.67:
                    nursery.append([coord[0],grade,coord[1],h0,w0,rng.uniform(0,2*np.pi),
                                    rng.uniform(.74,.95),rng.uniform(.81,.98),rng.uniform(.6,.85)])
    if nursery:
        out = np.vstack([out,nursery])
    out,register = registered_edge(road,ground,exclusion,walls,out)
    chainage,side = road.closest(out[:,[0,2]])
    limits = np.interp(chainage,road.s,road.w)
    # young_trees counts the original short-tree seeds before substitution.
    metrics = {"trees":len(out), "register":register, "young_trees":int(np.sum(brush[idx])),
               "within_15m_of_edge":int(np.sum(abs(side)-limits<=15)),
               "median_width_m":round(float(np.median(out[:,4])),2),
               "left":int(np.sum(side<0)), "right":int(np.sum(side>0)),
               "max_visual_overhang_m":round(float(np.max(out[:,4]*.5+limits-abs(side))),3),
               "median_height_m":round(float(np.median(out[:,3])),2),
               "counts_per_km":np.bincount((chainage/1000).astype(int),minlength=12).tolist()}
    out = out[np.argsort(chainage,kind="stable")]
    return out,metrics


def contact_shade(arrays, trees):
    """Soft local contact shade, independent of sun direction and time of day."""
    p = arrays["p"]
    eligible = np.where(np.isin(arrays["c"][:,3],[1,2,7]))[0]
    nearest = sh.STRtree(sh.points(trees[:,[0,2]])).nearest(sh.points(p[eligible][:,[0,2]]))
    d = np.linalg.norm(p[eligible]-trees[nearest,:3],axis=1)
    shade = 1.-.24*(1-smooth(d,.35,trees[nearest,4]*.87))
    arrays["c"][eligible,:3] *= shade[:,None]


def save_trees(path, tree_data):
    temp = path.with_suffix(".csv.part")
    with temp.open("w",newline="",encoding="ascii") as stream:
        writer = csv.writer(stream,lineterminator="\n")
        writer.writerow("x y z height width turn r g b".split())
        writer.writerows([[f"{v:.5f}" for v in point] for point in tree_data])
    temp.replace(path)


def root_flares(mesh, road, ground, trees):
    """Extend the downhill bark into the bank without moving any survey transform."""
    mesh.section = "root_flares"
    rng = np.random.default_rng(906531)
    q = trees[:,[0,2]]
    y,n = ground.sample(q,normals=True)
    s,off = road.closest(q)
    frame = road.frame(s)
    gap = abs(off)-frame.w
    stem_r = trees[:,4]*.028
    # Only flares on a visible downhill side. A vertical cylinder with its
    # bottom at the ground centre can expose a straight edge on a steep bank.
    facing = unit(frame.xz-q)
    slope = np.sum(n[:,[0,2]]*facing,axis=1)/n[:,1]
    exposed = stem_r*slope
    keep = np.where((gap<16.)&(y-frame.y>-.48)&(y-frame.y<15.)&(exposed>.081))[0]
    if not len(keep):
        return 0
    downhill = unit(n[keep][:,[0,2]])
    across = np.column_stack([-downhill[:,1],downhill[:,0]])
    bearing = np.array([-1.74,-.56,.56,1.74])+rng.uniform(-.09,.09,(len(keep),4))
    ray = (downhill[:,None]*np.cos(bearing[:,:,None])+across[:,None]*np.sin(bearing[:,:,None]))
    foot_width = rng.uniform(1.26,1.53,(len(keep),4))
    edge = q[keep,None] + ray*(stem_r[keep,None]*foot_width)[:,:,None]
    surface = ground.sample(edge.reshape(-1,2)).reshape(-1,4)
    bottom = np.minimum(y[keep,None]-.14,surface-.115)
    # Check the inner thirds of the foot as well. A sharp crease under a
    # root can sit lower than the plane through its two end samples.
    for t in (1/3,2/3):
        middle = edge[:,1:]*t+edge[:,:-1]*(1-t)
        held = ground.sample(middle.reshape(-1,2)).reshape(-1,3)
        gap = np.maximum(0,bottom[:,1:]*t+bottom[:,:-1]*(1-t)-held+.06)
        bottom -= np.maximum(np.pad(gap,((0,0),(1,0))),np.pad(gap,((0,0),(0,1))))
    lower = np.stack([edge[:,:,0],bottom,edge[:,:,1]],axis=2)
    # The upper ends narrow inside the trunk, so a small sink at bake time
    # will not create a detached collar. The splay is deliberately asymmetric.
    head = q[keep,None]+ray*(stem_r[keep,None,None]*.57)
    crest = y[keep,None]+np.minimum(trees[keep,3,None]*.048,.485)*rng.uniform(.73,1.,(len(keep),4))
    upper = np.stack([head[:,:,0],crest,head[:,:,1]],axis=2)
    for k in range(len(keep)):
        tint = np.array([.121,.082,.045])*rng.uniform(.72,1.12)
        for j in range(3):
            facing = ray[k,j]+ray[k,j+1]
            mesh.patch([lower[k,j],lower[k,j+1],upper[k,j+1],upper[k,j]],
                       [facing[0],0.,facing[1]],tint*rng.uniform(.83,1.035),0,
                       shade=(.36,.46,.91,.80))
    return len(keep)


def verge_plants(mesh,road,ground,sites):
    """Small wind-bent grass sprays, grouped on verges clear of the pavement."""
    rng = np.random.default_rng(90771)
    mesh.section = "verge_plants"
    centres = rng.uniform(80,road.length-30,495)
    count = 6
    source = road.frame(np.repeat(centres,count)+rng.normal(0.,.49,len(centres)*count))
    gap = np.repeat(rng.uniform(1.94,4.55,len(centres)),count)+rng.normal(0.,.27,len(source.s))
    seeds = source.at((source.w+gap)*np.repeat(rng.choice([-1,1],len(centres)),count))
    s,off = road.closest(seeds)
    h,n = ground.sample(seeds,normals=True)
    frames = road.frame(s)
    q = sh.points(seeds)
    blocked = sh.STRtree(sites.clear)
    free = sh.distance(q,blocked.geometries[blocked.nearest(q)])
    keep = ((abs(off)>frames.w+1.73)&(free>.58)&(n[:,1]>.43)&(abs(h-frames.y)<6.8))
    # Keep whole tufts of varying sizes. No large isolated radial fans.
    chosen = []
    for k,group in enumerate(keep.reshape(-1,count)):
        if group.sum()>=3 and rng.random()<grove_cover(centres[k]):
            chosen.extend(k*count+np.where(group)[0][:rng.integers(3,7)])
            if len(chosen)>=510:
                break
    for j in chosen:
        x,z = seeds[j]
        root = np.array([x,h[j]-.03,z])
        toward = unit(np.array([frames.xz[j,0]-x,1.,frames.xz[j,1]-z]))
        across = unit(np.cross(toward,n[j]))
        rise = unit(.33*n[j]+[0.,.67,0.])
        height = rng.uniform(.112,.294)
        grass = np.array([.109,.148,.056]) if h[j]<390 or rng.random()<.73 else np.array([.162,.144,.074])
        for t in rng.uniform(-.82,.82,5):
            size = height*rng.uniform(.68,1.07)
            tip = .83+rng.uniform(-.16,.16)
            spread = across*rng.uniform(.005,.012)
            wind = (across*(.32+t)+toward*rng.uniform(.12,.59))*size
            base = root+wind*.075
            mid = base+wind*.33+rise*(size*.62)
            end = base+wind+rise*(size*tip)
            tint = grass*rng.uniform(.67,1.19)
            mesh.patch([base-spread*.51,base+spread*.51,mid+spread,mid-spread],
                       toward,tint,0,shade=(.32,.36,.85,.91))
            mesh.patch([mid-spread,mid+spread,end],toward,tint,0,shade=(.91,.85,1.12))
    return len(chosen)


def understory(road,ground,sites,canopy):
    """Low, broad masses under the canopy, roots at terrain contact, no long stem."""
    rng = np.random.default_rng(725134)
    count = 5250
    cluster = np.repeat(np.arange(count),rng.integers(4,11,count))
    size = len(cluster)
    side = rng.choice([-1.,1.],count)
    along = rng.uniform(16.,road.length-14.,count)
    # Open patches interrupt dense roadside thickets, with a secondary woodland edge.
    edge = 2.36+rng.power(.43,count)*9.67
    frame = road.frame(along[cluster]+rng.normal(0.,2.41,size))
    gaps = np.maximum(1.86,edge[cluster]+rng.normal(0.,.92,size))
    q = frame.at(side[cluster]*(frame.w+gaps))
    s,off = road.closest(q)
    f = road.frame(s)
    gap = abs(off)-f.w
    y,n = ground.sample(q,normals=True)
    blocked = sh.STRtree(sites.clear)
    pts = sh.points(q)
    free = sh.distance(pts,blocked.geometries[blocked.nearest(pts)])
    grown = sh.STRtree(sh.points(canopy[:,[0,2]]))
    distance = sh.distance(pts,grown.geometries[grown.nearest(pts)])
    noise = waves(q[:,0]*.74,q[:,1]*.74)
    radius = rng.uniform(1.02,2.57,count)[cluster]*rng.uniform(.72,1.19,size)
    width = np.minimum.reduce([radius*2.,(gap-.90)*1.60,(free-.04)*1.86,np.full(size,4.8)])
    height = np.minimum(width*rng.uniform(.45,.91,size),rng.uniform(1.85,3.3,size))
    shade = np.clip(.32+.44*noise+rng.uniform(-.19,.19,count)[cluster],0,1)
    tint = (np.array([.71,.825,.67])+shade[:,None]*[.255,.16,.015])
    cover = (.27+.87*grove_cover(s))*(.97+.36*noise)
    cover *= 1.+.23*(gap<4.75)
    valid = ((width>1.2)&(height>.57)&(n[:,1]>.29)&(distance>.34)&
             (y-f.y>-13.5)&(y-f.y<16.5)&(rng.random(size)<cover))
    # Leave a traced channel and its dipping banks visible under each bridge.
    valid &= ~((gap<2.67)&(n[:,1]<.69))
    keep = []
    cells = defaultdict(list)
    for k in np.where(valid)[0]:
        x,z = q[k]
        ix,iz = int(np.floor(x/3)),int(np.floor(z/3))
        neighbours = (j for a in range(ix-1,ix+2) for b in range(iz-1,iz+2)
                      for j in cells.get((a,b),()))
        if any((q[j,0]-x)**2+(q[j,1]-z)**2 < (.203*(width[j]+width[k])+.092)**2
               for j in neighbours):
            continue
        cells[ix,iz].append(k)
        keep.append(k)
    idx = np.array(keep[:13900],dtype=int)
    out = np.column_stack([q[:,0],y,q[:,1],height,width,rng.uniform(0,2*np.pi,size),tint])[idx]
    return out[np.argsort(s[idx],kind="stable")]


def bench_scrub(road,ground,sites,canopy,shrubs):
    """Sporadic shrubs rooted on the berm, not a hedge on a steep cut.

    GEO report 200 plates 4, 5, 12 and 13. Keep the remediated face mostly
    bare, and the 200 mm channel on the inside of the tread unobstructed.
    """
    roots = shrubs[:,[0,2]]
    s,off = road.closest(roots)
    gap = off-road.frame(s).w
    foot,_,_,first = cuttings.section(s)
    lower = (s>53.)&(s<129.)&(gap>foot+.35)&(gap<foot+first*cuttings.RUN-.52)
    # Retain an occasional small isolated clump in a rock crevice.
    thin = lower & (np.sin(2.31*s)<-.74)
    shrubs[thin,3:5] *= .58
    retained = shrubs[~lower|thin]
    rng = np.random.default_rng(362200)
    groups = [(54,57),(63,70),(73,75),(82,85),(90,102),(106,112),(114,125),(126,129)]
    ts = np.hstack([rng.uniform(left,right,int((right-left)*2.75)) for left,right in groups])
    frame = road.frame(ts)
    foot,_,_,knee = cuttings.section(ts)
    pts = frame.at(frame.w+foot+knee*cuttings.RUN+rng.uniform(.04,.58,len(ts)))
    y,normal = ground.sample(pts,normals=True)
    occupied = sh.STRtree(sites.clear)
    coords = sh.points(pts)
    free = sh.distance(coords,occupied.geometries[occupied.nearest(coords)])
    thicket = retained[:,[0,2]]
    trunks = canopy[:,[0,2]]
    added = []
    for j,p in enumerate(pts):
        w = rng.uniform(1.06,2.18)
        h = w*rng.uniform(.38,.79)
        if normal[j,1]<.52 or free[j]<.63*w+.15:
            continue
        if np.any(np.linalg.norm(thicket-p,axis=1)<.23*(w+retained[:,4])+.15):
            continue
        if np.any(np.linalg.norm(trunks-p,axis=1)<.61+.042*canopy[:,4]):
            continue
        if any(np.hypot(p[0]-u[0],p[1]-u[2])<.235*(w+u[4])+.17 for u in added):
            continue
        tint = rng.uniform(.66,.97)
        added.append([p[0],y[j],p[1],h,w,rng.uniform(0.,2*np.pi),tint,.73+.21*tint,.67])
    if len(added)<16:
        raise ValueError("Lost berm shrubs")
    combined = np.vstack([retained,added])
    s,off = road.closest(combined[:,[0,2]])
    stats = {"shrubs":len(combined),"median_height_m":round(float(np.median(combined[:,3])),2),
             "within_8m_of_edge":int(np.sum(abs(off)-road.frame(s).w<8)),
             "route_counts_per_km":np.bincount((s/1000).astype(int),minlength=12).tolist(),
             "on_berm":len(added),"removed_on_batter":len(shrubs)-len(retained)}
    return combined[np.argsort(s,kind="stable")],stats
