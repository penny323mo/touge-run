"""Compile read-only, surveyed TRK-16 pavement control points into a Godot module."""
from __future__ import annotations

import argparse
import csv
import math
from collections import defaultdict
from functools import lru_cache
from pathlib import Path
from typing import NamedTuple

from audit import Survey

HERE = Path(__file__).resolve().parent
MODULE = HERE.parents[3] / "game/scripts/core/harbour/walk_paths.gd"
LANES = ("A", "C", "F", "I", "J", "M", "N")
GROUPS = (("A", "C"), ("F", "I", "J"), ("M", "N"))
STEP = 0.68
SLOPE_PITCH = 0.50


class Walker(NamedTuple):
    line: str
    low: float       # Horizontal metres on the reference line
    steps: int       # A whole number of steps places each stop at a footfall
    cruise: float    # m/s
    ramp: float      # Seconds to accelerate or brake
    far: float       # Stop before turning at the high end
    near: float      # Stop before turning at the low end
    turn: float      # Seconds for a half turn
    settle: float    # Time to replant before departure
    offset: float    # Initial elapsed time, not initial distance
    side: int        # Sign of the first turn about +Y


# The pair on A shares a trajectory with a timed lead. The different base distances
# keep them apart even when the leader is facing back the other way.
# Independent walkers on C and F have disjoint intervals without lateral shifts.
# Alongside the Promenade, I and J have separate, parallel lines on the same
# measured footway. Their walking clocks are slightly out of step.
WALKERS = (
    Walker("A", 0.95, 48, 1.21, 1.07, 0.56, 0.91, 1.53, 0.27, 8.30, -1),
    Walker("A", 10.93, 48, 1.21, 1.07, 0.56, 0.91, 1.53, 0.27, 9.83, -1),
    Walker("C", 1.45, 21, 1.06, 1.03, 0.78, 1.12, 1.68, 0.22, 8.72, 1),
    Walker("C", 18.67, 22, 1.37, 1.14, 0.32, 0.69, 1.51, 0.18, 17.64, 1),
    Walker("F", 0.93, 23, 1.32, 1.15, 0.58, 0.97, 1.49, 0.24, 5.11, -1),
    Walker("F", 19.20, 25, 1.13, 1.09, 0.92, 0.54, 1.72, 0.32, 26.48, -1),
    Walker("I", 1.25, 18, 1.17, 1.12, 1.29, 0.73, 1.62, 0.29, 1.02, 1),
    Walker("J", 1.48, 18, 1.17, 1.12, 1.29, 0.73, 1.62, 0.29, 1.47, -1),
    Walker("M", 0.94, 20, 1.29, 1.06, 0.36, 0.85, 1.55, 0.19, 11.92, -1),
    Walker("N", 3.25, 9, 0.94, 1.23, 2.14, 1.45, 1.89, 0.31, 1.27, 1),
)


def read_points():
    paths = defaultdict(list)
    with (HERE / "points.csv").open(newline="") as f:
        for row in csv.DictReader(f):
            paths[row["line"]].append(tuple(float(row[k]) for k in ("x", "y", "z", "along_m")))
    assert tuple(paths) == LANES
    for line, points in paths.items():
        assert len(points) >= 2 and points[0][3] == 0
        assert all(a[3] < b[3] for a, b in zip(points, points[1:]))
        # One heading per line is valid only for a straight plan alignment.
        x, _, z, _ = points[0]
        X, _, Z, length = points[-1]
        assert abs(math.hypot(X - x, Z - z) - length) < 0.00003
        assert X - x > .6 * length  # X alone is well conditioned for all walking lines.
        for px, _, pz, d in points:
            assert math.hypot(px - x - (X - x)*d/length, pz - z - (Z - z)*d/length) < 0.00003
        people = [w for w in WALKERS if w.line == line]
        assert 1 <= len(people) <= 2
        assert all(w.low >= .75 and w.low + STEP*w.steps <= length - .75 for w in people)
    return paths


@lru_cache(maxsize=1)
def survey():
    return Survey(read_points())


def measure_slopes(points):
    """Measure world X/Z centred differences over one step, independent of yaw."""
    x, _, z, _ = points[0]
    end_x, _, end_z, length = points[-1]
    segments = math.ceil(length / SLOPE_PITCH)
    axis = (x, segments / (end_x - x))
    foot = survey().foot
    material, _ = foot(x, z)
    slopes = []
    for j in range(segments + 1):
        px = x + (end_x - x) * j / segments
        pz = z + (end_z - z) * j / segments
        values = []
        for dx, dz in ((STEP / 2, 0.), (0., STEP / 2)):
            a, low = foot(px - dx, pz - dz)
            b, high = foot(px + dx, pz + dz)
            if a != material or b != material:
                raise ValueError("Slope measurement crossed a pavement boundary")
            values.append(round((high - low) / STEP, 6))
        slopes.append(values)
    return axis, slopes


def number(value):
    num = f"{value:.8f}".rstrip("0")
    return num + "0" if num.endswith(".") else num


def vector(*values):
    return f"Vector{len(values)}(" + ", ".join(map(number, values)) + ")"


def box(points):
    # Include the 1.05 m soft shadow in the same culling box as the figure.
    low = [math.floor((min(p[k] for p in points) - m)*100)/100
           for k, m in enumerate((1.1, .2, 1.1))]
    high = [math.ceil((max(p[k] for p in points) + m)*100)/100
            for k, m in enumerate((1.1, 2.2, 1.1))]
    return low, [b-a for a, b in zip(low, high)]


def generate():
    paths = read_points()
    starts = [0]
    for group in GROUPS:
        indexes = [i for i, w in enumerate(WALKERS) if w.line in group]
        assert indexes == list(range(starts[-1], starts[-1] + len(indexes)))
        starts.append(starts[-1] + len(indexes))
    assert starts[-1] == len(WALKERS)
    lines = [
        "extends RefCounted",
        "## TRK-16 only. Generated by generate_paths.py from the audited pavement in world metres.",
        "## IDs stay in survey order when the race reverses. No timers, nodes or random state.",
        "",
        f"const COUNT := {len(WALKERS)}",
        f"const GROUP_COUNT := {len(GROUPS)}",
        f"const STRIDE_M := {STEP*2:.2f}",
        f"const _FIRST: Array[int] = {starts}",
        "const _BOXES := [",
    ]
    for group in GROUPS:
        a, size = box([p for key in group for p in paths[key]])
        lines.append(f"\tAABB({vector(*a)}, {vector(*size)}),")
    lines += ["]", "", "# XYZ sole position and horizontal metres along the line.", "const _PATHS := ["]
    headings = []
    for key in LANES:
        points = paths[key]
        lines.append(f"\t[ # {key}")
        lines.extend(f"\t\t{vector(*point)}," for point in points)
        lines.append("\t],")
        x, _, z, _ = points[0]
        X, _, Z, _ = points[-1]
        headings.append(number(math.atan2(x-X, z-Z)))
    lines.append("]")
    gradients = [measure_slopes(paths[key]) for key in LANES]
    lines += [
        "",
        "# Uniform slope table. X increases along every straight survey line.",
        "# X origin and samples per metre of X, followed by world (dy/dx, dy/dz).",
        "const _SLOPE_X := [",
        *(f"\t{vector(*axis)}," for axis, _ in gradients),
        "]",
        "const _SLOPES := [",
    ]
    for key, (_, slopes) in zip(LANES, gradients):
        lines.append(f"\t[ # {key}")
        for start in range(0, len(slopes), 3):
            lines.append("\t\t" + ", ".join(vector(*p) for p in slopes[start:start + 3]) + ",")
        lines.append("\t],")
    lines += [
        "]",
        "const _YAW: Array[float] = [" + ", ".join(headings) + "]",
        "",
        "# Route, starting metre / steps / cruise / ramp, far / near / pivot / settle, clock / turn sign.",
        "const _PEOPLE := [",
    ]
    for w in WALKERS:
        pieces = [str(LANES.index(w.line)), vector(w.low, w.steps, w.cruise, w.ramp),
                  vector(w.far, w.near, w.turn, w.settle), vector(w.offset, w.side)]
        lines.append("\t[" + ", ".join(pieces) + f"], # {w.line}")
    lines.append("]")
    return "\n".join(lines) + RUNTIME


RUNTIME = r'''


static func first(group: int) -> int:
	return _FIRST[group]


static func size(group: int) -> int:
	return _FIRST[group + 1] - _FIRST[group]


static func bounds(group: int) -> AABB:
	return _BOXES[group]


## Supply sample().origin. Add gradient.dot(world_offset_xz) to the sole height.
## Independent of the actor's facing and the direction of the race.
static func gradient(id: int, origin: Vector3) -> Vector2:
	var line: int = _PEOPLE[id][0]
	var axis: Vector2 = _SLOPE_X[line]
	var slopes: Array = _SLOPES[line]
	var station := clampf((origin.x - axis.x) * axis.y, 0.0, slopes.size() - 1)
	var i := mini(int(station), slopes.size() - 2)
	var a: Vector2 = slopes[i]
	return a.lerp(slopes[i + 1], station - i)


static func _point(line: int, metres: float) -> Vector3:
	var path: Array = _PATHS[line]
	var a: Vector4 = path[0]
	for i in range(1, path.size()):
		var b: Vector4 = path[i]
		if metres <= b.w:
			var p := a.lerp(b, (metres - a.w) / (b.w - a.w))
			return Vector3(p.x, p.y, p.z)
		a = b
	return Vector3(a.x, a.y, a.z)


## Supply elapsed game seconds and reuse a four- or five-float buffer across calls.
## Returns an upright, unscaled frame. Local -Z travels forward, +Y is up.
## Gait = [stride phase (0..1), walk weight, m/s, signed turn weight].
## Optional fifth float: signed 0.68 m fraction at departure (+) or arrival (-),
## or the signed fraction of a half turn when stationary. Otherwise zero.
static func sample(id: int, seconds: float, gait: PackedFloat32Array) -> Transform3D:
	var actor: Array = _PEOPLE[id]
	var line: int = actor[0]
	var walk: Vector4 = actor[1]
	var stops: Vector4 = actor[2]
	var clock: Vector2 = actor[3]
	var length_m := walk.y * (STRIDE_M * 0.5)
	var cruise := walk.z
	var ramp := walk.w
	# Each smooth ramp covers half the distance of cruising for the same time.
	var moving := length_m / cruise + ramp
	var outward := moving + stops.x + stops.z + stops.w
	var period := outward + moving + stops.y + stops.z + stops.w
	var t := fposmod(seconds + clock.x, period)
	var returning := t >= outward
	if returning:
		t -= outward

	# Integral of smoothstep velocity: stop at a complete step, then pivot in place.
	var distance := length_m
	var weight := 0.0
	if t < moving:
		var u := minf(1.0, minf(t, moving - t) / ramp)
		weight = u * u * (3.0 - 2.0 * u)
		if u < 1.0:
			var easing := cruise * ramp * u * u * u * (1.0 - 0.5 * u)
			distance = easing if t < ramp else length_m - easing
		else:
			distance = cruise * (t - 0.5 * ramp)
	var hold := stops.y if returning else stops.x
	var turn := clampf((t - moving - hold) / stops.z, 0.0, 1.0)
	var blend := turn * turn * (3.0 - 2.0 * turn)
	var rotation := (1.0 - blend) if returning else blend
	var yaw := _YAW[line] + clock.y * PI * rotation
	var metres := walk.x + (length_m - distance if returning else distance)

	# Count distance in both directions. A full trip is an integer stride count.
	var travelled := (length_m if returning else 0.0) + distance
	gait[0] = fposmod(travelled / STRIDE_M, 1.0)
	if gait[0] >= 1.0:
		gait[0] = 0.0 # Rounding into a packed float at the phase wrap.
	gait[1] = weight
	gait[2] = cruise * weight
	gait[3] = (-clock.y if returning else clock.y) * 4.0 * turn * (1.0 - turn)
	# Optional foot contacts. Preserve all four existing outputs for old callers.
	if gait.size() > 4:
		var step_m := STRIDE_M * 0.5
		gait[4] = 0.0
		if t < moving:
			if distance < step_m:
				gait[4] = distance / step_m
			elif length_m - distance < step_m:
				gait[4] = (distance - length_m) / step_m
		elif turn < 1.0:
			gait[4] = (-clock.y if returning else clock.y) * blend
	return Transform3D(Basis(Vector3.UP, yaw), _point(line, metres))
'''


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("--check", action="store_true", help="compare without writing")
    opts = cli.parse_args()
    text = generate()
    if opts.check:
        if not MODULE.exists() or MODULE.read_text() != text:
            raise SystemExit("walk_paths.gd differs from generated data")
    else:
        MODULE.write_text(text)
    print(f"{len(GROUPS)} groups, {len(WALKERS)} people, {sum(map(len, read_points().values()))} points")
