"""Read check_grid.gd's transient float32 stream. No source-mesh imports."""
import hashlib
import json
import math
import re
import struct
import sys
from collections import defaultdict
from pathlib import Path

CORE = 0.10
VISUAL = 0.15 + CORE
MIN_Y = 4.80
SEARCH = 8.0
EPS = 1e-7
GAP = 0.0005
BINS = 12
REQUIRED = {"GuiaPit": 3, "GuiaCrossing": 4, "GuiaStand": 7, "GuiaOceanus": 6, "GuiaJaiAlai": 3,
            "GuiaPalace": 3, "GuiaInternational": 7, "GuiaTerminal": 6, "GuiaSquare": 2}
# Cell, station, d(station)/d(offset). Only the designated carrier can pass.
SPANS = (("GuiaStand6", 110.0, 0.004), ("GuiaCrossing0", 367.37, 0.918),
         ("GuiaCrossing1", 381.28, 0.923), ("GuiaCrossing3", 512.40, 0.005))


def lerp(a, b, t):
    return tuple(x + (y-x)*t for x, y in zip(a, b))


def plane_value(h, p):
    return h[0]*p[0] + h[1]*p[1] + h[2]*p[2] + h[3]


def side(a, b, inside):
    """Vertical half-space, normal pointing in, distance in metres."""
    x, z = b[2]-a[2], a[0]-b[0]
    k = math.copysign(1.0/math.hypot(x, z), x*(inside[0]-a[0])+z*(inside[2]-a[2]))
    return x*k, 0.0, z*k, -(a[0]*x+a[2]*z)*k


def normal(a, b, c):
    # Clockwise winding in Godot.
    x, y, z = c[0]-a[0], c[1]-a[1], c[2]-a[2]
    i, j, k = b[0]-a[0], b[1]-a[1], b[2]-a[2]
    return y*k-z*j, z*i-x*k, x*j-y*i


def grade(a, b, c):
    """Affine vertical height above a road triangle, not normal distance."""
    x, y, z = normal(a, b, c)
    return x/y, 1.0, z/y, -a[1]-(x*a[0]+z*a[2])/y


def clip(poly, planes):
    # Clip the original 3-D triangle. Its XZ projection may be a line
    # (a vertical wall) or a single point, neither of which can be culled.
    for h in planes:
        if not poly:
            break
        out = []
        a = poly[-1]
        da = plane_value(h, a)
        for b in poly:
            db = plane_value(h, b)
            if (da < -EPS) != (db < -EPS):
                out.append(lerp(a, b, min(1.0, max(0.0, da/(da-db)))))
            if db >= -EPS:
                out.append(b)
            a, da = b, db
        poly = out
    return poly


def sample(row, extra):
    x, y, z, width, heading = row[:5]
    dx, dz = math.cos(heading)*(width+extra), -math.sin(heading)*(width+extra)
    return (x-dx, y, z-dz), (x+dx, y, z+dz)


def bounds(pts):
    return (min(p[0] for p in pts), min(p[2] for p in pts),
            max(p[0] for p in pts), max(p[2] for p in pts))


def bins(box):
    for i in range(math.floor(box[0]/BINS), math.floor(box[2]/BINS)+1):
        for j in range(math.floor(box[1]/BINS), math.floor(box[3]/BINS)+1):
            yield i, j


def intersects(a, b):
    return a[2]+EPS >= b[0] and a[3]+EPS >= b[1] and b[2]+EPS >= a[0] and b[3]+EPS >= a[1]


class Section:
    def __init__(self, i, rows):
        a, b = rows[i], rows[(i+1) % len(rows)]
        self.station = 2*(i if i < len(rows)//2 else i-len(rows))
        self.i = i
        self.ymax = max(a[1], b[1])
        self.rails = []
        self.sides = {}
        for extra in (0.0, CORE, VISUAL, SEARCH):
            l, r = sample(a, extra)
            ll, rr = sample(b, extra)
            self.sides[extra] = (side(l, ll, r), side(r, rr, l))
            if extra == 0.0:
                self.rails = ((l, ll), (r, rr))
                self.ends = (side(l, r, ll), side(ll, rr, l))
            elif extra == VISUAL:
                self.visual_box = bounds((l, r, ll, rr))
            elif extra == SEARCH:
                self.box = bounds((l, r, ll, rr))
        # Use the actual diagonal and the full +15 cm rendered road strip.
        l, r = sample(a, 0.15)
        ll, rr = sample(b, 0.15)
        self.halves = ((side(l, rr, r), grade(l, rr, r)), (side(l, rr, ll), grade(l, rr, ll)))
        self.search = self.ends + self.sides[SEARCH]

    def at(self, p):
        s, t = (plane_value(h, p) for h in self.ends)
        return round(self.station+2*s/(s+t), 5)


def projection(p, a, b):
    dx, dz = b[0]-a[0], b[2]-a[2]
    denom = dx*dx+dz*dz
    t = ((p[0]-a[0])*dx+(p[2]-a[2])*dz)/denom if denom else 0.0
    q = lerp(a, b, max(0.0, min(1.0, t)))
    return math.hypot(p[0]-q[0], p[2]-q[2]), q


def rail_distance(poly, sec, best):
    # Exact nearest feature in XZ after clipping to a 2 m section. For a
    # disjoint convex polygon and segment, at least one end is a vertex.
    for idx, h in enumerate(sec.sides[0.0]):
        signed = [plane_value(h, p) for p in poly]
        if max(signed) < -best:
            continue
        if max(signed) >= 0.0:
            continue
        a, b = sec.rails[idx]
        for i, p in enumerate(poly):
            dist, q = projection(p, a, b)
            if dist < best:
                best = dist
                yield dist, p, q, idx
            for endpoint in (a, b):
                dist, q = projection(endpoint, poly[i-1], p)
                if dist < best:
                    best = dist
                    yield dist, q, endpoint, idx


def record_min(row, key, value, p, sec, ref, **extra):
    if row.get(key) is None or value < row[key]["m"]:
        row[key] = {"m": value, "world_xyz": p, "station_m": sec.at(p),
                    "section": sec.i, "face": ref, **extra}


def add_face(row, face, box, sec, ref):
    if not intersects(box, sec.box):
        return
    poly = clip(face, sec.search)
    if not poly:
        return
    if 918 <= sec.i <= 946 or 2263 <= sec.i <= 2325:
        raise ValueError("R37 mesh reached an unrelated Lisboa or Melco width override")
    for diagonal, ground in sec.halves:
        half = clip(poly, (diagonal,))
        if not half:
            continue
        heights = [plane_value(ground, p) for p in half]
        low, high = min(heights), max(heights)
        if low <= MIN_Y and high >= -EPS:
            # Include faces whose lower edge is buried in the pavement.
            band = clip(half, (ground, (-ground[0], -1., -ground[2], MIN_Y-ground[3])))
            if band:
                overlap = clip(band, sec.sides[0.0])
                if overlap:
                    record_min(row, "low_rail_distance", 0., overlap[0], sec, ref, side="inside")
                else:
                    best = (row["low_rail_distance"] or {}).get("m", SEARCH)
                    for d, p, q, idx in rail_distance(band, sec, best):
                        record_min(row, "low_rail_distance", d, p, sec, ref,
                                   rail_xyz=q, side=("left", "right")[idx])
        if not intersects(box, sec.visual_box):
            continue
        for margin, key in ((CORE, "rail_plus_10cm"), (VISUAL, "asphalt_plus_10cm")):
            hit = clip(half, sec.sides[margin])
            if not hit:
                continue
            check = row[key]
            check["projected_pieces"] += 1
            above = clip(hit, (ground,)) if low < 0.0 else hit
            if not above:
                check["entirely_below_road"] += 1
                continue
            p = min(above, key=lambda q: plane_value(ground, q))
            clearance = max(0., plane_value(ground, p))
            record_min(check, "minimum", clearance, p, sec, ref)
            if clearance < MIN_Y-EPS:
                check["blocking_pieces"] += 1
                if len(check["examples"]) < 3:
                    check["examples"].append({"face": ref, "world_xyz": p, "m": clearance,
                                              "station_m": sec.at(p), "section": sec.i})


class Span:
    """Continuous coverage along three lines parallel to the surveyed span."""
    def __init__(self, name, station, skew, rows):
        self.name, self.station, self.skew = name, station, skew
        i = int(station/2)
        self.centre = lerp(rows[i], rows[i+1], station/2-i)
        self.cos = math.cos(self.centre[4])
        self.sin = math.sin(self.centre[4])
        self.lines = []
        for offset in (-0.55, 0., 0.55):
            pieces = []
            for j in range(i-14, i+15):
                a, b = sample(rows[j], VISUAL)
                c, d = sample(rows[j+1], VISUAL)
                interval = self.cut((a, b, d, c), offset)
                if interval:
                    pieces.append(interval)
            if not pieces:
                raise ValueError("Bridge probe does not intersect the survey")
            target = min(p[0] for p in pieces), max(p[1] for p in pieces)
            self.lines.append((offset, target, []))

    def cut(self, poly, offset):
        values = []
        for p in poly:
            x, z = p[0]-self.centre[0], p[2]-self.centre[2]
            t = x*self.cos-z*self.sin
            values.append((t, -x*self.sin-z*self.cos-self.skew*t-offset))
        intersections = []
        for i, (t, d) in enumerate(values):
            a, b = values[i-1]
            if abs(d) <= EPS:
                intersections.append(t)
            if b*d < 0.:
                intersections.append(a+(t-a)*b/(b-d))
        if len(intersections) > 1:
            return min(intersections), max(intersections)
        return None

    def add(self, face, n_y, norm):
        if n_y < norm*.96:
            return
        y = self.centre[1]
        top = clip(face, ((0., 1., 0., -y-MIN_Y), (0., -1., 0., y+8.2)))
        if not top:
            return
        for offset, target, pieces in self.lines:
            span = self.cut(top, offset)
            if span and span[1] > target[0] and span[0] < target[1]:
                pieces.append(span)

    def result(self):
        result = {"cell": self.name, "station_m": self.station, "skew": self.skew,
                  "continuous": True, "probes": []}
        for offset, (lo, hi), pieces in self.lines:
            cursor = lo
            gaps = []
            for a, b in sorted(pieces):
                if a > cursor:
                    gaps.append((cursor, a))
                cursor = max(cursor, b)
            if cursor < hi:
                gaps.append((cursor, hi))
            worst = max((b-a for a, b in gaps), default=0.0)
            if worst > GAP:
                result["continuous"] = False
            result["probes"].append({"station_shift_m": offset, "required_lateral_m": [lo, hi],
                                     "intervals": len(pieces), "max_gap_m": worst,
                                     "gaps_over_tolerance_m": [(a, b) for a, b in gaps if b-a > GAP][:8]})
        return result


def blank_check():
    return {"projected_pieces": 0, "entirely_below_road": 0,
            "blocking_pieces": 0, "minimum": None, "examples": []}


def blank_cell(lib_id):
    return {"library_id": lib_id, "surfaces": 0, "vertices": 0, "triangles": 0,
            "degenerate": 0, "degenerate_examples": [], "area_min_m2": None,
            "area_min_face": None, "low_rail_distance": None,
            "rail_plus_10cm": blank_check(), "asphalt_plus_10cm": blank_check()}


# Horizontal envelope incl. stem lean, tip sweep and quantisation.
# Measure the final deck, railings and supports, not a centre-line sketch.
PALMS = [(814.82, -687.36), (821.69, -679.04), (797.38, -673.71),
         (778.87, -673.73), (810.93, -663.07), (866.69, -682.38)]
PALM_RADIUS = 4.65


def projected_distance(p, face):
    # A point in a nonzero projection touches the projected face.
    # Degenerate (vertical) triangles reduce to their three segments.
    signs = [(v[0]-u[0])*(p[2]-u[2]) - (v[2]-u[2])*(p[0]-u[0])
             for u, v in zip(face, face[1:]+face[:1])]
    if all(s > 0 for s in signs) or all(s < 0 for s in signs):
        return 0.
    return min(projection(p, v, face[i-1])[0] for i, v in enumerate(face))


def palm_clearance(name, face, box, ref, checks):
    for r in checks:
        x, z = r["xz_m"]
        lower = math.hypot(max(0., box[0]-x, x-box[2]), max(0., box[1]-z, z-box[3]))
        if lower >= r["distance_m"]:
            continue
        distance = projected_distance((x, 0., z), face)
        if distance < r["distance_m"]:
            r.update(distance_m=distance, margin_m=distance-PALM_RADIUS, bridge=name, face=ref)


def scan_surface(stream, tag, cell, road_bins, spans, checks):
    n, k = int(tag["vertices"]), int(tag["indices"])
    if n <= 0 or k < 0 or (k or n) % 3 != 0:
        raise ValueError("Invalid vertex or triangle count in "+tag["cell"])
    data = stream.read(n*12)
    if len(data) != n*12:
        raise ValueError("Truncated XYZ stream")
    points = list(struct.iter_unpack("<fff", data))
    if not all(math.isfinite(x) for p in points for x in p):
        raise ValueError("Non-finite coordinate in "+tag["cell"])
    ids = struct.unpack("<%di" % k, stream.read(k*4)) if k else range(n)
    if k and (min(ids) < 0 or max(ids) >= n):
        raise ValueError("Invalid triangle index in "+tag["cell"])
    surface = int(tag["surface"])
    if cell["surfaces"] != surface:
        raise ValueError("Duplicate or unordered surface in "+tag["cell"])
    cell["surfaces"] += 1
    cell["vertices"] += n
    cell["triangles"] += len(ids)//3
    for i in range(0, len(ids), 3):
        face = points[ids[i]], points[ids[i+1]], points[ids[i+2]]
        ref = (surface, i//3)
        normal_xyz = normal(*face)
        norm = math.hypot(*normal_xyz)
        if cell["area_min_m2"] is None or norm*.5 < cell["area_min_m2"]:
            cell["area_min_m2"], cell["area_min_face"] = norm*.5, ref
        if norm == 0.0:
            cell["degenerate"] += 1
            if len(cell["degenerate_examples"]) < 3:
                cell["degenerate_examples"].append({"face": ref, "world_xyz": face})
            continue
        if spans is not None:
            spans.add(face, normal_xyz[1], norm)
        box = bounds(face)
        if tag["cell"].startswith("GuiaCrossing"):
            palm_clearance(tag["cell"], face, box, ref, checks)
        candidates = set()
        for key in bins(box):
            candidates.update(road_bins.get(key, ()))
        ymin = min(p[1] for p in face)
        for sec in sorted(candidates, key=lambda s: s.i):
            if ymin > sec.ymax+MIN_Y and not intersects(box, sec.visual_box):
                continue
            add_face(cell, face, box, sec, ref)


def minimum(cells, key, nested=False):
    candidates = []
    for name, cell in cells.items():
        item = cell[key]["minimum"] if nested else cell[key]
        if item is not None:
            candidates.append(dict(item, cell=name))
    return min(candidates, key=lambda r: r["m"], default=None)


def inspect(stream, survey, report):
    raw = survey.read_bytes()
    if report["schema"] != 1 or hashlib.sha256(raw).hexdigest() != report["survey_sha256"]:
        raise ValueError("Geometry format or survey hash mismatch")
    rows = json.loads(raw)["samples"]
    if len(rows) < 400 or not all(len(r) >= 5 and r[3] > 0. and
                                 all(math.isfinite(v) for v in r[:5]) for r in rows):
        raise ValueError("Invalid two-metre Guia survey")
    bins_map = defaultdict(list)
    for i in range(len(rows)):
        sec = Section(i, rows)
        for key in bins(sec.box):
            bins_map[key].append(sec)
    spans = {name: Span(name, s, slope, rows) for name, s, slope in SPANS}
    report.update({"sample_count": len(rows), "required_minimum_cells": REQUIRED, "cells": {}, "errors": [],
        "method": {"units": "metres", "survey": "web/guia.json samples incl. final-to-first section",
            "road": "2 m sections, forward XZ normals, per-side sample[3], rendered ribbon diagonal",
            "tested_clearance_m": MIN_Y, "required_margin_beyond_rail_m": CORE,
            "secondary_margin_beyond_rail_m": VISUAL, "low_rail_search_m": SEARCH,
            "acceptance": "clearance gate rail +0.10 m. Rail +0.25 m is a separate measurement.",
            "height_rule": "3D clipping against triangular grade. Below-grade pieces reported separately.",
            "piece_counts": "one mesh face may overlap multiple road triangles",
            "face": "[zero-based surface, zero-based triangle within surface]",
            "coverage": "upward deck normals >= 0.96, centre grade +4.8..8.2 m, full asphalt plus 0.10 m on each side",
            "gap_tolerance_m": GAP, "degenerate_rule": "exact zero area from stored float32 positions",
            "scope": "named district cells only. No runtime scenery, animated spectators or other libraries."}})
    cells, errors = report["cells"], report["errors"]
    checks = [dict(xz_m=p, distance_m=1e6) for p in PALMS]
    report["palm_clearance"] = {"scope": "six independent XZ discs vs all harbour crossing triangles",
                                "radius_m": PALM_RADIUS, "positions": checks}
    while True:
        line = stream.readline()
        if not line:
            raise ValueError("Geometry stream lacks a completion marker")
        tag = json.loads(line)
        if tag.get("end") is True:
            errors.extend(tag["errors"])
            if stream.read(1):
                raise ValueError("Trailing bytes after geometry")
            break
        name = tag["cell"]
        lib_id = int(tag["library_id"])
        cell = cells.setdefault(name, blank_cell(lib_id))
        if cell["library_id"] != lib_id:
            raise ValueError("Duplicate library name "+name)
        scan_surface(stream, tag, cell, bins_map, spans.get(name), checks)
    if any(r.get("margin_m", -1.) <= 0 for r in checks):
        errors.append("Missing harbour geometry or palm disc touches a crossing.")
    for prefix, required in REQUIRED.items():
        names = [n for n in cells if n.startswith(prefix)]
        indexes = [int(n[len(prefix):]) for n in names if re.fullmatch(prefix+r"(0|[1-9][0-9]*)", n)]
        if len(indexes) != len(names) or sorted(indexes) != list(range(max(required, len(indexes)))):
            errors.append("%s requires contiguous numbered cells starting at 0, at least %d. Found %s" %
                          (prefix, required, names))
    for name, cell in cells.items():
        if cell["triangles"] <= cell["degenerate"] or cell["degenerate"]:
            errors.append("%s has %d degenerate faces out of %d" % (name, cell["degenerate"], cell["triangles"]))
        if cell["rail_plus_10cm"]["blocking_pieces"]:
            errors.append(name+" intersects the protected road volume. See rail_plus_10cm examples.")
    report["crossings"] = [s.result() for s in spans.values()]
    for crossing in report["crossings"]:
        if not crossing["continuous"]:
            errors.append(crossing["cell"]+" has incomplete deck coverage")
    report["summary"] = {"cells": len(cells), "triangles": sum(c["triangles"] for c in cells.values()),
                          "degenerate": sum(c["degenerate"] for c in cells.values()),
                          "minimum_clearance": minimum(cells, "rail_plus_10cm", True),
                          "minimum_asphalt_margin_clearance": minimum(cells, "asphalt_plus_10cm", True),
                          "nearest_low_component": minimum(cells, "low_rail_distance"),
                          "secondary_violations": [k for k, c in cells.items() if c["asphalt_plus_10cm"]["blocking_pieces"]]}
    report["summary"]["asphalt_plus_10cm_status"] = "FAIL" if report["summary"]["secondary_violations"] else "PASS"
    report["status"] = "FAIL" if errors else "PASS"


def main():
    src, survey, dest = map(Path, sys.argv[1:])
    report = {}
    try:
        with src.open("rb") as stream:
            report.update(json.loads(stream.readline()))
            inspect(stream, survey, report)
    except Exception as exc:
        report["status"] = "ERROR"
        report.setdefault("errors", []).append(type(exc).__name__+": "+str(exc))
    dest.write_text(json.dumps(report, ensure_ascii=False, allow_nan=False, indent=2)+"\n", encoding="utf8")
    print("Guia grid", report["status"], json.dumps(report.get("summary", {})))
    for error in report["errors"]:
        print(error)
    return int(report["status"] != "PASS")


if __name__ == "__main__":
    sys.exit(main())
