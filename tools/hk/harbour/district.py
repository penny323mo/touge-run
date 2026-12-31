"""iB1000 tower/podium reconstruction with surveyed penthouses and street relief."""
from dataclasses import dataclass
import math

import numpy as np
import shapely as sh

from landmarks import MASTERPIECE, MODELS, dress, model_mesh
from mesh import COOL, FLATS, GLASS, HIGH, LIGHT, METAL, OFFICE, STONE, TILE, VENT, tint, walls
from shopfronts import glyph, upper
from street import arcade, corner
from survey import features, parts, rows


# Named street ensembles. Tone of the repeating surface, actual frame and shop trim.
PALETTES = {
    "harbour": (HIGH, "dce9e6", "a5aca9", ("384957", "e6ebd9", "b09b77")),
    "sheraton": (OFFICE, "ffe7ce", "c19b7a", ("654f43", "efd4a7", "c3a177")),
    "shangri": (OFFICE, "e4e5db", "a7a998", ("364347", "f9d29a", "ceaf80")),
    "promenade": (HIGH, "c0dce9", "8a999d", ("3a4b54", "d1e6e5", "c59766")),
    "hotel": (OFFICE, "f1e6d1", "a49481", ("534642", "f9d48f", "ad865f")),
    "poly": (TILE, "ad654c", "a75f48", None),
    "crystal": (HIGH, "c2d9df", "a69f8c", ("534741", "ecc998", "d8bc8a")),
    "mall": (OFFICE, "e0d1b3", "a18460", ("685144", "eacc96", "b49469")),
    "mirador": (FLATS, "e2e1cc", "bdb7a7", None),
    "chungking": (FLATS, "ede2cf", "c7b69f", None),
    "civic": (OFFICE, "e2ddd4", "a29a8d", None),
    "art": (HIGH, "f0e7dc", "aba8a3", None),
}
ENSEMBLES = {
    "sheraton": ("1108247457", "1108244285"),
    "shangri": ("1108247410", "1108244080"),
    "promenade": ("1108247381", "1108243978", "1108247365", "1108243875"),
    "harbour": ("1108244152", "1108243740", "1910229204", "1108243644", "1108247313",
                "1108243494", "1108247293", "1108243333", "1108247284", "1108247278", "1108243259"),
    "mall": ("1108247384", "1108244023", "1108244072", "1108244035"),
    "crystal": ("1108247412", "1108244082", "1108244151", "1810019230", "1810019429"),
    "chungking": ("1108247433", "1108244190", "1810070927", "1810070930", "1810070931", "1810070935"),
    "mirador": ("1108247406", "1108244060"),
    "art": ("1108244397", "1810141373", "1108244270", "1108247477", "1108244367"),
    "civic": ("1108243400", "1108243672", "1108242671", "1108242925"),
    "poly": ("1108247110",),
    "hotel": ("1108244148", "1108247424", "1108247309", "1108243639", "1810079329", "1108244404"),
}
NAMES = {i: name for name, ids in ENSEMBLES.items() for i in ids}
COLOURS = {
    FLATS: ("e0d7bf", "f2dfbf", "cbd3c7", "e1d3cd", "ede3c9", "bfc9bf", "d2c8b9", "e2cbbb", "e5dfdc"),
    OFFICE: ("e4d6bf", "e9c9ac", "dbcebd", "ebe0cb", "e9ddcc", "e5d9c3", "c5c7bf", "e5c8b9"),
    HIGH: ("c3dbde", "dee4e2", "cfdbda", "b6c6ce", "c9d7d6", "c7e0dc", "d4c9b7", "bccfd2"),
}


@dataclass
class Building:
    id: str
    footprint: object
    base: float
    roof: float
    distance: float
    station: float
    name: str
    podium: bool
    model: str
    grounded: bool = True

    @property
    def seed(self):
        # Stable across interpreters and input file order.
        return (int(self.id) * 2654435761) & 0xffffffff

    def palette(self):
        if self.name:
            return PALETTES[self.name]
        tones = COLOURS
        older = 1917 <= self.station <= 2635 and self.roof < 60
        if self.roof > 86:
            material = HIGH
        elif older:
            material = (FLATS, OFFICE, FLATS, FLATS, HIGH)[self.seed % 5]
        else:
            material = (HIGH, OFFICE, FLATS, OFFICE)[self.seed % 4]
        body = tones[material][(self.seed // 7) % len(tones[material])]
        return material, body, tint(body, .64 + .025 * (self.seed % 7)), None


def outlines(study, course, stats):
    links = {i["ib_id"]: i["likely_model"] for i in rows(study / "survey" / "named_buildings.csv")
             if i["match"] == "candidate"}
    buildings = []
    truncated = []
    for a, footprint in features(study, "buildings"):
        base, roof = a["base_mPD"], a["roof_mPD"]
        if base is None or roof is None or roof - base < .7:
            stats["no_usable_height"] += 1
            continue
        d = footprint.distance(course.line)
        if footprint.area < (2. if d < 52 else 8. if d < 120 else 24.):
            stats["minor_outbuildings_omitted"] += 1
            continue
        identity = a["id"]
        name = NAMES.get(identity)
        if not name and "Polytechnic University" in (a["name_en"] or ""):
            name = "poly"
        if not name and "Hotel" in (a["name_en"] or ""):
            name = "hotel"
        if identity not in MODELS:
            tolerance = .12 if d < 25 else .28 if d < 55 else .61 if d < 120 else 1.06
            footprint = footprint.simplify(tolerance)
            if course.setback.intersects(footprint):
                original = footprint.area
                footprint = footprint.difference(course.setback).simplify(.012)
                truncated.append({"id": identity, "s": a["s_centroid_m"],
                                  "area_removed_m2": round(original - footprint.area, 3)})
        if not footprint.is_empty:
            buildings.append(Building(identity, footprint, base, roof, d, a["s_centroid_m"],
                                      name, a["type"] == "P", links.get(identity, "")))
    index = sh.STRtree([b.footprint for b in buildings])
    for a, pt in features(study, "points"):
        if a["type"] != "MTE" or a["dist_m"] > 96.:
            continue
        match = buildings[index.nearest(pt)]
        if match.footprint.distance(pt) < .24 and match.footprint.area < 145.:
            match.name = "station"
    for b in buildings:
        candidates = []
        for i in index.query(b.footprint, predicate="intersects"):
            q = buildings[i]
            if q is b or q.roof >= b.roof - .2:
                continue
            if not q.podium and (b.base < 7. or abs(q.roof - b.base) > 1.8):
                continue
            ratio = q.footprint.intersection(b.footprint).area / b.footprint.area
            if ratio > .6 or (ratio > .16 and abs(q.roof - b.base) < 1.7):
                candidates.append((ratio, q.roof))
        if candidates:
            _, deck = max(candidates)
            # Some tower entries share the podium's ground level. At the street
            # retain just the podium face, then join the upper part at the deck.
            if deck > b.base + 1.:
                stats["coincident_towers_raised"] += 1
            b.base, b.grounded = deck - .09, False
        elif b.base > 7.5:
            # Hillslope blocks beyond the edge of the survey still need a plinth.
            stats["sloped_plinths"] += 1
    stats["building_parts"] = len(buildings)
    return buildings, index, truncated


def canopy_network(study, course, surface, stats):
    raw = list(features(study, "canopies"))
    covered = []
    for kind in ("CA", "OH", "UN"):
        lines = [p for a, p in raw if a["type"] == kind and a["dist_m"] < 55.]
        # Split at line intersections, dissolve construction diagonals, then
        # retain the measured projection rather than guessing a uniform width.
        polys = sh.get_parts(sh.polygonize(sh.get_parts(sh.union_all(lines))))
        for p in parts(sh.union_all(polys)):
            if p.distance(course.line) > 40. or p.area < 2. or p.area > 510.:
                continue
            p = p.simplify(.1).difference(course.setback)
            if p.is_empty or p.area < 1.3:
                continue
            center = p.centroid.coords[0]
            ground = course.level(center)
            h = ground + {"OH": 5.6, "UN": 4.08, "CA": 4.48}[kind]
            colour = {"OH": "9c958c", "UN": "a39785", "CA": "7e8886"}[kind]
            surface.solid(p, h, h + (.54 if kind == "OH" else .26), colour, METAL, bottom=True)
            if p.distance(course.line) < 24.:
                for part in parts(p):
                    for w in walls(surface, part):
                        if w.length > 2.5:
                            w.face(.04, w.length - .04, h + .05, h + .135, .017, "f5d7aa", LIGHT)
            stats["surveyed_" + kind] += 1
            covered.append(p)
    return covered


def crown(surface, b, models, stats):
    """Trace roof plant, lift cores and secondary setbacks in the actual 3D model."""
    if not b.model or b.distance > 160 or b.podium or b.footprint.area < 65 or b.roof < 13:
        return
    v, f = models.load(b.model)
    tri = v[f]
    delta = tri[:, :, 1].mean(axis=1) - b.roof
    if delta.max() < 1.5 or delta.max() > 32:
        return
    n = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
    top = (n[:, 1] > .65) & (delta > 1.1)
    if not np.any(top):
        return
    heights = delta[top]
    projected = sh.polygons(tri[top][:, :, (0, 2)])
    # Tiered volumes from the projections of upward-facing roof planes only.
    height = np.quantile(heights, .91)
    if b.distance < 65. and height > 4.:
        levels = (1.1, height * .55)
    else:
        levels = (1.1,)
    prev = b.footprint
    base = b.roof - .16
    for j, cutoff in enumerate(levels):
        keep = heights >= cutoff
        if not np.any(keep):
            continue
        profile = sh.union_all(projected[keep], grid_size=.035)
        mask = profile.buffer(.29, join_style=2).buffer(-.29, join_style=2)
        mask = mask.intersection(prev).simplify(.43 if b.distance < 52. else .96)
        selected = [x for x in parts(mask) if x.area > (4 if b.distance < 60. else 14)]
        if not selected:
            break
        prev = sh.union_all(selected)
        y = b.roof + (levels[1] if len(levels) > 1 and j == 0 else height)
        if y <= base + .28:
            break
        surface.solid(prev, base, y, "96918a" if j == 0 else "a9aba3",
                      VENT if b.seed % 4 == 0 else STONE, "979793")
        models.crowns[b.id] = b.model
        stats["derived_roof_tiers"] += 1
        base = y - .09


def frontage(w, b, neighborhood, index, course):
    """Test the face orientation and sightline, including the middle of long walls."""
    if b.distance > 71. or w.length < 2.45:
        return None
    best = 1000.
    for f in ((.23, .5, .77) if w.length > 12 else (.5,)):
        x, z = w.xz(w.length * f, .13)
        x2, z2, *_ = course.nearest((x, z))
        delta = math.hypot(x2 - x, z2 - z)
        if delta >= best or delta > (58. if b.name else 41.):
            continue
        if (x2 - x) * w.dz - (z2 - z) * w.dx < delta * .21:
            continue
        ray = sh.LineString(((x, z), (x2, z2)))
        if any(neighborhood[i].roof > max(9., b.base + 1.5)
               and (neighborhood[i].grounded or not b.grounded)
               and neighborhood[i].footprint.intersection(ray).length > .28
               for i in index.query(ray, predicate="intersects")):
            continue
        best = delta
    if best >= 1000.:
        return None
    segment = sh.LineString((w.a, w.b))
    return best, min(3., segment.distance(course.clear) - .105)


def showcase(w, b, ground, reach, stats):
    """Waterfront elevations, mall fins and continuous upper-level entrance canopies."""
    if w.length < 8 or reach < .6:
        return
    width = w.length
    if b.name == "promenade" and not b.grounded and width > 33.:
        # A hand-drawn harbour-light ribbon runs along the street-facing wall.
        # Inset point glazing remains visible above and below the installation.
        low = b.base + 5.1
        high = min(b.roof - 2., low + 17.4)
        w.box(1.2, width - 1.2, low - .25, high + .25, .03, .68, "36485a", METAL)
        n = round(width / 1.13)
        for j in range(n):
            u = 1.38 + (width - 2.76) * j / n
            v = 1.38 + (width - 2.76) * (j + .78) / n
            t = j * math.tau / n
            w.face(u, v, low, high, .7, "385160", GLASS)
            mean = (high + low) * .5
            for k in range(3):
                y = mean + (k - 1) * 2.25 + math.sin(t * 1.7 + k * .7) * 3.1
                w.face(u, v, y - .32, y + .32, .738, ("e6af66", "6cb5bb", "c7d8e0")[k], LIGHT)
        stats["harbour_ribbons"] += 1
    if b.name == "chungking" and b.podium and width > 23. and w.dz < -.8:
        # Broad stepped entrance on Nathan Road.
        c = width * .5
        for k in range(3):
            r = 6.2 - k * .64
            y = ground + 8.78 - k * .6
            d = 1.77 + .19 * k
            tone = ("807562", "b49978", "decaa4")[k]
            w.box(c - r - .24, c + r + .24, y, y + .38, .08, d, tone, METAL)
            w.face(c - r, c + r, y + .048, y + .13, d + .018, "ffdb94", LIGHT)
            for x in (c - r, c + r):
                w.box(x - .24, x + .24, ground - .36, y, .13, d, tone, STONE)
        for j in range(19):
            u = c + (j - 9) * .49
            w.box(u - .095, u + .095, ground + 5.1, ground + 7.54, .12, 1.88, "74533e", METAL)
        # Original raised lettering from a small line alphabet, using the survey name.
        w.box(c - 4.8, c + 4.8, ground + 5.48, ground + 6.91, 1.74, 1.99, "443631", METAL)
        glyph(w, "CHUNGKING MANSIONS", c, ground + 6.21, .435, 2.027, "ffdb81")
        for j in range(3):
            w.box(c - 4.27, c + 4.27, ground - .42, ground + .14 * (j + 1),
                  .01, 2.2 - j * .49, "93867a", STONE)
        for x in (c - 3.99, c + 3.99):
            w.box(x - .25, x + .25, ground + .22, ground + 4.48, .15, 1.25, "655349", METAL)
            w.face(x - .12, x + .12, ground + .67, ground + 4.33, 1.26, "f3d79d", LIGHT)
        stats["chungking_portals"] += 1
    if b.name in ("mall", "crystal") and b.grounded:
        # Folded bronze blades on Carnarvon Road, pale glass fins on Nathan Road.
        start = ground + 6.1
        end = min(b.roof - .4, ground + (15. if b.name == "mall" else 42.))
        if end - start < 2.:
            return
        n = max(3, round(width / (1.16 if b.name == "mall" else 1.8)))
        for j in range(n):
            u = .1 + (width - .2) * j / n
            v = .1 + (width - .2) * (j + 1) / n
            d = min(reach - .05, .86 + .48 * math.sin(j * .36))
            col = "a68b65" if b.name == "mall" else "a5b9ba"
            w.face(u, v, start, end, .21, "466371", GLASS if j % 5 else COOL)
            w.box(u, u + .19, start + .09, end + .22, -.09, d, col, METAL)
            if j % 5 == 0:
                w.face(u + .04, u + .12, start + .58, end - .52, d + .02, "ffe1aa", LIGHT)
        stats["sculpted_mall_walls"] += 1


def build(surface, buildings, index, course, models, stats):
    for b in buildings:
        if b.id in MODELS:
            continue
        if b.name == "station" or (b.distance < 55 and not b.name and b.grounded and b.footprint.area < 80 and b.roof < 20.):
            facility(surface, b, course)
            stats["rail_entrances" if b.name == "station" else "service_structures"] += 1
            continue
        if b.id == "1108244035":
            # The Masterpiece stands on the inland K11 podium, 2 km after Dockside.
            xyz, ix = models.load(MASTERPIECE[0])
            dress(surface, model_mesh(xyz, ix, MASTERPIECE[2]), "rosewood")
            stats["masterpiece_mesh"] += 1
            continue
        material, tone, trim, signature = b.palette()
        near = b.distance < 58.
        old = (1918. < b.station < 2640. and not signature and b.name != "civic") or b.name in ("mirador", "chungking")
        floor_height = (3.0 if old else 3.38) + .09 * (b.seed % 5)
        for p in parts(b.footprint):
            if p.area < .22:
                continue
            surface.cap(p, b.roof, tint(trim, .93))
            if not b.grounded and b.distance < 80.:
                surface.cap(p, b.base, tint(trim, .58), underside=True)
            for w in walls(surface, p):
                seed = int(b.seed + abs(w.a[0] * 13. + w.a[1] * 7.))
                width = w.length
                street = frontage(w, b, buildings, index, course) if near else None
                basement = 0. if b.grounded else b.base
                ground = min(b.roof - .24, course.level(w.xz(width * .5))) if b.grounded else b.base
                detail = street is not None and street[0] < (54. if b.name == "poly" else 34.)
                if b.grounded:
                    # Continuous plinth down past the game terrain, including changes in grade.
                    datum = min(b.roof, max(ground + (.105 if detail else .07), b.base if b.base > 7. else 0.))
                    w.face(0., width, basement, datum, 0., tint(trim, .66), STONE, bottom=.52)
                    basement = datum
                if basement >= b.roof:
                    continue
                band = basement
                if detail and b.grounded:
                    level = 4.31 + (b.seed % 5) * .172 if old else 5.13 + (b.seed % 4) * .17
                    if b.id == "1108243736":
                        level = 5.36
                    if b.id == "1108247110" and width > 28.:
                        level = b.roof - ground
                    elif b.name == "sheraton":
                        level = b.roof - ground
                    elif b.name == "chungking":
                        level = 5.29
                    band = max(basement, min(b.roof, ground + level))
                    if not arcade(w, b, course, p, basement, band, street[1], seed, old, signature, stats):
                        w.face(0, width, basement, band, 0, tint(trim, .66), STONE, bottom=.69)
                if b.roof > band:
                    height = b.roof - band
                    uv_width = 2.5 * max(1, round(width / (2.22 + b.seed % 7 * .149)))
                    uv_height = 3 * max(1, round(height / floor_height))
                    # Align floor rows on returns. Small and blind walls use a plain finish.
                    opaque = (width < 1.44 or height < 2.63 or b.name == "art"
                              or (b.podium and b.name == "poly") or (b.roof < 11.5 and p.area < 130.))
                    u, v = (b.seed % 6) * 2.5, ((b.seed // 9) % 4) * 3.
                    uv = ((u, v), (u + uv_width, v), (u + uv_width, v + uv_height), (u, v + uv_height))
                    w.face(0., width, band, b.roof, 0., trim if opaque else tone,
                           STONE if opaque else material, bottom=.76 if b.grounded else .9, uv=uv)
                if b.name == "poly" and b.distance < 106.:
                    campus(w, b, course, stats)
                if b.id in ("1810141373", "1108244397") and w.dx > .46 and w.length > 13.:
                    art_museum(w, b, stats)
                if not detail:
                    corner(w, b, course, ground, stats)
                if not street:
                    continue
                distance, reach = street
                if reach < .12:
                    continue
                if b.name in ("poly", "sheraton"):
                    if b.name == "sheraton" and not b.grounded and reach > .89:
                        hotel_windows(w, b)
                    stats["detailed_street_walls"] += 1
                    continue
                upper(w, max(band, ground + 5.39) if b.grounded else b.base, b.roof, reach,
                      seed, material, tone, old and material != HIGH, distance < 24., stats)
                if b.name and reach > 2.3:
                    showcase(w, b, ground, reach, stats)
                stats["detailed_street_walls"] += 1
        crown(surface, b, models, stats)


def art_museum(w, b, stats):
    """The harbour museum behind the planetarium, seen down Nathan Road."""
    length = w.length
    if b.id == "1108244397":
        # The lighter glass volume is set back from the heavier gallery plinth.
        w.face(0., length, b.base, b.roof, .052, "586e77", GLASS)
        for x in np.arange(.08, length, 2.33):
            w.face(x - .051, x + .051, b.base, b.roof, .094, "aebbc0", METAL)
        w.box(0., length, b.roof - .62, b.roof, -.13, .69, "888887", METAL)
        return
    base = b.roof - 18.3
    w.face(0., length, 4.28, base, .06, "38525d", GLASS, bottom=.57)
    for x in np.arange(.22, length - .13, 3.66):
        w.box(x - .087, x + .087, 4., base, -.09, .36, "a3b2b4", METAL, top=False)
    w.box(0., length, base - .5, base, -.05, .71, "969d9d", STONE)
    # Fold each tile inwards. Winding and actual face relief carry the broken
    # diagonal bands through daytime sunlight and headlight illumination.
    columns = round(length / 2.69)
    triangles, colours = [], []
    for j in range(6):
        for k in range(columns):
            a, r = length * k / columns, length * (k + 1) / columns
            low, high = base + j * 3.05, base + (j + 1) * 3.05
            phase = k * .36 + j * .74
            x = a + (r - a) * (.5 + .23 * math.sin(phase))
            middle = w.point(x, low + 1.41 + .46 * math.cos(phase), .072)
            rim = [w.point(a, low, .218), w.point(r, low, .218),
                   w.point(r, high, .218), w.point(a, high, .218)]
            for i, tone in enumerate(("c2c4c3", "aeb6b4", "cdcbc8", "b6b8b7")):
                triangles.append((rim[i], rim[(i + 1) % 4], middle))
                colours.append(tint(tone, .954 + .046 * math.sin(phase)))
    w.mesh.triangles(triangles, colours, STONE)
    stats["art_relief_panels"] += columns * 6


def campus(w, b, course, stats):
    """Red-brick rounded service cores, slit windows and horizontal shadow lines."""
    xy = w.xz(w.length * .5)
    x, z, *_ = course.nearest(xy)
    if math.dist(xy, (x, z)) > 116.:
        return
    core = {"1108242743": "A", "1108242818": "B"}.get(b.id)
    if core:
        w.face(0., w.length, b.base, b.roof, .027, "9c5945", TILE)
        for y in np.arange(b.base + .1, b.roof - .25, 3.42):
            w.face(-.032, w.length + .032, y, y + .17, .068, "633c32", METAL)
        if math.dist(xy, (604.7, -907.5) if core == "A" else (621.2, -876.6)) < .25:
            glyph(w, core, w.length / 2, b.base + 6.04, 1.84, .093, "f3e5bd", weight=1.42)
            stats["campus_numbered_cores"] += 1
        elif w.dz > .03:
            mid = w.length * .5
            w.face(mid - .31, mid + .31, b.base + .61, b.roof - .21, .09, "39505b", GLASS)
    elif b.id == "1108247110" and w.length < 3.:
        for y in (5.34, 8.32, 12.56):
            w.face(-.033, w.length + .033, y, y + .21, .084, "794337", TILE)
    elif not b.grounded and b.roof - b.base > 6. and w.length > 7.:
        # The long classroom wings have bands of dark glazing cut into brick.
        # The opposite façades are buried in the connected podium or face inland.
        if (x - xy[0]) * w.dz - (z - xy[1]) * w.dx < -2.:
            return
        stories = max(1, round((b.roof - b.base) / 3.79))
        step = (b.roof - b.base) / stories
        near = b.distance < 61.
        for i in range(stories):
            lo = b.base + i * step + .94
            hi = lo + min(1.34, step * .41)
            w.face(0., w.length, lo, hi, .06, "3c4849", GLASS, bottom=.72)
            if near:
                w.box(0., w.length, hi, hi + .21, -.05, .28, "864c39", TILE, caps=False, top=False)
                w.face(0., w.length, lo - .15, lo, .108, "ac7960", TILE)
                bays = max(1, round(w.length / 2.27))
                for j in range(1, bays):
                    t = j * w.length / bays
                    w.face(t - .055, t + .055, lo, hi, .084, "7b7e76", METAL)
                    if (i * 7 + j * 3) % 11 < 2:
                        w.face(t + .06, t + w.length / bays - .06, lo, hi, .076, "596165", GLASS)
            stats["campus_window_bands"] += 1


def facility(surface, b, course):
    """Glazed subway entrances and metal-clad service or lift shafts."""
    station = b.name == "station"
    for poly in parts(b.footprint):
        base = course.level(poly.centroid.coords[0])
        roof = b.roof
        sill = min(base + .82, roof - .71)
        top = roof - (.54 if station else .32)
        surface.solid(poly, 0., sill, "88877f", STONE)
        surface.solid(poly, top, roof, "9dabae" if station else "797f7c", METAL, bottom=True)
        for w in walls(surface, poly):
            length = w.length
            if length < .48 or top < sill + .48:
                w.face(0., length, sill, top, 0., "696c6e", METAL)
                continue
            mid = w.xz(length * .5)
            road = course.nearest(mid)
            facing = (road[0] - mid[0]) * w.dz - (road[1] - mid[1]) * w.dx
            if b.distance > 32. or facing < -2.:
                w.face(0., length, sill, top, 0., "546569", GLASS if station else VENT)
                continue
            if station and length < 3.97:
                w.face(0., length, sill, top, 0., "243236", GLASS)
                w.face(.03, length - .03, top - .63, top, .046, "26415b", METAL)
                for j in range(3):
                    x = .11 + (length - .21) * j / 3
                    w.face(x, x + min(.32, length / 5), top - .45, top - .28, .061, "e4ebdf", LIGHT)
                w.face(.04, length - .04, top - .1, top + .065, .08, "9f453b", METAL)
            else:
                glazed = station or roof - base > 8.
                w.face(0., length, sill, top, 0., "43606a" if glazed else "5f6562",
                       GLASS if glazed else VENT, bottom=.65)
                panels = max(1, round(length / (1.52 if station else 1.19)))
                for k in range(panels):
                    x = (length - .1) * k / panels
                    if not station and b.distance > 14.:
                        w.face(x, x + .1, sill - .13, top + .12, .06, "a6abab", METAL)
                    else:
                        w.box(x, x + .1, sill - .13, top + .12, -.03, .127, "a6abab", METAL, top=False)
                    if station:
                        end = length * (k + 1) / panels
                        h = sill + (top - sill) * (.75 - .22 * k / panels)
                        w.face(x + .14, end - .04, h, h + .096, .049, "98b9c5", COOL)
                for height in np.arange(sill + .33, top - .22, 1.43):
                    if station or b.distance < 14.:
                        w.box(0., length, height, height + .11, -.025, .16, "9ba29f", METAL, caps=False)
                    else:
                        w.face(0., length, height, height + .11, .105, "9ba29f", METAL)
            w.box(0., length, top + .05, top + .19, -.035, .21, "3c5461", METAL)

def hotel_windows(w, b):
    """The white structural grid and recessed blue glazing above 20 Nathan Road."""
    width = w.length
    height = b.roof - b.base
    if width < 3. or height < 18.:
        return
    if 15. < width < 18. and w.a[1] > -50.:
        # Twin dark lift tracks at the Salisbury corner of the Nathan Road wing.
        w.face(0., width, b.base, b.roof, .065, "e7e4d9", STONE)
        for t in (width * .5 - 1.38, width * .5 + 1.38):
            w.face(t - .8, t + .8, b.base, b.roof - 1.5, .14, "31444e", GLASS)
            w.box(t - .9, t - .78, b.base, b.roof - 1.5, .033, .29, "817c6d", METAL)
        return
    w.face(0., width, b.base, b.roof, .055, "698694", GLASS, bottom=.77)
    bays = max(1, round(width / 3.78))
    for i in range(bays + 1):
        t = .17 + (width - .34) * i / bays
        w.box(t - .18, t + .18, b.base, b.roof, -.03, .55, "dedbce", STONE, top=False)
        if i < bays:
            t += (width - .34) / (2. * bays)
            w.face(t - .05, t + .05, b.base, b.roof, .123, "9dacae", METAL)
    for i in range(13):
        y = b.base + (height - .69) * i / 12
        w.box(0., width, y, y + (.69 if i else .94), -.04, .478, "d8d7ce" if i < 4 else "b28b65",
              STONE, caps=False, top=False)
