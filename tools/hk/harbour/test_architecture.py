"""Geometry and negative tests. These fixtures do not depend on the survey cache."""
import csv
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
import unittest

import numpy as np
import shapely as sh

from mesh import GLASS, SIGN, Surface, Wall
from shopfronts import glyph
from street import PLATES, reveal
from survey import Course, E0, N0, decode_gltf
from verify import check_mesh, clearances


def segment():
    lines = np.asarray([sh.LineString([(0., 0.), (10., 0.)])])
    return SimpleNamespace(widths=np.array([1.]), segments=lines, index=sh.STRtree(lines),
                           samples=np.array([[0., 0., 25.]]))


def facade():
    mesh = Surface()
    wall = Wall(mesh, (0., 4.), (6., 4.))
    wall.face(0., 6., 0., 3., 0., "becfea", GLASS)
    return mesh


class TestArchitecture(unittest.TestCase):
    def test_winding_and_uv(self):
        obj = facade().arrays()
        self.assertEqual(len(obj["i"]), 2)
        self.assertEqual(len(obj["p"]), 4)
        np.testing.assert_allclose(obj["n"], np.tile((0., 0., -1.), (4, 1)))
        np.testing.assert_allclose(np.ptp(obj["uv"], axis=0), (6., 3.))
        self.assertTrue((obj["c"][:, 3] == GLASS).all())

    def test_caps_preserve_courtyard(self):
        shape = sh.box(0., 0., 7., 5.).difference(sh.box(1., 1., 3., 3.))
        for underside in (False, True):
            mesh = Surface()
            mesh.cap(shape, 3., "acbacd", underside=underside)
            obj = mesh.arrays()
            projected = obj["p"][obj["i"]][:, :, (0, 2)]
            self.assertTrue((obj["n"][:, 1] == (-1 if underside else 1)).all())
            self.assertEqual(sh.union_all(sh.polygons(projected)).symmetric_difference(shape).area, 0.)

    def test_return_normals_face_inward(self):
        mesh = Surface()
        w = Wall(mesh, (0., 0.), (5., 0.))
        reveal(w, .25, 4.75, 2., 6., 1.2, "cfb679")
        obj = mesh.arrays()
        centroid = obj["p"][obj["i"]].mean(axis=1)
        normals = obj["n"][obj["i"][:, 0]]
        # Ignore the two street-facing corner piers. Every inside face must be
        # visible from a point inside the room, including the soffit and floor.
        interior = centroid[:, 2] > .01
        facing = np.einsum("ij,ij->i", (2.5, 4., .6) - centroid, normals)
        self.assertEqual(interior.sum(), 10)
        self.assertTrue((facing[interior] > 0.).all())

    def test_duplicate_suppression_keeps_party_walls(self):
        mesh = facade()
        wall = Wall(mesh, (0., 4.), (6., 4.))
        wall.face(0., 6., 0., 3., 0., "becfea", GLASS)
        wall.face(6., 0., 0., 3., 0., "becfea", GLASS)
        obj = mesh.arrays()
        self.assertEqual(mesh.repeats, 2)
        self.assertEqual(len(obj["i"]), 4)

    def test_between_samples_and_crown_radius(self):
        track = segment()
        triangle = sh.Polygon(((3., -5.), (7., -5.), (5., 6.)))
        # All three vertices pass when considered in isolation.
        self.assertGreater(clearances(track, sh.points(sh.get_coordinates(triangle)), 0.), .75)
        with self.assertRaisesRegex(ValueError, "Clearance"):
            clearances(track, np.array([triangle]), 0.)
        self.assertAlmostEqual(clearances(track, sh.points([(5., 3.)]), 1.25), .75)
        with self.assertRaisesRegex(ValueError, "Clearance"):
            clearances(track, sh.points([(5., 3.)]), 1.26)

    def test_closed_course_and_above_underpass_ground(self):
        # End before the first station on purpose. The closing segment must be
        # checked even if neither endpoint is near the test point.
        with TemporaryDirectory() as root:
            path = Path(root) / "road.csv"
            with path.open("w", newline="") as handle:
                writer = csv.writer(handle)
                writer.writerow(("x", "z", "s", "y", "w"))
                for i, angle in enumerate(np.linspace(.1, 2 * np.pi - .1, 201)):
                    writer.writerow((50 * np.cos(angle), 50 * np.sin(angle), i * 3, 1., 2. if i == 0 else 1.))
            c = Course(path)
            self.assertEqual(c.widths[-1], 2.)
            self.assertTrue(c.clear.contains(sh.Point(52.4, 0.)))
            # Surface scenery at s=300 lies on the ground above the tunnel.
            xz = c.samples[100, :2]
            self.assertAlmostEqual(c.level(xz), np.interp(300, (235, 364), (4.13, 4.64)) + .06)
            self.assertAlmostEqual(c.level(c.samples[2, :2]), 1.06)
            point = np.array([sh.Point(52.4, 0.)])
            with self.assertRaisesRegex(ValueError, "Clearance"):
                clearances(c, point, 0.)

    def test_readback_rejects_corruption(self):
        with TemporaryDirectory() as root:
            path = Path(root) / "district.npz"
            obj = facade().arrays()
            np.savez(path, **obj)
            self.assertEqual(check_mesh(path, segment())[0]["triangles"], 2)
            for key, index, value, error in (
                ("c", (0, 3), 99., "material code"), ("c", (0, 0), 1.5, "tint"),
                ("n", (0, 2), 1., "Winding"), ("n", (1, 2), .8, "unit normal"),
                ("i", (1, 2), 9, "Index outside"), ("uv", (0, 0), np.nan, "Non-finite"),
            ):
                with self.subTest(error=error):
                    broken = {k: a.copy() for k, a in obj.items()}
                    broken[key][index] = value
                    np.savez(path, **broken)
                    with self.assertRaisesRegex(ValueError, error):
                        check_mesh(path, segment())

    def test_matrix_composition_and_strided_accessor(self):
        placement = np.eye(4)
        placement[:3, 3] = (E0, 3., -N0)
        child = np.eye(4)
        child[:3, 3] = (.037, 4., -.013)
        data = np.array([[0, 1, 0, 0], [3, 1, 0, 0], [0, 1, 3, 0]], dtype="<f4")
        payload = data.tobytes() + np.array([0, 1, 2], dtype="<u2").tobytes()
        doc = {"scenes": [{"nodes": [0]}],
               "nodes": [{"matrix": placement.ravel(order="F"), "children": [1]},
                         {"matrix": child.ravel(order="F"), "mesh": 0}],
               "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}],
               "accessors": [{"bufferView": 0, "type": "VEC3", "count": 3, "componentType": 5126},
                             {"bufferView": 1, "type": "SCALAR", "count": 3, "componentType": 5123}],
               "bufferViews": [{"byteStride": 16}, {"byteOffset": 48}]}
        vertices, indices = decode_gltf(doc, payload)
        np.testing.assert_allclose(vertices, data[:, :3] + (.037, 7., -.013), atol=1.e-8)
        np.testing.assert_array_equal(indices, [[0, 1, 2]])

    def test_bilingual_sign_faces(self):
        mesh = Surface()
        wall = Wall(mesh, (0., 0.), (8., 0.))
        for k, (_, english, chinese) in enumerate(row for group in PLATES.values() for row in group):
            glyph(wall, english, 4., k + .63, .31, .27, "f7e6dd", stretch=.67)
            glyph(wall, chinese, 4., k + .24, .41, .27, "f7e6dd")
        obj = mesh.arrays()
        self.assertTrue(np.all(obj["n"][:, 2] < -.999))
        self.assertTrue(np.all(obj["c"][:, 3] == SIGN))
        self.assertEqual(mesh.slivers, 0)


if __name__ == "__main__":
    unittest.main()
