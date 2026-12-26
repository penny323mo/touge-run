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

var image: Image
var length: float
var reverse: bool


static func width_for(metres: float) -> int:
	return ceili(metres / (STEP * ROWS)) * WIDTH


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
	if data == null or data.get_width() != width_for(path.length) or data.get_height() != HEIGHT:
		return
	var map := RoadSun.new()
	map.image = data
	map.length = path.length
	map.reverse = course.get("reverse_sun", false)
	var road: ShaderMaterial = track.get_meta("road_material")
	if not data.has_mipmaps():
		data.generate_mipmaps()
	road.set_shader_parameter("road_shade", ImageTexture.create_from_image(data))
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
	var block := floori(row / ROWS)
	var u := block * WIDTH + WIDTH * 0.5 + clampf(x / STEP, -28.0, 28.0)
	var v := row - block * ROWS + BORDER
	var px := int(u)
	var py := int(v)
	return 0.25 * (image.get_pixel(px - 2, py - 2).r + image.get_pixel(px + 2, py - 2).r
		+ image.get_pixel(px - 2, py + 2).r + image.get_pixel(px + 2, py + 2).r)
