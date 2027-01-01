"""Fixture solids and a --survey STUDY ROAD_CSV SCENE check of the exported skyline."""
from collections import Counter
from pathlib import Path
import sys
import unittest

import numpy as np
import shapely as sh

from model import Mesh
from towers import build


def office():
    # Repeat one side of the stepped footprint, then change the starting
    # vertex, orientation, map heading and position to exercise the join.
    half = np.array([[-13.35,-13.],[13.35,-13.],[13.35,-10.7],[18.15,-10.7],
                     [18.15,-8.2],[23.15,-8.2],[23.15,8.2],[18.15,8.2],
                     [18.15,10.7],[13.35,10.7]])
    q = np.roll(np.vstack([half,-half])[::-1],7,axis=0)
    sine,cosine = np.sin(.41),np.cos(.41)
    return sh.Polygon(q@[[cosine,sine],[-sine,cosine]]+[-546.,140.])


def flats():
    half = np.array([[-4.3,-14.85],[4.3,-14.85],[4.3,-13.35],[6.5,-13.35],
                     [6.5,-6.5],[12.05,-6.5],[13.2,-3.85],[12.05,6.5],
                     [6.5,6.5],[6.5,13.35],[4.3,13.35]])
    return sh.Polygon(np.vstack([half,-half]))


class TowerTests(unittest.TestCase):
    def shell(self,key,poly,base,roof,bottom):
        mesh = Mesh()
        self.assertTrue(build(mesh,key,poly,base,roof,"T",bottom))
        data = mesh.arrays()
        self.inspect(data,base,roof,bottom)
        return data

    def inspect(self,data,base,roof,bottom):
        p,n,uv,c,i = (data[k] for k in ("p","n","uv","c","i"))
        q = p[i]
        self.assertAlmostEqual(p[:,1].min(),bottom,places=4)
        self.assertAlmostEqual(p[:,1].max(),roof,places=4)
        self.assertTrue(np.all(c[i,3]==c[i[:,0],3,None]))
        self.assertTrue(np.all((c[:,:3]>=0)&(c[:,:3]<=1)))
        cross = np.cross(q[:,1]-q[:,0],q[:,2]-q[:,0])
        self.assertTrue(np.all(np.einsum("ijk,ik->ij",n[i],cross)<0))
        # Every exposed edge must have exactly two incident triangles, all
        # the way up the setbacks. Only the buried bottom is open.
        edges = Counter(tuple(sorted((tuple(a),tuple(b)))) for tri in q
                        for a,b in zip(tri,np.roll(tri,-1,axis=0))
                        if max(a[1],b[1])>bottom+.001)
        self.assertEqual(set(edges.values()),{2})
        walls = abs(n[:,1])<.01
        np.testing.assert_allclose(uv[walls,1],p[walls,1]-base,atol=.0001)
        vertical = i[walls[i[:,0]]]
        np.testing.assert_allclose(np.ptp(uv[vertical,0],axis=1),
                                   np.linalg.norm(np.ptp(p[vertical][:,:,[0,2]],axis=1),axis=1),
                                   atol=.0003)

    def test_unrecognised_tower_or_footprint_has_no_side_effects(self):
        mesh = Mesh()
        small = sh.box(0,0,6,8)
        for key,kind in (("1100004624","T"),("1100004653","P"),
                         ("1100004623","T"),("1100004483","T")):
            self.assertFalse(build(mesh,key,small,12.,110.,kind,6.))
        for base,roof in ((None,None),(20.,20.),(20.,np.nan)):
            self.assertFalse(build(mesh,"1100004653",flats(),base,roof,"T",6.))
        self.assertFalse(mesh.groups or mesh.counts)

    def test_glass_wrap_and_measured_plinth(self):
        poly = sh.box(-56.,-20.45,56.,20.45)
        data = self.shell("1100004623",poly,7.,99.,4.)
        glass = data["c"][:,3]==22
        normals = np.unique(data["n"][glass].round(3),axis=0)
        self.assertGreaterEqual(len(normals),16)
        # Two darker splayed returns run uninterrupted from plinth to roof.
        joints = glass & (data["c"][:,0]<.135)
        self.assertEqual(len(np.unique(data["n"][joints].round(3),axis=0)),2)
        self.assertAlmostEqual(np.ptp(data["p"][joints,1]),92.-6.4,places=4)
        self.assertGreater(np.ptp(data["uv"][glass,0]),290.)
        self.assertGreater(data["p"][glass,1].min(),7.)
        triangles = data["p"][data["i"]]
        flat = data["n"][data["i"][:,0],1]>.99
        projected = sh.polygons(triangles[flat][:,:,[0,2]])
        self.assertAlmostEqual(sh.area(projected).sum(),poly.area,places=3)
        self.assertLess(poly.symmetric_difference(sh.union_all(projected)).area,.001)

    def test_office_shoulders_and_recessed_central_glass(self):
        data = self.shell("1100004483",office(),15.4,131.1,6.7)
        p,n,c = (data[k] for k in ("p","n","c"))
        levels = np.unique(p[n[:,1]>.99,1])
        self.assertEqual(len(levels),5)
        widths = [np.ptp(p[p[:,1]>=y,0]) for y in levels]
        self.assertTrue(np.all(np.diff(widths)<0))
        self.assertEqual(set(c[:,3]),{0,1,23,24})
        self.assertAlmostEqual(p[c[:,3]==24,1].max(),levels[2]-4.,places=4)
        self.assertAlmostEqual(data["uv"][c[:,3]==24,0].max(),8.75)
        # Dark stone jambs rise either side of the six vertical slots.
        crown = (c[:,3]==0)&(p[:,1]>levels[3]-.01)&(abs(n[:,1])<.01)
        self.assertTrue(np.any(c[crown,0]<.48))
        self.assertTrue(np.any(c[crown,0]>.70))

    def test_estate_coverage_and_net_budget(self):
        plans = [("1100004623",22,sh.box(-56.,-20.45,56.,20.45)),
                 ("1100004483",23,office())]
        other = sh.Polygon([(0,0),(10,0),(10,6),(12,6),(12,0),(22,0),(22,19),(0,19)])
        for suffix in ("4653","4697","4735","4813"):
            plans.append(("110000"+suffix,25,flats()))
        for suffix in ("4533","4584","4191","4250","4289","4348"):
            plans.append(("110000"+suffix,26 if suffix in ("4533","4584") else 27,other))
        net = 0
        for key,code,poly in plans:
            data = self.shell(key,poly,19.3,105.2,6.)
            self.assertIn(code,data["c"][:,3])
            delta = len(data["i"])-(3*(len(poly.exterior.coords)-1)-2)
            if code==25:
                self.assertGreater(delta,0)
                self.assertEqual(len(np.unique(data["p"][:,[0,2]],axis=0)),32)
            if code in (26,27):
                self.assertEqual(delta,0)
                self.assertEqual(set(map(tuple,data["p"][:,[0,2]])),set(poly.exterior.coords))
            net += delta
        self.assertLessEqual(net,450)


def walls(data):
    # Each of these finishes belongs to a single estate or public building.
    # Account for every rendered vertex, including returns and shared edges.
    # On disk matching vertices are welded. Compare actual triangle corners.
    i = data["i"].ravel()
    c = data["c"][i,3]
    selected = (c>=22)&(c<=27)
    return np.column_stack((c,data["p"][i][:,[0,2,1]]))[selected]


def audit(study,road_path,scene):
    from geo import Road
    from landscape import Ground
    from verify import check_objects
    from villages import add_house, footprints

    road = Road(road_path)
    ribbon = sh.STRtree(sh.polygons(road.panels(.75)[:,:,[0,2]]))
    with np.load(scene/"terrain.npz") as near, np.load(scene/"hills.npz") as far:
        ground = Ground(np.vstack((near["p"],far["p"])),
                        np.vstack((near["i"],far["i"]+len(near["p"]))))
    # Derive the expected IDs independently of the replacement dispatch table.
    expected = {f"110000{k}":code for code,keys in (
        (22,[4623]),(23,[4483]),(25,[4653,4697,4735,4813]),
        (26,[4533,4584]),(27,[4191,4250,4289,4348])) for k in keys}
    case = TowerTests()
    counts,parts = {},[]
    for key,kind,base,roof,merged,close in footprints(study,road):
        if key not in expected:
            continue
        assert key not in counts and not close and kind=="T"
        poly = sh.orient_polygons(merged.simplify(1.12))
        assert poly.geom_type=="Polygon" and poly.distance(road.line)>170.
        bottom = min(base-.15,float(min(ground.sample(sh.get_coordinates(poly))))-.28)
        mesh = Mesh()
        assert add_house(mesh,poly,base,roof,kind,ground,road,close,np.random.default_rng(int(key)),key)
        data = mesh.arrays()
        case.inspect(data,base,roof,bottom)
        assert expected[key] in data["c"][:,3]
        if expected[key]==23:
            assert 24 in data["c"][:,3] and len(np.unique(data["p"][data["n"][:,1]>.99,1]))==5
        tris = data["p"][data["i"]]
        flat = data["n"][data["i"][:,0],1]>.99
        roof_parts = sh.polygons(tris[flat][:,:,[0,2]])
        footprint = sh.union_all(roof_parts)
        assert footprint.geom_type=="Polygon" and footprint.is_valid
        assert abs(footprint.area-sum(sh.area(roof_parts)))<.00001
        # Luk Yeung restores projecting bays from the full survey. Comparing
        # against the district simplification would reward losing those bays.
        target = merged if expected[key]==25 else poly
        assert target.symmetric_difference(footprint).area < target.area*.01
        if expected[key]==25:
            assert target.hausdorff_distance(footprint)<.44
        clear = check_objects(tris,ribbon)
        assert clear>167.
        parts.append(walls(data))
        counts[key] = len(tris)
        print(f"{key}: {len(tris)} triangles, roof {roof:.2f}, clearance {clear:.3f} m")
    assert counts.keys()==expected.keys()
    # Rebuilding on float32 terrain may shift the buried bottom slightly.
    with np.load(scene/"district.npz") as district:
        baked = walls(district)
    observed = np.vstack(parts)
    ordered = lambda a: a[np.lexsort(a[:,::-1].T)]
    np.testing.assert_allclose(ordered(baked),ordered(observed),rtol=0,atol=.001)
    total = sum(counts.values())
    assert total<=951+450
    print(f"{len(counts)} towers, {total} triangles (delta {total-951:+d}), {len(baked)} baked vertices")


if __name__=="__main__":
    if sys.argv[1:2]==["--survey"]:
        audit(*(Path(v) for v in sys.argv[2:5]))
        del sys.argv[1:5]
    unittest.main()
