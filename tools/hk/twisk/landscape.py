"""A single continuous, graded TIN, including both arms of every switchback."""
import numpy as np
import shapely as sh

from earthworks import key
from geo import ground_heights, smooth, unit, xyz


def plan_nodes(road, sites):
    rng = np.random.default_rng(18310)
    nodes = sites.works.nodes()
    # Offset samples can cross one another at a bend. They are sites for one
    # XY triangulation, never independent strips.
    for width,step in ((0,3.),(1.12,2.6),(1.94,2.6),(3.75,2.85),(6.15,3.4),
                       (9.4,4.2),(14.,5.3),(20.,6.8)):
        s = np.linspace(0,road.length,round(road.length/step)+1)
        f = road.frame(s)
        if width == 0:
            nodes.append(f.xz)
            continue
        for k in (-1,1):
            jitter = rng.uniform(-1,1,len(s)) * max(0,width-2.) * .06
            nodes.append(f.at(k*(f.w+width+jitter)))
    # Jittered bands break up the parallel-road pattern on banks and hillsides.
    line = road.line.simplify(.10)
    for low,high,step in ((26,61,6.7),(61,153,12.6),(153,390,26.),(390,975,53.),
                          (975,2260,94.),(2260,4160,165.),(4160,6600,242.)):
        zone = line.buffer(high).difference(line.buffer(low))
        sh.prepare(zone)
        x0,z0,x1,z1 = zone.bounds
        x,z = np.meshgrid(np.arange(x0,x1+step,step),np.arange(z0,z1+step,step))
        points = np.column_stack([x.ravel(),z.ravel()])
        points += rng.uniform(-.36,.36,points.shape)*step
        nodes.append(points[sh.contains_xy(zone,*points.T)])
    for end in (road.frame(0.),road.frame(road.length)):
        x,z = np.meshgrid(np.arange(-38.,40.,2.35),np.arange(-39.,39.,2.35))
        nodes.append(end.xz + np.column_stack([x.ravel(),z.ravel()]))
    for _,centre,w,d in sites.pavilions:
        x,z = np.meshgrid(np.arange(-w,w,1.25),np.arange(-d,d,1.25))
        nodes.append(centre + np.column_stack([x.ravel(),z.ravel()]))
    for path,w in sites.spurs:
        for k in (-1,0,1):
            nodes.append(sh.get_coordinates(path.offset_curve(k*w).segmentize(1.7)))
    nodes.append(sh.get_coordinates(sites.island.segmentize(1.7)))
    nodes.append(sh.get_coordinates(sites.feeder.boundary.segmentize(2.5)))
    for line in (sites.entry_street,sites.exit_street):
        nodes.append(sh.get_coordinates(line.segmentize(2.6)))
    for stop in sites.stops:
        frame = road.frame(np.arange(stop.s-stop.length*.5,stop.s+stop.length*.5+.5,2.))
        nodes.append(frame.at(stop.side * (frame.w + stop.apron(frame.s))))
    # Millimetre-like quantization keeps Delaunay sites and the float32 export identical.
    return np.unique(np.rint(np.vstack(nodes)*256).astype(np.int64), axis=0)/256.


def triangulate(xz):
    geometry = sh.delaunay_triangles(sh.multipoints(xz))
    tri = sh.get_coordinates(geometry).reshape(-1,4,2)[:,:3]
    idx = np.searchsorted(key(xz),key(tri))
    if not np.array_equal(xz[idx],tri):
        raise ValueError("Unexpected GEOS-generated vertices")
    a,b,c = tri.transpose(1,0,2)
    ab,ac = b-a,c-a
    signed = ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0]
    if np.any(signed == 0):
        raise ValueError("Flat XY triangle")
    idx[signed<0] = idx[signed<0,::-1]
    return idx.astype(np.int32)


class Ground:
    """Ray height on the exported triangles, also used to plant every tree."""
    def __init__(self, points, index):
        self.p = points
        self.i = index
        self.xz = points[:,[0,2]].astype(float)
        self.faces = self.xz[index]
        self.tree = sh.STRtree(sh.polygons(self.faces))
        a,b,c = self.p[self.i].astype(float).transpose(1,0,2)
        self.normals = unit(np.cross(c-a,b-a))
        if np.min(self.normals[:,1]) <= 0:
            raise ValueError("Ground face not upward after float32 encoding")

    def sample(self, xy, normals=False):
        xy = np.asarray(xy)
        vector = xy.ndim == 2
        pts = xy.reshape(-1,2)
        q,t = self.tree.query(sh.points(pts), predicate="covered_by")
        tri = np.full(len(pts),-1)
        tri[q] = t
        if np.min(tri) < 0:
            raise ValueError(f"{np.sum(tri<0)} points outside TIN")
        n = self.normals[tri]
        v = self.p[self.i[tri,0]]
        y = v[:,1] - np.sum(n[:,[0,2]]*(pts-v[:,[0,2]]),axis=1)/n[:,1]
        if not vector:
            y,n = y[0],n[0]
        return (y,n) if normals else y


def ground_mesh(road, sites, study, wide):
    xz = plan_nodes(road, sites)
    s,off = road.closest(xz)
    raw,stats = ground_heights(study, wide, xz, abs(off))
    y = sites.flatten(raw,xz,s,off,road)
    y = sites.works.grade(road,raw,y,xz,s,off)
    ground = Ground(xyz(xz,y).astype(np.float32), triangulate(xz))
    stats.update(vertices=len(xz),triangles=len(ground.i),
                 range_mPD=[round(float(y.min()),2), round(float(y.max()),2)])
    return ground, s, off, stats


def waves(x,z):
    return (.45*np.sin(.069*x+.033*z) + .32*np.sin(.14*z-.084*x) +
            .23*np.cos(.039*z+.019*x)*np.sin(.37*x+.08*z))


def terrain_arrays(ground, road, sites, s, off):
    """Index both visibility ranges from the same vertex lighting and shared edge."""
    p,i,n = ground.p, ground.i, ground.normals
    x,y,z = p.astype(float).T
    gap = abs(off)-np.interp(s,road.s,road.w)
    hill = smooth(y,430,820)
    brush = waves(x,z)
    fine = waves(4.9*x,4.9*z)
    distances = smooth(gap,45,350)
    steep = np.zeros((len(p),3))
    # Average unit face vectors. Giant far triangles must not dominate nearby slopes.
    for j in range(3):
        np.add.at(steep, i[:,j], n)
    vertex_normal = unit(steep)
    vegetation = (np.array([.235,.35,.172]) + hill[:,None]*[.17,.088,.024] +
                  brush[:,None]*[.082,.071,.029] + fine[:,None]*[.026,.035,.013])
    vegetation += distances[:,None]*[-.037,-.024,.018]
    vegetation *= np.clip(.86+.11*vertex_normal[:,1]-.035*vertex_normal[:,2],.62,1)[:,None]
    stone = (np.array([.48,.452,.394]) + brush[:,None]*[.10,.077,.065] +
             fine[:,None]*[.039,.033,.031])
    warm = np.array([.472,.406,.288]) + brush[:,None]*[.073,.084,.059]
    centre = np.mean(ground.xz[i],axis=1)
    d = gap[i].mean(axis=1)
    nv = vertex_normal[i,1].mean(axis=1)
    noise = brush[i].mean(axis=1)
    rugged = .49*n[:,1]+.51*nv
    mat = np.full(len(i),1,dtype=np.int32)
    mat[(rugged<.71+.048*noise)&(d<25)] = 2
    mat[(rugged<.62+.026*noise)&(d>=25)] = 2
    edge = gap[i].max(axis=1)
    gullies = sh.contains_xy(sites.works.chutes,*centre.T)
    mat[gullies] = 2
    mat[edge<2.12] = 3
    mat[(edge<2.12)&(rugged>.85)&(noise>.08)] = 7
    for _,centre_p,w,depth in sites.pavilions:
        mat[np.linalg.norm(centre-centre_p,axis=1)<max(w,depth)*.78] = 3
    mat[sh.contains_xy(sites.branches,*centre.T)] = 5
    mat[sh.contains_xy(sites.island,*centre.T)] = 1
    end_dist = np.linalg.norm(centre-sites.exit,axis=1)
    mat[sh.contains_xy(sites.feeder,*centre.T)] = 5
    mat[end_dist<4.85] = 1
    # A paved approach runs from the outlook bay to the pavilion steps.
    outlook = sites.verge(road,7406,7419,-1,12.5)
    mat[sh.contains_xy(outlook,*centre.T)] = 3
    mat[(y[i].max(axis=1)<.1)&(d>100)] = 4
    concrete = np.array([.491,.476,.43]) + fine[:,None]*[.036,.038,.033]
    asphalt = np.array([.272,.276,.27]) + fine[:,None]*[.018,.018,.016]
    # Tint on shared sites is continuous even across a rock/grass material switch.
    # This keeps diagonal triangulation edges out of the visible shoulder.
    turf = smooth(vertex_normal[:,1]-.06*brush, .56, .81)[:,None]
    hillside = stone*(1-turf)+vegetation*turf
    verge = smooth(brush,-.26,.41)[:,None]
    shoulder = concrete*(1-verge)+warm*verge
    transition = smooth(gap,1.52,2.75)[:,None]
    terrain_rgb = shoulder*(1-transition)+hillside*transition
    wet = sh.contains_xy(sites.works.chutes,*ground.xz.T)
    terrain_rgb[wet] = stone[wet]*[.51,.60,.63]
    palette = {1:terrain_rgb,2:terrain_rgb,3:shoulder,4:[.20,.35,.37],5:asphalt,7:shoulder}
    # Split at material seams and steep UV projection planes. Indexed normals
    # within a continuous surface are shared to avoid a low-poly faceted skyline.
    uv_axis = np.where((mat==2)&(n[:,1]<.62), np.where(abs(n[:,0])>abs(n[:,2]),1,2),0)
    codes = mat*3+uv_axis
    for name,mask in (("terrain",d<=195),("hills",d>195)):
        count = len(p)
        split, inverse = np.unique(i[mask].astype(np.int64) + codes[mask,None]*count, return_inverse=True)
        vert = split % count
        tri = inverse.reshape(-1,3)
        m,axis = (split//count)//3,(split//count)%3
        tint = np.empty((len(split),4))
        for k,colors in palette.items():
            use = m==k
            tint[use,:3] = colors[vert[use]] if isinstance(colors,np.ndarray) else colors
        tint[:,3] = m
        coords = p[vert]
        uv = coords[:,[0,2]].copy()
        for k,projection in ((1,[2,1]),(2,[0,1])):
            uv[axis==k] = coords[axis==k][:,projection]
        normal = vertex_normal[vert]
        # At a deep cut, replace only the offending corner with a hard normal.
        bad = np.einsum('ijk,ik->ij',normal[tri],n[mask]) < .14
        face,corner = np.where(bad)
        extra = tri[face,corner]
        tri[face,corner] = len(coords)+np.arange(len(extra))
        yield name,dict(p=np.concatenate([coords,coords[extra]]), n=np.concatenate([normal,n[mask][face]]),
                        uv=np.concatenate([uv,uv[extra]]), c=np.concatenate([tint,tint[extra]]), i=tri)
