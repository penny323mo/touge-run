class_name Traffic
extends Node3D
## Traffic mode: ordinary cars trundling down the course in both lanes, to be overtaken cleanly.
## They run on rails (no physics body): each follows the road at its own pace, slowing for bends.
## Touching one shoves the player (same soft contact as the rival) and spoils that overtake.

const LANE := 2.35                ## m either side of the centreline: the middle of each lane, so the centre line stays clear
const HOG_LAT := 0.7              ## ...except for the odd car straddling the centre line, which blocks it
const HOG_CHANCE := 0.25
const FIRST_M := 110.0            ## first car this far down the road (clear of the start)
## Cars start in the first part of the course only: they drive at about half the player's pace, so a
## car that starts further down than this reaches the flag before anyone can catch it.
const PLACE_SHARE := 0.4
const SPACING_MIN_M := 60.0       ## between starting positions; the player meets them 2-3 times further apart
const SPACING_MAX_M := 95.0
const SPEED_MIN := 13.0           ## m/s (47 km/h)
const SPEED_MAX := 18.5           ## m/s (67 km/h)
const CORNER_BUDGET := 4.5        ## m/s² they corner at: unhurried
const SHOW_M := 280.0             ## drawn only this close to the player
const PASS_CLEAR_M := 5.0         ## the player must be this far ahead for the pass to count
const BODIES: Array[String] = ["traffic_a", "traffic_b", "liftback", "traffic_a", "traffic_b"]      # light low-poly bodies only: several are on screen at once
const SIZES: Dictionary = {"traffic_a": Vector2(4.3, 1.82), "traffic_b": Vector2(4.6, 2.02)}      ## length, width (m)
const PAINTS: Array[Color] = [Color(0.82, 0.82, 0.8), Color(0.42, 0.44, 0.47), Color(0.1, 0.24, 0.16), Color(0.62, 0.55, 0.4),
	Color(0.35, 0.07, 0.07), Color(0.12, 0.13, 0.15), Color(0.2, 0.33, 0.5)]

signal overtaken(count: int)
signal bumped(count: int)

var path: TrackPath
var grip: float = 1.0
var cars: Array = []              ## {node, s0, s, lat, cruise, v, length, width, passed, hit, touching}
var overtakes: int = 0
var hits: int = 0
var _end_s: float = 0.0


## Where the cars start: [{s, lat, cruise, body, paint}], the same for a given course and seed.
static func plan(finish_s: float, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var out: Array = []
	var s := FIRST_M
	var side := 1.0 if rng.randf() < 0.5 else -1.0
	var speeds: Array = []
	while s < finish_s * PLACE_SHARE:
		out.append({"s": s, "lat": side * (HOG_LAT if rng.randf() < HOG_CHANCE else LANE), "cruise": 0.0,
			"body": BODIES[rng.randi() % BODIES.size()], "paint": PAINTS[rng.randi() % PAINTS.size()]})
		speeds.append(rng.randf_range(SPEED_MIN, SPEED_MAX))
		if rng.randf() < 0.65:
			side = -side                       # mostly alternate lanes; sometimes two in a row on one side
		s += rng.randf_range(SPACING_MIN_M, SPACING_MAX_M)
	# Slower cars behind, faster ones ahead: they never run into each other.
	speeds.sort()
	for i in out.size():
		out[i]["cruise"] = speeds[i]
	return out


## Pace for a bend of curvature k (1/m) at a cruising speed.
static func pace_for(cruise: float, k: float, surface_grip: float = 1.0) -> float:
	if absf(k) < 0.0005:
		return cruise
	return minf(cruise, sqrt(CORNER_BUDGET * surface_grip / absf(k)))


func setup(p: TrackPath, finish_s: float, seed_value: int, surface_grip: float, skip_body: String = "") -> void:
	path = p
	grip = surface_grip
	_end_s = p.length - 30.0
	for d: Dictionary in plan(finish_s, seed_value):
		var body := String(d["body"])
		var spec := CarCatalog.make_spec(CarCatalog.get_def("tofu"))
		if SIZES.has(body):
			spec.length = (SIZES[body] as Vector2).x
			spec.width = (SIZES[body] as Vector2).y
		var holder := Node3D.new()
		add_child(holder)
		CarVisualBuilder.build_visual(holder, spec, {"body": body, "paint": d["paint"]})
		cars.append({"node": holder, "s0": float(d["s"]), "s": float(d["s"]), "lat": float(d["lat"]), "cruise": float(d["cruise"]),
			"v": 0.0, "length": spec.length, "width": spec.width, "passed": false, "hit": false, "touching": false})
	reset()


func reset() -> void:
	overtakes = 0
	hits = 0
	for c: Dictionary in cars:
		c["s"] = c["s0"]
		c["v"] = 0.0
		c["passed"] = false
		c["hit"] = false
		c["touching"] = false
		(c["node"] as Node3D).global_transform = _xf(float(c["s"]), float(c["lat"]))


func _xf(s: float, lat: float) -> Transform3D:
	var u := clampf(s / path.length * (path.count() - 1), 0.0, path.count() - 1.001)
	var i := int(u)
	var t := u - i
	var f := path.forward(i).lerp(path.forward(i + 1), t).normalized()
	var r := path.right(i).lerp(path.right(i + 1), t).normalized()
	var up := r.cross(f).normalized()
	return Transform3D(Basis(r, up, -f), path.positions[i].lerp(path.positions[i + 1], t) + r * lat)


## One physics tick. `player_s` = the player's distance down the road.
func step(dt: float, player: ArcadeCar, player_s: float, phase: RaceDirector.Phase) -> void:
	var fwd := -player.global_transform.basis.z
	var right := player.global_transform.basis.x
	for c: Dictionary in cars:
		var node := c["node"] as Node3D
		var s := float(c["s"])
		if phase != RaceDirector.Phase.COUNTDOWN and s < _end_s:
			var i := path.index_at(s + 12.0)
			c["v"] = move_toward(float(c["v"]), pace_for(float(c["cruise"]), path.curvature[i], grip), 3.5 * dt)
			s = minf(s + float(c["v"]) * dt, _end_s)
			c["s"] = s
			node.global_transform = _xf(s, float(c["lat"]))
		elif s >= _end_s:
			c["v"] = 0.0
		node.visible = absf(s - player_s) < SHOW_M
		# Keep the background rolling without scoring or nudging a car
		# that has crossed the line. The result is final at the flag.
		if phase != RaceDirector.Phase.RUNNING:
			continue
		if not c["passed"] and player_s > s + PASS_CLEAR_M:
			c["passed"] = true
			if not c["hit"]:
				overtakes += 1
				overtaken.emit(overtakes)
		var d := node.global_position - player.global_position
		if d.length_squared() > 49.0:
			c["touching"] = false
			continue
		var car_v := -node.global_transform.basis.z * float(c["v"])
		var rel := player.velocity - car_v
		var a := Rival.contact(d.dot(fwd), d.dot(right), rel.dot(fwd) * signf(d.dot(fwd)),
			(player.spec.width + float(c["width"])) * 0.5 + 0.3, (player.spec.length + float(c["length"])) * 0.5 + 0.1, rel.dot(right) * signf(d.dot(right)))
		if a == Vector2.ZERO:
			c["touching"] = false
			continue
		# The traffic car stays on its rails; the player takes the whole shove.
		player.nudge(-(right * a.x + fwd * a.y) * dt * 1.6)
		if a.y > 0.0:
			c["v"] = minf(float(c["v"]) + minf(a.y, 20.0) * dt * 0.5, SPEED_MAX + 6.0)      # rear-ended: bumped along a little
		if not c["touching"]:
			c["touching"] = true
			if not c["hit"] and not c["passed"]:
				c["hit"] = true
			hits += 1
			bumped.emit(hits)


func total() -> int:
	return cars.size()
