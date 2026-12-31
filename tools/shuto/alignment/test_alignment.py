"""Regression checks for the horizontal release. No network or game process."""
import csv
from pathlib import Path
import tempfile
import unittest

import numpy as np
import shapely as sh

from route import build, DATA


class Alignment(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        tmp = tempfile.TemporaryDirectory(prefix='c1-review-')
        cls.addClassCleanup(tmp.cleanup)
        cls.folder = Path(tmp.name)
        cls.report = build(cls.folder)
        cls.rows = np.loadtxt(cls.folder/'centre.csv', skiprows=1, delimiter=',')
        cls.xy = cls.rows[:-1, 1:3]

    def test_mainline(self):
        self.assertTrue(self.report['clockwise'] and self.report['cycle'])
        np.testing.assert_array_equal(self.rows[0, 1:], self.rows[-1, 1:])
        self.assertAlmostEqual(self.rows[-1, 0], 13846.59317, places=2)
        self.assertLess(self.rows[10, 1], self.rows[0, 1]-17)
        self.assertEqual(self.report['tile_seams'], [0, 6])
        self.assertLess(self.report['gsi_hausdorff_m'], .5)
        self.assertEqual(self.report['samples_by_surface'], [12417, 766, 698, 23])
        self.assertTrue(np.isfinite(self.rows).all())
        self.assertTrue(np.all(np.diff(self.rows[:, 0]) > 0))

    def test_geometry(self):
        d = np.roll(self.xy, -1, axis=0)-self.xy
        lengths = np.linalg.norm(d, axis=1)
        self.assertLess(abs(lengths-2).max(), .001)
        v = d/lengths[:, None]
        k = np.linalg.norm(v-np.roll(v, 1, axis=0), axis=1)/lengths
        self.assertGreater(1/k.max(), 42)
        self.assertLess(1/k.max(), 45)
        self.assertTrue(np.all((self.rows[:, 4] >= 7.5) & (self.rows[:, 4] <= 12.35)))
        self.assertEqual(set(self.rows[:, 7]), {2, 3})
        self.assertLess(abs(np.diff(self.rows[:, 4])).max(), .2)

    def test_carriageway(self):
        with (DATA/'pavements.csv').open(encoding='utf-8') as f:
            faces = [(r['function'], sh.from_wkt(r['wkt'])) for r in csv.DictReader(f)]
        p = sh.points(self.xy)
        road = sh.union_all([g for code, g in faces if code in ('1000', '1020')])
        islands = sh.union_all([g for code, g in faces if code == '3000'])
        self.assertFalse(sh.contains(islands, p).any())
        missing = sh.distance(p, road) > .1
        stations = self.rows[:-1, 0][missing]
        self.assertEqual(len(stations), 352)
        self.assertTrue(np.all((stations > 3830) & (stations < 4536)))

    def test_sections_and_current_access(self):
        spans = np.loadtxt(self.folder/'sections.csv', skiprows=1, delimiter=',')
        np.testing.assert_array_equal(spans[:-1, 1], spans[1:, 0])
        self.assertEqual((spans[0, 0], spans[-1, 1]), (0, 13846.593))
        self.assertEqual(sum(spans[:, 2] == 2704), 5)
        with (self.folder/'access.csv').open(encoding='utf-8') as f:
            rows = list(csv.DictReader(f))
        self.assertEqual(len(rows), 21)
        self.assertEqual([r['name'] for r in rows if r['outer_access'] == 'junction'],
                         ['一ノ橋JCT', '谷町JCT', '三宅坂JCT', '竹橋JCT', '江戸橋JCT', '浜崎橋JCT'])
        access = {r['name']:r['outer_access'] for r in rows}
        self.assertEqual(access['新富町'], 'retired')
        self.assertEqual(access['東銀座'], 'exit')
        self.assertEqual(access['北の丸'], 'inner_only')
        self.assertEqual(access['神田橋JCT'], 'closed_branch')


if __name__ == '__main__':
    unittest.main()
