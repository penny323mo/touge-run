"""Small geometric checks for the measured tree substitution, without raw surveys."""
from pathlib import Path
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

import numpy as np
import shapely as sh

from forest_edge import observations, on_cut, registered_edge, substitutions
from geo import ORIGIN, Road, xyz
from landscape import Ground, triangulate


class ForestEdgeTests(unittest.TestCase):
    def test_offline_register_keeps_measured_scale_and_missing_levels(self):
        data = observations()
        self.assertEqual(data.shape, (3481,6))
        self.assertEqual(np.isnan(data[:,5]).sum(),77)
        np.testing.assert_array_equal(np.median(data[:,3:5],axis=0),[7,5])

    def test_only_the_exposed_right_cut_loses_canopy(self):
        s = np.array([50,50,50,50,15,210])
        side = np.array([1,-1,1,1,1,1])
        gap = np.array([3,3,11,3,3,3])
        rise = np.array([6,6,6,11,6,6])
        np.testing.assert_array_equal(on_cut(s,side,gap,rise),[True,False,False,False,False,False])

    def test_keep_high_trees_and_never_stack_two_stems_on_one_site(self):
        old = np.array([[4.,0.],[8.,0.],[15.,0.],[20.,0.],[27.,0.]])
        new = np.array([[4.,.1],[8.,.1],[8.,.2],[15.,.1],[20.,.1],[30.,1.]])
        # The first old tree projects above the road. The fourth and fifth
        # candidates belong to the opposite side and another arm respectively.
        prior = np.array([10,12,17,24,32])
        survey = np.array([10,12,12,17,102,32])
        ids,slots = substitutions(old,np.full(5,5.),prior,np.ones(5),np.array([0,1,1,1,1],bool),
                                  new,np.full(6,5.),survey,np.array([1,1,1,-1,1,1]))
        np.testing.assert_array_equal(ids,[1,5])
        np.testing.assert_array_equal(slots,[1,4])

    def test_level_and_reserved_space_override_the_registered_height(self):
        # One simple flat bank. The neighbouring deck and missing levels
        # are both unusable. A mapped pole must also block replacement.
        with TemporaryDirectory() as folder:
            path = Path(folder)/"road.csv"
            path.write_text("s,x,y,z,w,h,d\n0,0,10,0,4,0,0\n11436.279,0,10,-11436,4,0,11436\n")
            road = Road(path)
        points = np.array([[-28.,-500.],[-28.,0.],[28.,-500.],[28.,0.]])
        ground = Ground(xyz(points,np.full(4,10.)),triangulate(points))
        tree = np.array([[11.,10.,-400.,9.,7.,.31,.8,.9,.8]])
        far = sh.STRtree([sh.Point(-22.,-400.)])
        pole = sh.STRtree([sh.Point(10.,-399.)])
        for level,space,accepted in [(16.,far,False),(np.nan,far,False),(10.,pole,False),(10.6,far,True)]:
            row = np.array([[1,ORIGIN[0]+10.,ORIGIN[1]+400.,7.,5.,level]])
            with patch("forest_edge.observations",return_value=row):
                out,report = registered_edge(road,ground,space,far,tree.copy())
            self.assertEqual(report["survey_roots"],int(accepted))
            if accepted:
                np.testing.assert_allclose(out[0,:5],[10.,10.,-400.,7.,5.])
                np.testing.assert_array_equal(out[0,5:],tree[0,5:])
            else:
                np.testing.assert_array_equal(out,tree)

    def test_no_replacement_when_two_existing_trunks_are_too_close(self):
        old = np.array([[0.,0.],[4.,0.]])
        ids,slots = substitutions(old,np.full(2,8.),np.array([42,46]),np.ones(2),np.ones(2,bool),
                                  np.array([[2.,0.]]),np.array([7.]),np.array([44]),np.ones(1))
        self.assertEqual(len(ids),0)
        self.assertEqual(len(slots),0)


if __name__=="__main__":
    unittest.main()
