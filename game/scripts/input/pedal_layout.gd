class_name PedalLayout
extends RefCounted
## Store positions as fractions of the safe pedal region, measured from the steering side.
## The editor and the driver resolve the same layout, even after a rotation or a notch swap.

const PEDALS := [TouchState.Ctl.GAS, TouchState.Ctl.BRAKE, TouchState.Ctl.DRIFT]
const KEYS := ["gas", "brake", "drift"]
const RADII := [1.0, 0.74, 0.66]
const HIT := 1.08
const STICK_WIDTH := 0.46
const AUTO := Vector2(-1, -1)
const PRECISION := 100000.0

var left := false
var sizes := Vector3i(5, 5, 5)
var alphas := Vector3i(10, 10, 10)
var positions: Array[Vector2] = [AUTO, AUTO, AUTO]


func load_saved() -> void:
	left = SaveService.option("pedals_left", false)
	for i in PEDALS.size():
		var key := "pedal_%s_" % KEYS[i]
		sizes[i] = clampi(SaveService.number(key + "size", 5), 0, 10)
		alphas[i] = clampi(SaveService.number(key + "alpha", 10), 0, 10)
		var p := Vector2(SaveService.number(key + "x", -1), SaveService.number(key + "y", -1)) / PRECISION
		positions[i] = p if p == p.clamp(Vector2.ZERO, Vector2.ONE) else AUTO


func save() -> bool:
	var values := {"pedals_left": left}
	# Commit the old effective master with the first layout edit. Otherwise
	# customising one pedal would trigger legacy migration on the next run.
	if SaveService.number(TouchControls.FADE_KEY, -1) == -1:
		values[TouchControls.FADE_KEY] = TouchControls.saved_fade()
	for i in PEDALS.size():
		var key := "pedal_%s_" % KEYS[i]
		values[key + "size"] = sizes[i]
		values[key + "alpha"] = alphas[i]
		values[key + "x"] = roundi(positions[i].x * PRECISION)
		values[key + "y"] = roundi(positions[i].y * PRECISION)
	return SaveService.set_options(values)


func scale_percent(i: int) -> int:
	return 75 + sizes[i] * 5


func opacity_percent(i: int) -> int:
	return 40 + alphas[i] * 6


func area(vp: Vector2, safe: Rect2) -> Rect2:
	var x := vp.x * STICK_WIDTH + 14.0
	var edge := (safe.position.x if left else safe.size.x) + 24.0
	var top := maxf(274.0, safe.position.y + 226.0)
	return Rect2(edge if left else x, top, vp.x - x - edge, vp.y - safe.size.y - 20.0 - top)


func move(i: int, point: Vector2, bounds: Rect2, buttons: Dictionary) -> void:
	var radius: float = buttons[PEDALS[i]].r
	var limits := bounds.grow(-radius)
	var centre := point.clamp(limits.position, limits.end)
	if not _fits(centre, radius, buttons, PEDALS[i]):
		return
	var uv := (centre - bounds.position) / bounds.size
	positions[i] = Vector2(1.0 - uv.x if left else uv.x, uv.y)


func _fits(p: Vector2, radius: float, buttons: Dictionary, skip: int = -1) -> bool:
	for ctl: int in buttons:
		if ctl != skip and ctl in PEDALS and p.distance_to(buttons[ctl].c) < HIT * (radius + float(buttons[ctl].r)):
			return false
	return true


func buttons_for(vp: Vector2, safe: Rect2) -> Dictionary:
	var bounds := area(vp, safe)
	var base := minf(clampf(vp.y * 0.15, 86.0, 124.0), minf(bounds.size.x / 3.8, bounds.size.y / 3.35))
	var gas := bounds.size - Vector2(base + 6.0, base + 4.0)
	var defaults := [gas, gas + Vector2(-1.95, 0.2) * base, gas + Vector2(-1.2, -1.55) * base]
	var result := {}
	for i in PEDALS.size():
		var radius: float = base * RADII[i] * scale_percent(i) / 100.0
		var p: Vector2 = defaults[i] if positions[i] == AUTO else bounds.size * positions[i]
		if left:
			p.x = bounds.size.x - p.x
		var limits := bounds.grow(-radius)
		p = (bounds.position + p).clamp(limits.position, limits.end)
		if not _fits(p, radius, result):
			# Size changes or a different aspect ratio can bring stored positions together.
			# Only search on a collision. Rendering and input use the same resolved centres.
			var nearest := Vector2.INF
			for x in 33:
				for y in 25:
					var q := limits.position + limits.size * Vector2(x / 32.0, y / 24.0)
					if q.distance_squared_to(p) < nearest.distance_squared_to(p) and _fits(q, radius, result):
						nearest = q
			if nearest == Vector2.INF:
				return _compact(bounds)
			p = nearest
		result[PEDALS[i]] = {"c": p, "r": radius}
	return result


## Guaranteed separation for crowded, narrow screens. Keep the saved positions for wider screens.
func _compact(bounds: Rect2) -> Dictionary:
	var result := {}
	var base := minf(bounds.size.x, bounds.size.y) / (4.0 * HIT * 1.25)
	for i in PEDALS.size():
		var uv: Vector2 = [Vector2(0.75, 0.75), Vector2(0.25, 0.75), Vector2(0.5, 0.25)][i]
		if left:
			uv.x = 1.0 - uv.x
		result[PEDALS[i]] = {"c": bounds.position + bounds.size * uv,
			"r": base * RADII[i] * scale_percent(i) / 100.0}
	return result
