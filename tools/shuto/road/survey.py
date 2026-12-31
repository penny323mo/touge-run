"""Convert the C1 outer carriageway and its vertical section into a closed TrackPath."""
from __future__ import annotations

import argparse
import csv
from itertools import groupby
import json
from pathlib import Path
import numpy as np
from shapely import LineString

CREDIT = ('国土地理院最適化ベクトルタイル、国土数値情報（高速道路時系列データ・2025年時点、'
          '国土交通省）、東京都 3D 都市モデル（Project PLATEAU、2025 年度、千代田区・中央区・港区）'
          '及び東京都の点群データを加工して作成。')


def rows(path):
    with path.open(encoding='utf-8-sig') as stream:
        return list(csv.DictReader(stream))


def columns(data, *keys):
    return np.array([[float(r[k]) for r in data] for k in keys])


def spans(s, labels):
    """Boundaries halfway between adjacent samples, in forward metres."""
    out = []
    first = 0
    for kind, group in groupby(labels):
        end = first + len(list(group))
        a = .5 * (s[first-1] + s[first]) if first else 0.
        b = .5 * (s[end-1] + s[end]) if end < len(s) else s[-1]
        if kind:
            out.append((round(a, 3), round(b, 3), kind))
        first = end
    return out


class Survey:
    def __init__(self, src: Path):
        plan = rows(src/'alignment'/'centre.csv')
        height = rows(src/'elevation'/'profile.csv')
        assert len(plan) == len(height) == 6924
        g = columns(plan, 's_m', 'e', 'n')
        assert np.max(abs(g - columns(height, 's_m', 'e', 'n'))) < .0001
        self.s, e, n = g
        self.origin = [e[0], n[0]]
        self.length = self.s[-1]
        self.x, self.z = e-e[0], n[0]-n
        self.y, self.ground = columns(height, 'y_m', 'terrain_m')
        self.w = columns(plan, 'w_m')[0] * .5
        self.lanes = columns(plan, 'lanes')[0].astype(int)
        self.kind = np.array([p['kind'] for p in height])
        self.roof = np.array([p['cover'] for p in height])
        self.covers = spans(self.s, self.roof)
        self.tunnels = [[a, b] for a, b, k in self.covers if k == 'enclosed']
        self.overhead = [[a, b] for a, b, k in self.covers if k != 'enclosed']
        self.cuts = [[a, b] for a, b, k in spans(self.s, self.kind) if k == 'cutting']
        # The last row repeats the first. Drop it only for periodic derivatives.
        self.p = np.c_[self.x, self.y, self.z]
        v = np.roll(self.p[:-1], -1, axis=0)-np.roll(self.p[:-1], 1, axis=0)
        h = np.arctan2(-v[:, 0], -v[:, 2])
        delta = np.angle(np.exp(1j * (np.roll(h, -1)-np.roll(h, 1))))
        self.h = np.r_[h, h[0]]
        k = delta * .5 / self.s[1]
        self.k = np.r_[k, k[0]]
        self.r = np.c_[np.cos(self.h), np.zeros(len(self.h)), -np.sin(self.h)]
        self.f = np.c_[-np.sin(self.h), np.zeros(len(self.h)), -np.cos(self.h)]
        self.lamps = self.poles()

    def poles(self):
        # Race lighting on open sections only. Keep the start / split gates
        # and the low soffits clear, including in the reverse event.
        posts = []
        avoid = self.covers + [(d-13., d+13., '') for d in
                               (22., self.length/3+22., self.length*2/3+22., self.length-22.,
                                self.length/3-22., self.length*2/3-22.)]
        for j, s in enumerate(np.arange(36., self.length-10., 31.)):
            if any(a-10 < s < b+10 for a, b, _ in avoid):
                continue
            i = round(s/self.s[1])
            side = -1 if j % 2 else 1
            # On the 410 mm coping, between the running edge and the
            # acoustic screen. No suspended pole outside a viaduct.
            posts.append([i, round(side * (self.w[i]+.176), 3)])
        return posts

    def check(self):
        assert abs(self.length - 13846.593) < 1
        assert np.max(abs(np.diff(self.s) - 2)) < .001
        assert np.array_equal(self.p[0], self.p[-1])
        assert self.w[0] == self.w[-1] and self.w.min() >= 3.75
        step = np.diff(self.p, axis=0)
        assert np.max(abs(step[:, 1]/np.diff(self.s))) < .081
        route = LineString(self.p[:, [0, 2]])
        assert route.is_ring and abs(route.length-self.length) < .5
        clearances = []
        for offset in (0., .55, 1.):
            edges = []
            for side in (-1, 1):
                pts = self.p + self.r * (side * (self.w+offset))[:, None]
                assert ((np.diff(pts, axis=0)*step).sum(axis=1)>0).all()
                line = LineString(pts[:, [0, 2]])
                assert line.is_ring and line.disjoint(route)
                edges.append(line)
            assert edges[0].disjoint(edges[1])
            clearances.append(round(edges[0].distance(edges[1]), 4))
        assert len(self.tunnels) == 6 and self.lamps
        assert all(.17 < abs(x)-self.w[i] < .18 for i,x in self.lamps)
        assert sum(self.k>0)>200 and sum(self.k<0)>200
        assert np.max(abs(self.k)*self.w) < .17
        return dict(samples=len(self.s), station_m=self.length, length_xz=route.length,
                    spatial_m=np.linalg.norm(step,axis=1).sum(), rail_gap_m=clearances,
                    y_range_m=[self.y.min(),self.y.max()], lamps=len(self.lamps),
                    min_radius_m=1 / np.max(abs(self.k)), covers=self.covers,
                    width_range_m=[2*self.w.min(), 2*self.w.max()])

    def export(self, out: Path, resources: Path):
        out.mkdir(parents=True, exist_ok=True)
        resources.mkdir(parents=True, exist_ok=True)
        report = self.check()
        (out/'geometry.json').write_text(json.dumps(report, indent=2)+'\n')
        curvature = np.where(abs(self.k)<.0005, 0., self.k)
        samples = np.column_stack([self.p.round(4), self.w.round(4),
                                   self.h.round(7), curvature.round(7)])
        data = dict(source='https://www.mlit.go.jp/plateau/', attribution=CREDIT,
                    origin=self.origin, epsg=6677, length=self.length, closed=True,
                    tunnels=self.tunnels, overhead=self.overhead, lamps=self.lamps,
                    samples=samples.tolist())
        (resources/'trk18.json').write_text(json.dumps(data, separators=(',', ':'),
                                            ensure_ascii=False)+'\n', encoding='utf-8')
        print('C1', len(self.s)-1, 'sections,', len(self.tunnels), 'tunnels,',
              len(self.overhead), 'crossings, radius', round(report['min_radius_m'], 1))


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    for arg in ('src','out','resources'):
        cli.add_argument(arg, type=Path)
    args = cli.parse_args()
    Survey(args.src).export(args.out, args.resources)
