class_name StreetSurvey
extends Resource
## All three views of the district are in world XZ, including on a return run.
## pavement = contact, day, dusk, dawn. roofs = height, district finish, distance
## to race line, tree cover. spill = reflected lamp colour at the doorstep.
## Images stay compressed on disk.
@export var uv := Vector4.ZERO
@export var infill: TreeField
@export var pavement_png: PackedByteArray
@export var roofs_png: PackedByteArray
@export var spill_png: PackedByteArray
# Off-track lamps contribute to diffuse light only. Do not give them a
# racing distance or let them displace a lamp from the road reflection set.
@export var walkway_lamps := PackedVector3Array()
# R is empty on disk for the lamps used in each race direction.
# GBA holds three channels of storefront spill at half roof resolution.
@export var frontage_rgba := PackedByteArray()

# The survey holds compressed payloads even when a course stays in the cache.
# Each decoded staging image is released just after its texture upload.
var pavement: Image:
	get: return _unpack(pavement_png)
	set(image): pavement_png = image.save_png_to_buffer()
var roofs: Image:
	get: return _unpack(roofs_png)
	set(image): roofs_png = image.save_png_to_buffer()
var spill: Image:
	get: return _unpack(spill_png)
	set(image): spill_png = image.save_png_to_buffer()


static func _unpack(bytes: PackedByteArray) -> Image:
	var image := Image.new()
	return image if image.load_png_from_buffer(bytes) == OK else null


## A half-resolution field shared by trees, stone and lower storeys. Centre the
## falloff on the head. Reversing may change the road lamps, never the quay.
func lamp_chart(lights: WetLighting, size: Vector2i) -> Image:
	var channels := 4 if frontage_rgba.size() == size.x * size.y * 4 else 1
	var grid := frontage_rgba.duplicate() if channels == 4 else PackedByteArray()
	if channels == 1:
		grid.resize(size.x * size.y)
	var inset := Vector2(uv.x, uv.y)
	var density := Vector2(uv.z, uv.w) * Vector2(size)
	# Each grid cell spans 2 m on the waterfront and 3 m on the hill.
	# Account for a head falling between the centres of two cells.
	var heads := lights.lamps + walkway_lamps
	for i in heads.size():
		# The broad diffusers above the seats are about 25 m apart. Let
		# their penumbrae overlap on the inland side of the footpath.
		# The race lamps retain their short falloff and reflection set.
		var head := heads[i]
		var quay := i >= lights.lamps.size()
		var reach := 22. if quay else 13.
		var shoulder := 105. if quay else 31.
		var radius := Vector2i((density * reach).ceil())
		var at := (Vector2(head.x,head.z) - inset) * density - Vector2(.5,.5)
		var cell := Vector2i(at.round())
		for y in range(maxi(0, cell.y-radius.y), mini(size.y, cell.y+radius.y+1)):
			for x in range(maxi(0, cell.x-radius.x), mini(size.x, cell.x+radius.x+1)):
				var r2 := ((Vector2(x,y) - at) / density).length_squared()
				var light := maxf(.0, 1.0 - r2/(reach * reach)) / (1.0 + r2/shoulder)
				var index := channels * (y * size.x + x)
				grid[index] = maxi(grid[index], roundi(255.0*light))
	var encoding := Image.FORMAT_RGBA8 if channels == 4 else Image.FORMAT_L8
	return Image.create_from_data(size.x, size.y, false, encoding, grid)


func install(track: Node3D, theme: Dictionary, facade: ShaderMaterial, canopy: ShaderMaterial) -> void:
	var map := ImageTexture.create_from_image(roofs)
	var shadow := ImageTexture.create_from_image(pavement)
	if theme["lamps_lit"] and not spill_png.is_empty():
		var ground: ShaderMaterial = track.get_meta("terrain_material")
		var shop_map := ImageTexture.create_from_image(spill)
		ground.set_shader_parameter("shop_spill", shop_map)
		canopy.set_shader_parameter("shop_spill", shop_map)
		ground.set_shader_parameter("shop_level", 1.0 if theme.fill_light else .39)
	var lights: WetLighting = track.get_meta("wet_lighting") if track.has_meta("wet_lighting") else null
	if theme.lamps_lit and lights and not lights.lamps.is_empty():
		var chart := lamp_chart(lights, Vector2i(map.get_width()/2, map.get_height()/2))
		var halo := ImageTexture.create_from_image(chart)
		var tint := lights.colour * (1.0 if theme.fill_light else .24)
		for receiver: ShaderMaterial in [canopy, facade, track.get_meta("terrain_material")]:
			receiver.set_shader_parameter("street_halo", halo)
			receiver.set_shader_parameter("lamp_return", tint)
		canopy.set_shader_parameter("halo_uv", uv)
	var slot := 0
	if RoadSun.available(theme):
		slot = int({"day": 1, "dusk": 2, "dawn": 3}[RoadSun.light_key(theme)])
	track.set_meta("street_roofs", map)
	track.set_meta("street_uv", uv)
	var receivers: Array[ShaderMaterial] = [facade]
	for key: String in ["road_material", "terrain_material"]:
		if track.has_meta(key):
			receivers.append(track.get_meta(key))
	for mat: ShaderMaterial in receivers:
		mat.set_shader_parameter("street_uv", uv)
		mat.set_shader_parameter("street_roofs", map)
	for mat: ShaderMaterial in [facade, track.get_meta("terrain_material")]:
		mat.set_shader_parameter("street_light", shadow)
		mat.set_shader_parameter("street_sun", slot)
