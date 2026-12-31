class_name Rival
extends RefCounted
## Versus mode: the rules for the computer-driven opponent, kept as pure functions (unit tested).
## The opponent is a real ArcadeCar driven by PathDriver; main.gd owns the nodes.

const GRID_LATERAL := 1.7        ## m either side of the centreline on the start grid
const PASS_LATERAL := 1.6        ## m the rival moves off the centreline to leave room / go round
## Cornering budget (m/s²) the rival plans with, per difficulty: level with the player / far ahead
## (it eases off) / far behind (it pushes). The baked pace car - the gold-medal lap - uses 7.5.
const LEVELS := [
	{"name": "EASY", "base": 6.5, "ahead": 5.6, "behind": 7.4},
	{"name": "NORMAL", "base": 7.6, "ahead": 6.5, "behind": 8.8},
	{"name": "HARD", "base": 9.1, "ahead": 7.8, "behind": 10.6},
]
const BAND_START_M := 25.0       ## the pace starts to change beyond this gap
const BAND_FULL_M := 90.0        ## ...and is fully changed at this gap
const CONTACT_LEN := 4.3         ## m, bumper to bumper
const CONTACT_WIDTH := 1.95      ## m, door to door
const BODY_KEYS := ["length", "width", "wheelbase", "wheel_radius", "eye_height", "eye_back", "two_wheeler"]


## Pick another shell within the player's class, with the same performance.
## Keep the original eight in order so existing course/rival pairings survive.
## A one-model class races an identical chassis in a contrasting colour.
static func pick_def(player_def: Dictionary, roll: int) -> Dictionary:
	var group := CarCatalog.class_id(player_def.id)
	var all: Array = []
	if group == "classic":
		all = CarCatalog.classics()
	else:
		for candidate: Dictionary in CarCatalog.expansion():
			if CarCatalog.class_id(candidate.id) == group:
				all.append(candidate)
		if all.size() == 1:
			return player_def.duplicate(true)
	var mine := 0
	for i in all.size():
		if all[i]["id"] == player_def["id"]:
			mine = i
	var other: Dictionary = (all[GameConfig.random_other_index(all.size(), mine, roll)] as Dictionary).duplicate(true)
	var spec := {}
	for k: String in (other["spec"] as Dictionary):
		if BODY_KEYS.has(k):
			spec[k] = other["spec"][k]
	for k: String in (player_def["spec"] as Dictionary):
		if not BODY_KEYS.has(k):
			spec[k] = player_def["spec"][k]
	other["spec"] = spec
	return other


## Use the player's actual body colour, including an alternate saved paint.
## Only used by local opponents. The network peer always owns its own look.
static func contrast_paint(id: String, colour: Color) -> int:
	var palette := CarCatalog.paints(id)
	var best := 0
	var distance := -1.0
	for i in palette.size():
		var delta: Color = palette[i][1] - colour
		var d := Vector3(delta.r, delta.g, delta.b).length_squared()
		if d > distance:
			distance = d
			best = i
	return best


static func level(versus: int) -> Dictionary:
	return LEVELS[clampi(versus, 1, LEVELS.size()) - 1]


## Cornering budget for the rival's driver. gap_m = rival distance - player distance (+ = rival ahead).
static func budget_for(gap_m: float, versus: int = 2) -> float:
	var l := level(versus)
	var k := smoothstep(BAND_START_M, BAND_FULL_M, absf(gap_m))
	return lerpf(float(l["base"]), float(l["ahead"] if gap_m > 0.0 else l["behind"]), k)


## Top speed the rival allows itself, as a share of its car's maximum.
static func speed_share_for(gap_m: float) -> float:
	var k := smoothstep(BAND_START_M, BAND_FULL_M, absf(gap_m))
	return lerpf(0.97, 0.9 if gap_m > 0.0 else 1.0, k)


## Where across the road the rival aims (m right of the centreline). Alone it takes the middle; with
## the player close it keeps to its own side so the two cars pass each other instead of colliding.
static func lane_for(gap_m: float, player_lat: float, rival_lat: float, curvature: float = 0.0) -> float:
	var near := 1.0 - smoothstep(10.0, 22.0, absf(gap_m))
	if near <= 0.0:
		return 0.0
	var side := signf(rival_lat - player_lat)
	if side == 0.0:
		side = 1.0
	# In a bend the driver's line cuts towards the inside, so it keeps closer to the middle there.
	return side * PASS_LATERAL * near * lerpf(1.0, 0.45, smoothstep(0.008, 0.03, absf(curvature)))


## Door to door and squeezed out towards a rail: the rival lifts and tucks in behind rather than
## scraping along the barrier.
static func should_yield(gap_m: float, rival_lat: float) -> bool:
	return absf(gap_m) < 6.0 and absf(rival_lat) > 2.4


## Soft contact between the two cars (they do not collide as rigid bodies: a rival that stops the
## player dead like a wall is no fun). `lon` / `lat` = rival position relative to the player along /
## across the player's heading; `closing` = speed at which the gap along the road is shrinking.
## `width` / `length` = centre-to-centre distances at which the two bodies touch; `lat_closing` =
## speed at which they are moving together sideways.
## Returns the acceleration (x = across, y = along) to give the rival; the player gets the opposite.
static func contact(lon: float, lat: float, closing: float, width: float = CONTACT_WIDTH, length: float = CONTACT_LEN, lat_closing: float = 0.0) -> Vector2:
	var pen_lon := length - absf(lon)
	var pen_lat := width - absf(lat)
	if pen_lon <= 0.0 or pen_lat <= 0.0:
		return Vector2.ZERO
	if pen_lat < pen_lon:
		# side by side: lean on each other (stiff, and damped so they do not bounce apart)
		var side := 1.0 if lat >= 0.0 else -1.0
		return Vector2(side * minf(pen_lat * 70.0 + maxf(lat_closing, 0.0) * 9.0, 34.0), 0.0)
	# nose to tail: the car in front is shoved along, the one behind is held back
	var front := 1.0 if lon >= 0.0 else -1.0
	return Vector2(0.0, front * (minf(pen_lon * 16.0, 10.0) + maxf(closing, 0.0) * 4.0))


## Seconds between the two cars at the flag (+ = the player won). `rival_finish_s` < 0: the rival is
## still on the road, `rival_left_m` short of the line at `rival_speed`.
static func result_gap(player_finish_s: float, rival_finish_s: float, rival_left_m: float, rival_speed: float) -> float:
	if rival_finish_s >= 0.0:
		return rival_finish_s - player_finish_s
	return maxf(rival_left_m, 0.0) / maxf(rival_speed, 12.0) + 0.001
