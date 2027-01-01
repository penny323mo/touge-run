"""Village geometry regression tests. Use --survey STUDY ROAD_CSV SCENE for all IDs."""
import sys
import unittest
from pathlib import Path

import numpy as np
import shapely as sh

from geo import Road
from landscape import Ground
from model import Mesh
from terraces import build
from verify import check_objects


# iB1000 building outlines in game X,Z (rounded to mm), © Hong Kong SAR
# Government via CSDI. Full-precision inputs are checked separately below.
EXAMPLES = {
    "1100004253": (37.2,38.1,45.6,[(-159.803,4.810),(-158.024,-5.790),(-151.688,-4.660),(-153.525,5.985)]),
    "1100004242": (37.789,38.1,45.6,[(-191.127,-10.132),(-192.999,.533),(-199.106,-.559),(-197.176,-11.208)]),
    "1100000451": (295.95,296.1,302.,[(-1300.333,-2089.695),(-1302.270,-2076.372),
                                      (-1306.310,-2077.053),(-1304.157,-2090.201)]),
    "1100000384": (301.089,302.1,310.4,[(-1251.929,-2109.423),(-1259.362,-2107.924),
                                         (-1260.903,-2115.677),(-1253.464,-2117.155)]),
    "1100000481": (295.256,296.3,303.2,[(-1256.034,-2071.342),(-1258.846,-2062.009),
                                         (-1266.397,-2064.279),(-1263.487,-2073.879)]),
    "1100000358": (302.618,303.6,313.5,[(-1212.752,-2126.339),(-1213.844,-2122.713),
                   (-1216.612,-2123.368),(-1219.050,-2116.296),(-1222.566,-2117.372),(-1219.198,-2128.162)]),
}


def check_row(mesh, poly, base, roof):
    """Separate projecting balustrade and recessed room on both upper storeys."""
    rise = (roof-base)/3
    for level in (1,2):
        y = base+level*rise
        balcony = room = False
        for vertices,normal,_,colour in mesh.groups[4]:
            if normal[2]<.9 or not y < vertices[:,1].max() < y+rise:
                continue
            inset = sh.distance(poly.boundary,sh.points(vertices[:,[0,2]])).min()
            if colour[0,3]==31 and inset>.36 and np.ptp(vertices[:,1])>.7:
                balcony |= not sh.intersects_xy(poly,*vertices[:,[0,2]].T).any()
            if colour[0,3]==29 and inset>.53 and vertices[:,1].min()>=y:
                room = True
        assert balcony and room, f"storey {level}: balcony={balcony} room={room}"


def check_overlap(triangles):
    """Catch coincident patches even when their triangulations differ after float32 rounding."""
    plans = sh.convex_hull(sh.multipoints(triangles[:,:,[0,2]]))
    a,b = sh.STRtree(plans).query(plans)
    lo,hi = triangles[:,:,1].min(1),triangles[:,:,1].max(1)
    near = (a<b)&(hi[a]+.0004>=lo[b])&(hi[b]+.0004>=lo[a])
    a,b = a[near],b[near]
    p,q,r = triangles.transpose(1,0,2)
    normals = np.cross(q-p,r-p)
    normals /= np.linalg.norm(normals,axis=1,keepdims=True)
    offset = np.abs(((triangles[b]-p[a,None,:])*normals[a,None,:]).sum(2))
    parallel = np.abs((normals[a]*normals[b]).sum(1))>.999999
    same_plane = parallel & (offset.max(1)<.0004)
    a,b = a[same_plane],b[same_plane]
    for axis in range(3):
        keep = np.abs(normals[a]).argmax(1)==axis
        faces = [sh.polygons(np.delete(triangles[idx[keep]],axis,axis=2)) for idx in (a,b)]
        # Allow slivers from rounding split wall segments to the final XZ grid.
        overlap = sh.area(sh.intersection(*faces))
        assert np.all(overlap<.0005),f"coplanar overlap {overlap.max():.5f} m²"


def inspect(mesh, bottom, roof, poly):
    arrays = mesh.arrays()
    i,p,n,c = (arrays[k] for k in ("i","p","n","c"))
    assert all(np.isfinite(a).all() for a in arrays.values())
    assert abs(p[:,1].min()-bottom)<.0001 and abs(p[:,1].max()-roof)<.0001
    assert np.all((c[:,:3]>=0)&(c[:,:3]<=1))
    assert set(c[:,3]) <= {0,1,28,29,30,31,32}
    triangles = p[i]
    a,b,d = triangles.transpose(1,0,2)
    assert np.all(np.einsum("ijk,ik->ij",n[i],np.cross(b-a,d-a)) < 0.)
    assert np.all(c[i,3]==c[i[:,0],3,None])
    glass = p[c[:,3]==29][:,[0,2]]
    assert len(glass) and sh.contains_xy(poly,*glass.T).all()
    assert sh.distance(poly.boundary,sh.points(glass)).min()>.1
    # Each pane or grille is an actual four-corner aperture in the atlas.
    for vertices,normal,unit,colour in mesh.groups[4]:
        if colour[0,3] not in (29,32):
            continue
        np.testing.assert_array_equal(unit,[(0,0),(1,0),(1,1),(0,1)])
        right,up = vertices[1]-vertices[0],vertices[3]-vertices[0]
        assert up[1]>0 and np.dot(np.cross(right,up),normal)>0
    return triangles


class TerraceTests(unittest.TestCase):
    def test_only_named_survey_houses(self):
        mesh = Mesh()
        for key,kind in (("1100004241","T"),("1100000358","TS"),("1100000384","P")):
            self.assertFalse(build(mesh,key,sh.box(0,0,6,7),0,7,kind,-1,None))
        self.assertFalse(mesh.groups)

    def test_actual_outline_height_and_frame_orientation(self):
        for key,(bottom,base,roof,points) in EXAMPLES.items():
            with self.subTest(key=key):
                mesh = Mesh()
                poly = sh.Polygon(points)
                self.assertTrue(build(mesh,key,poly,base,roof,"T",bottom,None))
                check_overlap(inspect(mesh,bottom,roof,poly))
                self.assertTrue({28,29,31}<=set(mesh.arrays()["c"][:,3]))

    def test_muk_min_ha_two_upper_balconies(self):
        for key in ("1100004253","1100004242"):
            with self.subTest(key=key):
                bottom,base,roof,points = EXAMPLES[key]
                poly,mesh = sh.Polygon(points),Mesh()
                self.assertTrue(build(mesh,key,poly,base,roof,"T",bottom,None))
                check_row(mesh,poly,base,roof)

    def test_first_house_return_and_sheltered_entrance(self):
        key = "1100004253"
        bottom,base,roof,points = EXAMPLES[key]
        poly,mesh = sh.Polygon(points),Mesh()
        self.assertTrue(build(mesh,key,poly,base,roof,"T",bottom,None))
        panels = [(q,c[0,3]) for q,n,_,c in mesh.groups[4] if n[0]>.90]
        entry = [q for q,m in panels if m==0 and q[:,1].min()<base+.18
                 and np.ptp(q[:,1])>1.61 and np.ptp(q[:,2])>.72]
        self.assertTrue(any(sh.distance(poly.boundary,sh.points(q[:,[0,2]])).min()>.40 for q in entry))
        for level in (base+2.5,base+5.):
            self.assertTrue(any(m==31 and abs(q[:,1].min()-level)<.12 and
                                np.ptp(q[:,2])>3.8 and np.ptp(q[:,1])>.8 for q,m in panels))

    def test_chuen_lung_split_frontage_and_roof_plant(self):
        for key in ("1100000384","1100000358"):
            with self.subTest(key=key):
                bottom,base,roof,points = EXAMPLES[key]
                poly,mesh = sh.Polygon(points),Mesh()
                self.assertTrue(build(mesh,key,poly,base,roof,"T",bottom,None))
                panels = [(q,n,c[0,3]) for q,n,_,c in mesh.groups[4]]
                fans = [q for q,_,m in panels if m==32 and q[:,1].max()>roof-1.]
                self.assertGreaterEqual(len(fans),2)
                self.assertTrue(all(sh.contains_xy(poly,*q[:,[0,2]].T).all() for q in fans))
                if key=="1100000384":
                    # At the upper street elevation, there must be solid piers,
                    # deep openings and a sunshade, not a single ribbon window.
                    face = [q for q,n,m in panels if n[0]<-.96 and m==29 and
                            q[:,1].min()>base+3. and q[:,1].max()<roof-2.12]
                    width = np.linalg.norm(np.subtract(points[1],points[2]))
                    self.assertGreaterEqual(len(face),3)
                    self.assertLess(sum(np.linalg.norm(q[1]-q[0]) for q in face),.60*width)
                    self.assertTrue(any(m==30 and np.ptp(q[:,2])>5. and np.ptp(q[:,1])>.25
                                        for q,_,m in panels))

    def test_open_tea_terrace_stair_setback_and_recessed_balcony(self):
        # Distance of the deepest glazing from the surveyed building boundary.
        for key,depth in (("1100000358",1.85),("1100000384",3.35),("1100004242",.70),
                          ("1100000481",.85)):
            with self.subTest(key=key):
                bottom,base,roof,points = EXAMPLES[key]
                poly,mesh = sh.Polygon(points),Mesh()
                self.assertTrue(build(mesh,key,poly,base,roof,"T",bottom,None))
                arrays = mesh.arrays()
                glass = arrays["p"][arrays["c"][:,3]==29][:,[0,2]]
                self.assertGreater(sh.distance(poly.boundary,sh.points(glass)).max(),depth)


def audit(study, road_path, scene):
    from villages import add_house, footprints
    road = Road(road_path)
    with np.load(scene/"terrain.npz") as source:
        ground = Ground(source["p"],source["i"])
    ribbon = sh.STRtree(sh.polygons(road.panels(.75)[:,:,[0,2]]))
    # Compare to the GT camera's race distance d, not the building centroid's plan station s.
    race = np.genfromtxt(road_path,names=True,delimiter=",")
    y220,y4340,y4380 = np.interp([220.,4340.,4380.],race["d"],race["y"])
    expected = {f"110000{k:04d}" for k in
                (4253,4252,4249,4245,4244,4243,4242,4240,4239,4238,4234,4231,4229,4228,4226,4224,
                 451,481,384,360,354,358,387,440,438,378,371,369)}
    protected = road.corridor(1.85)
    counts,parts = {},[]
    closest = float("inf")
    for key,kind,base,roof,merged,close in footprints(study,road):
        if key not in expected:
            continue
        assert not merged.intersects(protected)
        poly = sh.orient_polygons(merged.simplify(.14 if close else 1.12))
        bottom = min(base-.15,float(np.min(ground.sample(sh.get_coordinates(poly))))-.28)
        mesh = Mesh()
        assert add_house(mesh,poly,base,roof,kind,ground,road,close,np.random.default_rng(int(key)),key)
        tri = inspect(mesh,bottom,roof,poly)
        foot = tri[np.abs(tri[:,:,1]-bottom)<.0001]
        assert np.all(ground.sample(foot[:,[0,2]])>=foot[:,1])
        if key.startswith("1100004"):
            check_row(mesh,poly,base,roof)
        if key in ("1100004240","1100004242","1100004243"):
            assert abs((base-y220)-3.09)<.05 and abs((roof-base)-7.5)<.01
        if key=="1100000451":
            assert abs((roof-y4340)+4.16)<.05
        if key=="1100000384":
            assert abs((roof-y4380)-3.43)<.05
        parts.append(tri)
        nearest = check_objects(tri,ribbon)
        closest = min(closest,nearest)
        assert key not in counts
        counts[key] = len(tri)
        print(f"{key}: {len(tri)} triangles, roof {roof:.2f}, clearance {nearest:.3f} m")
    assert counts.keys()==expected
    # Same 28 measured outlines via R40's add_house at cf132e1c.
    total = sum(counts.values())
    print(f"{len(counts)} buildings, {total} triangles (delta {total-6775:+d}), min clearance {closest:.5f} m")
    assert total<=6775+1250 and closest>4.5
    check_overlap(np.concatenate(parts))


if __name__=="__main__":
    if sys.argv[1:2]==["--survey"]:
        audit(*(Path(v) for v in sys.argv[2:5]))
        del sys.argv[1:5]
    unittest.main()
