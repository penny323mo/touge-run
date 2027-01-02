"""Lightweight numeric and surveyed-geometry checks. This script does not run Godot."""
from __future__ import annotations

import ast
import csv
import itertools
import math
import re
import struct
import sys
import unittest
from array import array
from collections import defaultdict, namedtuple
from io import BytesIO

sys.dont_write_bytecode = True
from readmesh import BLOCK, MAX_BYTES, _decode
from audit import bounds, cells, height, key as cell_key, line_dist
from generate_paths import GROUPS, HERE, LANES, MODULE, STEP, WALKERS, generate, read_points, survey

POINTS = read_points()
SOURCE = MODULE.read_text()
if SOURCE != generate():
    raise ValueError("Regenerate the module before checking its numeric core")


def constant(name, source=SOURCE):
    """Only decode literal arrays in the checked local output."""
    body = source.split("const " + name, 1)[1].split("=", 1)[1].split("\nconst ", 1)[0]
    body = body.split("\n\n", 1)[0].strip()
    return ast.literal_eval(re.sub(r"(?:Vector[234]|AABB)\(", "(", body))


MESH = MODULE.with_name("pedestrian_mesh.gd").read_text()
_, LEG_X, SOLE_Z, HALF_WIDTH, HALF_DEPTH, *_ = constant("LEG", MESH)[1]
SOLE = [(x * HALF_WIDTH, SOLE_Z + z * HALF_DEPTH) for x, z in constant("SHOE_XZ", MESH)]
SOLE.append((0., SOLE_Z))
HEEL, TOE = max(z for _, z in SOLE), min(z for _, z in SOLE)
V3 = namedtuple("V3", "x y z")


def f32(x):
    return struct.unpack("<f", struct.pack("<f", x))[0]


class V2(namedtuple("V2", "x y")):
    def lerp(self, other, fraction):
        return V2(*(f32(x + f32(y - x)*f32(fraction)) for x, y in zip(self, other)))


class V4(namedtuple("V4", "x y z w")):
    def lerp(self, other, fraction):
        return V4(*(f32(x + f32(y - x)*f32(fraction)) for x, y in zip(self, other)))


def numeric_kernel():
    """Exercise the generated scalar expressions with Python numbers and vector stubs.

    The input is the fixed function text from this generator (never CSV or a downloaded
    script). The wrapper strips type annotations and replaces the two engine return types.
    It is deliberately not a GDScript parser, runtime test or GPU simulation.
    """
    functions = SOURCE[SOURCE.index("static func gradient"):]
    functions = re.sub(r"(?m)^static func (\w+)\((.+)\) -> \w+:",
                       lambda m: "def " + m[1] + "(" + re.sub(r": \w+", "", m[2]) + "):", functions)
    functions = re.sub(r"(?m)^(\t+)var (\w+)(?:: \w+)? :?=", r"\1\2 =", functions)
    functions = re.sub(r"(\w+)\.size\(\)", r"len(\1)", functions)
    functions = functions.replace("Transform3D(Basis(Vector3.UP, yaw), _point(line, metres))",
                                  "(line, metres, yaw, _point(line, metres))")
    vectors = lambda x: V4(*map(f32, x))
    people = [(line, vectors(a), vectors(b), V2(f32(clock), side))
              for line, a, b, (clock, side) in constant("_PEOPLE")]
    env = {"__builtins__": {}, "len": len, "range": range, "minf": min, "mini": min, "int": int,
           "clampf": lambda x, a, b: max(a, min(b, x)), "fposmod": lambda x, n: x % n,
           "Vector3": V3, "PI": math.pi, "_PEOPLE": people,
           "_PATHS": [[vectors(p) for p in lane] for lane in constant("_PATHS")],
           "_SLOPE_X": [V2(*map(f32, v)) for v in constant("_SLOPE_X")],
           "_SLOPES": [[V2(*map(f32, v)) for v in lane] for lane in constant("_SLOPES")],
           "_YAW": constant("_YAW"), "STRIDE_M": constant("STRIDE_M")}
    exec(compile(functions, "<generated scalar motion>", "exec"), env)
    return env["sample"], env["_point"], env["gradient"], people


SAMPLE, AT, GRADIENT, ACTORS = numeric_kernel()


def pose(i, t):
    out = array("f", [float("nan")]*4)
    _, station, yaw, xyz = SAMPLE(i, t, out)
    return station, yaw, xyz, *out


def timeline(i):
    _, a, b, clock = ACTORS[i]
    duration = STEP*a.y/a.z + a.w
    half = duration + b.x + b.z + b.w
    period = 2*(duration + b.z + b.w) + b.x + b.y
    return duration, half, period, clock.x


def planted_vertices(gait, yaw):
    """Projected support vertices for pedestrian.gdshader's heel, sole and toe.

    During a short step or pivot, only a stationary foot is in contact. Skip the
    lifted one. This is a numerical contact model, not an execution of the shader.
    """
    phase, weight, _, _, hint = gait
    for side in (-1, 1):
        heading = yaw
        q = (phase + (.5 if side < 0 else 0.)) % 1.
        centre = LEG_X * side
        rest = -.024 * side
        flat = False
        if weight == 0.:
            # A planted foot keeps its last world heading while the root turns.
            u = abs(hint)
            first = side * hint < 0.
            start = 0. if first else .25
            if start < u < start + .25 or start + .5 < u < start + .75:
                continue
            planted = 0. if u <= start else 1. if u >= start + .75 else .44 if first else .56
            heading -= math.copysign(math.pi, hint) * (u - planted)
            centre += .012 * side
            travel = rest
            flat = True
        elif hint != 0.:
            short = ((q - .5 * hint + .25) % 1. < .5) == (hint > 0.)
            u = abs(hint)
            if short:
                if u < .225:
                    continue
                target = -.28 if hint > 0. else .4
            elif u <= .225:
                centre += .012 * side
                target = rest
                flat = True
            elif u < (1. if hint > 0. else .938):
                continue
            else:
                target = -.96 if hint > 0. else 1.08
            travel = STEP * hint + target
        else:
            if q > .531:
                continue
            drive = min(1., 1.04 * weight)
            centre += .012 * side * (1. - drive)
            travel = rest + (2 * STEP * q - .280 - rest) * drive
        co, si = math.cos(heading), math.sin(heading)
        for j, (x, z) in enumerate(SOLE):
            if not flat and ((q < .085 and z != HEEL) or (q > .348 and z != TOE)):
                continue
            u, v = centre + x, travel + z
            yield (side, j), co * u + si * v, co * v - si * u


def sign_sightlines(audit):
    """Bound both directions of TrackBuilder.SignVerge in the XZ plane.

    Include all possible bends up to the grip floor (64/.72 m), before spacing
    and tunnel rejection. Use the actual 50 m braking-radius test and 2 m samples.
    """
    rows = audit.samples
    pitch = audit.track["length"]/(len(rows)-1)
    for sense in (1, -1):
        path = rows[::sense]
        calm = 0.
        for i, (x, _, z, w, h, k) in enumerate(path):
            left = path[max(0, i-3)][5]
            right = path[min(len(path)-1, i+3)][5]
            if abs(k) >= 1/89 and k*left > 0 and k*right > 0:
                u = math.copysign(w+.69, k)
                a = x+math.cos(h)*u, 0., z-math.sin(h)*u
                bx, _, bz = path[max(0, round(i-35/pitch))][:3]
                dx, dz = bx-a[0], bz-a[2]
                r = 8/math.hypot(dx, dz)
                yield a, (a[0]+dx*r, 0., a[2]+dz*r)
            if abs(k) < 1/50:
                calm += 2.
                continue
            if calm >= 55 and i*pitch > 80:
                bx, _, bz = path[min(len(path)-1, i+10)][:3]
                world_side = -1 if (bx-x)*math.cos(h)-(bz-z)*math.sin(h) > 0 else 1
                for gap in (150, 100, 50):
                    if gap > calm or i*pitch-gap < 40:
                        continue
                    j = round(i-gap/pitch)
                    px, _, pz, pw, ph, _ = path[j]
                    u = (pw+.69)*world_side
                    a = px+math.cos(ph)*u, 0., pz-math.sin(ph)*u
                    yield a, (a[0]+8*sense*math.sin(ph), 0., a[2]+8*sense*math.cos(ph))
            calm = 0.


def clip_to_face(a, b, triangle):
    """Intersect the XZ line with the three oriented half-planes of a floor triangle."""
    p, q, r = triangle

    def side(u, v, x):
        return (v[0]-u[0])*(x[2]-u[2]) - (v[2]-u[2])*(x[0]-u[0])

    winding = side(p, q, r)
    if abs(winding) < 1e-10:
        return None
    lo, hi = 0., 1.
    for u, v in ((p, q), (q, r), (r, p)):
        f = side(u, v, a)/winding
        g = side(u, v, b)/winding
        if max(f, g) < 0.:
            return None
        if f < 0.:
            lo = max(lo, f/(f-g))
        elif g < 0.:
            hi = min(hi, f/(f-g))
        if lo > hi:
            return None
    return lo, hi


class WalkTests(unittest.TestCase):
    def test_contract(self):
        self.assertTrue(SOURCE.startswith("extends RefCounted\n"))
        self.assertNotRegex(SOURCE, r"\b(class_name|_process|randf|Time|Engine|Node3D|load|preload)\b")
        self.assertIn("return Transform3D(Basis(Vector3.UP, yaw), _point(line, metres))", SOURCE)
        self.assertEqual((constant("COUNT"), constant("GROUP_COUNT")), (10, 3))
        self.assertEqual(constant("_FIRST"), [0, 3, 8, 10])
        self.assertEqual(constant("STRIDE_M"), 1.36)
        self.assertEqual(constant("_PATHS"), [POINTS[key] for key in LANES])
        self.assertAlmostEqual(HEEL, .068)
        self.assertAlmostEqual(TOE, -.174)
        shader = MODULE.parents[3] / "assets/shaders/pedestrian_gait.gdshaderinc"
        self.assertRegex(shader.read_text(), r"if\s*\(\s*edge\s*!=\s*0\.0*\s*\)")
        for gi, group in enumerate(GROUPS):
            low, size = constant("_BOXES")[gi]
            a, b = constant("_FIRST")[gi:gi+2]
            self.assertEqual({w.line for w in WALKERS[a:b]}, set(group))
            for key in group:
                for p in POINTS[key]:
                    for j in range(3):
                        self.assertLessEqual(low[j], p[j] - (1.1, .15, 1.1)[j] + 1e-9)
                        self.assertGreaterEqual(low[j] + size[j], p[j] + (1.1, 2.1, 1.1)[j] - 1e-9)

    def test_inner_walkway_after_bus_stop(self):
        # The gap between the traffic lanes and the water opens up after the bus.
        # Verify the walk belongs to that footway, before the crossing.
        audit = survey()
        with (HERE / "routes.csv").open(newline="") as f:
            routes = [r for r in csv.DictReader(f) if r["line"] in ("I", "J")]
        self.assertEqual([r["line"] for r in routes], ["I", "J"])
        for route in routes:
            for end in (0, 1):
                metres = int(route[f"index{end}"]) * audit.track["length"] / (len(audit.samples) - 1)
                self.assertTrue(550 <= metres < 595, metres)
                self.assertTrue(19 <= float(route[f"u{end}"]) <= 22, route)
            self.assertEqual(int(route["kind"]), 0)
        pairs = [w for w in WALKERS if w.line in ("I", "J")]
        self.assertEqual([w.line for w in pairs], ["I", "J", "I", "J"])
        self.assertEqual([w.line for w in WALKERS if w.line not in ("I", "J")],
                         ["A", "A", "C", "F", "M", "N"])
        for near, far in (pairs[:2], pairs[2:]):
            self.assertEqual(near[2:9], far[2:9])
            self.assertEqual(near.cruise, 1.17)
            self.assertLess(abs(near.low - far.low) + abs(near.offset - far.offset) * near.cruise, 1.)
            phase = abs(near.offset - far.offset) * near.cruise / (2 * STEP)
            self.assertTrue(.19 < phase < .81)
        for trailing, lead in zip(pairs[:2], pairs[2:]):
            self.assertEqual(trailing[2:9], lead[2:9])
            gap = lead.low - trailing.low
            drift = abs(lead.offset - trailing.offset) * lead.cruise
            self.assertTrue(6 < gap - drift and gap + drift < 9)

    def test_all_time_separation(self):
        # A temporal lead can reduce the gap by no more than speed * lead.
        # This covers turns / pauses and arbitrarily many loops, not one selected lap.
        gaps = {}
        for (i, w), (j, v) in itertools.combinations(enumerate(WALKERS), 2):
            if {w.line, v.line} == {"I", "J"}:
                # Both paths are straight and diagonal. Project all points onto
                # I's normal to bound the clearance even while turning.
                a, b = POINTS["I"], POINTS["J"]
                dx, dz = a[-1][0] - a[0][0], a[-1][2] - a[0][2]

                def across(p):
                    return (-dz * (p[0] - a[0][0]) + dx * (p[2] - a[0][2])) / math.hypot(dx, dz)

                dist = min(map(across, b)) - max(map(across, a))
                self.assertGreater(dist - .0003, 2.1)
                print(f"Promenade parallel gap, metres: {dist:.4f}")
            elif w.line != v.line:
                a, b = POINTS[w.line], POINTS[v.line]
                dist = max(max(min(p[k] for p in a)-max(p[k] for p in b),
                               min(p[k] for p in b)-max(p[k] for p in a)) for k in (0, 2))
            else:
                dist = v.low - (w.low + STEP*w.steps)
                if dist <= 0:
                    self.assertEqual(w[2:9], v[2:9])
                    dt = abs(w.offset - v.offset)
                    dist = v.low - w.low - w.cruise*dt
                    phase = (dt*w.cruise/1.36) % 1.
                    self.assertTrue(.19 < phase < .81)
                gaps[w.line] = round(dist, 4)
            self.assertGreater(dist - .0003, 2.0, (i, j))
        print("Guaranteed same-line centre gaps (m), before 0.3 mm rounding allowance", gaps)

    def test_motion(self):
        max_move = max_turn = max_accel = max_phase_error = 0.
        total = 0
        for i, w in enumerate(WALKERS):
            moving, outward, period, offset = timeline(i)
            travelled = 0.
            before = pose(i, -offset)
            dt = 1/60
            self.assertGreater(moving, 2*w.ramp)
            # Check each tick up to the period, then the exact, possibly fractional last tick.
            for frame in range(1, math.ceil(period/dt)+1):
                t = min(period, frame*dt)
                h = t - (frame-1)*dt
                now = pose(i, t-offset)
                s, yaw, xyz, phase, weight, speed, turn = now
                self.assertTrue(0 <= phase < 1 and 0 <= weight <= 1 and abs(turn) <= 1)
                self.assertTrue(0 <= speed <= 1.4)
                self.assertAlmostEqual(speed, weight*w.cruise, delta=3e-7)
                self.assertTrue(w.low-.00001 <= s <= w.low + STEP*w.steps+.00001)
                ds = abs(s - before[0])
                travelled += ds
                expected = (before[5] + speed)*.5*h
                self.assertAlmostEqual(ds, expected, delta=.000005)
                x0, _, z0 = before[2]
                dx, dz = xyz[0]-x0, xyz[2]-z0
                self.assertAlmostEqual(math.hypot(dx, dz), ds, delta=.00013)
                if ds > .0003:
                    self.assertAlmostEqual(-math.sin(yaw)*dx - math.cos(yaw)*dz, ds, delta=.00013)
                if turn:
                    self.assertEqual(speed, 0.)
                angle = math.degrees(yaw - before[1])
                if abs(angle) > .00001:
                    self.assertLess(ds, 1e-8)
                    self.assertGreater((before[6] + turn)*angle, 0.)
                max_move = max(max_move, math.dist(xyz, before[2]))
                max_turn = max(max_turn, abs(angle)/h)
                max_accel = max(max_accel, abs(speed - before[5])/h)
                error = abs(math.remainder(phase - before[3] - ds/1.36, 1.))
                max_phase_error = max(max_phase_error, error)
                before = now
                total += 1
            self.assertAlmostEqual(travelled, 2*w.steps*STEP, delta=.000001)
        print(f"{total} steps at 60 Hz, max movement {max_move*1000:.3f} mm, "
              f"turn {max_turn:.2f} deg/s, acceleration {max_accel:.3f} m/s², "
              f"phase error {max_phase_error:.2g} cycles")
        self.assertLess(max_move, .024)
        self.assertLess(max_turn, 200.)
        self.assertLess(max_accel, 2.1)
        self.assertLess(max_phase_error, 2e-7)

    def test_holds_turns_replay(self):
        for i, w in enumerate(WALKERS):
            moving, outward, period, offset = timeline(i)
            _, _, b, _ = ACTORS[i]
            for origin, hold, sign in ((0, b.x, w.side), (outward, b.y, -w.side)):
                t = origin + moving - offset
                start = pose(i, t)
                still = pose(i, t + hold*.5)
                pivot = pose(i, t + hold + b.z*.5)
                end = pose(i, t + hold + b.z + b.w*.5)
                self.assertEqual(start[2], still[2])
                self.assertEqual(still[2], pivot[2])
                self.assertEqual(still[2], end[2])
                self.assertEqual(still[3], pivot[3])
                self.assertEqual(still[3], end[3])
                self.assertIn(still[3], (0., .5))
                self.assertEqual((still[4:], end[4:]), ((0., 0., 0.),)*2)
                self.assertAlmostEqual(pivot[6], sign)
                self.assertAlmostEqual(end[1]-still[1], sign*math.pi)
            for t in [-offset, 0.0, 3.71, 92.5, 1e5, 43200.25]:
                p = pose(i, t)
                pose(i, t+42)
                self.assertEqual(p, pose(i, t))
                q = pose(i, t + period)
                self.assertLess(math.dist(p[2], q[2]), .0001)
                self.assertAlmostEqual(p[1], q[1], delta=.000001)
                self.assertLess(abs(math.remainder(p[3]-q[3], 1.)), .000001)

    def test_decoder_bounds(self):
        header = struct.pack("<4sIII", b"RSCC", 2, BLOCK, 80)
        for data in (b"", struct.pack("<4sIII", b"RSCC", 2, BLOCK, MAX_BYTES + 1),
                     struct.pack("<4sIII", b"RSCC", 2, 0, 80), header,
                     header + struct.pack("<I", 0xffffffff), header + struct.pack("<I", 10) + b"x",
                     header + struct.pack("<I", 5) + b"bogus"):
            with self.assertRaises(ValueError):
                _decode(BytesIO(data))

    def test_gradient(self):
        # Both tables share the same world alignment. Test left and right limits
        # of every path and gradient knot, including clamping at both endpoints.
        slopes = constant("_SLOPES")
        total, jump = 0, 0.
        for line, key in enumerate(LANES):
            actor = next(i for i, w in enumerate(WALKERS) if w.line == key)
            points = POINTS[key]
            length = points[-1][3]
            n = len(slopes[line]) - 1
            self.assertLessEqual(length / n, .5)
            stations = {p[3] for p in points} | {j * length / n for j in range(n + 1)}
            for s in stations:
                left = GRADIENT(actor, AT(line, max(0., s - .0005)))
                right = GRADIENT(actor, AT(line, min(length, s + .0005)))
                jump = max(jump, math.dist(left, right))
                total += 1
            for x, expected in ((-1e4, slopes[line][0]), (1e4, slopes[line][-1])):
                self.assertLess(math.dist(GRADIENT(actor, V3(x, 0., 0.)), expected), 1e-7)
        print(f"{total} distinct knots, max gradient change across 1 mm {jump:.7f}")
        self.assertLess(jump, .00015)

    def test_planted_soles(self):
        audit = survey()
        for direction in ("outward", "return"):
            count = 0
            worst = flat = squares = slip = 0.
            gait = array("f", [0.] * 5)
            for i, w in enumerate(WALKERS):
                _, outward, period, offset = timeline(i)
                t0, t1 = (0., outward) if direction == "outward" else (outward, period)
                previous = {}
                for tick in range(math.ceil((t1 - t0) * 60)):
                    _, _, yaw, origin = SAMPLE(i, t0 + tick / 60 - offset, gait)
                    gx, gz = GRADIENT(i, origin)
                    self.assertLessEqual(abs(gait[4]), 1.)
                    contacts = {}
                    for corner, dx, dz in planted_vertices(gait, yaw):
                        x, z = origin.x + dx, origin.z + dz
                        material, ground = audit.foot(x, z)
                        self.assertEqual(material, 0 if w.line in ("I", "J", "N") else 3)
                        error = origin.y + dx * gx + dz * gz - ground
                        flat = max(flat, abs(origin.y - ground))
                        worst = max(worst, abs(error))
                        squares += error * error
                        contacts[corner] = x, z
                        if corner in previous:
                            slip = max(slip, math.dist(previous[corner], (x, z)))
                        count += 1
                    self.assertTrue(contacts, (i, tick, gait))
                    previous = contacts
            print(f"{direction}: {count} planted vertices at 60 Hz, uncorrected max "
                  f"{flat*1000:.3f} mm, corrected max {worst*1000:.3f} mm, "
                  f"RMS {math.sqrt(squares/count)*1000:.3f} mm, max XZ drift/tick {slip*1000:.3f} mm")
            self.assertLess(worst, .006)
            self.assertLess(worst, flat * .5)
            self.assertLess(math.sqrt(squares / count), .0008)
            self.assertLess(slip, .0002)

    def test_shadow_footprint(self):
        # Both footprints are symmetric under reversal. Include intermediate
        # headings at the two turns. Values are signed and exclude any depth bias.
        audit = survey()
        circle = [(math.cos(i * math.pi / 16), math.sin(i * math.pi / 16)) for i in range(32)]
        shapes = {
            "contact": [(.38 * u * r, .66 * v * r) for r in (.5, 1.) for u, v in circle],
            "corners": [(.38 * u, .66 * v) for u, v in itertools.product((-1, 1), repeat=2)],
            "shadow": [(.15 * r * u, .15 * r * v) for r in range(1, 8) for u, v in circle],
        }
        ranges = {label: [math.inf, -math.inf] for label in shapes}
        count = 0
        headings = constant("_YAW")
        for i, w in enumerate(WALKERS):
            line = LANES.index(w.line)
            heading = headings[line]
            n = math.ceil(w.steps * STEP / .08)
            for j in range(n + 1):
                origin = AT(line, w.low + w.steps * STEP * j / n)
                gx, gz = GRADIENT(i, origin)
                for turn in range(16 if j in (0, n) else 1):
                    yaw = heading + turn * math.pi / 16
                    co, si = math.cos(yaw), math.sin(yaw)
                    for label, offsets in shapes.items():
                        if turn and label == "shadow":
                            continue  # The same full circle for every heading.
                        low, high = ranges[label]
                        for u, v in offsets:
                            dx, dz = u * co + v * si, v * co - u * si
                            kind, y = audit.foot(origin.x + dx, origin.z + dz)
                            self.assertEqual(kind, 0 if w.line in ("I", "J", "N") else 3)
                            error = origin.y + dx * gx + dz * gz - y
                            low, high = min(low, error), max(high, error)
                            count += 1
                        ranges[label] = [low, high]
        print(f"{count} shadow probes (mm above mesh before bias):",
              ", ".join(f"{k} {lo*1000:.2f} to {hi*1000:.2f}" for k, (lo, hi) in ranges.items()))
        for label, limit in (("contact", .012), ("corners", .014), ("shadow", .023)):
            self.assertLess(max(map(abs, ranges[label])), limit)

    def test_sign_verge(self):
        audit = survey()
        segments = defaultdict(list)
        nearest = 2.5
        for p, q in sign_sightlines(audit):
            for grid in cells(bounds(p, q, q), 2.5):
                segments[grid].append((p, q))
        self.assertTrue(segments)
        for line, key in enumerate(LANES):
            length = POINTS[key][-1][3]
            n = math.ceil(length/.08)
            for j in range(n+1):
                x, _, z = AT(line, length*j/n)
                for a, b in segments[cell_key(x, z)]:
                    nearest = min(nearest, line_dist(x, z, a, b))
        print(f"Closest sampled distance to 8 m sign approach, both directions: {nearest:.3f} m")
        self.assertGreater(nearest-.0402, 1.4)

    def test_all_terrain_crossings(self):
        # Between consecutive triangle crossings, both heights are affine functions.
        # The worst vertical difference therefore occurs at one of the two ends.
        audit = survey()
        worst = 0.
        pieces = 0
        for line, knots in zip(LANES, constant("_PATHS")):
            pts = [tuple(map(f32, k[:3])) for k in knots]
            for a, b in zip(pts, pts[1:]):
                candidates = set()
                for cell in cells(bounds(a, b, b)):
                    candidates.update(audit.deck[cell])
                coverage = []
                for kind, triangle in candidates:
                    interval = clip_to_face(a, b, triangle)
                    if not interval:
                        continue
                    self.assertEqual(kind, 0 if line in ("I", "J", "N") else 3)
                    coverage.append(interval)
                    for t in interval:
                        x, y, z = (p+(q-p)*t for p, q in zip(a, b))
                        h = height(x, z, triangle)
                        self.assertIsNotNone(h)
                        worst = max(worst, abs(h-y))
                end = 0.
                for start, stop in sorted(coverage):
                    self.assertLessEqual(start, end+1e-8)
                    end = max(stop, end)
                    pieces += 1
                self.assertGreaterEqual(end, 1.-1e-8)
        print(f"{pieces} clipped floor intervals with continuous coverage, "
              f"peak piecewise-linear height error {worst*1000:.3f} mm")
        self.assertLess(worst, .003)

    def test_ground_and_clearance(self):
        audit = survey()
        with (HERE / "routes.csv").open(newline="") as f:
            routes = list(csv.DictReader(f))
        self.assertEqual(tuple(row["line"] for row in routes), LANES)
        audit.index_obstacles()
        stats = [math.inf] * 3
        limiter = None
        error = 0.
        count = 0
        for line, key in enumerate(LANES):
            route = routes[line]
            for end in (0, 1):
                idx, u = int(route[f"index{end}"]), float(route[f"u{end}"])
                self.assertGreater(abs(u), audit.samples[idx][3]+2)
                metres = idx * audit.track["length"] / (len(audit.samples) - 1)
                self.assertTrue(0 <= metres < 90 or 480 < metres < 780)
                pt = POINTS[key][-end]
                self.assertLess(math.dist(audit.xz(idx, u), (pt[0], pt[2])), .00002)
            length = POINTS[key][-1][3]
            n = math.ceil(length/.08)
            for j in range(n+1):
                x, y, z = AT(line, length*j/n)
                material, ground = audit.foot(x, z)
                self.assertEqual(material, int(route["kind"]))
                delta = abs(y-ground)
                error = max(error, delta)
                rim, rail = audit.margins(x, z, material)
                item, name = audit.room(x, y, z)
                if item < stats[2]:
                    limiter = (key, name)
                stats = [min(a, b) for a, b in zip(stats, (rim, rail, item))]
                count += 1
        print(f"{count} floor points, max sole error {error*1000:.3f} mm; sampled minimum "
              f"material edge {stats[0]:.3f}, road edge {stats[1]:.3f}, object {stats[2]:.3f} m {limiter}")
        self.assertLess(error, .003)
        # Account for the unsampled half-step and float32 world coordinates.
        for measured, limit in zip(stats, (1.20, 2.0, 1.0)):
            self.assertGreater(measured-.0402, limit)


if __name__ == "__main__":
    unittest.main(verbosity=2)
