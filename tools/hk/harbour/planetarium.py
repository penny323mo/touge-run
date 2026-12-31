"""Salisbury Road entrance and projected cladding joints on the surveyed egg."""
import numpy as np

from mesh import GLASS, LIGHT, MATTE, METAL, STONE, TILE, WARM, Wall, rgb
from shopfronts import glyph


# Inside the observed shell at the centre of its lowest horizontal section.
# The shell is asymmetric. No radius is used to construct its silhouette.
ORIGIN = np.array((-36., 3.8, 53.7))
ALUMINIUM = "e2e5e3"


def shell(points, normal):
    offset = points - ORIGIN
    radius = np.linalg.norm(offset, axis=-1)
    dot = np.einsum("...i,...i->...", offset, normal)
    return ((points[..., 1] > 4.35) & (points[..., 0] < -13.) & (radius > 17.) & (radius < 27.)
            & (normal[..., 1] > -.07) & (dot > .71 * radius))


def intersect(tri, directions):
    """Intersect rays from inside the hall with the actual simplified surface.

    For each facet, solve V q = ray with the three offsets as columns of V.
    Nonnegative q gives the barycentrics up to scale. The largest sum(q) is
    the nearest positive hit. Small blocks keep the offline working set low.
    """
    inv = np.linalg.inv((tri - ORIGIN).transpose(0, 2, 1))
    result = np.zeros(len(directions))
    for j in range(0, len(directions), 48):
        points = directions[j:j + 48]
        q = np.einsum("tij,pj->pti", inv, points)
        hit = q.sum(axis=-1)
        hit[np.any(q < -1.e-8, axis=2)] = 0.
        weight = hit.max(axis=1)
        np.divide(1., weight, out=result[j:j + 48], where=weight > 0.)
    return result


def joints(surface, tri):
    """Two diagonal families of joints on the silver cladding facing the roads."""
    normal = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    normal /= np.maximum(1.e-10, np.linalg.norm(normal, axis=1)[:, None])
    skin = tri[shell(tri.mean(axis=1), normal)]
    # A conformal direction grid keeps the diamonds nearly square around the lip.
    # Its orientation and pitch are photographic estimates. Each 3D vertex is a
    # separate survey hit, including at the narrow end of the egg.
    axis = np.array((.53, .44, -.73))
    axis /= np.linalg.norm(axis)
    east = np.cross(axis, (0., 1., 0.))
    east /= np.linalg.norm(east)
    up = np.cross(east, axis)
    a, b = np.meshgrid(np.arange(-49., 49.1, 1.75), np.arange(-9, 10) * 5.3)
    u = np.concatenate((a + b, a - b)) / (44. * np.sqrt(2))
    v = np.concatenate((a - b, -a - b)) / (44. * np.sqrt(2))
    squared = u * u + v * v
    ray = ((1. - squared)[..., None] * axis + 2 * u[..., None] * east + 2 * v[..., None] * up)
    ray /= (1. + squared)[..., None]
    active = (squared < 1.22) & (ray[..., 1] > .036)
    dist = np.zeros_like(u)
    dist[active] = intersect(skin, ray[active])
    point = ORIGIN + (dist + .074)[..., None] * ray
    # An open end at the entrance or the access ramp is never bridged.
    step = np.linalg.norm(np.diff(point, axis=1), axis=2)
    adjacent = (dist > 0.)[:, :-1] & (dist > 0.)[:, 1:] & (step < 2.78)
    tangent = np.gradient(point, axis=1)
    tangent[:, 1:][adjacent] = np.diff(point, axis=1)[adjacent]
    tangent[:, :-1][adjacent] = np.diff(point, axis=1)[adjacent]
    interior = adjacent[:, :-1] & adjacent[:, 1:]
    tangent[:, 1:-1][interior] = (point[:, 2:] - point[:, :-2])[interior]
    side = np.cross(tangent, ray)
    side *= .047 / np.maximum(np.linalg.norm(side, axis=2), .001)[..., None]
    l, r = point - side, point + side
    panel = np.stack((l[:, :-1], l[:, 1:], r[:, 1:], r[:, :-1]), axis=2)[adjacent]
    surface.triangles(panel[:, (0, 1, 2, 0, 2, 3)].reshape(-1, 3, 3), "929ea3", MATTE)
    return int(len(panel))


def entry(surface):
    """Trace the two entrance leaves, return wall, inscribed sill and red stair."""
    # Long west exhibit wall curving into a short return beneath the cantilever.
    outline = [(-100.6, 52.2), (-74., 50.1), (-71.9, 49.5), (-70., 48.2),
               (-68.1, 45.6), (-62.73, 30.31)]
    for a, b in zip(outline, outline[1:]):
        w = Wall(surface, a, b)
        for low, high, tone in ((7.48, 7.63, "9c7863"), (9.66, 9.78, "887465"),
                                (11.11, 11.91, "baa592"), (12.31, 12.42, "887465"),
                                (14.73, 14.94, "dfcfbd")):
            w.face(-.02, w.length + .02, low, high, .125, tone, STONE)
    # The free-standing tall blade and the link above the entry are both in the
    # LandsD mesh. Only their tile reveals, grooves and the lit underside are added.
    for a, b, y, top in (((-57.04, 32.56), (-57.86, 34.62), 4.6, 19.54),
                         ((-63.23, 35.06), (-55.86, 34.43), 11.71, 14.94),
                         ((-62.29, 30.43), (-68.42, 47.81), 7.46, 14.94)):
        w = Wall(surface, a, b)
        for h in np.arange(y + .34, top - .04, .79):
            w.face(0., w.length, h, h + .05, .087, "9e897c", MATTE)
        if y > 7.:
            w.face(0., w.length, y + .04, y + .16, .096, "ffe0b5", LIGHT)
    # Glazed connector at the end of the covered approach.
    w = Wall(surface, (-70.67, 52.56), (-61.11, 51.81))
    for i in range(6):
        u, v = w.length * i / 6., w.length * (i + 1) / 6.
        w.face(u, v, 4.46, 11.7, .045, "4c646d" if i % 3 else "88715b", GLASS if i % 3 else WARM)
        w.face(u, u + .1, 4.42, 11.7, .139, "c9c6bb", METAL)
    for h in (6.95, 7.36, 9.59):
        w.box(0., w.length, h, h + .13, -.02, .18, "b1b7b9", METAL, caps=False)
    name = Wall(surface, (-71.79, 38.43), (-64.36, 37.75))
    name.face(.03, name.length - .03, 4.45, 7.46, .069, "ded1bd", TILE)
    glyph(name, "香港太空館", name.length / 2, 6.76, .63, .11, "302c2c", weight=1.32, material=METAL)
    glyph(name, "HONG KONG SPACE MUSEUM", name.length / 2, 6.12, .31, .11,
          "302c2c", stretch=.8, weight=1.25, material=METAL)
    # Actual north parapet and slanted return, retaining their surveyed turns.
    edge = [(-57.3, 25.32), (-52.36, 25.), (-22.86, 22.93), (-10.11, 38.18), (-9.61, 44.18)]
    for a, b in zip(edge, edge[1:]):
        w = Wall(surface, a, b)
        w.box(-.023, w.length + .023, 3.03, 4.57, -.22, .098, "ab8070", TILE, top=False)
        w.box(-.035, w.length + .035, 4.57, 4.73, -.27, .14, "dbbca1", STONE)
        count = max(1, round(w.length / 2.58))
        for i in range(count):
            u = w.length * i / count
            w.face(u, u + .084, 3.57, 5.34, .134, "82796e", METAL)
        for h in (4.93, 5.29):
            w.box(-.021, w.length + .021, h, h + .075, -.033, .087, "bbb7a8", METAL, caps=False, rear=True)
    stairs = Wall(surface, (-70.61, 26.33), (-57.31, 25.32))
    for k in range(6):
        height = 3.79 + .147 * k
        d = .23 - .49 * k
        stairs.box(.41 * k, stairs.length, 3.23, height, d - .52, d, "b56954", TILE, caps=True)
        stairs.face(.41 * k, stairs.length, height - .065, height, d + .019, "b1a99f", METAL)
    stairs.box(2.05, stairs.length, 3.1, height, -9.83, d - .5, "b56d59", TILE)
    # Two bright tubular handrails, rising with the stair stringer.
    for u in (2.14, stairs.length - .11):
        rail = Wall(surface, stairs.xz(u, .24), stairs.xz(u, -6.17))
        for z in (0., 1.24, 2.48, 4.34, 6.3):
            rise = 3.8 + .735 * min(1., z / 2.48)
            rail.box(z - .041, z + .041, rise - .16, rise + .99, -.04, .04, "999998",
                     METAL, rear=True, top=False)
        for h in (4.23, 4.72):
            p = rail.point
            for u0, u1, y0, y1 in ((0., 2.48, h, h + .735), (2.48, 6.4, h + .735, h + .735)):
                panel = (p(u0, y0, .043), p(u1, y1, .043), p(u1, y1 + .075, .043), p(u0, y0 + .075, .043))
                surface.quad(panel, "bebebb", METAL)
                surface.quad(panel[::-1], "bebebb", METAL)


def smooth(mesh):
    """Angle-weight the surveyed tile shell only, keeping hard creases flat."""
    xyz, n, c, faces = (mesh[k] for k in ("p", "n", "c", "i"))
    dome = (c[:, 3] == TILE) & np.all(c[:, :3] == np.array(rgb(ALUMINIUM), np.float32), axis=1)
    ix = faces[np.all(dome[faces], axis=1)]
    tri = xyz[ix].astype(float)
    a, b = np.roll(tri, -1, axis=1) - tri, np.roll(tri, 1, axis=1) - tri
    angle = np.arctan2(np.linalg.norm(np.cross(a, b), axis=2), np.einsum("ijk,ijk->ij", a, b))
    points, inverse = np.unique(tri.reshape(-1, 3), axis=0, return_inverse=True)
    smoothed = np.zeros_like(points)
    np.add.at(smoothed, inverse.ravel(), (n[ix] * angle[:, :, None]).reshape(-1, 3))
    smoothed /= np.maximum(np.linalg.norm(smoothed, axis=1)[:, None], 1.e-9)
    target = smoothed[inverse.ravel()]
    ids = ix.ravel()
    accept = np.einsum("ij,ij->i", target, n[ids]) > .966
    n[ids[accept]] = target[accept]
    return int(len(np.unique(ids[accept])))
