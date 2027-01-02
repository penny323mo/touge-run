"""Waterfront slabs, retaining walls, tunnel, elevated pedestrian crossings.
Data © HKSAR Government, CSDI Portal and the relevant organisations. See data/README.md.
"""
import argparse
import csv
import json
from pathlib import Path

import numpy as np
import shapely as sh
from shapely import affinity, LineString, Polygon, Point, box

ORIGIN = (835805.1062, 817313.5588)
HERE = Path(__file__).resolve().parent
UP = np.array([0.,1.,0.])


def rgb(value):
    return np.array(list(bytes.fromhex(value)))/255.


def unit(v):
    return v / np.maximum(1e-10, np.linalg.norm(v, axis=-1, keepdims=True))


def features(path):
    for row in json.loads(path.read_text())['features']:
        obj = sh.geometry.shape(row['geometry'])
        yield row['properties'], affinity.affine_transform(obj,[1.,0.,0.,-1.,-ORIGIN[0],ORIGIN[1]])


class Batch:
    def __init__(self):
        self.arrays = []

    def faces(self, triangles, tint, code, normal=None, uv=None):
        """Flat face normals, with rows of metre-based UVs on each surface."""
        tri = np.asarray(triangles).reshape(-1,3,3)
        v = np.cross(tri[:,2]-tri[:,0],tri[:,1]-tri[:,0])
        n = unit(v)
        if uv is not None:
            uv = np.array(uv,copy=True).reshape(-1,3,2)
        if normal is not None:
            wrong = (n * normal).sum(1) < 0
            tri[wrong] = tri[wrong,::-1,:]
            if uv is not None:
                uv[wrong] = uv[wrong,::-1,:]
            n[wrong] *= -1
        keep = np.linalg.norm(v,axis=1)>2.e-6
        if not keep.any():
            return
        c = np.empty((len(tri),4))
        c[:,:3] = rgb(tint) if isinstance(tint,str) else tint
        c[:,3] = code
        if uv is None:
            # A panel facing either direction receives the same real-world scale.
            axis = np.where(abs(n[:,0])>abs(n[:,2]),2,0)
            u = np.where(axis[:,None]==0,tri[:,:,0],tri[:,:,2])
            w = np.where(abs(n[:,1:2])>.72,tri[:,:,2],tri[:,:,1])
            uv = np.stack((u,w),2)
        self.arrays.append((tri[keep].reshape(-1,3),np.repeat(n[keep],3,axis=0),
                            uv[keep].reshape(-1,2),np.repeat(c[keep],3,axis=0)))

    def strip(self, a, b, tint, code=0, normal=None, coords=None):
        a,b = np.asarray(a),np.asarray(b)
        triangles = np.stack((a[:-1],a[1:],b[:-1],b[:-1],a[1:],b[1:]),axis=1)
        uv = None
        if coords is not None:
            l,r = coords
            uv = np.stack((l[:-1],l[1:],r[:-1],r[:-1],l[1:],r[1:]),axis=1)
        self.faces(triangles,tint,code,normal,uv)

    def beam(self, a, b, width, depth, tint, code=0):
        a,b = np.atleast_2d(a),np.atleast_2d(b)
        a,b = np.broadcast_arrays(a,b)
        d = unit(b-a)
        u = np.cross(d,UP)
        vertical = np.linalg.norm(u,axis=1)<.0001
        u[vertical] = [1.,0.,0.]
        u = unit(u)
        v = np.cross(u,d)
        u *= width*.5
        v *= depth*.5
        corners = np.stack([a-u-v,a-u+v,a+u+v,a+u-v,b-u-v,b-u+v,b+u+v,b+u-v],1)
        for wall in ([0,1,2,3],[7,6,5,4],[1,0,4,5],[2,1,5,6],[3,2,6,7],[0,3,7,4]):
            face = corners[:,wall]
            normal = face.mean(1)-(a+b)*.5
            self.faces(face[:,[0,1,2,2,3,0]],tint,code,np.repeat(normal,2,axis=0))

    def save(self,out):
        # Share vertices only when *all* attributes agree. Hard edges and
        # material breaks must not be averaged by the offline indexer.
        a = np.column_stack([np.concatenate(blocks).astype('f4') for blocks in zip(*self.arrays)])
        a,i = np.unique(a,axis=0,return_inverse=True)
        p,n,uv,c = np.split(a,[3,6,8],axis=1)
        i = i.astype('i4').reshape(-1,3)
        np.savez(out,p=p,n=n,uv=uv,c=c,i=i)
        print(out.name,len(i),'triangles')


class Street:
    def __init__(self,csv_path,source):
        self.src = source
        self.rows = np.loadtxt(csv_path,delimiter=',',skiprows=1)
        self.rows[:,5] = np.unwrap(self.rows[:,5])
        self.xz = self.rows[:,[1,3]]
        self.td = self.rows[:,0]
        self.fwd = LineString(self.xz)
        # Plan distance for the line-projection operation. TD station and
        # game distance are different, and the latter includes elevation.
        self.plan = np.r_[0.,np.cumsum(np.linalg.norm(np.diff(self.xz,axis=0),axis=1))]
        self.tunnel = np.loadtxt(HERE/'data/underpass.csv',delimiter=',',skiprows=1)
        # Public road resumes on both sides of the cut. The surface
        # intersection over the vault belongs to a different level.
        self.surface = self.rows[:,2].copy()
        q = (self.td>=128) & (self.td<=461)
        self.surface[q] = np.interp(self.td[q],[128,235,364,461],[3.75,4.13,4.64,4.45])
        self.surface = np.maximum(self.surface,self.rows[:,2])
        self.trees = sh.STRtree(sh.points(self.xz))

    def at(self,s,offset=0.,height=0.):
        x,y,z,w,h,d = [np.interp(s,self.td,v) for v in self.rows[:,1:].T]
        return np.stack((x+np.cos(h)*offset, y+height, z-np.sin(h)*offset),axis=-1)

    def width(self,s):
        return np.interp(s,self.td,self.rows[:,4])

    def ground(self,xz):
        nearest = self.trees.nearest(sh.points(xz))
        return self.surface[nearest]

    def paving_height(self,xz):
        """One datum across both materials at every joint beside the two ramps."""
        result = self.ground(xz)-.45
        s = sh.line_locate_point(self.fwd,sh.points(xz))
        td = np.interp(s,self.plan,self.td)
        # Ease the first section across the loop seam. The middle section
        # stays on the public street over the chamber, not on its floor.
        end = self.td[-1]
        fit = np.interp(td,[0.,123.,146.,446.,475.,806.,842.,end-20.,end],
                           [1.,1.,0.,0.,1.,1.,0.,0.,1.])
        x,z = self.at(td)[:,[0,2]].T
        h = np.interp(td,self.td,self.rows[:,5])
        u = (xz[:,0]-x)*np.cos(h)-(xz[:,1]-z)*np.sin(h)
        fit *= np.clip((32.-u)/6.,0.,1.)
        # The driving mesh owns the space between the walls. Leave the
        # old subgrade under it and grade up behind the divider only.
        fit *= np.clip((u-self.width(td)-.36)/.98,0.,1.)
        return result+fit*(np.interp(td,self.td,self.surface)-.04-result)

    def ground_cells(self):
        """Keep four-metre cells beside Salisbury Road, 32 m elsewhere.

        Node the shared edges before polygonising. Splitting just one side
        of a graded cell would leave a T junction above the promenade.
        """
        x,z = np.mgrid[-276:1060:32,-1130:300:32]
        coverage = box(x.min(),z.min(),x.max()+32,z.max()+32)
        blocks = sh.box(x.ravel(),z.ravel(),x.ravel()+32,z.ravel()+32)
        areas = []
        for start,end in [(-20.,146.),(446.,842.)]:
            s = np.arange(start,end+.1,2.)%self.td[-1]
            near = self.at(s,self.width(s)-2.)[:,[0,2]]
            far = self.at(s,33.)[:,[0,2]]
            areas.append(Polygon(np.vstack((near,far[::-1]))).buffer(0))
        zone = sh.union_all(areas)
        refine = sh.intersects(blocks,zone)
        a,b = sh.bounds(blocks[refine])[:,:2].T
        dx,dz = np.mgrid[0:32:4,0:32:4]
        x = (a[:,None]+dx.ravel()).ravel()
        z = (b[:,None]+dz.ravel()).ravel()
        cells = np.r_[blocks[~refine],sh.box(x,z,x+4,z+4)]
        edges = sh.union_all(sh.boundary(cells))
        return sh.get_parts(sh.polygonize(sh.get_parts(edges))),coverage

    def clearance(self,pad):
        left,right = (self.at(self.td,side*(self.width(self.td)+pad))[:,[0,2]] for side in (-1,1))
        outside,inside = sorted((Polygon(a).buffer(0) for a in (left,right)), key=lambda a:-a.area)
        assert outside.contains(inside)
        reserve = outside.difference(inside)
        return reserve.union(self.outline(113.,479.,pad))

    def ramp(self,s,border=0.):
        w = self.width(s)
        # Opposite carriageway beyond the single concrete divider.
        other = np.interp(s,self.tunnel[:,0],self.tunnel[:,6]-self.tunnel[:,5])
        return self.at(s,-w-.87-border), self.at(s,w+.68+other+border)

    def outline(self,a,b,pad=0.):
        s = np.linspace(a,b,round((b-a)/2)+1)
        left,right = self.ramp(s,pad)
        return Polygon(np.vstack((left[:,[0,2]],right[::-1][:,[0,2]]))).buffer(0)

    def land(self,out):
        # The promenade is a mapped sea wall, with simplified pier recesses.
        coasts = [g for _,obj in features(self.src/'shore.geojson') for g in sh.get_parts(obj)]
        main = sorted(coasts,key=lambda g:-g.length)[:2]
        edge = [(-1200.,88.)]
        for g in main:
            run = list(g.simplify(.7).coords)
            if run[0][0]>run[-1][0]:
                run.reverse()
            if len(edge)>1:
                edge += [(50.,157.), (87.,108.), (102.,107.), (206.,95.), (317.,67.), (405.,-66.)]
            edge.extend(run)
        edge += [(877.,-485.), (898.,-518.), (938.,-524.), (1046.,-536.), (1100.,-435.),(1500.,-160.)]
        land = Polygon(edge+[(1500.,-1700.),(-1200.,-1700.)]).buffer(0)
        assert land.contains(self.fwd)
        paved = {1:[],2:[],6:[]}
        for props,g in features(self.src/'pavement_hyd.geojson'):
            key = props['type']
            if key in paved and props['level']==0 and g.is_valid:
                paved[key].append(g)
        # A topological cut keeps both ramps open, including when seen from
        # the opposite direction. The street deck only crosses the closed bore.
        pits = sh.union_all([self.outline(123,235.75),self.outline(364.25,475)])
        land = land.difference(pits).buffer(0)
        batch = Batch()
        shape = land
        cells,coverage = self.ground_cells()
        central = self.fwd.buffer(84.,quad_segs=4)
        for material,tint,key in [(5,'615f60',1),(3,'ada698',2),(1,'556139',6),(0,'827d77',None)]:
            if key is not None:
                polygons = sh.union_all(paved[key]).intersection(central).simplify(.16).buffer(0)
                use = shape.intersection(polygons)
                shape = shape.difference(polygons)
            else:
                use = shape
            clean = sh.set_precision(use,.015)
            # Control interpolation across graded city blocks by cutting to
            # cells, not just the outer polygon of each long road.
            # Intersect each block only with the polygons that touch it.
            # Testing 1,900 blocks against the complete coast costs minutes.
            pieces = sh.get_parts(clean)
            c,i = sh.STRtree(pieces).query(cells)
            parts = sh.intersection(cells[c],pieces[i])
            outer = clean.difference(coverage)
            slices = sh.get_parts(sh.constrained_delaunay_triangles(np.append(parts,outer)))
            if not len(slices):
                continue
            xy = sh.get_coordinates(slices).reshape(-1,4,2)[:,:3].reshape(-1,2)
            # One common datum at every material seam. The lowest short
            # crest near Carnarvon Road sits 0.32 m below its city block.
            unique,inverse = np.unique(xy,axis=0,return_inverse=True)
            y = self.paving_height(unique)[inverse.ravel()]
            tri = np.c_[xy[:,0], y, xy[:,1]].reshape(-1,3,3)
            batch.faces(tri,tint,material,UP)
        # Drape the surveyed lines over the actual baked road triangles.
        from salisbury import furnish
        furnish(self,batch)
        # Continuous harbour, protect against the water cutting the underpass.
        sea = Polygon(edge+[(1500.,-1400.),(6800.,-1400.),(6800.,4850.),
                             (-6100.,4850.),(-6100.,88.)]).buffer(0)
        assert not sea.intersects(self.outline(123.,475.))
        tris = sh.get_parts(sh.constrained_delaunay_triangles(sea))
        v = sh.get_coordinates(tris).reshape(-1,4,2)[:,:3].reshape(-1,2)
        batch.faces(np.c_[v[:,0],np.full(len(v),1.27),v[:,1]],'336974',4,UP)
        ring = np.asarray(edge)
        wall = np.c_[ring[:,0],self.paving_height(ring),ring[:,1]]
        batch.strip(wall,wall*np.array([1.,0.,1.]),'766e63',2)
        batch.save(out/'terrain.npz')

    def portal(self,out):
        """The Salisbury Road underpass is one wide chamber with two carriageways."""
        b = Batch()
        start,end = self.tunnel[[0,-1],0]
        s = np.unique(np.r_[123:475.1:2, self.tunnel[:,0]])
        w = self.width(s)
        left,right = self.ramp(s)
        # Never use the city datum as the floor of the ramps.
        centre = self.at(s,w+.39)
        lbase = self.at(s,-w+.02,-.024)
        rbase = self.at(s,w-.02,-.024)
        b.strip(lbase,left-UP*.025,'5d5b58',0,UP)
        b.strip(rbase,centre-UP*.025,'50504f',0,UP)
        # Keep the original chamber geometry. Give the other carriageway
        # longitudinal metres and a lateral position relative to its centre
        # so it can receive the same lamp rows as the racing surface.
        u = s-start
        middle = (right+centre)*.5
        across = unit(right-centre)
        def lane_uv(p):
            return np.c_[u,((p-middle)*across).sum(1)]
        b.strip(centre,right,'4c4b49',19,UP,(lane_uv(centre),lane_uv(right)))
        for delta in [-.10,.10]:
            line = (right-centre)*((delta+.052)/7.73)
            other = (right-centre)*((delta-.052)/7.73)
            a,c = middle+line+UP*.018,middle+other+UP*.018
            b.strip(a,c,'e5e4d7',20,UP,(lane_uv(a),lane_uv(c)))
        # The existing race wall forms the inner face of this concrete median.
        for a,c in [(centre-UP*.10,centre+UP*.83),
                    (centre+UP*.83,self.at(s,w,.84))]:
            b.strip(a,c,'9f9e94',21,coords=(lane_uv(a),lane_uv(c)))
        roof = np.interp(s,self.tunnel[:,0],self.tunnel[:,2])
        under = (s>=start)&(s<=end)
        street = np.interp(s,self.td,self.surface)+.77
        walls = []
        for side,foot in [(-1,left),(1,right)]:
            inward = unit((right-left)*-side)
            # The wall and city deck overlap behind the lip of the opening.
            top = foot.copy()
            top[:,1] = street
            # First coordinate is measured along the carriageway, not a
            # projection onto the nearest world axis. No slip around the bend.
            upper = np.c_[u,np.zeros_like(s)]
            b.strip(foot-UP*.16,top,'c8c8c3',18,inward[len(inward)//2],
                    (np.c_[u,top[:,1]-foot[:,1]+.16],upper))
            b.strip(top,top-inward*.48,'9c9b93',0,UP)
            for exposed in [s<=start,s>=end]:
                a = top[exposed]
                b.beam(a[:-1]+UP*.08,a[1:]+UP*.08,.18,.14,'414947',1)
                posts = a[::3]
                b.beam(posts,posts+UP*.64,.058,.055,'62706c',1)
                b.beam(a[:-1]+UP*.62,a[1:]+UP*.62,.06,.05,'687571',1)
            crown = foot[under].copy()
            crown[:,1] = roof[under]
            walls.append(crown)
            # Duplicated skin only on the interior for warm grazed panels.
            into = inward[under]*.044
            b.strip(foot[under]+into,crown+into,'dfdbd0',15,inward[len(inward)//2],
                    (upper[under],np.c_[u[under],crown[:,1]-foot[under,1]]))
        # No transverse wall at carriageway height. Upper deck reads as an
        # independent street crossing over the mouth, in either direction.
        a,c = walls
        # Signed lane-relative metres on both halves of the covered deck.
        # The arrow of increasing u stays the same in a reversed event.
        divider = centre[under].copy()
        divider[:,1] = roof[under]
        width = np.interp(s,self.tunnel[:,0],self.tunnel[:,6]-self.tunnel[:,5])
        west = w + .535 + .5*width
        def uv(cross):
            return np.column_stack((u[under],cross[under]))
        b.strip(a,divider,'797673',16,-UP,(uv(-w-.87),uv(w+.39)))
        b.strip(divider,c,'797673',16,-UP,(uv(w+.39-west),uv(w+.68+width-west)))
        for j,k in [(0,1),(-1,-2)]:
            lip = np.array([a[j],c[j]])
            cap = lip.copy()
            cap[:,1] = street[under][j]+.20
            normal = a[j]-a[k]
            offset = np.array([0.,np.linalg.norm(lip[0]-lip[1])])
            b.strip(lip,cap,'c7c6c1',18,normal,
                    (np.c_[offset,cap[:,1]-lip[:,1]],np.c_[offset,np.zeros(2)]))
            b.beam(lip[0],lip[1],.15,.10,'535956',1)
            b.beam(cap[0],cap[1],.20,.18,'596260',1)
            # Slender paired handrails keep the skyline visible.
            b.beam(cap[0]+UP*.55,cap[1]+UP*.55,.065,.07,'66716e',1)
            stanchions = np.linspace(cap[0],cap[1],14)
            b.beam(stanchions,stanchions+UP*.56,.056,.056,'505654',1)
        # One rail of neutral lights over each two-lane carriageway.
        # Each offset is relative to the same centre as its deck and soffit.
        def fitting(st, westbound, offset, drop):
            height = np.interp(st,self.tunnel[:,0],self.tunnel[:,2])
            mid = np.interp(st,s,west) if westbound else 0.
            return self.at(st,mid+offset,height-np.interp(st,self.td,self.rows[:,2])-drop)

        for opposite in (False, True):
            run = fitting(self.tunnel[:,0],opposite,0.,.053)
            b.beam(run[:-1],run[1:],.399,.11,'373333',1)
            slots = np.arange(start+.15,end-1.70,2.)
            b.beam(fitting(slots,opposite,0.,.136),fitting(slots+1.84,opposite,0.,.136),
                   .235,.057,'fff5d6',13)
            # Keep the amber fittings 2 m into the first bay on 12 m centres.
            at = np.arange(start+1.6,end-2.,12.)
            for offset in (-2.87,2.87):
                b.beam(fitting(at,opposite,offset,.083),fitting(at+.8,opposite,offset,.083),
                       .24,.115,'ffbd63',14)
        b.save(out/'tunnel.npz')

    def bridges(self,out):
        """Keep the five different decks, staircases, lifts and curved ramps."""
        b = Batch()
        dist = np.r_[0.,np.linalg.norm(np.diff(self.xz,axis=0),axis=1).cumsum()]
        with (HERE/'data/crossings.csv').open() as f:
            for record in csv.DictReader(f):
                with np.load(self.src/'engineering'/(record['model']+'.npz')) as model:
                    east,north,y = model['enu'].astype(float).T
                    points = np.c_[east-ORIGIN[0],y,ORIGIN[1]-north]
                    # Keep the mapped deck heights. Ease the two low pier
                    # flares behind the broader race barrier and its posts.
                    along = sh.line_locate_point(self.fwd,sh.points(points[:,[0,2]]))
                    st = np.interp(along,dist,self.td)
                    offset = points-self.at(st)
                    low = offset[:,1] < 5.18
                    offset[:,1] = 0.
                    shift = np.maximum(0.,self.width(st)+1.56-np.linalg.norm(offset,axis=1))
                    assert np.max(shift[low],initial=0.) < 1.56
                    points += unit(offset)*(shift*low)[:,None]
                    # Surveyed meshes use counterclockwise winding.
                    tri = points[model['indices'][:,::-1]]
                u = unit(np.cross(tri[:,2]-tri[:,0],tri[:,1]-tri[:,0]))
                centre = tri.mean(1)
                z = centre[:,1]
                deck = float(record['model_low_m'])
                top = float(record['model_top_m'])
                tint = np.tile(rgb('bebdb3'),(len(tri),1))
                code = np.zeros(len(tri))
                tint[(z<deck+.08) & (u[:,1]<-.32)] = rgb('847f76')
                trim = (z>deck+.16) & (z<deck+.6) & (abs(u[:,1])<.4)
                tint[trim],code[trim] = rgb('697e7d'),1
                cap = (z>top-.44) & (u[:,1]>-.1)
                tint[cap],code[cap] = rgb('647f7d'),1
                rail = (z>deck+.65) & (z<top-.62) & (abs(u[:,1])<.34)
                tint[rail],code[rail] = rgb('698d94'),4
                b.faces(tri,tint,code)
        b.save(out/'structures.npz')


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    for key in ('road','harbour','out'):
        cli.add_argument(key,type=Path)
    args = cli.parse_args()
    args.out.mkdir(exist_ok=True,parents=True)
    street = Street(args.road/'trk16.csv',args.harbour)
    street.land(args.out)
    street.portal(args.out)
    street.bridges(args.out)
