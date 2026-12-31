class_name TrackPath
extends RefCounted
## Single source of truth for a track centreline (Master Plan §6.3).
## Built from a segment list: ["S", length_m, grade] | ["L"|"R", radius_m, angle_deg, grade].
## grade = rise/run (negative = downhill). Sampled every DS metres.
## Conventions match CarState: heading + = left (CCW from above), forward = (-sin h, 0, -cos h).

const DEFAULT_RAIL := 4.35
const DS := 2.0
const GRADE_SMOOTH_HALF_WINDOW := 10  ## samples (±20 m) — rounds off crests and dips

var positions: PackedVector3Array = PackedVector3Array()
var headings: PackedFloat32Array = PackedFloat32Array()
var curvature: PackedFloat32Array = PackedFloat32Array()  ## 1/m, + = left
var segment_index: PackedInt32Array = PackedInt32Array()
var widths := PackedFloat32Array()  ## Optional centre-to-rail distances in metres.
var closed_survey := false  ## A surveyed point-to-point road has widths too.
var lamp_posts := PackedVector2Array()  ## Ordered path index, signed metres from centre.
## Optional signed extension beyond the nominal half-width. Negative
## widens the left only, positive the right. The timed centreline stays fixed.
var extra_side := PackedFloat32Array()
var length: float = 0.0
var segments: Array = []
var uv_offset: float = 0.0   ## m added to the along-road texture coordinate (a rally chunk continues the stage's)


static func from_segments(segs: Array, start: Vector3 = Vector3.ZERO, start_heading: float = 0.0) -> TrackPath:
	var p := TrackPath.new()
	p.segments = segs
	var xz := Vector2(start.x, start.z)
	var h := start_heading
	var flat: PackedVector2Array = PackedVector2Array()
	var grades: PackedFloat32Array = PackedFloat32Array()
	for si in segs.size():
		var seg: Array = segs[si]
		var kind: String = seg[0]
		var seg_len: float
		var k := 0.0
		var grade: float
		if kind == "S":
			seg_len = seg[1]
			grade = seg[2]
		else:
			seg_len = float(seg[1]) * deg_to_rad(float(seg[2]))
			k = (1.0 if kind == "L" else -1.0) / float(seg[1])
			grade = seg[3]
		var n := maxi(1, roundi(seg_len / DS))
		var step := seg_len / n
		for i in n:
			flat.append(xz)
			p.headings.append(h)
			p.curvature.append(k)
			p.segment_index.append(si)
			grades.append(grade)
			var hm := h + k * step * 0.5
			xz += Vector2(-sin(hm), -cos(hm)) * step
			h += k * step
		p.length += seg_len
	flat.append(xz)
	p.headings.append(h)
	p.curvature.append(0.0)
	p.segment_index.append(segs.size() - 1)
	grades.append(grades[grades.size() - 1])
	# Smooth grades, then integrate height.
	var y := start.y
	var count := flat.size()
	for i in count:
		var acc := 0.0
		var c := 0
		for j in range(maxi(0, i - GRADE_SMOOTH_HALF_WINDOW), mini(count, i + GRADE_SMOOTH_HALF_WINDOW + 1)):
			acc += grades[j]
			c += 1
		p.positions.append(Vector3(flat[i].x, y, flat[i].y))
		if i < count - 1:
			y += (acc / c) * flat[i].distance_to(flat[i + 1])
	return p


func rail(i: int, side: float = 0.) -> float:
	var w := widths[i] if not widths.is_empty() else DEFAULT_RAIL
	if side != 0. and not extra_side.is_empty():
		w += maxf(0.,signf(side)*extra_side[i])
	return w


## Add the grid lead and finish run-out to the timed path only. The road,
## walls and scenery still close at sample zero without duplicated geometry.
func for_race(laps: int) -> TrackPath:
	if not closed_survey:
		return repeated(laps)
	var p := TrackPath.new()
	var extra := index_at(22.0 + 40.0)
	var last := (count() - 1) * laps + extra
	for j in last + 1:
		var i := j % (count() - 1)
		p.positions.append(positions[i])
		p.headings.append(headings[i])
		p.curvature.append(curvature[i])
		p.widths.append(widths[i])
		if not extra_side.is_empty():
			p.extra_side.append(extra_side[i])
		p.segment_index.append(segment_index[i])
	p.length = length * laps + distance_at(extra)
	return p


## Same road driven the other way: start and finish swap, lefts become rights, climbs become descents.
func reversed() -> TrackPath:
	var p := TrackPath.new()
	p.closed_survey = closed_survey
	for j in range(lamp_posts.size() - 1, -1, -1):
		var lamp := lamp_posts[j]
		p.lamp_posts.append(Vector2(count() - 1 - lamp.x, -lamp.y))
	p.segments = segments
	p.length = length
	for i in range(count() - 1, -1, -1):
		p.positions.append(positions[i])
		p.headings.append(headings[i] + PI)
		p.curvature.append(-curvature[i])
		if not widths.is_empty():
			p.widths.append(widths[i])
		if not extra_side.is_empty():
			p.extra_side.append(-extra_side[i])
		p.segment_index.append(segment_index[i])
	return p


## This path driven `n` times over (a closed circuit: its end is its start). Samples simply repeat,
## so everything that works along a point-to-point road works lap after lap.
func repeated(n: int) -> TrackPath:
	if n <= 1:
		return self
	var p := TrackPath.new()
	p.segments = segments
	for lap in n:
		var skip := 0 if lap == 0 else 1                 # each lap's first sample is the previous lap's last
		for i in range(skip, count()):
			p.positions.append(positions[i])
			p.headings.append(headings[i])
			p.curvature.append(curvature[i])
			p.segment_index.append(segment_index[i])
	p.length = length * n
	return p


## Endless stage: join `next` (built from this path's end point and heading) onto the end.
## Append-only, so sample indices already handed out stay valid.
func append_from(next: TrackPath) -> void:
	var skip := 0 if positions.is_empty() else 1          # its first sample is our last
	for i in range(skip, next.count()):
		positions.append(next.positions[i])
		headings.append(next.headings[i])
		curvature.append(next.curvature[i])
		segment_index.append(0)
	if skip == 1:
		curvature[count() - next.count()] = next.curvature[0]
	length += next.length


func clear() -> void:
	lamp_posts.clear()
	positions.clear()
	closed_survey = false
	widths.clear()
	extra_side.clear()
	headings.clear()
	curvature.clear()
	segment_index.clear()
	length = 0.0


func end_heading() -> float:
	return headings[count() - 1]


func count() -> int:
	return positions.size()


func forward(i: int) -> Vector3:
	var a := positions[maxi(i - 1, 0)]
	var b := positions[mini(i + 1, count() - 1)]
	return (b - a).normalized()


func right(i: int) -> Vector3:
	var h := headings[i]
	return Vector3(cos(h), 0.0, -sin(h))


func distance_at(i: int) -> float:
	return length * float(i) / float(count() - 1)


func index_at(s: float) -> int:
	return clampi(roundi(s / length * (count() - 1)), 0, count() - 1)


## Transform on the road surface at arc distance s, offset `lateral` metres to the right.
func transform_at(s: float, lateral: float = 0.0, lift: float = 0.0) -> Transform3D:
	var i := index_at(s)
	var f := forward(i)
	var r := right(i)
	var up := r.cross(f).normalized()
	return Transform3D(Basis(r, up, -f), positions[i] + r * lateral + up * lift)


## Nearest sample index to world point, searching [from - back, from + ahead] (pass from = -1 for global).
func nearest_index(p: Vector3, from: int = -1, back: int = 10, ahead: int = 60) -> int:
	var lo := 0
	var hi := count() - 1
	if from >= 0:
		lo = maxi(0, from - back)
		hi = mini(count() - 1, from + ahead)
	var best := lo
	var best_d := INF
	for i in range(lo, hi + 1):
		var d := Vector2(positions[i].x - p.x, positions[i].z - p.z).length_squared()
		if d < best_d:
			best_d = d
			best = i
	return best
