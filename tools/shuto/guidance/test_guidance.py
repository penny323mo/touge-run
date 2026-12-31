"""Small semantic and negative controls for the offline sign audit."""
from pathlib import Path
import csv
import json
import sys
import unittest

from fontTools.ttLib import TTFont
import numpy as np
from PIL import Image

from audit import Circuit, Scene, collisions, read_mesh
from lettering import PAGE
from route_signs import NAMES


class SignChecks(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.plan = json.loads((OUT/'placements.json').read_text())
        cls.im = np.asarray(Image.open(OUT/'atlas.png'))
        with (SRC/'alignment'/'access.csv').open(encoding='utf-8-sig') as f:
            cls.places = {r['name']: r for r in csv.DictReader(f)}

    def test_only_active_mainline_places(self):
        for key, d in [('guidance', 1), ('return', -1)]:
            boards = [e for e in self.plan[key] if e['kind'] == 'gantry']
            self.assertGreaterEqual(len(boards), 10)
            self.assertTrue(np.all(np.diff([e['station'] for e in boards])*d > 300))
            for e in boards:
                place = self.places[e['destination']]
                self.assertIn(place['outer_access'], ('both', 'entry', 'exit', 'junction'))
                self.assertAlmostEqual(d*(float(place['near_s_m'])-e['station']),
                                       e['metres'], delta=20.)
                if d == -1:
                    self.assertFalse(e['bend'])

    def test_actual_ink_and_typeface_coverage(self):
        face = TTFont(Path(__file__).with_name('course.ttf'))
        letters = ('都環外回り逆急カーブ減速日本橋日本国道路元標C1OUTERREVERSEMAIN LINE0123456789m'
                   + ''.join(NAMES)+''.join(NAMES.values()))
        self.assertTrue(set(map(ord, letters)) <= set(face.getBestCmap()))
        for key, (x, y, w, h) in self.plan['rects'].items():
            if '/' not in key:
                continue
            white = (self.im[y:y+h, x:x+w] > 184).all(axis=2)
            for zone in (white[53:139, 25:115], white[50:160, 124:183],
                         white[28:108, 194:478], white[118:168, 193:473],
                         white[27:102, 497:623], white[118:170, 496:623]):
                self.assertTrue(.055 < zone.mean() < .64, key)

    def test_bridge_markers_and_confirmation(self):
        for key, direction in [('guidance', 1), ('return', -1)]:
            groups = self.plan[key]
            pair = [g for g in groups if g['kind'] == 'riverside']
            self.assertEqual(len(pair), 2)
            self.assertEqual({g['title']: g['side']*direction for g in pair},
                             {'bridge': -1, 'origin': 1})
            self.assertEqual(pair[0]['station'], pair[1]['station'])
            s = pair[0]['station']
            self.assertLessEqual(abs(s-9024.), 12.)
            gate, = [g for g in groups if g['kind'] == 'confirmation']
            self.assertTrue(46. <= gate['station']-s <= 75.)
            for g in groups:
                if g['kind'] in ('marker', 'gantry'):
                    self.assertGreaterEqual(abs(g['station']-s), 46.)
                    self.assertGreaterEqual(abs(g['station']-gate['station']), 46.)
        for title in ('bridge', 'origin', 'mainline'):
            x, y, w, h = self.plan['rects'][title]
            white = (self.im[y+9:y+h-9, x+14:x+w-14] > 184).all(axis=2)
            self.assertTrue(.095 < white.mean() < .56, title)

    def test_ring_direction_and_unmirrored_text(self):
        # Check pixels in the final PNG. Reversing the UV would mirror C1 too.
        centres = []
        for key, (x, y, w, h) in self.plan['rects'].items():
            if '/' in key:
                cx, cy, r = 68, 101, 47
            elif key in ('shield', 'reverse_shield'):
                cx, cy, r = 64, 97, 45
            else:
                continue
            ink = (self.im[y:y+h, x:x+w] > 184).all(axis=2)
            crown = ink[cy-r-4:cy-r+8]
            delta = int(crown[:, cx+2:cx+15].sum()) - int(crown[:, cx-15:cx-2].sum())
            reverse = key.startswith('-1/') or key == 'reverse_shield'
            self.assertGreater(delta*(-1 if reverse else 1), 15, key)
            if '/' in key:
                centres.append(ink[cy-21:cy+21, cx-36:cx+36])
        self.assertEqual(len(centres), 24)
        for letters in centres[1:]:
            np.testing.assert_array_equal(letters, centres[0])
        self.assertIn('reverse_shield', self.plan['rects'])

    def test_ink_side_and_continuous_arrow(self):
        for direction, key in ((1, 'guidance'), (-1, 'return')):
            tri, n, uv, material = read_mesh(OUT/(key+'.npz'))
            for turn in self.plan[key]:
                if turn['kind'] != 'turn':
                    continue
                first, end = turn['start'], turn['end']
                ids = first+np.flatnonzero(material[first:end:2] == 3)*2
                self.assertEqual(len(ids), 2*turn['panels'])
                points = tri[ids]
                # U grows towards the right as seen from the road even on the
                # inner side of a deliberately reversed event.
                horizontal = np.cross([0., 1., 0.], n[ids])
                self.assertTrue(np.all(((points[:, 1]-points[:, 0])*horizontal).sum(axis=1) > 0))
                # The physical top edge is continuous from one half to the next.
                left, right = (1, 0) if turn['side'] == -1 else (0, 1)
                self.assertTrue(np.allclose(points[:-1, left], points[1:, right], atol=.001))
                leftward = direction*turn['side'] == 1
                x, y, w, h = self.plan['rects']['left' if leftward else 'right']
                self.assertTrue(np.all(uv[ids, 0]*PAGE >= x))
                self.assertTrue(np.all(uv[ids, 0]*PAGE <= x+w))
                # Real tip of the printed arrow, not just the metadata.
                ink = self.im[y+h//2, x:x+w]
                red = (ink[:, 0]>153) & (ink[:, 1]<89)
                self.assertEqual(bool(red[20]), leftward)
                self.assertEqual(bool(red[-20]), not leftward)

    def test_road_sun_at_each_chevron(self):
        q = Circuit(SRC/'alignment'/'centre.csv', SRC/'elevation'/'profile.csv')
        for key in ('guidance', 'return'):
            with np.load(OUT/(key+'.npz'), allow_pickle=False) as mesh:
                c, i = mesh['c'], mesh['i']
            for group in self.plan[key]:
                if group['kind'] != 'turn':
                    continue
                faces = i[group['start']:group['end']:2]
                d = c[faces]
                panel = np.rint(d[d[:, 0, 3] == 3, :, :3]*255.)
                lo = round(group['first']/q.s[1])
                hi = round(group['last']/q.s[1])
                self.assertEqual(len(panel), hi-lo)
                station = (256*panel[:, :, 0]+panel[:, :, 1])*.25
                across = panel[:, :, 2]*(16./255.)-8.
                np.testing.assert_allclose(station.min(axis=1), q.s[lo:hi], atol=.126)
                np.testing.assert_allclose(station.max(axis=1), q.s[lo+1:hi+1], atol=.126)
                side = group['side']
                np.testing.assert_allclose(across.mean(axis=1), side*q.half[lo:hi], atol=.12)

    def test_a_downshifted_panel_is_an_obstruction(self):
        tri, _, _, material = read_mesh(OUT/'guidance.npz')
        cut = self.plan['guidance'][0]['end']
        printed = tri[:cut][material[:cut] == 2]
        c = Circuit(SRC/'alignment'/'centre.csv', SRC/'elevation'/'profile.csv')
        self.assertEqual(len(collisions(c, printed, margin=0, top=5.2)[0]), 0)
        dropped = printed-np.array([0., .5, 0.])
        self.assertGreater(len(collisions(c, dropped, margin=0, top=5.2)[0]), 0)

    def test_occlusion_accounts_for_height_and_endpoint(self):
        tri = np.array([[[0., -1., 1.], [0., 1., 1.], [0., 0., -1.]]])
        source = np.array([[-1., 0., 0.], [-1., 2., 0.], [-1., 0., 0.]])
        target = np.array([[1., 0., 0.], [1., 2., 0.], [0., 0., 0.]])
        np.testing.assert_array_equal(Scene(tri).blockers(source, target), [True, False, False])


if __name__ == '__main__':
    SRC, OUT = map(Path, sys.argv[1:3])
    unittest.main(argv=[sys.argv[0], *sys.argv[3:]])
