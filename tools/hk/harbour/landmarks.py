"""Selected LandsD 3D forms and original architectural treatments for the harbour loop."""
from math import cos, pi, sin

import fast_simplification
import numpy as np

import planetarium

from mesh import COOL, GLASS, HIGH, LIGHT, MATTE, METAL, OFFICE, STONE, TILE, WARM, Wall, rgb, walls
from shopfronts import glyph
from survey import parts

# Local correspondences between different survey editions, based on site and profile.
MASTERPIECE = ("B359541762701063C0", "masterpiece", 5150)
MODELS = {
    "1108244351": ("B357521725801063C1", "planetarium", 3800),
    "1108244354": ("B357271725101063C1", "west_hall", 1750),
    "1108244288": ("B357421737102063C0", "peninsula", 6500),
    "1108244290": ("B357411738401063C0", "north_wing", 2200),
    "1810178263": ("B360521726202063C0", "musea", 12400),
    "1810178253": ("B360561723301063C0", "artus", 5350),
    "1810178226": ("B361521733001063C0", "rosewood", 3200),
    "1810178227": ("B361561733402063C0", "dockside", 1900),
    "1108243181": ("B363491801601063C0", "science", 4300),
    "1108242877": ("B363231808901063C0", "history", 6900),
    "1108242853": ("B362191817101063C0", "rosary", 2850),
}


def model_mesh(vertices, faces, target):
    # The LandsD assets are open shells. Preserve boundary vertices during QEM
    # reduction or a long façade triangle can collapse across an unjoined seam.
    pos, rev = np.unique(vertices, axis=0, return_inverse=True)
    face = rev.ravel()[faces].astype(np.int32)
    xyz = pos[face]
    area = np.linalg.norm(np.cross(xyz[:, 1] - xyz[:, 0], xyz[:, 2] - xyz[:, 0]), axis=1)
    face = face[area > .0002]
    if len(face) > target:
        pos, face = fast_simplification.simplify(pos, face, target_count=target, agg=5, preserve_border=True)
    return pos[face]


def patch_attributes(tri, cross, normals):
    """Classify connected surfaces together so diagonal splits never become windows."""
    _, rev = np.unique(tri.reshape(-1, 3), axis=0, return_inverse=True)
    idx = rev.reshape(-1, 3)
    roots = list(range(len(tri)))
    seen = {}

    def find(i):
        while roots[i] != i:
            roots[i] = roots[roots[i]]
            i = roots[i]
        return i

    for i, (a, b, c) in enumerate(idx.tolist()):
        for u, v in ((a, b), (b, c), (c, a)):
            j = seen.get((v, u))
            if j is not None and normals[i] @ normals[j] > .989:
                roots[find(i)] = find(j)
            seen[(u, v)] = i
    ids = np.array([find(i) for i in range(len(tri))])
    low = np.full((len(tri), 3), np.inf)
    high = np.full((len(tri), 3), -np.inf)
    np.minimum.at(low, ids, tri.min(axis=1))
    np.maximum.at(high, ids, tri.max(axis=1))
    normal = np.zeros_like(cross)
    np.add.at(normal, ids, cross)
    normal /= np.maximum(np.linalg.norm(normal, axis=1)[:, None], 1e-10)
    return ((low[ids] + high[ids]) / 2., high[ids] - low[ids], normal[ids])


def dress(surface, tri, style):
    """Classify terraces, glazing, walls, spandrels and roofs by slope and elevation."""
    cross = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    n = cross / np.maximum(np.linalg.norm(cross, axis=1)[:, None], 1e-10)
    center = tri.mean(axis=1)
    patch, span, axis = patch_attributes(tri, cross, n)
    x, y, z = patch.T
    up = axis[:, 1]
    side, soffit = np.abs(up) < .34, up < -.55
    dy = span[:, 1]
    wide = np.maximum(span[:, 0], span[:, 2])
    facade = side & (wide > 1.45) & (dy > 2.55)
    material = np.full(len(tri), STONE, np.uint8)
    colour = np.tile(rgb("b9af9f"), (len(tri), 1))
    scale = (1., 1.)

    def paint(mask, tone, code):
        colour[mask] = rgb(tone)
        material[mask] = code

    if style in ("planetarium", "west_hall"):
        paint(up > -.6, "dfceba", TILE)
        paint((y < 5.) & (up < .8), "9b8273", STONE)
        if style == "west_hall":
            paint(side & (z > 51.) & (y < 7.46) & (dy > 1.65), "4f6671", GLASS)
            paint((np.abs(up) > .8) & (y < 5.2), "b56954", TILE)
        else:
            paint(y > 5.6, "ddd8ca", TILE)
            paint((y <= 5.6) & side, "9c8778", STONE)
    elif style in ("peninsula", "north_wing"):
        paint(up > -.6, "e4d1ae", STONE)
        paint(up > .54, "aca591", MATTE)
        paint(side & (dy < 1.5), "f6e9cf", STONE)
        if style == "north_wing":
            paint(facade & (y > 46.), "ffefd5", OFFICE)
            paint(side & (y > 116.), "ceb183", METAL)
            scale = (1.06, .91)
        else:
            paint(facade & (y > 12.) & (n[:, 0] < .8) & (n[:, 2] < .75), "fff1ce", OFFICE)
            paint(facade & (n[:, 2] < -.8) & (x > -42.), "e9d6b5", STONE)
            paint(facade & (y < 9.) & (n[:, 2] > .75), "594f44", WARM)
    elif style in ("musea", "dockside", "artus", "rosewood"):
        paint(up > -.6, "bea98d", STONE)
        paint(up > .5, "988b74", STONE)
        paint(side & (dy < 1.4), "d6bf9d", METAL)
        if style in ("musea", "dockside"):
            paint(facade & (y < 15.), "46545b", GLASS)
            paint(facade & (y >= 15.) & (y < 36.), "a88b6a", STONE)
            paint(side & (wide > 2.8) & (dy > 1.25) & (dy < 4.), "6b6356", GLASS)
            paint(side & (wide > 3.) & (dy < .27) & (y > 12.), "ffdba7", LIGHT)
        else:
            paint(facade, "d1dfdc" if style == "rosewood" else "e8d2aa", HIGH)
            paint(side & (wide < .95), "d2bb98", STONE)
            paint((dy < .65) & side & (wide > 4.), "916d50", METAL)
            scale = (.92, .78)
    elif style == "history":
        paint(up > -.5, "b2a493", STONE)
        paint(up > .58, "8c9191", METAL)
        paint((np.abs(up) > .22) & (np.abs(up) < .75) & (y > 14.), "638486", GLASS)
        paint(side & (y <= 9.) & (wide > 2.2), "536b6e", GLASS)
        paint(side & (dy < .8), "d1c3a8", STONE)
        paint(side & (y > 24.) & (dy < 3.) & (wide > 3.), "547477", GLASS)
    elif style == "science":
        paint(up > -.55, "c6c6bf", TILE)
        paint((up > .48) & (y > 23.), "77a4ac", METAL)
        paint(side & (y < 10.) & (dy > 1.6), "416570", GLASS)
        paint(side & (wide < 1.) & (y > 14.), "5997a4", METAL)
        paint(side & (y > 31.) & (dy > 1.2), "458699", GLASS)
    elif style == "rosary":
        paint(up > -.6, "eec2af", STONE)
        paint((up > .23) & (y > 10.8), "9d4934", TILE)
        paint(side & (wide < .38), "f6ead1", STONE)
        paint(side & (wide > .48) & (wide < 1.2) & (dy > 2.1) & (dy < 5.4), "536871", GLASS)
    else:
        raise KeyError(style)
    paint(soffit, "837466", MATTE)
    # Snapped azimuth keeps adjacent flat triangles on a common UV projection.
    angle = np.round(np.arctan2(axis[:, 2], axis[:, 0]) * (180 / pi)) * (pi / 180)
    origin = np.round(np.mean(center, axis=0) / 10) * 10
    u = (tri[:, :, 2] - origin[2]) * np.cos(angle[:, None]) - (tri[:, :, 0] - origin[0]) * np.sin(angle[:, None])
    uv = np.stack((u * scale[0], (tri[:, :, 1] - 4.) * scale[1]), axis=2)
    uv[~side] = tri[~side][:, :, (0, 2)]
    colour *= np.clip(.74 + (y - 3.) * .032, .68, 1.)[:, None]
    if style == "planetarium":
        paint(planetarium.shell(center, n), planetarium.ALUMINIUM, TILE)
    surface.triangles(tri[:, ::-1], colour, material, uv[:, ::-1])


def arch(wall, center, width, sill, spring, d, bay):
    """Stone archivolt, inner reveal, glazed fanlight and bronze doors."""
    p = wall.point
    rad = width * .5
    outer = rad + .22
    frame = "f5e6c7"
    wall.face(center - rad, center + rad, sill, spring, d, "324552", GLASS)
    wall.face(center - .62 * rad, center + .62 * rad, sill + .08, spring - .15,
              d + .025, "79604a" if bay % 3 else "394856", WARM if bay % 3 else GLASS)
    for u in (center - .62 * rad, center, center + .62 * rad):
        wall.face(u - .046, u + .046, sill, spring, d + .055, "c1a177", METAL)
    wall.face(center - rad, center + rad, spring - .13, spring, d + .075, "a4865d", METAL)
    fan = []
    for i in range(10):
        a, b = pi * i / 10., pi * (i + 1) / 10.

        def at(t, radius, depth):
            return p(center + cos(t) * radius, spring + sin(t) * radius, depth)

        fan.append((p(center, spring, d), at(a, rad, d), at(b, rad, d)))
        wall.mesh.quad((at(a, rad, d + .3), at(a, outer, d + .3), at(b, outer, d + .3),
                        at(b, rad, d + .3)), frame, STONE)
        wall.mesh.quad((at(a, rad, d), at(a, rad, d + .3), at(b, rad, d + .3),
                        at(b, rad, d)), "c9ae85", STONE)
    wall.mesh.triangles(fan, "4f4338", WARM)
    # Gold fanlight bars and gallery display windows beneath the arcade.
    for j in (2, 4, 6, 8):
        angle = j * pi / 10.
        u, v = cos(angle), sin(angle)
        outline = [p(center + u * t - v * offset, spring + v * t + u * offset, d + .061)
                   for t, offset in ((.03, -.025), (rad, -.025), (rad, .025), (.03, .025))]
        wall.mesh.quad(outline, "d2b579", METAL)
    wall.face(center - rad, center + rad, spring - .42, spring - .36, d + .086, "ebc682", LIGHT)
    if bay % 3:
        wall.box(center - rad + .12, center + rad - .12, sill - .07, sill + .86,
                 d, d + .21, "81603e", METAL)
        wall.face(center - rad + .12, center + rad - .12, sill + .77, sill + .85, d + .226, "f6d187", LIGHT)
        for j in (-1, 0, 1):
            x = center + j * .52 * rad
            h = sill + (1.31 if j else 1.76)
            wall.box(x - .24, x + .24, sill + .86, h, d + .07, d + .19, "b59169", METAL)
            wall.mesh.quad((p(x - .1, h, d + .125), p(x + .1, h, d + .125),
                            p(x + .18, h + .4, d + .125), p(x - .18, h + .4, d + .125)),
                           "e7ddd0" if j else "292d33")
            wall.face(x - .056, x + .056, h + .15, h + .22, d + .15, "ffca59", LIGHT)
    else:
        for x in (center - .13, center + .13):
            wall.face(x - .035, x + .035, sill + .96, sill + 1.91, d + .109, "e4c289", METAL)
        wall.face(center - rad, center + rad, spring - .66, spring - .5, d + .1, "ae9470", METAL)
    for l, r in ((center - outer, center - rad), (center + rad, center + outer)):
        wall.box(l, r, sill - .15, spring, d - .32, d + .32, frame, STONE)
        wall.box(l - .1, r + .1, spring - .15, spring + .1, d, d + .39, frame, STONE)


def peninsula(surface):
    # East wing on Nathan Road, south corner pavilions and recessed porte cochère.
    faces = [((-23.8, -85.9), (-18.3, -20.6), 15, .11),
             ((-18.45, -20.95), (-42.1, -19.04), 5, .34),
             ((-77.37, -16.15), (-100.9, -14.2), 5, .34)]
    cream, cornice = "eddcbc", "f7e8c9"
    for side, (a, b, bays, d) in enumerate(faces):
        w = Wall(surface, a, b)
        pitch = (w.length - 1.25) / bays
        for i in range(bays):
            u = .625 + (i + .5) * pitch
            arch(w, u, pitch * .74, 3.71, 7.54, d + .41, i)
            if i % 4 == 2 or side:
                # The outer edge is lower than the wall attachment.
                w.mesh.quad((w.point(u - 1.76, 7.72, d + 1.66), w.point(u + 1.76, 7.72, d + 1.66),
                             w.point(u + 1.76, 8.42, d), w.point(u - 1.76, 8.42, d)),
                            "263f5b", METAL)
                w.box(u - 1.76, u + 1.76, 7.49, 7.73, d + 1.5, d + 1.67, "253b53", METAL, rear=True)
                w.face(u - 1.76, u + 1.76, 7.52, 7.56, d + 1.69, "f1c989", LIGHT)
            for floor in range(6):
                y = 11.6 + floor * 4.89
                r = pitch * (.285 if floor < 5 else .24)
                w.face(u - r - .18, u + r + .18, y - .14, y + 3.13, d, cream, STONE)
                w.face(u - r, u + r, y, y + 2.92, d + .04, "64625b" if (i + 2 * floor) % 5 else "ad8966",
                       GLASS if (floor + i) % 3 else WARM)
                w.face(u - .044, u + .044, y, y + 2.92, d + .09, cream)
                w.face(u - r, u + r, y + 1.92, y + 2.06, d + .09, cream)
                w.box(u - r - .2, u + r + .2, y - .15, y + .05, d - .08, d + .36, cornice, STONE, caps=False)
            if i % 3 == 0:
                x = u - pitch / 2
                w.box(x - .23, x + .23, 10.43, 40.8, -.12, d + .44, cream, STONE)
        for y, h, depth in ((9.95, .33, .53), (10.41, .27, .81), (15.44, .22, .42),
                            (35.15, .34, .49), (40.21, .42, .75), (41.08, .32, 1.04)):
            w.box(0., w.length, y, y + h, -.19, d + depth, cornice, STONE)
        for i in range(0, bays - 1, 3):
            u, v = .7 + i * pitch, .7 + (i + 1.85) * pitch
            w.box(u, v, 2.9, 3.95, 1.95, 2.79, "968978", STONE, rear=True)
            w.box(u + .12, v - .12, 3.88, 4.68, 1.98, 2.76, "405c37", rear=True)
        if not side:
            mid = w.length * .5
            w.box(mid - 7.86, mid + 7.86, 9.35, 10.39, -.08, 1.04, "243849", METAL)
            glyph(w, "THE PENINSULA", mid, 9.88, .76, 1.069, "ffdc9d", stretch=.8, weight=1.24)
    # The Salisbury Road hotel turns the corner into Middle Road. Its five
    # sash-window bays sit in front of the recessed modern office tower.
    north = Wall(surface, (-41.28, -84.5), (-23.77, -85.93))
    for j in range(5):
        t = (j + .5) * north.length / 5
        for k in range(6):
            y = 11.73 + k * 4.86
            north.face(t - 1.09, t + 1.09, y, y + 2.78, .37, "52616a", GLASS)
            north.face(t - .052, t + .052, y, y + 2.78, .43, cream)
            north.face(t - 1.09, t + 1.09, y + 1.95, y + 2.08, .43, cream)
        north.box(t - .96, t + .96, 3.32, 8.42, -.13, .26, "554740", WARM)
        north.face(t - .08, t + .08, 3.43, 8.41, .28, "bca376", METAL)
    for y in (9.83, 10.32, 15.47, 35.3, 40.79):
        north.box(0., north.length, y, y + .34, -.09, .62, cornice, STONE)
    w = Wall(surface, (-43.7, -38.3), (-78.9, -35.5))
    center = w.length / 2.
    w.box(center - 7, center + 7, 8.88, 9.48, .25, 7.15, "36475a", METAL)
    w.face(center - 7., center + 7., 8.93, 9.09, 7.18, "ffd697", LIGHT)
    for i in (-6.5, -5.55, 5.55, 6.5):
        w.box(center + i - .16, center + i + .16, 3.3, 8.9, 6.26, 6.65, "ebd6b5", STONE, rear=True)


def dockside(surface, shape):
    """Curved stone ribbons, recessed displays and terraces on Salisbury Road."""
    for poly in parts(shape.simplify(.42)):
        for w in walls(surface, poly):
            mid = w.xz(.5 * w.length)
            if mid[1] > 41. or (w.dx < .26 and w.dz > -.55) or w.length < 1.15:
                continue
            for j, y in enumerate((11.9, 13.2, 18.7, 20.1, 26.4, 32.1, 38.4, 42.9)):
                projection = 1.05 + .59 * sin(mid[0] * .061 + j * .62)
                w.box(-.06, w.length + .06, y, y + (.37 if j % 2 == 0 else .74), -2.5,
                      projection, "d6bd98" if j % 2 == 0 else "ab8965", STONE)
                if j in (1, 4, 6):
                    w.face(.03, w.length - .03, y + .06, y + .18, projection + .03, "ffda98", LIGHT)
            num = max(1, round(w.length / 4.2))
            for i in range(num):
                u, v = w.length * i / num, w.length * (i + 1) / num
                w.face(u, v, 5.02, 11.87, .4, "3c4950", WARM if i % 3 == 0 else GLASS, bottom=.6)
                w.box(u, u + min(.45, w.length * .2), 4., 12., -.8, .77, "c7b39b", STONE)
                if (i + int(mid[0])) % 3:
                    w.face(u + .08, v - .08, 20.95, 25.94, .28, "4c5659", GLASS)
    for a, b in [((323.9, 8.1), (320.6, -34.2)), ((331.4, -47.), (362.7, -49.5))]:
        w = Wall(surface, a, b)
        for i in range(12):
            u = .5 + (w.length - 1.) * i / 11
            w.box(u - .24, u + .24, 37.6, 165.5, -.9, .51, "ccb498", STONE)
        for y in (54., 82., 114., 142.):
            w.box(.3, w.length - .3, y, y + 1.1, -.73, 1.09, "d9bf97", STONE)


def museums(surface):
    """Two distinct institutions. Blue metal fins and recessed stone bands."""
    w = Wall(surface, (556.9, -737.5), (584.3, -706.8))
    for u, v in ((1.4, 12.), (14.2, 26.4), (29., 39.6)):
        w.face(u, v, 9.5, 27.3, .12, "55828b", GLASS)
        for y in np.arange(10., 27., 3.45):
            w.box(u, v, y, y + .23, -.08, .45, "afc4c3", METAL)
        for x in np.arange(u, v, 1.5):
            w.box(x, x + .14, 9.4, 27.9, -.11, .84, "5f9fac", METAL)
    for a, b in (((528.8, -863.6), (563.8, -824.3)), ((562.5, -820.), (560.9, -793.8)),
                 ((577.9, -761.4), (553.8, -739.9))):
        w = Wall(surface, a, b)
        for y in (8.7, 13.3, 17.9, 22.5, 26.9):
            w.box(.04, w.length - .04, y, y + .22, -.35, .34, "cabaab", STONE)
        for u in np.arange(.95, w.length - 2.1, 5.4):
            w.face(u, u + 1.67, 10.7, 16.9, .16, "4e7074", GLASS)
            w.box(u - .2, u + 1.88, 10.41, 10.72, -.22, .45, "d0c2a9", STONE)


def build(surface, footprints, models):
    report = {}
    for identity, (model, name, budget) in MODELS.items():
        v, f = models.load(model)
        tri = model_mesh(v, f, budget)
        start = surface.count
        dress(surface, tri, name)
        if name not in ("artus", "north_wing", "rosewood"):
            # Plinth continues the surveyed outline down through the floor.
            height = {"musea": 5.62, "dockside": 5.63, "science": 5.25, "history": 5.16,
                      "rosary": 4.83, "peninsula": 4.18, "planetarium": 4.53, "west_hall": 4.53}[name]
            surface.solid(footprints[identity].simplify(.23), 0., height, "998f80", STONE)
        report[name] = {"id": identity, "model": model, "input": len(f), "geometry": surface.count - start}
        if name == "planetarium":
            panels = planetarium.joints(surface, tri)
            report[name]["joint_segments"] = panels
    start = surface.count
    planetarium.entry(surface)
    peninsula(surface)
    dockside(surface, footprints["1810178263"])
    museums(surface)
    rosary(surface)
    gallery(surface)
    report["ornament_triangles"] = surface.count - start
    return report


def lancet(w, mid, radius, sill, spring, depth, tone, code):
    """Pointed door or window, with a pale Gothic surround and centre mullion."""
    stone = "fff2da"
    w.face(mid - radius, mid + radius, sill, spring, depth, tone, code)
    w.face(mid - .041, mid + .041, sill, spring + radius * .85, depth + .049, stone)
    for side in (-1, 1):
        u = mid + radius * side
        w.box(u - .081, u + .081, sill - .09, spring, depth - .16, depth + .14, stone, STONE)
    w.box(mid - radius - .19, mid + radius + .19, sill - .11, sill + .07, depth - .13, depth + .23,
          stone, STONE)

    def at(theta, size, d):
        return w.point(mid + radius * size * cos(theta), spring + radius * size * (1 - abs(cos(theta))) ** .65 * 1.48, d)

    tri = []
    for j in range(8):
        a, b = j * pi / 8, (j + 1) * pi / 8
        tri.append((w.point(mid, spring, depth), at(a, 1., depth), at(b, 1., depth)))
        w.mesh.quad((at(a, 1., depth + .13), at(a, 1.16, depth + .13),
                     at(b, 1.16, depth + .13), at(b, 1., depth + .13)), stone, STONE)
    w.mesh.triangles(tri, tone, code)


def rosary(surface):
    # Principal wall planes measured on the LandsD church shell.
    front = Wall(surface, (436.4, -853.1), (432.3, -843.8))
    lancet(front, 5.1, 1.57, 4.65, 7.02, 1.94, "6d4231", WARM)
    for x in (1.48, 8.7):
        lancet(front, x, .54, 5.42, 8.38, .27, "497479", GLASS)
    for x in (2.62, 7.56):
        front.box(x - .16, x + .16, 4.41, 10.8, .07, 2.04, "f3e2cb", STONE)
    for x in (4.48, 4.81, 5.39, 5.72):
        front.face(x - .027, x + .027, 4.93, 7.01, 1.99, "d5b388", METAL)
    front.box(4.98, 5.22, 9.78, 12.34, 1.75, 2.18, "e4c183", METAL, rear=True)
    front.box(4.33, 5.87, 11.18, 11.43, 1.75, 2.17, "e4c183", METAL, rear=True)
    for a, b, count in (((402.5, -872.9), (426.4, -862.3), 7), ((418.8, -845.4), (398.5, -854.5), 6)):
        wall = Wall(surface, a, b)
        for i in range(count):
            x = wall.length * (i + .5) / count
            lancet(wall, x, .78, 5.78, 8.83, .21, "385e71" if i % 2 else "55586d", GLASS)
            wall.face(x - .74, x + .74, 7.22, 7.32, .28, "efdcae", METAL)


def gallery(surface):
    # The three shallow curved Chatham Road bays step up the length of the museum.
    # Measurements are (distance along a local chord, outward offset in metres).
    plane = Wall(surface, (473.3, -789.6), (509.5, -858.1))
    for bottom, top, arc in [
        (8., 15.6, [(8., -.4), (10., .1), (12., .3), (14., .3), (16., .1), (18., -.2), (20., -.6)]),
        (9.8, 18.4, [(30., .3), (32., .6), (34., .9), (36., 1.), (38., .9), (40., .7), (42., .4), (44., -.1)]),
        (6., 20.1, [(56., 1.2), (58., 1.5), (60., 1.5), (62., 1.5), (64., 1.3), (66., 1.), (68., .6)])]:
        for i, (a, b) in enumerate(zip(arc, arc[1:])):
            wall = Wall(surface, plane.xz(*a), plane.xz(*b))
            wall.box(-.03, wall.length + .03, bottom, top, -.64, .24, "526a6e", GLASS, caps=False)
            wall.box(-.093, .092, bottom - .13, top + .13, -.28, .39, "c5b89f", METAL)
            for y in np.arange(bottom, top - .12, 3.4):
                wall.box(-.02, wall.length + .02, y, y + .17, -.2, .45, "a49480", METAL, caps=False)
            if i % 3 == 1:
                wall.face(.3, wall.length - .3, bottom + .76, bottom + 2.66, .252, "558187", COOL)
