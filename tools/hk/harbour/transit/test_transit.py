"""Check the *installed* pair of batches, not just the modeller's design coordinates."""
import argparse
import json
import sys
from math import cos, sin
from pathlib import Path
import unittest

import numpy as np
import shapely as sh
from shapely.affinity import translate
from shapely.ops import split

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "walk"))
from audit import Survey, height, key
from readmesh import MODELS, triangles, tree_points

# A separate transform from the actual alignment decision. The sketch axes
# are +X on the driver's right (toward the course), +Z towards the rear.
BEARING = .8372614 - .092
U = np.array((-cos(BEARING), -sin(BEARING)))
V = np.array((sin(BEARING), -cos(BEARING)))
FRAME = np.stack((U, V))
CENTRE = np.array([475.94248, -170.48619])
AXLES = (-3.60, 2.0, 3.5)
MESHES = ("sightseeing", "standing_shadow")


def read(name):
    path = MODELS / ("trk16_" + name + ".res")
    if not path.is_file():
        raise AssertionError(f"Not installed: {path}")
    data = list(triangles(name))
    return np.asarray([d[0] for d in data]), np.asarray([d[1:] for d in data])


def plan(vertices):
    return (vertices[..., [0, 2]] - CENTRE) @ FRAME.T


def local_xyz(x, z):
    return CENTRE + U*x + V*z


def feature(filename, uid, field="uid"):
    rows = json.loads((survey / (filename + ".geojson")).read_bytes())["features"]
    match = [sh.geometry.shape(row["geometry"]) for row in rows if row["properties"].get(field) == uid]
    if len(match) != 1:
        raise ValueError((filename, uid, len(match)))
    return match[0]


class Quay(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.slots, cls.body = read(MESHES[0])
        _, cls.shadow = read(MESHES[1])
        cls.road = Survey({"both": [(453., 3., -198.), (500., 10., -144.)]})

    def test_footprint(self):
        xy = self.body[..., (0, 2)].reshape(-1, 2)
        e, n = self.road.track["origin"]
        world = sh.MultiPoint(xy * [1., -1.] + [e, n]).convex_hull
        asphalt = feature("pavement_hyd", "PG12865E0913")
        footway = feature("pavement_hyd", "PG2067577R0312")
        white = feature("markings", 1568353, "FEATUREID")
        # Distances by themselves are unsigned. Cut this actual road cross
        # section at the white line and retain only the part on the kerb.
        window = sh.Polygon([local_xyz(x,z)*[1., -1.] + [e,n]
                             for x,z in ((-3.,-7.3),(-3.,7.3),(6.,7.3),(6.,-7.3))])
        sections = split(asphalt.intersection(window), white).geoms
        self.assertEqual(len(sections), 2)
        bay, = (part for part in sections if part.distance(footway) < .001)
        self.assertTrue(bay.covers(world), "bus must stay on kerb side of line")
        kerb = world.distance(footway)
        line = world.distance(white) - .09
        # A 3.75 m shift passes the unsigned margins in the wrong lane.
        wrong = translate(world, xoff=3.75*U[0], yoff=-3.75*U[1])
        self.assertTrue(asphalt.covers(wrong))
        self.assertGreater(min(wrong.distance(footway), wrong.distance(white)-.09), .18)
        self.assertFalse(bay.covers(wrong))
        self.assertGreater(min(kerb, line), .18)
        print(f"body to kerb {kerb:.3f} m, to paint with 90 mm allowance {line:.3f} m")
        local = plan(self.body).reshape(-1, 2)
        np.testing.assert_allclose(np.ptp(local, axis=0), [2.55, 12], atol=.025)
        self.assertLess(abs(np.ptp(self.body[..., 1]) - 4.4), .1)
        # Check at both heights so a closed roof or a simple shell is caught.
        roof = plan(self.body[self.body[..., 1].min(1) > 8.30])
        self.assertGreater(roof.size, 0)
        self.assertAlmostEqual(roof[..., 1].min(), -5.88, delta=.19)
        self.assertTrue(-3.25 < roof[..., 1].max() < -.60)
        self.assertLess(plan(self.body[self.slots == 9])[..., 0].max(), -1.12,
                        "passenger doors must face the pavement")
        # Powered destination, tyres, open deck seats, door glass and grille.
        for slot in (2, 3, 5, 6, 7, 8, 9):
            self.assertIn(slot, self.slots)

    def test_destination_as_read_from_the_road(self):
        # Decode the installed LED quads, not the string passed to the builder.
        # Screen right is local -X for anyone looking into the windscreen.
        matrices = self.body[self.slots == 5]
        signs = {1: "HK1", -1: "HK1 PIER"}
        patterns = {
            "H": "101101111101101", "K": "101101110101101", "1": "010110010010111",
            " ": "000000000000000", "P": "110101110100100", "I": "111010010010111",
            "E": "111100111100111", "R": "110101110101101",
        }
        for face, label in signs.items():
            with self.subTest(end=face):
                data = matrices[plan(matrices)[:, :, 1].mean(axis=1)*face > 5.9]
                self.assertTrue(len(data))
                uv = np.stack([plan(data)[:, :, 0]*face, -data[:, :, 1]], axis=2)
                dots = .5*(uv.max(axis=1)+uv.min(axis=1))
                xy = (dots-dots.min(axis=0))/.051
                pixels, counts = np.unique(xy.round().astype(int), axis=0, return_counts=True)
                self.assertTrue(np.all(counts == 2), "two triangles per visible cell")
                desired = {(4*i+j%3,j//3) for i,ch in enumerate(label)
                           for j,v in enumerate(patterns[ch]) if v == "1"}
                self.assertTrue({tuple(p) for p in pixels} == desired,
                                f"read {label} in outward view on end {face}")
                print("outward matrix",face,label,len(pixels))

    def test_axles(self):
        pts = self.body[self.slots == 3].reshape(-1, 3)
        x, z = plan(pts).T
        errors = []
        for axle in AXLES:
            for side in (-1, 1):
                tyre = pts[(np.abs(z - axle) < .60) & (side * x > .69)]
                self.assertGreater(len(tyre), 65)
                zz = plan(tyre)[:, 1]
                self.assertLess(abs(.5 * (zz.max() + zz.min()) - axle), .004)
                self.assertAlmostEqual(np.ptp(zz), 1.01, delta=.03)
                contact = tyre[tyre[:, 1] < tyre[:, 1].min() + .003]
                self.assertGreaterEqual(np.ptp(plan(contact)[:, 0]), .19)
                for px, py, pz in contact:
                    material, floor = self.road.foot(px, pz)
                    self.assertEqual(material, 5)
                    errors.append(py - floor)
        print(f"6 tyre patches, {len(errors)} contact vertices, max error {max(map(abs, errors))*1000:.3f} mm")
        self.assertLess(max(map(abs, errors)), .010)

    def test_cost(self):
        counts = [len(self.body), len(self.shadow)]
        sizes = [(MODELS / ("trk16_" + layer + ".res")).stat().st_size for layer in MESHES]
        self.assertLessEqual(sum(counts), 9000)
        self.assertLessEqual(sum(sizes), 524288)
        print("triangles", counts, "resource bytes", sizes)
        for mesh in (self.body, self.shadow):
            self.assertTrue(np.isfinite(mesh).all())
            lengths = np.linalg.norm(np.cross(mesh[:, 2] - mesh[:, 0], mesh[:, 1] - mesh[:, 0]), axis=1)
            self.assertGreater(lengths.min(), 1e-8)

    def test_ground(self):
        # Shadow triangles must not hover over kerb steps. Probe corners,
        # edge midpoints and centroids against the matching terrain faces.
        distances = []
        for face in self.shadow:
            for x, y, z in np.vstack((face, face.mean(0), (face + np.roll(face, 1, axis=0)) * .5)):
                candidates = [height(x, z, tri) for k, tri in self.road.deck[key(x, z)] if k in (3, 5)]
                delta = [y - value for value in candidates if value is not None]
                self.assertTrue(delta, (x, z))
                distances.append(min(delta, key=lambda t: abs(t - .012)))
        print(f"{len(distances)} projected samples {min(distances)*1000:.2f} to {max(distances)*1000:.2f} mm over surface")
        self.assertGreater(min(distances), .009)
        self.assertLess(max(distances), .015)

    def test_room(self):
        self.road.index_obstacles()
        margins = []
        # 0.1 m over the complete envelope, including the upper deck.
        for i in range(27):
            for j in range(121):
                x, z = local_xyz((i-13)*.1, (j-60)*.1)
                material, floor = self.road.foot(x, z)
                self.assertEqual(material, 5)
                for h in (.0, 2.20):
                    room, limiter = self.road.room(x, floor+h, z)
                    margins.append((room, limiter or "range"))
        d, obs = min(margins)
        self.assertGreater(d, .52, (d, obs))
        other = np.array(list(tree_points()))
        trees = plan(other)
        gap = np.linalg.norm(np.maximum(np.abs(trees) - [1.275, 6.], 0.), axis=1)
        print(f"sample clearance {d:.3f} m ({obs}), nearest tree centre {gap.min():.3f} m")
        self.assertGreater(gap.min(), 2.)
        # Actual stored pedestrian centre-lines, not the notional footway.
        import csv
        with (HERE.parent/"walk"/"points.csv").open() as stream:
            paths = np.array([[float(row[d]) for d in "xyz"] for row in csv.DictReader(stream)])
        distance = np.linalg.norm(np.maximum(np.abs(plan(paths)) - [1.275, 6.], 0.), axis=1)
        self.assertGreater(distance.min(), 1.8)
        print(f"nearest pedestrian path sample {distance.min():.3f} m")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("survey", type=Path, help="TRK-16 raw HK1980 survey directory")
    args, flags = parser.parse_known_args()
    survey = args.survey
    unittest.main(argv=[sys.argv[0], *flags])
