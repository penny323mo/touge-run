"""Otemachi Kawabata promenade, on the right bank of the Nihonbashi River."""
import numpy as np
import shapely as sh
from circuit import unit
from mesh import CONCRETE, STONE, xyz


class Kawabata:
    def __init__(self, c, shore, block):
        self.body = next(g for name, _, g in shore if name == '日本橋川')
        # The mapped river meanders away from C1. Use the station range to
        # isolate its right bank, but measure the 12 m path from the shore.
        chain = np.arange(7490., 8321., 5.)
        region = sh.Polygon(np.vstack((c.position(chain, 2.),
                                       c.position(chain[::-1], 64.)))).buffer(0)
        self.area = block.intersection(region).intersection(self.body.buffer(12., quad_segs=3))
        self.area = sh.set_precision(self.area, .02)
        # The setback widens into a paved office forecourt beyond the crossing.
        chain = np.arange(8090., 8226., 5.)
        plaza = sh.Polygon(np.vstack((c.position(chain, 2.), c.position(chain[::-1], 66.))))
        self.plaza = block.intersection(plaza.buffer(0))

    def uv(self, points, chain):
        # The top edge of the C1 world chart is below V=1024. Reserve the
        # next 12 m for bank distance without changing the material table.
        distance = sh.distance(sh.points(points), self.body)
        return np.column_stack((chain-7490., 1024.+distance))

    def row(self, offset, interval, region=None):
        """Sites on a constant shoreline offset, cropped at road crossings."""
        region = self.area if region is None else region
        edge = sh.boundary(self.body.buffer(offset, quad_segs=3)).intersection(region)
        groups = []
        for line in sh.get_parts(edge):
            if line.geom_type != 'LineString' or line.length < interval:
                continue
            s = np.arange(interval*.5, line.length-1., interval)
            p, q = [sh.get_coordinates(sh.line_interpolate_point(line, s+h))
                    for h in (-.5, .5)]
            groups.append(np.column_stack(((p+q)*.5, unit(q-p))))
        return np.vstack(groups) if groups else np.empty((0, 4))

    def rail(self, mesh, p, r, crest, normal):
        """Silver guardrail anchored to the same split edges as the masonry."""
        mid = .5*(p+r)-normal*.44
        keep = sh.contains_xy(self.area, *mid.T) & (np.linalg.norm(r-p, axis=1) > .48)
        if not keep.any():
            return
        normal, crest = normal[keep], crest[keep]
        p, r = p[keep]-normal*.23, r[keep]-normal*.23
        mesh.section('Kawabata rail')
        metal = np.array([.49, .535, .519])
        n = xyz(normal)
        for h, width in ((.49, .078), (.953, .127)):
            a, b = crest[:, 0]+h, crest[:, 1]+h
            mesh.quads(xyz(p, a), xyz(r, b), xyz(r, b+width), xyz(p, a+width),
                       metal, CONCRETE, n)
        count = np.ceil(np.linalg.norm(r-p, axis=1)/3.35).astype(int)
        idx = np.repeat(np.arange(len(count)), count)
        t = (np.arange(len(idx))-(np.cumsum(count)-count)[idx])/count[idx]
        base = crest[idx, 0]+(crest[idx, 1]-crest[idx, 0])*t
        tangent = unit(r-p)[idx]*.061
        q = p[idx]+(r-p)[idx]*t[:, None]-.065*normal[idx]
        mesh.quads(xyz(q-tangent, base-.05), xyz(q+tangent, base-.05),
                   xyz(q+tangent, base+1.08), xyz(q-tangent, base+1.08),
                   metal*.84, CONCRETE, n[idx])

    def seats(self, mesh, ground):
        """Short granite seating blocks on the landward edge of the path."""
        sites = self.row(8.97, 21.5)
        p, t = sites[:, :2], sites[:, 2:]
        a, b = p-t*1.32, p+t*1.32
        h = ground.actual(np.vstack((a, b))).reshape(2, -1).T
        keep = sh.contains_xy(self.area, *a.T) & sh.contains_xy(self.area, *b.T)
        keep &= np.isfinite(h).all(axis=1) & (np.ptp(h, axis=1) < .26)
        keep[ground.bldg.query(sh.points(p), predicate='dwithin', distance=1.7)[0]] = False
        mesh.section('Kawabata stone seats')
        mesh.boxes(a[keep], b[keep], .69, h[keep]-.15, h[keep]+.50,
                   [.328, .331, .318], STONE, cap_bottom=False)
