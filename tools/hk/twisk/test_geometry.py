"""Small adversarial geometry tests, independent of the large survey batch."""
from pathlib import Path
from types import SimpleNamespace
from tempfile import TemporaryDirectory
import unittest

import numpy as np
import shapely as sh

from earthworks import keyed_edge
from geo import Road, xyz
from landscape import Ground, terrain_arrays, triangulate
import cuttings
from model import Mesh, UP, save_arrays
from verify import check_objects, check_trees, exact_clearance, inspect_layer
from woodland import root_flares, save_trees


def floor(centre=10.):
    points = np.array([[-8.,-12.],[-8.,2.],[0.,-5.],[8.,-12.],[8.,2.]])
    height = np.array([10.,10.,centre,10.,10.])
    return Ground(xyz(points,height).astype(np.float32),triangulate(points))


class GeometryTests(unittest.TestCase):
    def setUp(self):
        temp = TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.path = Path(temp.name)
        self.csv = self.path/"road.csv"
        self.csv.write_text("s,x,y,z,w,h,d\n0,0,10.3,0,1.8,0,0\n11436.279,0,10.3,-10,1.8,0,10\n")
        self.road = Road(self.csv)
        panels = self.road.panels(.75)
        self.corridor = sh.STRtree(sh.polygons(panels[:,:,[0,2]]))

    def test_c362_drain_bench_and_upper_batter(self):
        s = np.full(5,72.)
        foot,rise,tread,first = cuttings.section(s)
        knee = first[0]*cuttings.RUN
        top = knee+tread[0]
        x = foot + np.array([knee,knee+.20,top-.20,top,rise[0]*cuttings.RUN+tread[0]])
        self.assertTrue(1.8 < tread[0] < 2.5)
        frame = self.road.frame(s)
        height = cuttings.grade(self.road,frame.y.copy(),s,x+frame.w)-frame.y
        np.testing.assert_allclose(height[[0,3]],np.array([.21,.294])+first[0],atol=.001)
        self.assertTrue(0. < height[2]-height[1] < .09)
        self.assertTrue(15. < height[4] < 17.1)
        bare,net = cuttings.exposure(s,x,x+frame.w).T
        self.assertTrue(np.all(bare[:4]>.99))
        self.assertEqual(net[0],0.)
        self.assertGreater(net[3],.2)

    def test_cut_cannot_regrade_pavement_opposite_bank_or_next_site(self):
        s = np.array([30.,100.,78.,78.,78.,78.,186.])
        frame = self.road.frame(s)
        off = np.array([8.,-8.,0.,1.8,3.7,31.,7.])
        original = np.linspace(18.,20.,len(s))
        np.testing.assert_array_equal(cuttings.grade(self.road,original.copy(),s,off),original)
        np.testing.assert_array_equal(cuttings.exposure(s,abs(off)-frame.w,off),np.zeros((len(s),2)))

    def test_rock_and_grass_share_continuous_inputs(self):
        # A flat triangle abutting a steep incline. The two common
        # coordinates must keep identical shading despite different IDs.
        xx = np.array([[10.,0.],[10.,1.],[9.,0.],[11.,0.]])
        yy = np.array([12.,12.,12.,18.])
        ground = Ground(xyz(xx,yy),np.array([[0,1,2],[0,3,1]],dtype=np.int32))
        empty = sh.Polygon()
        sites = SimpleNamespace(works=SimpleNamespace(chutes=empty),pavilions=[],
            exit=np.array([0.,-100.]),branches=empty,island=empty,feeder=empty,
            verge=lambda *args: empty)
        s = np.full(4,72.)
        layers = dict(terrain_arrays(ground,self.road,sites,s,xx[:,0]))
        a = layers["terrain"]
        self.assertEqual(set(a["c"][:,3]),{1,2})
        for p in ground.p[:2]:
            ij = np.flatnonzero((a["p"]==p).all(axis=1))
            self.assertEqual(len(ij),2)
            for v in [a["n"],a["uv"],a["c"][:,:3]]:
                np.testing.assert_allclose(*v[ij],atol=1e-7)

    def test_middle_of_road_can_fail_even_when_all_four_corners_pass(self):
        self.assertEqual(exact_clearance(floor(),self.road,.75)["min_m"],.3)
        with self.assertRaisesRegex(ValueError,"Grading outside range"):
            exact_clearance(floor(10.23),self.road,.75)

    def test_wall_meets_low_point_between_end_supports(self):
        points = np.array([[-5.,-5.],[5.,-5.]])
        lower = keyed_edge(floor(8.),points,np.array([9.6,9.6]),.1)
        np.testing.assert_allclose(lower,7.9)
        upper = keyed_edge(floor(12.),points,np.array([10.6,10.6]),-.1)
        np.testing.assert_allclose(upper,12.1)

    def test_projected_vertical_face_cannot_cross_road(self):
        face = np.array([[[-5.,12.,-3.],[5.,13.,-3.],[5.,12.,-3.]]])
        with self.assertRaisesRegex(ValueError,"Solid crosses"):
            check_objects(face,self.corridor)

    def test_high_tree_has_trunk_clearance_and_low_tree_must_fail(self):
        path = self.path/"trees.csv"
        plants = np.array([[4.4,10,-3.,42.,4.,0,.7,.9,.8],[-4.4,10,-8.,4.,2.,0,.8,.7,.7]])
        def verify():
            save_trees(path,plants)
            return check_trees(path,floor(),self.corridor,self.road,limits=(2,2))
        self.assertEqual(verify()["overhead_crowns"],1)
        plants[0,3] = 22.
        with self.assertRaisesRegex(ValueError,"Low branches"):
            verify()
        plants[0,1] = 11.
        with self.assertRaisesRegex(ValueError,"Tree root"):
            verify()

    def test_clearance_checks_both_arms_of_a_switchback(self):
        self.csv.write_text("s,x,y,z,w,h,d\n0,0,7,0,1.8,0,0\n4000,0,7,-30,1.8,0,30\n"
                            "5300,5,12,-35,1.8,-1.57,37\n7000,10,17,-30,1.8,-3.14,44\n"
                            "11436.279,10,17,0,1.8,-3.14,74\n")
        road = Road(self.csv)
        # The nearest arm is lower. An overhead canopy must clear the higher one too.
        pos = np.array([[4.,-10.],[4.,-10.]])
        np.testing.assert_allclose(road.crown_ceiling(pos,np.array([2.,4.])),[7.,17.])

    def test_downhill_root_buries_its_foot_without_moving_the_tree(self):
        plan = np.array([[-8.,-12.],[-8.,2.],[8.,-12.],[8.,2.]])
        bank = Ground(xyz(plan,10.+plan[:,0]*.91).astype(np.float32),triangulate(plan))
        tree = np.array([[4.5,bank.sample([4.5,-5.]),-5.,8.,4.4,0,.7,.9,.8]])
        original = tree.copy()
        mesh = Mesh()
        self.assertEqual(root_flares(mesh,self.road,bank,tree),1)
        foot = mesh.arrays()["p"]
        depth = bank.sample(foot[:,[0,2]])-foot[:,1]
        self.assertEqual(len(np.unique(foot[depth>.11],axis=0)),4)
        np.testing.assert_array_equal(original,tree)
        self.assertEqual(root_flares(Mesh(),self.road,floor(),tree),0)

    def test_retaining_finish_reserves_code_17_for_landmarks(self):
        mesh = Mesh()
        mesh.patch([[0,0,0],[1,0,0],[1,0,1],[0,0,1]],UP,[.3,.3,.3],17)
        for name in ("landmarks","terrain","district"):
            path = self.path/(name+".npz")
            save_arrays(path,mesh.arrays())
            if name=="landmarks":
                _,report = inspect_layer(path,False)
                self.assertEqual(report["materials"],{"17":2})
            else:
                with self.assertRaisesRegex(ValueError,"bad colour or material"):
                    inspect_layer(path,name=="terrain")

    def test_only_district_can_carry_architecture_materials(self):
        for code in (21,*range(22,33),33):
            mesh = Mesh()
            mesh.patch([[0,0,0],[1,0,0],[1,0,1],[0,0,1]],UP,[.3,.3,.3],code)
            for name in ("landmarks","terrain","hills","district"):
                path = self.path/(name+".npz")
                save_arrays(path,mesh.arrays())
                if name=="district" and 22<=code<=32:
                    _,report = inspect_layer(path,False)
                    self.assertEqual(report["materials"],{str(code):2})
                else:
                    with self.assertRaisesRegex(ValueError,"bad colour or material"):
                        inspect_layer(path,name in ("terrain","hills"))

    def test_clockwise_faces_and_material_splits_survive_welding(self):
        output = self.path/"fixture.npz"
        mesh = Mesh()
        for i in (0,1):
            mesh.patch([[i,0,0],[i+1,0,0],[i+1,0,1],[i,0,1]],UP,[.5,.5,.5],i)
        save_arrays(output,mesh.arrays())
        _,report = inspect_layer(output,False)
        self.assertEqual(report["vertices"],8)
        self.assertEqual(report["materials"],{"0":2,"1":2})
        with np.load(output) as archive:
            values = {k:archive[k] for k in archive.files}
        values["i"][0] = values["i"][0,::-1]
        save_arrays(output,values)
        with self.assertRaisesRegex(ValueError,"clockwise winding"):
            inspect_layer(output,False)


if __name__=="__main__":
    unittest.main()
