class_name RoadSun
extends RefCounted
## One R8 light mask per course and light direction. The browser uses the same
## physical coordinates for both directions and never reads back a GPU texture.
## The dimensions match tools/sunlight/project.cpp and road.gdshader.

const WIDTH := 64
const HEIGHT := 1024
const BORDER := 4
const ROWS := HEIGHT - 2 * BORDER
const STEP := 0.16
const STANDARD := Vector2i(WIDTH, HEIGHT)
# 15.36 m across the multi-lane harbour. Taller columns fit all 11.38 km
# of Route Twisk below a 4096 px texture limit at the same sample pitch.
const HONG_KONG := Vector2i(96, 2048)
# C1 needs 43 columns. At 88 texels, each covers 14.08 m across a road
# at most 12.35 m wide, and the complete mask stays below 4096 pixels.
const SHUTO := Vector2i(88, 2048)


static func tile_for(course: Dictionary) -> Vector2i:
	if course.get("shuto", false):
		return SHUTO
	return HONG_KONG if course.get("hong_kong", false) else STANDARD

var image: Image
var length: float
var reverse: bool
var tile := STANDARD


static func width_for(metres: float, size: Vector2i = STANDARD) -> int:
	return ceili(metres / (STEP * (size.y - BORDER*2))) * size.x


static func available(theme: Dictionary) -> bool:
	return bool(theme["shadows"]) and not bool(theme.get("rain", false)) and not theme["fill_light"]


static func light_key(theme: Dictionary) -> String:
	if not theme["golden_hour"]:
		return "day"
	return "dawn" if float(theme["twilight"]) < 0.95 else "dusk"


static func install(track: Node3D, course: Dictionary, path: TrackPath, theme: Dictionary) -> void:
	if not available(theme) or not track.has_meta("road_material"):
		return
	var time := light_key(theme)
	var key := TrackCatalog.file_key(course)
	var file := "res://game/assets/models/%s_sun_%s.res" % [key, time]
	if not ResourceLoader.exists(file):
		return
	var data := load(file) as Image
	var size := tile_for(course)
	if data == null or data.get_width() != width_for(path.length,size) or data.get_height() != size.y:
		return
	var map := RoadSun.new()
	map.tile = size
	map.image = data
	map.length = path.length
	map.reverse = course.get("reverse_sun", false)
	var road: ShaderMaterial = track.get_meta("road_material")
	if not data.has_mipmaps():
		data.generate_mipmaps()
	road.set_shader_parameter("road_shade", ImageTexture.create_from_image(data))
	road.set_shader_parameter("shade_tile", Vector2(size))
	road.set_shader_parameter("shade_layout", Vector2((-1.0 if map.reverse else 1.0) / data.get_width(), path.length))
	track.set_meta("road_sun", map)


func vehicle(path: TrackPath, index: int, pos: Vector3) -> float:
	var i := clampi(index, 0, path.count() - 1)
	var offset := pos - path.positions[i]
	var s := clampf(path.distance_at(i) + offset.dot(path.forward(i)), 0.0, path.length)
	if s > length:
		s = fposmod(s, length)
	return sample(s, offset.dot(path.right(i)))


## The car samples a broader footprint than a road pixel. A four-point
## footprint prevents fine leaves from strobing the whole paint surface.
func sample(s: float, x: float) -> float:
	if reverse:
		s = length - s
		x = -x
	var row := clampf(s, 0.0, length - 0.0001) / STEP
	var rows := tile.y - 2*BORDER
	var block := floori(row / rows)
	var span := tile.x * .5
	var u := block * tile.x + span + clampf(x / STEP, 4.-span, span-4.)
	var v := row - block * rows + BORDER
	var px := int(u)
	var py := int(v)
	return 0.25 * (image.get_pixel(px - 2, py - 2).r + image.get_pixel(px + 2, py - 2).r
		+ image.get_pixel(px - 2, py + 2).r + image.get_pixel(px + 2, py + 2).r)
