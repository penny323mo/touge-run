class_name RallyGen
extends RefCounted
## Endless rally stage: an unending list of road pieces picked at random from a small set of
## straights and bends (with climbs and drops), handed out a chunk at a time. Pure and seeded:
## the same seed always gives the same stage. Segment format: see TrackPath.
##
## Rules that keep an endless road buildable:
##  - the heading never leaves +-HEADING_LIMIT_DEG of the start direction, so the road always makes
##    ground "north" and can never cross itself;
##  - every chunk starts and ends with a SEAM_M straight at the same grade as its neighbour, so the
##    joins are smooth;
##  - the height wanders but is steered back towards the start level.

const STRAIGHTS: Array = [[60.0, 0.0], [90.0, -0.03], [120.0, 0.03], [150.0, -0.05], [70.0, 0.05], [190.0, 0.0]]   ## [length m, grade]
const BENDS: Array = [[120.0, 35.0], [80.0, 50.0], [55.0, 70.0], [40.0, 90.0], [30.0, 110.0], [24.0, 120.0]]        ## [radius m, angle deg], gentle -> tight
const HEADING_LIMIT_DEG := 80.0
const SEAM_M := 30.0
const START_STRAIGHT_M := 90.0
const PIECES_PER_CHUNK := 2         ## a checkpoint about every 400 m
const HARD_AT_CHUNK := 24          ## the tightest mix is reached here (about 8 km in)
const HEIGHT_BAND_M := 45.0

var rng := RandomNumberGenerator.new()
var chunk: int = 0
var heading_deg: float = 0.0       ## relative to the start direction, + = left
var grade: float = 0.0             ## grade the previous chunk ended on
var height: float = 0.0            ## metres above the start (estimate)


func _init(seed_value: int = 1) -> void:
	rng.seed = seed_value


## 0 at the start .. 1 from HARD_AT_CHUNK on.
static func difficulty(chunk_index: int) -> float:
	return clampf(float(chunk_index) / float(HARD_AT_CHUNK), 0.0, 1.0)


func next_chunk() -> Array:
	var d := difficulty(chunk)
	var segs: Array = [["S", START_STRAIGHT_M if chunk == 0 else SEAM_M, grade]]
	for i in PIECES_PER_CHUNK:
		_bend(segs, d)
		if rng.randf() < 0.3 + 0.3 * d:
			_bend(segs, d)                         # two bends back to back: an S or a tightening corner
		var st: Array = STRAIGHTS[rng.randi_range(0, STRAIGHTS.size() - 1)]
		grade = _steer_grade(float(st[1]))
		var ln := float(st[0]) * lerpf(1.0, 0.6, d)
		segs.append(["S", ln, grade])
		height += ln * grade
	segs.append(["S", SEAM_M, grade])
	height += SEAM_M * grade
	chunk += 1
	return segs


func _bend(segs: Array, d: float) -> void:
	var hardest := mini(2 + int(d * 3.99), BENDS.size() - 1)
	var b: Array = BENDS[rng.randi_range(0 if d < 0.6 else 1, hardest)]
	var angle := float(b[1])
	var dir := 1.0 if rng.randf() < 0.5 else -1.0
	if absf(heading_deg + dir * angle) > HEADING_LIMIT_DEG:
		dir = -dir
	if absf(heading_deg + dir * angle) > HEADING_LIMIT_DEG:
		dir = -signf(heading_deg) if heading_deg != 0.0 else dir
		angle = minf(angle, HEADING_LIMIT_DEG + absf(heading_deg))
	heading_deg += dir * angle
	var radius := float(b[0])
	segs.append(["L" if dir > 0.0 else "R", radius, angle, grade * 0.6])
	height += radius * deg_to_rad(angle) * grade * 0.6


## A preset's grade, turned round when the stage has climbed or dropped too far.
func _steer_grade(g: float) -> float:
	if absf(height) > HEIGHT_BAND_M and signf(g) == signf(height):
		return -g
	return g


static func length_of(segs: Array) -> float:
	var total := 0.0
	for s: Array in segs:
		total += float(s[1]) if s[0] == "S" else float(s[1]) * deg_to_rad(float(s[2]))
	return total
