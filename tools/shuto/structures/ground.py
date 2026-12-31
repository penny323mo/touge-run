"""Street-level Tokyo. Carve connected water polygons and the sunken road out of the DEM."""
import argparse
import gzip
import json
from collections import defaultdict
from pathlib import Path

import numpy as np
import shapely as sh
from circuit import Circuit, field, right, spans, unit
from mesh import ASPHALT, CONCRETE, GRASS, PAINT, PAVING, STONE, WATER, Mesh, xyz
from riverside import Kawabata
from scipy.interpolate import RegularGridInterpolator
from scipy.ndimage import maximum_filter1d
from scipy.spatial import cKDTree

GRID = .02
RADIUS = 310.


def load(path):
    data = defaultdict(list)
    with gzip.open(path, 'rt', encoding='utf8') as f:
        for row in f:
            kind, key, value, geom = json.loads(row)
            data[kind].append((key, value, sh.from_wkt(geom)))
    return data


def polygons(g):
    parts = sh.get_parts(g)
    nested = sh.get_type_id(parts) > 3
    if nested.any():
        parts = np.concatenate([parts[~nested], sh.get_parts(parts[nested])])
    return parts[(sh.get_type_id(parts) == 3) & (sh.area(parts) > .005)]


def clean(g):
    return sh.set_precision(sh.buffer(g, 0), GRID)


def merge(items):
    return clean(sh.union_all(np.asarray(items, dtype=object), grid_size=GRID))


class DeckShade:
    """Sky occlusion by the mainline, side decks, cross streets and railways."""
    def __init__(self, c, decks):
        parts = []
        for xy, y, w, use in [(c.xy, c.y, c.half, (c.kind[:-1] == 'deck') &
                              (c.kind[1:] == 'deck')),
                              *((d.xy, d.y, d.w*.5, slice(None)) for d in decks)]:
            samples = np.column_stack((xy, y, w))
            parts.append(np.stack((samples[:-1], samples[1:]), axis=1)[use])
        segments = np.concatenate(parts)
        self.start = segments[:, 0]
        self.step = segments[:, 1]-self.start
        self.length2 = np.maximum(.001, (self.step[:, :2]**2).sum(axis=1))
        pad = segments[:, :, 3].max(axis=1)[:, None]+6.
        lo = segments[:, :, :2].min(axis=1)-pad
        hi = segments[:, :, :2].max(axis=1)+pad
        self.tree = sh.STRtree(sh.box(*lo.T, *hi.T))

    def __call__(self, points, height):
        i, j = self.tree.query(sh.points(points))
        delta = points[i]-self.start[j, :2]
        along = np.clip((delta*self.step[j, :2]).sum(axis=1)/self.length2[j], 0., 1.)
        foot = self.start[j]+self.step[j]*along[:, None]
        edge = np.linalg.norm(points[i]-foot[:, :2], axis=1)-foot[:, 3]
        gap = foot[:, 2]-np.broadcast_to(height, (len(points),))[i]
        # Lost skylight beneath a deck, not a second sun shadow. Adjacent
        # survey segments and stacked spans must not darken one another.
        shade = np.clip((6.-edge)/10., 0., 1.)*np.clip((gap-1.)/2., 0., 1.)
        result = np.zeros(len(points))
        np.maximum.at(result, i, shade)
        return result


class Ground:
    def __init__(self, circuit, work):
        self.c = c = circuit
        with np.load(work/'dem.npz') as d:
            height = np.cumsum(d['delta_cm'], axis=1)*.01
            self.sample = RegularGridInterpolator((d['x'], d['z']), height,
                                                  bounds_error=False, fill_value=2.)
            self.fallback = RegularGridInterpolator((d['x'], d['z']), d['fallback'].astype(float),
                                                    bounds_error=False, fill_value=1.)
            self.missing = RegularGridInterpolator((d['x'], d['z']), d['missing'].astype(float),
                                                   bounds_error=False, fill_value=1.)
        self.domain = clean(c.line.simplify(2).buffer(RADIUS).simplify(1.))
        self.shore = []
        self.water = self.waterways(load(work/'water.gz')['water'])
        streets = load(work/'streets.gz')
        self.bldg = sh.STRtree([x.buffer(0) for _, _, x in streets['building']])
        self.street = streets['road']
        self.rail = streets['rail']
        self.parks = merge([g.buffer(0) for _, _, g in load(work/'parks.gz')['garden']])
        self.trench = self.excavation()
        # Sample sites for the bank rise. A point on the DEM may lie in the river.
        points = []
        levels = []
        for _, h, obj in self.shore:
            edge = sh.get_coordinates(obj.segmentize(2.0))
            points.append(edge)
            levels.extend([h]*len(edge))
        self.bank = cKDTree(np.concatenate(points))
        self.level = field(levels)

    def waterways(self, rows):
        bodies = []
        for name, original, geom in rows:
            g = clean(geom).intersection(self.domain)
            if g.area < 175:
                continue
            # LOD1 often drapes a sloping triangulation across a moat. Use a
            # single level per basin inferred from its lower DEM samples.
            rim = sh.get_coordinates(g.segmentize(8.))
            interior = sh.get_coordinates(sh.point_on_surface(polygons(g)))
            z = self.sample(np.concatenate([rim, interior]))
            lon = np.quantile(z, .08)
            if name in ('日本橋川', '古川', '汐留川', '築地川') or (original < .1 and lon < 1.):
                height = -.40
            elif original > 0 and abs(original-lon) < 1.:
                height = min(original, lon-.06)
            else:
                height = lon-.16
            height = round(float(max(-.48, height)), 2)
            bodies.append(g)
            self.shore.append((name, height, g))
        return merge(bodies)

    def excavation(self):
        c = self.c
        # The driving mesh is independent. Protect its approaches as well as the
        # open cuttings. Do not cut the water directly below normal viaducts.
        near = (self.sample(c.xy) > c.y-2.) | (c.kind != 'deck')
        active = maximum_filter1d(near.astype(int), size=33, mode='wrap') > 0
        if active[0] or active[-1]:
            raise ValueError('C1 start must remain over the Furukawa channel')
        cuts = []
        for group in spans(active):
            side = c.right[group]*(c.half[group]+1.30)[:, None]
            p = c.xy[group]
            cuts.append(sh.Polygon(np.concatenate([p-side, (p+side)[::-1]])).simplify(.14))
        return merge(cuts)

    def y(self, q):
        q = field(q)
        d, i = self.bank.query(q)
        h = self.sample(q)
        # Extrapolate land to a raised quayside. A low lip follows the river,
        # taller banks follow observed retaining walls and the palace slopes.
        high = np.maximum(h, self.level[i] + 1.1)
        return h+(high-h)*np.clip((8.-d)/5., 0., 1.)

    def arterial_shapes(self):
        paths = []
        wide = self.c.line.simplify(2.).buffer(215)
        close = self.c.line.simplify(2.).buffer(122)
        nearest = self.c.line.simplify(2.).buffer(75)
        for code, width, g in self.street:
            if code != 2701 or width < 4.:
                continue
            extent = wide if width >= 13 else close if width >= 7 else nearest
            if not extent.intersects(g):
                continue
            path = g.intersection(extent).simplify(.58)
            if path.length >= 1.:
                paths.append(path.buffer(width*.47, quad_segs=1, cap_style='flat',
                                         join_style='bevel'))
        paved = merge(paths).simplify(.61)
        return clean(paved)

    def cut_adjacent(self, mesh, decks):
        """Carve visible ramp trenches where the bare-earth model spans a road."""
        self.shade = DeckShade(self.c, decks)
        cuts = []
        mesh.section('retaining walls')
        for d in decks:
            if d.type not in ('inner', 'branch'):
                continue
            p = d.xy
            offset = d.cross*(d.w*.5+.15)[:, None]
            a, b = p-offset, p+offset
            rim = np.stack([self.y(a), self.y(b)], axis=1)
            _, side, k = self.c.project(p)
            # Keep the surface over tunnels. The GSI layer does not locate
            # the exact portal of every adjoining road.
            needs = (np.max(rim, axis=1) > d.y-.06) & (self.c.kind[k] != 'tunnel')
            valid = (abs(side) > self.c.half[k]+d.w*.5+.68) & (abs(side) < 80.)
            active = maximum_filter1d(needs.astype(int), size=3) & valid
            for run in spans(active):
                if len(run) < 2:
                    continue
                cuts.append(sh.Polygon(np.concatenate([a[run], b[run][::-1]])).buffer(0))
                for j, (side, sign) in enumerate(((a, 1.), (b, -1.))):
                    edge = side[run]
                    hi = np.maximum(d.y[run]-.55, rim[run, j]+.27)
                    lo = d.y[run]-1.25
                    mesh.quads(xyz(edge[:-1], lo[:-1]), xyz(edge[1:], lo[1:]),
                               xyz(edge[1:], hi[1:]), xyz(edge[:-1], hi[:-1]),
                               [.485, .482, .442], STONE, xyz(d.right[run[:-1]]*sign))
        self.trench = self.trench.union(merge(cuts))

    def cells(self):
        # One common lattice avoids unmatched T-junctions between coarse and
        # fine terrain cells at steep banks, and maintains bounded triangles.
        box = self.domain.bounds
        size = 34.
        x, z = np.meshgrid(np.arange(box[0], box[2], size), np.arange(box[1], box[3], size))
        q = np.stack((x.ravel(), z.ravel()), axis=1)
        d, _ = self.c.tree.query(q+size*.5)
        q = q[d < RADIUS+size]
        return sh.set_precision(sh.box(*q.T, *(q+size).T), GRID)

    def foundations(self, mesh, grid, index):
        # Close the excavated terrain below the racing deck and the adjoining
        # ramps. Parent road walls are closer to the car than the soil faces.
        c = self.c
        mesh.section('trench bed')
        parts = polygons(self.trench)
        i, j = index.query(parts, predicate='intersects')
        faces = polygons(sh.intersection(parts[i], grid[j]))
        tri = sh.get_parts(sh.constrained_delaunay_triangles(faces))
        pts = sh.get_coordinates(tri).reshape(-1, 4, 2)[:, :3]
        def bed(points):
            st, _, _ = c.project(points)
            return np.minimum(c.sample(st, c.y)-2.8, self.y(points)-1.55)
        mesh.triangles(xyz(pts, bed(pts)), [.247, .253, .246], STONE)
        edges = sh.get_parts(sh.intersection(sh.boundary(parts[i]), grid[j]))
        lines = edges[sh.get_type_id(edges) == 1]
        pt, key = sh.get_coordinates(lines, return_index=True)
        good = (key[1:] == key[:-1]) & (np.linalg.norm(np.diff(pt, axis=0), axis=1) > .01)
        a, b = pt[:-1][good], pt[1:][good]
        normal = right(unit(b-a))
        mid = (a+b)*.5+.05*normal
        normal[~sh.contains_xy(self.trench, *mid.T)] *= -1.
        # At transverse ends the terrain meets a viaduct and remains below it.
        y0, y1 = self.y(a), self.y(b)
        low0, low1 = bed(a), bed(b)
        mesh.quads(xyz(a, low0), xyz(b, low1), xyz(b, y1+.025), xyz(a, y0+.025),
                   [.391, .399, .372], STONE, xyz(normal))

    def draw(self, mesh):
        paved = self.arterial_shapes()
        land = self.domain.difference(self.water).difference(self.trench)
        asphalt = land.intersection(paved)
        other = land.difference(paved)
        green = other.intersection(self.parks)
        block = other.difference(self.parks)
        self.walk = Kawabata(self.c, self.shore, block)
        block = block.difference(self.walk.area)
        self.asphalt = asphalt
        self.green = green
        grid = self.cells()
        grid_tree = sh.STRtree(grid)
        self.terrain = []
        for name, region, material, base in (
                ('footpaths', block, PAVING, [.41, .425, .422]),
                ('Kawabata path', self.walk.area, PAVING, [.482, .483, .458]),
                ('parkland', green, GRASS, [.307, .391, .208]),
                ('streets', asphalt, ASPHALT, [.296, .315, .323])):
            mesh.section(name)
            pieces = polygons(region)
            i, j = grid_tree.query(pieces, predicate='intersects')
            tiled = polygons(sh.intersection(pieces[i], grid[j]))
            tri = sh.get_parts(sh.constrained_delaunay_triangles(tiled))
            planar = sh.get_coordinates(tri).reshape(-1, 4, 2)[:, :3]
            points, indices = np.unique(planar.reshape(-1, 2), axis=0, return_inverse=True)
            y = self.y(points)
            st, side, idx = self.c.project(points)
            near = abs(side) < self.c.half[idx] + 2.7
            y[near] = np.minimum(y[near], self.c.sample(st[near], self.c.y)-1.18)
            coords = xyz(points, y)[indices].reshape(-1, 3, 3)
            self.terrain.append(coords)
            # Skylight under the elevated road, contact shade near the blocks,
            # low-frequency variation over the grass and hardscape.
            shadow = self.shade(points, y)
            tone = 1.-.42*shadow
            x, z = points.T
            tone += (.09 if material == GRASS else .035)*(np.sin(.0613*x+.025*z)
                                                          *np.sin(.047*z-.079*x))
            if material != ASPHALT:
                a, _ = self.bldg.query(sh.points(points), predicate='dwithin', distance=1.35)
                tone[np.unique(a)] *= .83
            colours = (tone[:, None]*base)[indices].reshape(-1, 3, 3)
            # Zero marks at-grade asphalt. Viaducts use station/lane UV bands.
            uv = np.zeros((len(coords), 3, 2)) if material == ASPHALT else None
            if region is self.walk.area:
                uv = self.walk.uv(points, st)[indices].reshape(-1, 3, 2)
            mesh.triangles(coords, colours, material, uv=uv)
            print(name, len(tri), flush=True)
        self.terrain = np.concatenate(self.terrain)
        self.locator = sh.STRtree(sh.polygons(self.terrain[:, :, [0, 2]]))
        self.foundations(mesh, grid, grid_tree)
        self.draw_water(mesh, grid, grid_tree)
        self.walk.seats(mesh, self)
        self.markings(mesh)

    def actual(self, q):
        """Interpolate the emitted terrain triangles, including embankment edges."""
        q = field(q).reshape(-1, 2)
        a, b = self.locator.query(sh.points(q), predicate='intersects')
        verts = self.terrain[b]
        n = np.cross(verts[:, 1]-verts[:, 0], verts[:, 2]-verts[:, 0])
        out = np.full(len(q), np.nan)
        out[a] = (verts[:, 0, 1] -
                  np.sum((q[a]-verts[:, 0, ::2])*n[:, ::2], 1)/n[:, 1])
        return out

    def draw_water(self, mesh, grid, tree):
        for j, (name, level, water) in enumerate(self.shore):
            water = water.difference(self.trench)
            if water.is_empty:
                continue
            mesh.section('water')
            parts = polygons(water)
            a, b = tree.query(parts, predicate='intersects')
            faces = polygons(sh.intersection(parts[a], grid[b]))
            tri = sh.get_parts(sh.constrained_delaunay_triangles(faces))
            q = sh.get_coordinates(tri).reshape(-1, 4, 2)[:, :3]
            shadow = self.shade(q.reshape(-1, 2), level)
            distance = self.bank.query(q.reshape(-1, 2))[0]
            tone = (1.-.35*shadow)*(.79+.21*np.clip(distance/7., 0., 1.))
            colour = [.19, .342, .342] if level < 0 else [.198, .353, .295]
            mesh.triangles(xyz(q, level), tone.reshape(-1, 3, 1)*colour, WATER)

            mesh.section('embankments')
            # Split at the same tile borders as the DEM, avoiding cracks.
            edges = sh.intersection(sh.boundary(parts[a]), grid[b])
            lines = sh.get_parts(edges)
            lines = lines[sh.get_type_id(lines) == 1]
            coords, obj = sh.get_coordinates(lines, return_index=True)
            good = (obj[1:] == obj[:-1]) & (np.linalg.norm(np.diff(coords, axis=0), axis=1) > .03)
            p, r = coords[:-1][good], coords[1:][good]
            d, i = self.c.tree.query((p+r)*.5)
            top = np.stack((self.y(p), self.y(r)), axis=1)
            # The projection of the canal can meet the edge of a portal.
            valid = (d > self.c.half[i]+1.2) | (np.max(top, axis=1) < self.c.y[i]-1.75)
            p, r, top, d, i = p[valid], r[valid], top[valid], d[valid], i[valid]
            normal = right(unit(r-p))
            mid = (p+r)*.5 + normal*.10
            normal[~sh.contains_xy(water, *mid.T)] *= -1.
            deep, crest = np.maximum(level+.16, top-.32), np.maximum(level+.32, top+.17)
            for a0, b0, colour, material in (
                    (level-.15, deep, [.33, .345, .314], STONE),
                    (deep, crest, [.542, .545, .497], CONCRETE)):
                lo, hi = np.broadcast_to(a0, top.shape), np.broadcast_to(b0, top.shape)
                mesh.quads(xyz(p, lo[:, 0]), xyz(r, lo[:, 1]), xyz(r, hi[:, 1]), xyz(p, hi[:, 0]),
                           colour, material, xyz(normal))
            visible = (d < 40.) & (d > self.c.half[i]+2.6) & (np.linalg.norm(r-p, axis=1) > 1.)
            # Dark splash line on tidal quays. Place inside the channel by
            # 35 mm so it remains legible against the vertical stone wall.
            pa, pb = (pt[visible]+normal[visible]*.035 for pt in (p, r))
            mesh.quads(xyz(pa, level-.05), xyz(pb, level-.05),
                       xyz(pb, level+.21), xyz(pa, level+.21),
                       [.175, .224, .192], STONE, xyz(normal[visible]))
            mask = (d < 81.) & (d > self.c.half[i]+2.6) & (np.linalg.norm(r-p, axis=1) > 1.)
            mesh.quads(xyz(p[mask], crest[mask, 0]), xyz(r[mask], crest[mask, 1]),
                       xyz(r[mask]-normal[mask]*.54, crest[mask, 1]),
                       xyz(p[mask]-normal[mask]*.54, crest[mask, 0]),
                       [.66, .652, .588], STONE)
            if name == '日本橋川':
                self.walk.rail(mesh, p[mask], r[mask], crest[mask], normal[mask])

    def markings(self, mesh):
        mesh.section('street paint')
        marks = []
        for lo, hi, radius in ((13., np.inf, 95.), (7.5, 13., 41.)):
            lines = [g for code, width, g in self.street if code == 2701 and lo <= width < hi]
            main = sh.get_parts(sh.line_merge(sh.union_all(lines, grid_size=.08)))
            for g in main:
                if g.length < 12 or g.distance(self.c.line) > radius:
                    continue
                u = np.arange(3., g.length-2, 9.)
                v = np.stack([sh.get_coordinates(sh.line_interpolate_point(g, u+delta))
                              for delta in (-1.6, 1.6)], axis=1)
                d, i = self.c.tree.query(v.mean(axis=1))
                marks.extend(v[(d < radius) & (d > self.c.half[i]+5.) & (self.c.kind[i] != 'tunnel')])
        if not marks:
            return
        m = np.asarray(marks)
        p, r = m[:, 0], m[:, 1]
        h = self.actual(m.reshape(-1, 2)).reshape(-1, 2)
        keep = np.isfinite(h).all(axis=1) & (abs(h[:, 1]-h[:, 0]) < .37)
        p, r, h = p[keep], r[keep], h[keep]+.041
        mesh.boxes(p, r, .18, h, h, [.78, .757, .68], PAINT, cap_bottom=False,
                   sides=False, ends=False)


def build(c, work, out):
    scene = Ground(c, work)
    mesh = Mesh()
    from network import gsi_decks, inner_decks
    scene.cut_adjacent(mesh, [*gsi_decks(c, work), *inner_decks(c)])
    scene.draw(mesh)
    report = mesh.save(out/'ground.npz')
    report['water'] = [{'name': name, 'level': z, 'area': round(g.area)}
                       for name, z, g in scene.shore]
    report['missing_dem_at_road'] = int(np.count_nonzero(scene.missing(c.xy) > .5))
    (out/'ground.json').write_text(json.dumps(report, indent=2, ensure_ascii=False)+'\n')
    print(report['groups'], report['triangles'], 'triangles', flush=True)
    return scene


if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    for name in ('centre', 'profile', 'work', 'out'):
        cli.add_argument(name, type=Path)
    a = cli.parse_args()
    a.out.mkdir(exist_ok=True, parents=True)
    build(Circuit(a.centre, a.profile), a.work, a.out)
