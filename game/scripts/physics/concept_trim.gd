extends RefCounted
## The plate textures and shared CONCEPT GT coachwork are built once per resource.
## The C++ generator uses the original wheel-aligned Body coordinate frame.
const COACHWORK := preload("res://game/assets/models/car_concept_trim.res")
const FLEET := {"coupe": 2, "muscle": 3, "sedan": 4, "tofu": 5, "hyper": 6, "pod": 7, "liner": 8,
	"sprint": 9, "roadster": 10, "apex": 11, "vector": 12, "kart": 13, "formula": 14, "grandprix": 15, "moto": 16}
static var _plates := {}


## Plain reflective TR-01 number plate. Mipmaps keep the dark glyphs stable
## at the ~26 CSS pixels of a phone chase view.
static func plate(number := 1) -> ImageTexture:
	if not _plates.has(number):
		_plates[number] = ImageTexture.create_from_image(_plate_image(number))
	return _plates[number]


static func _plate_image(number: int) -> Image:
	var img := Image.create_empty(112, 28, false, Image.FORMAT_RGB8)
	var ink := Color("102031")
	img.fill(ink)
	img.fill_rect(Rect2i(7, 1, 98, 26), Color("e7ecdf"))
	img.fill_rect(Rect2i(9, 3, 8, 22), Color("c52d25"))
	const DIGITS := [
		[14, 17, 17, 17, 17, 17, 14], [4, 12, 20, 4, 4, 4, 31],
		[14, 17, 1, 2, 4, 8, 31], [30, 1, 1, 14, 1, 1, 30],
		[2, 6, 10, 18, 31, 2, 2], [31, 16, 16, 30, 1, 1, 30],
		[14, 16, 16, 30, 17, 17, 14], [31, 1, 2, 4, 8, 8, 8],
		[14, 17, 17, 14, 17, 17, 14], [14, 17, 17, 15, 1, 2, 28]]
	var glyphs := [[31, 31, 4, 4, 4, 4, 4], [30, 17, 17, 30, 20, 18, 17], DIGITS[floori(number / 10.0)], DIGITS[number % 10]]
	img.fill_rect(Rect2i(54, 12, 7, 4), ink)
	for i in glyphs.size():
		var x := 20 + 17 * i + (10 if i >= 2 else 0)
		for y in 7:
			for b in 5:
				if glyphs[i][y] & (16 >> b):
					img.fill_rect(Rect2i(x + b * 3, 3 + y * 3, 3, 3), ink)
	if number != 1:
		# White swatch for vertex-coloured metal. Mesh UVs reserve
		# the upper left 112 x 28 pixels for the number plate.
		var atlas := Image.create_empty(256, 64, false, Image.FORMAT_RGB8)
		atlas.fill(Color.WHITE)
		atlas.blit_rect(img, Rect2i(0, 0, 112, 28), Vector2i.ZERO)
		img = atlas
	img.generate_mipmaps()
	return img


static func fit(body: Node3D, lamp: StandardMaterial3D) -> void:
	var part := MeshInstance3D.new()
	part.name = "RearTrim"
	part.mesh = COACHWORK
	# Bind the braking car, never mutate a material on the shared resource.
	part.set_surface_override_material(1, lamp)
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.add_child(part)
