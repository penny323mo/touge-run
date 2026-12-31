class_name SkidTrail
extends RefCounted
## One tyre's rubber mark on the road: a strip of quads through the last CAPACITY points the tyre
## slid over (pure data -> unit testable). A lifted or gripping tyre breaks the strip; the oldest
## part fades out as new rubber is laid.

const CAPACITY := 140             ## points kept per tyre (at STEP_M apart: about 75 m of marks)
const STEP_M := 0.55              ## a new point every this far
const HALF_WIDTH := 0.105         ## m: a mark a little narrower than the tyre
const FADE_TAIL := 0.35           ## the oldest share of the strip fades to nothing

var half_width := HALF_WIDTH
var points: Array = []            ## {"l": Vector3, "r": Vector3, "a": float, "start": bool}
var _last: Vector3 = Vector3.INF
var _open: bool = false           ## the tyre is laying rubber right now


## The tyre is at `pos` (on the road), the road's side direction is `side`; `strength` 0..1 is how
## hard it is sliding (0 = not marking). Returns true when the strip changed.
func lay(pos: Vector3, side: Vector3, strength: float) -> bool:
	if strength <= 0.0:
		_open = false
		return false
	if _open and pos.distance_to(_last) < STEP_M:
		return false
	points.append({"l": pos - side * half_width, "r": pos + side * half_width, "a": clampf(strength, 0.0, 1.0), "start": not _open})
	if points.size() > CAPACITY:
		points.pop_front()
		points[0]["start"] = true            # the strip now begins here
	_open = true
	_last = pos
	return true


func clear() -> void:
	points.clear()
	_open = false
	_last = Vector3.INF


## Number of quads the strip draws (points joined to the one before, except across a break).
func quad_count() -> int:
	var n := 0
	for i in range(1, points.size()):
		if not points[i]["start"]:
			n += 1
	return n


## Opacity share of point i from its age alone: 1 for fresh rubber, down to 0 at the very oldest.
func age_alpha(i: int) -> float:
	# Count the point's place as if the buffer were full, so a short new mark is not faded.
	var place := float(i) + maxf(float(CAPACITY - points.size()), 0.0)
	return clampf(place / (CAPACITY * FADE_TAIL), 0.0, 1.0)


## Appends this strip's triangles to the arrays (two triangles per quad).
func append_to(verts: PackedVector3Array, colors: PackedColorArray, tint: Color) -> void:
	for i in range(1, points.size()):
		var b: Dictionary = points[i]
		if b["start"]:
			continue
		var a: Dictionary = points[i - 1]
		var ca := Color(tint.r, tint.g, tint.b, tint.a * float(a["a"]) * age_alpha(i - 1))
		var cb := Color(tint.r, tint.g, tint.b, tint.a * float(b["a"]) * age_alpha(i))
		for v: Array in [[a["l"], ca], [a["r"], ca], [b["r"], cb], [a["l"], ca], [b["r"], cb], [b["l"], cb]]:
			verts.append(v[0])
			colors.append(v[1])
