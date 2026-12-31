"""C1 geometry regressions. No archive downloads or rendering runtime required."""
import tempfile
import unittest
from pathlib import Path
from types import SimpleNamespace

import numpy as np
import shapely as sh
from circuit import Circuit
from crossings import shiodome_axis
from details import bridge_treatment
from engineering import lane_count, span_uv
from ground import DeckShade
from mesh import CONCRETE, GRASS, PAVING, UP, Mesh
from network import Deck, limit_grade
from planting import moat_groves
from riverside import Kawabata
from scipy.spatial import cKDTree
from survey import altitude
from verify import collisions, headroom, planting_contact, promenade_uv, road_uv, touches

from build import DATA, inputs


class RoadVolume(unittest.TestCase):
    def setUp(self):
        self.road = SimpleNamespace(
            xy=np.array([[0., 0.], [0., 2.]]), right=np.array([[1., 0.], [1., 0.]]),
            half=np.array([4., 4.]), y=np.array([0., 0.]))

    def test_edges_cut_volume_even_when_all_vertices_outside(self):
        faces = np.array([
            [[-6., 1., 1.], [6., 1., 1.], [0., 1., 4.]],
            [[-6., 1., 1.], [6., 1., 1.], [0., 6., 1.]],
            [[4.74, 1., 1.], [4.74, 1., 3.], [4.74, 3., 1.]],
            [[4.76, 1., 1.], [4.76, 1., 3.], [4.76, 3., 1.]],
        ])
        hit, cells = collisions(self.road, faces)
        self.assertEqual(set(hit), {0, 1, 2})
        self.assertEqual(set(cells), {0})

    def test_sloping_prism_uses_local_y_not_global_extremes(self):
        road = np.array([[[0., 1., 0.], [4., 2., 0.], [0., 1., 4.]]])
        for offset, expected in ((-.11, False), (-.09, True), (5.29, True), (5.31, False)):
            tri = road + [0., offset, 0.]
            self.assertEqual(bool(touches(tri, road, 5.3, .1)[0]), expected)

    def test_separate_upward_and_downward_intersections(self):
        frame = np.array([[[-8., 0., -4.], [8., 0., -4.], [0., 0., 12.]]])
        ceiling = frame+[0., 6., 0.]
        ground = frame-[0., 3., 0.]
        gap, holes = headroom(self.road, np.vstack([ground, ceiling]))
        np.testing.assert_allclose(gap, 6.)
        self.assertFalse(holes.any())
        self.assertTrue(headroom(self.road, ceiling)[1].all())


class Geometry(unittest.TestCase):
    def test_planting_on_slope_ignores_overhead_walk_and_missing_ground(self):
        t = np.array([[0., 1., 0.], [12., 4., 0.], [0., 1., 8.]])
        roots = np.array([[4., 1.935, 1.], [5., 1.935, 1.], [-1., 0., 4.]])
        err = planting_contact(np.stack((t, t+[0., 9., 0.])), [GRASS, PAVING], roots)
        np.testing.assert_allclose(err[:2], [0., .25], atol=1.e-6)
        self.assertTrue(np.isinf(err[2]))

    def test_walk_uv_cannot_bleed_into_footpaths(self):
        face = np.array([[[35., 1024.], [36., 1036.], [37., 1025.]]])
        self.assertEqual(promenade_uv(np.vstack((face, face-1024.))), 1)
        for v in (280., 1037.):
            face[0, 2, 1] = v
            with self.assertRaises(AssertionError):
                promenade_uv(face)

    def test_shiodome_rail_deduplicates_tiles_and_skips_short_gaps(self):
        z = np.arange(-550., -700., -15.)
        lines = [(2813, 0, sh.LineString([(x, -730.), (x, -540.)]))
                 for x in (268., 268.1, 272.)]
        lines.append((2801, 0, sh.LineString([(334., -730.), (334., -540.)])))
        lines[2] = (2813, 0, lines[2][2].difference(sh.box(269., -613., 280., -607.)))
        p = shiodome_axis(lines, z, 2)
        np.testing.assert_allclose(p[:, 0], 270.)
        np.testing.assert_array_equal(p[:, 1], z)
        with self.assertRaises(ValueError):
            shiodome_axis(lines[:2], z, 2)

    def test_kawabata_follows_river_and_stops_at_crossing(self):
        c = SimpleNamespace(position=lambda s, r: np.column_stack((s, np.full(len(s), r))))
        water = sh.box(7300., -20., 8600., 22.)
        block = sh.box(7300., 22., 8600., 49.).difference(sh.box(7920., 22., 7940., 49.))
        walk = Kawabata(c, [('日本橋川', -.4, water)], block)
        self.assertAlmostEqual(walk.area.area, (8320.-7490.-20.)*12.)
        row = walk.row(2.13, 10.1)
        self.assertGreater(len(row), 70)
        self.assertTrue(np.all(sh.contains_xy(walk.area, *row[:, :2].T)))
        self.assertTrue(np.all((row[:, 0] < 7920.) | (row[:, 0] > 7940.)))
        np.testing.assert_allclose(walk.uv(row[:, :2], row[:, 0])[:, 1], 1026.13)
        np.testing.assert_allclose(np.linalg.norm(row[:, 2:], axis=1), 1.)

    def test_moat_planting_respects_park_and_road_edges(self):
        s = np.arange(6100., 6550., 2.)
        c = SimpleNamespace(position=lambda s, r: np.column_stack((s, r)),
                            half=np.full(len(s), 4.),
                            tree=cKDTree(np.column_stack((s, np.zeros(len(s))))))
        g = SimpleNamespace(c=c, actual=lambda p: p[:, 1]*.05+12.,
                            green=sh.box(6200., 11., 6500., 50.),
                            bank=cKDTree(np.column_stack((s, np.full(len(s), 11.)))),
                            bldg=sh.STRtree([sh.box(6240., 19., 6300., 50.)]))
        roads = sh.STRtree([sh.box(6200., 11., 6450., 17.)])
        streets = sh.STRtree([sh.box(6350., 17., 6360., 50.)])
        trees = []
        self.assertGreater(moat_groves(g, roads, streets, trees), 25)
        x, y, z, h, w = np.asarray(trees).T[:5]
        sites = sh.points(np.column_stack((x, z)))
        self.assertTrue(np.all(sh.contains(g.green, sites)))
        self.assertTrue(np.all(sh.distance(sites, streets.geometries[0]) > 1.25))
        for index in (roads, g.bldg):
            self.assertTrue(np.all(sh.distance(sites, index.geometries[0]) > w*.5))
        np.testing.assert_allclose(y, z*.05+12.-.065)
        self.assertTrue(np.any(h < 5.) and np.any(h > 10.))

    def test_bridge_shade_follows_width_height_and_cuttings(self):
        c = SimpleNamespace(xy=np.array([[0., 0.], [0., 40.], [0., 80.]]),
                            half=np.full(3, 4.), y=np.full(3, 10.),
                            kind=np.array(['deck', 'deck', 'cutting']))
        branch = Deck('ramp', 'branch', np.array([[30., 0.], [30., 40.]]),
                      np.full(2, 12.), np.full(2, 7.))
        shade = DeckShade(c, [branch])
        points = np.array([[0., 20.], [30., 20.], [34., 20.], [0., 72.],
                           [30., 20.], [11., 20.]])
        result = shade(points, np.array([0., 1., 1., 0., 13., 1.]))
        self.assertGreater(result[0], .8)
        self.assertGreater(result[1], result[2])
        self.assertGreater(result[2], 0.)
        np.testing.assert_array_equal(result[3:], 0.)

    def test_deck_paint_uv_survives_taper(self):
        points = np.array([[0., 0.], [1., 7.], [3., 11.]])
        for width, expected in ((5.2, 1), (8.8, 2), (16.4, 4)):
            road = Deck('taper', 'branch', points, np.zeros(3), np.array([1.1, 4., width]))
            self.assertEqual(lane_count(road), expected)
            uv = span_uv(road, -road.w*.5, road.w*.5, road=True)
            np.testing.assert_allclose(uv[0, 1:3], uv[1, [0, 3]])
            tri = uv[:, [0, 1, 2, 0, 2, 3]].reshape(-1, 3, 2)
            decoded = road_uv(np.concatenate([tri, np.zeros((1, 3, 2))]))
            self.assertEqual(decoded['street_triangles'], 1)
            self.assertEqual(decoded['deck_lanes'], {str(expected): 4})

    def test_shader_rejects_crossed_or_unassigned_lane_bands(self):
        for bad in ([[0., 31.], [7., 32.], [7., 64.]],
                    [[2., 0.], [7., 0.], [2., 1.]],
                    [[0., 29.52], [7., 29.52], [7., 33.]]):
            with self.assertRaises(AssertionError):
                road_uv(np.asarray([bad]))

    def test_skew_portal_respects_edge_camera_envelope(self):
        # A deliberately skewed Uneme approach, including the full lower
        # traffic span and both vertical faces of each crown.
        road = SimpleNamespace()
        road.s = np.arange(11430., 11600., 2.)
        road.xy = np.column_stack((np.zeros(len(road.s)), 11515.-road.s))
        road.dir = np.broadcast_to([0., -1.], road.xy.shape)
        road.right = np.broadcast_to([1., 0.], road.xy.shape)
        road.half = np.full(len(road.s), 4.63)
        road.y = np.full(len(road.s), -2.49)
        road.period = 13846.593
        road.tree = cKDTree(road.xy)
        for name in ('sample', 'position', 'project'):
            setattr(road, name, getattr(Circuit, name).__get__(road))
        axis = np.array([.77, np.sqrt(1.-.77**2)])
        xy = np.linspace(-27., 35., 11)[:, None]*axis
        deck = Deck('跨線橋-11515', 'cross', xy, np.full(len(xy), 4.86), 16.27)
        mesh = Mesh()
        bridge_treatment(mesh, deck, road, np.array([.31, .452, .399]))
        faces = np.concatenate(mesh.faces)[:, :, :3]
        self.assertEqual(mesh.count['Uneme arch'], 488)
        self.assertEqual(len(collisions(road, faces, 1., 5.5, .5)[0]), 0)

    def test_reduced_surveys(self):
        self.assertEqual(len(inputs(DATA)), 5)
        with np.load(DATA/'bridges.npz') as data:
            self.assertEqual(len(data.files), 107)
            self.assertEqual(sum(len(data[k]) for k in data.files), 7494)
        with np.load(DATA/'dem.npz') as data:
            self.assertTrue(np.all(np.diff(data['x']) == 3.))
            self.assertTrue(np.all(np.diff(data['z']) == 3.))
            self.assertEqual(data['delta_cm'].shape, (len(data['x']), len(data['z'])))

    def test_stepped_observation_cannot_form_a_ramp_cliff(self):
        xy = np.column_stack((np.arange(0., 165., 5.), np.zeros(33)))
        heights = np.where(xy[:, 0] < 80., 11., 17.)
        fixed = limit_grade(xy, heights)
        np.testing.assert_allclose(fixed[[0, -1]], heights[[0, -1]])
        self.assertLessEqual(max(abs(np.diff(fixed)))/5., .0930001)
        np.testing.assert_allclose(limit_grade(xy, fixed), fixed)

    def test_clockwise_normals_and_hard_edges(self):
        mesh = Mesh()
        for normal in (UP, -UP):
            mesh.triangles([[[0., 0., 0.], [0., 0., 1.], [1., 0., 0.]]],
                           [.4, .5, .6], CONCRETE, normal)
        with tempfile.TemporaryDirectory() as directory:
            file = Path(directory)/'test.npz'
            mesh.save(file)
            with np.load(file) as data:
                p, n, i = data['p'], data['n'], data['i']
        self.assertEqual(len(p), 6)
        tri = p[i]
        cross = np.cross(tri[:, 1]-tri[:, 0], tri[:, 2]-tri[:, 0])
        self.assertTrue(np.all((cross[:, None, :]*n[i]).sum(axis=2) < 0.))

    def test_transparent_is_missing_and_signed_centimetres_survive(self):
        packed = np.array([[0, 2, 3, 255], [255, 255, 246, 255], [0, 0, 0, 0],
                           [0, 0, 0, 255], [128, 0, 0, 255]], dtype=np.uint8)
        expected = np.array([5.15, -.1, np.nan, 0., np.nan])
        np.testing.assert_allclose(altitude(packed), expected)


if __name__ == '__main__':
    unittest.main()
