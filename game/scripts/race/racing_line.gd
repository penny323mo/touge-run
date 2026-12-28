class_name RacingLine
extends RefCounted
## Visual advice only. x is the lateral offset in metres (right is positive);
## y fades the line off on straights. A loop reuses the same strip each lap.

const MAX_OFFSET := 1.55
const APPROACH := 70.0
const EXIT := 26.0
const LOOK_AHEAD := 58.0
const TURN_BLEND := 11.0


static func profile(path: TrackPath, circuit: bool) -> PackedVector2Array:
	var n := path.count() - 1
	var points := PackedVector2Array()
	if n < 1 or path.length <= 0.0:
		return points
	points.resize(n + 1)
	var weights := PackedFloat32Array()
	weights.resize(n + 1)
	var step := path.length / n
	var i := 0
	while i < n:
		var k := path.curvature[i]
		if is_zero_approx(k):
			i += 1
			continue
		var start := i
		var tightest := absf(k)
		while i < n and path.curvature[i] * k > 0.0:
			tightest = maxf(tightest, absf(path.curvature[i]))
			i += 1
		var length := (i - start) * step
		var outside := signf(k) * MAX_OFFSET * smoothstep(0.0, 0.018, tightest) * smoothstep(0.0, 32.0, length)
		# Neighbouring bends share their approach and exit instead of jumping
		# from one shoulder to the other at an S-bend.
		for j in range(start - ceili(APPROACH / step), i + ceili(EXIT / step) + 1):
			if not circuit and (j < 0 or j > n):
				continue
			var at := posmod(j, n) if circuit else j
			var s := (j - start) * step
			var weight := smoothstep(-40.0, 0.0, s) * (1.0 - smoothstep(length, length + EXIT, s))
			var visible := smoothstep(-APPROACH, -30.0, s) * (1.0 - smoothstep(length, length + EXIT, s))
			var u := clampf((s + TURN_BLEND) / (length + 2.0 * TURN_BLEND), 0.0, 1.0)
			points[at].x += outside * cos(TAU * u) * weight
			points[at].y = maxf(points[at].y, visible)
			weights[at] += weight
	for j in n + 1:
		points[j].x /= maxf(1.0, weights[j])
		# A rally chunk starts with a short straight. Start its guide at
		# zero to meet the previous chunk, then fade in before the turn.
		if path.uv_offset > 0.0 and j * step < EXIT:
			points[j].y *= smoothstep(0.0, EXIT, j * step)
	if circuit:
		points[n] = points[0]
	return points


## Same grip and braking model as the speed board. Amber asks for a lift;
## red means slowing down is needed even if braking starts now.
static func pressure(plan: PathDriver, at: int, speed: float, cue: Dictionary) -> float:
	var limit := plan.corner_speed(plan.path.curvature[at])
	if not cue.is_empty():
		var target := float(cue.target) / 3.6
		limit = minf(limit, sqrt(target * target + 2.0 * plan.brake_decel * float(cue.metres)))
	var lift := 0.5 if cue.get("lift", false) else 0.0
	return maxf(lift, smoothstep(0.2, 3.0, speed - limit))


static func window(s: float, lap: float, finish: float, speed: float, urgency: float) -> Vector4:
	var reach := minf(LOOK_AHEAD, finish - s)
	if speed <= 1.0 or reach <= 4.0:
		return Vector4.ZERO
	return Vector4(fposmod(s, lap) if lap > 0.0 else s, reach, urgency, smoothstep(1.0, 6.0, speed))
