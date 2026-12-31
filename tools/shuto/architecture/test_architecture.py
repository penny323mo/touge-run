"""C1 model regressions that do not need the source archives or the game."""
from types import SimpleNamespace
import unittest

import numpy as np
import shapely as sh

from build import DATA
import finishes as mat
from monuments import TokyoTower
from prepare import SPECIAL
from stock import Building, Skyline, Surface, VENT, Wall, floors, read_data
from verify import clearance


class Architecture(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        rows, cls.source = read_data(DATA)
        cls.buildings = {r['g'][:8]:r for r in rows}
        if len(cls.buildings)!=len(rows):
            raise AssertionError('Non-unique site ID')

    def test_tiers_and_sites(self):
        rows = self.buildings
        self.assertEqual(set(SPECIAL),{k for k,r in rows.items() if r['m']=='l'})
        self.assertEqual(self.source['counts']['stepped'],sum(len(r['levels'])>1 for r in rows.values()))
        # The low annex and the shaft of Mori Tower occupy different plans.
        low,*_,high = list(floors(rows['6006c155']))
        self.assertGreater(low[1][0].area/high[1][0].area,3.)
        self.assertGreater(high[0]-low[0],200.)
        # Two separate circular service cores at Takebashi.
        a,b = list(floors(rows['b9cd8027']))[-1][1]
        self.assertAlmostEqual(a.centroid.distance(b.centroid),104.,delta=2.)
        self.assertLess(abs(a.area-b.area),10.)

    def test_street_faces(self):
        # A small street block, a hotel and the residential slab are
        # distinct from the curtain wall in the background.
        for key,kind in [('851beefc',mat.RIBBON),('b3f803f9',mat.BALCONY),
                         ('c39d5b96',mat.HOTEL),('c205096d',mat.MASONRY),
                         ('874ae7cd',mat.BRICK)]:
            self.assertEqual(Building(self.buildings[key],None).mode,kind)
        self.assertTrue(mat.FINISH.keys()<=self.buildings.keys())
        self.assertEqual(set(mat.FACADE),set(range(20,28)))

    def test_grid_ignores_underground_skirt(self):
        b=Building(self.buildings['851beefc'],None)
        width=22.
        mesh=Surface()
        b.shell(Wall(mesh,(.0,.0),(width,.0)),b.base-1.9,b.roof,1.9)
        uv=np.asarray(mesh.panels[0][3])
        self.assertAlmostEqual((uv[1,0]-uv[0,0])/2.5,mat.bays(width,b.mode))
        bottom=uv[0,1]+(uv[3,1]-uv[0,1])*1.9/(b.height+1.9)
        self.assertAlmostEqual((uv[3,1]-bottom)/3.,b.row['f'])

    def test_skyline_setbacks(self):
        # Otemachi, Nihombashi and Shiodome. Glass shafts and rooftop plant
        # are separate measured plans even though the 1st pass merged them.
        for key,minimum,peak in (('1adfa46d',4,198.1),('413a3165',4,192.8),
                                 ('39bebf14',3,150.3),('0cb73b02',3,201.3),
                                 ('2c5b0807',4,141.0),('b75139d8',4,156.0)):
            b=Building(self.buildings[key],None)
            self.assertEqual(b.kind,'s')
            self.assertGreaterEqual(len(b.levels),minimum)
            self.assertAlmostEqual(b.height,peak,delta=.15)
            area=[sum(p.area for p in parts) for _,parts in b.levels]
            self.assertLess(area[-1],area[-2]*.91)
            self.assertTrue(all(a>b for a,b in zip(area,area[1:])))

    def test_skyline_rooftop_plant_keeps_its_surveyed_peak(self):
        # Distinct equipment platforms used to be swallowed by the next
        # highest roof when the main storeys used all available tiers.
        for key,peak in [('1193d409',80.70),('2b04103d',77.14),('2e813bd9',91.67),
                         ('6e88f54c',88.63),('eac91745',213.32)]:
            with self.subTest(site=key):
                b=Building(self.buildings[key],None)
                self.assertAlmostEqual(b.height,peak,delta=.02)
                self.assertGreaterEqual(len(b.levels),3)

    def test_skyline_exposure_follows_the_street(self):
        # A single 35 m block occupies only the negative Z side of the street.
        block=dict(levels=[[3500,[[[[-4000,-2400],[4000,-2400],[4000,-1000],[-4000,-1000]]]]]])
        sky=Skyline([block])
        low,high=sky.cover(Wall(None,(-5.,0.),(5.,0.)),2.,48.)
        self.assertGreater(low,.55)
        self.assertEqual(high,0.)
        self.assertEqual(sky.cover(Wall(None,(5.,0.),(-5.,0.)),2.,48.),(0.,0.))

    def test_skyline_storeys_continue_over_setbacks(self):
        b=Building(self.buildings['1adfa46d'],None)
        self.assertLess(b.occupied,b.roof)
        self.assertEqual(b.row['f'],30)
        sky=Skyline([])
        base=b.base
        lines=[]
        for top,parts in b.levels:
            mesh=Surface()
            sky.wall(b,Wall(mesh,(0.,0.),(30.,0.)),base,top,0.,base>=b.occupied)
            uv=mesh.panels[0][3]
            if base>=b.occupied:
                self.assertEqual(mesh.panels[0][2],VENT)
            else:
                if lines:
                    self.assertEqual(lines[-1],uv[0][1])
                else:
                    lines.append(uv[0][1])
                lines.append(uv[2][1])
            base=top
        self.assertEqual((lines[-1]-lines[0])/3.,b.row['f'])

    def test_skyline_screen_meets_glass_without_overlap(self):
        b=Building(self.buildings['0cb73b02'],None)
        sky=Skyline([])
        mesh=Surface()
        sky.wall(b,Wall(mesh,(0.,0.),(36.,0.)),b.base,b.roof,1.9,False)
        self.assertEqual(len(mesh.panels),2)
        screen,shaft=mesh.panels
        self.assertEqual(screen[2],VENT)
        self.assertIn(shaft[2],mat.FACADE)
        self.assertEqual(screen[0][0],shaft[0][3])
        self.assertEqual(screen[0][1],shaft[0][2])
        self.assertAlmostEqual(screen[0][2][1],b.roof)
        self.assertAlmostEqual(shaft[0][0][1],b.base-1.9)

    def test_tower(self):
        tower = Building(self.buildings['7aff4a51'],None)
        mesh = Surface()
        TokyoTower(mesh,tower)
        q = mesh.arrays()
        self.assertEqual((mesh.repeats,mesh.slivers),(0,0))
        top = q['p'][:,1].max()
        self.assertAlmostEqual(float(top)-tower.base,333.,places=3)
        peak = q['p'][q['p'][:,1]==top][:,[0,2]].mean(axis=0)
        np.testing.assert_allclose(peak,[-895.,-623.5],atol=1.)
        for y in [150.,250.]:
            deck = q['p'][abs(q['p'][:,1]-tower.base-y)<2.]
            self.assertGreater(len(deck),20)

    def test_clearance_uses_faces_including_edge_on_walls(self):
        # All three vertices are beyond the lane. Both projected triangles
        # still cross it, including the one whose plan is a straight line.
        tree = sh.STRtree([sh.box(-1.,-1.,1.,1.)])
        args = (np.array([0]),tree,SimpleNamespace(s=np.array([0.])))
        for third in [[0.,1.,3.],[0.,3.,0.]]:
            tri = np.array([[[-3.,0.,0.],[3.,0.,0.],third]])
            with self.assertRaisesRegex(ValueError,'C1 road prism'):
                clearance(tri,*args)
            clear = clearance(tri+[0.,0.,1.7],*args)
            self.assertEqual(clear['overlaps'],0)
            self.assertAlmostEqual(clear['extra_horizontal_m'],.7)


if __name__=='__main__':
    unittest.main()
