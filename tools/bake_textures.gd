extends SceneTree
## Offline bake of original procedural textures (no third-party images).
## godot --headless --path . --script tools/bake_textures.gd
## Saved as Image resources (with mipmaps); runtime wraps them in ImageTexture.

const OUT := "res://game/assets/textures/"
var rng := RandomNumberGenerator.new()


func _initialize() -> void:
	rng.seed = 4711
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	_save("asphalt", _asphalt(512))
	_save("grass", _grass(512))
	_save("dapple", _dapple(256))
	_save("clouds", _clouds(1024, 512))
	_save("foliage", _foliage(512))
	_save("tuft", _tuft(256, 128))
	_save("bark", _bark(64))
	quit()


func _save(n: String, img: Image) -> void:
	img.generate_mipmaps()
	var e := ResourceSaver.save(img, OUT + n + ".res", ResourceSaver.FLAG_COMPRESS)
	print("texture ", n, " ", img.get_width(), "x", img.get_height(), " fmt=", img.get_format(), " save=", e)


func _noise(seed_: int, freq: float, octaves: int, size: int, h: int = 0) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = freq
	n.fractal_octaves = octaves
	return n.get_seamless_image(size, h if h > 0 else size)


func _asphalt(s: int) -> Image:
	var fine := _noise(1, 0.35, 2, s)
	var blotch := _noise(2, 0.012, 3, s)
	var crack := _noise(3, 0.03, 2, s)
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			var v := 0.33 + (fine.get_pixel(x, y).r - 0.5) * 0.2 + (blotch.get_pixel(x, y).r - 0.5) * 0.16
			var r := rng.randf()
			if r < 0.05:
				v += 0.16      # light aggregate
			elif r < 0.09:
				v -= 0.1       # dark pits
			var c := absf(crack.get_pixel(x, y).r - 0.5)
			if c < 0.006:
				v -= 0.12      # hairline cracks
			v = clampf(v, 0.05, 0.8)
			img.set_pixel(x, y, Color(v, v, v * 1.03))
	return img


func _grass(s: int) -> Image:
	var big := _noise(11, 0.01, 3, s)
	var mid := _noise(12, 0.06, 2, s)
	var fine := _noise(13, 0.4, 1, s)
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			var a := big.get_pixel(x, y).r
			var b := mid.get_pixel(x, y).r
			var f := fine.get_pixel(x, y).r
			var col := Color(0.2, 0.36, 0.1).lerp(Color(0.34, 0.5, 0.16), a)
			col = col.lerp(Color(0.5, 0.5, 0.22), smoothstep(0.62, 0.8, b) * 0.5)   # dry patches
			col = col * (0.72 + f * 0.56)
			img.set_pixel(x, y, col)
	return img


func _dapple(s: int) -> Image:
	var a := _noise(21, 0.035, 3, s)
	var b := _noise(22, 0.12, 2, s)
	var img := Image.create(s, s, false, Image.FORMAT_L8)
	for y in s:
		for x in s:
			var v := a.get_pixel(x, y).r * 0.7 + b.get_pixel(x, y).r * 0.3
			var shade := smoothstep(0.42, 0.6, v)   # 0 = lit, 1 = leaf shadow
			img.set_pixel(x, y, Color(shade, shade, shade))
	return img


func _clouds(w: int, h: int) -> Image:
	var a := _noise(31, 0.006, 5, w, h)
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		var lat := 1.0 - absf(float(y) / h - 0.38) * 2.2   # clouds mostly above the horizon band
		for x in w:
			var v := smoothstep(0.5, 0.78, a.get_pixel(x, y).r) * clampf(lat, 0.0, 1.0)
			img.set_pixel(x, y, Color(v, v, v))
	return img


func _foliage(s: int) -> Image:
	# Leafy clump with hard alpha: hundreds of small rotated leaf ellipses, darker in the core/bottom.
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.16, 0.3, 0.1, 0.0))
	var c := Vector2(s * 0.5, s * 0.5)
	for i in 5200:
		var ang := rng.randf() * TAU
		var rad := sqrt(rng.randf()) * s * 0.46
		var p := c + Vector2(cos(ang), sin(ang) * 0.92) * rad
		var la := rng.randf() * PI
		var ll := rng.randf_range(4.5, 9.0)
		var lw := ll * rng.randf_range(0.35, 0.55)
		var depth := 1.0 - rad / (s * 0.46)
		var light := rng.randf_range(0.55, 1.25) * (0.75 + 0.35 * (1.0 - p.y / s)) * (1.0 - depth * 0.25)
		var base := Color(0.1, 0.25, 0.07).lerp(Color(0.3, 0.44, 0.14), rng.randf())
		var col := Color(base.r * light, base.g * light, base.b * light, 1.0)
		var ca := cos(la)
		var sa := sin(la)
		for dy in range(-9, 10):
			for dx in range(-9, 10):
				var u := (dx * ca + dy * sa) / ll
				var v := (-dx * sa + dy * ca) / lw
				if u * u + v * v <= 1.0:
					var px := int(p.x) + dx
					var py := int(p.y) + dy
					if px >= 0 and py >= 0 and px < s and py < s:
						img.set_pixel(px, py, col)
	return img


func _tuft(w: int, h: int) -> Image:
	# Tall grass card: blades growing from the bottom edge.
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.26, 0.42, 0.12, 0.0))
	for i in 240:
		var x0 := rng.randf() * w
		var height := rng.randf_range(0.35, 0.98) * h
		var lean := rng.randf_range(-0.35, 0.35)
		var light := rng.randf_range(0.6, 1.25)
		var base := Color(0.2, 0.38, 0.09).lerp(Color(0.5, 0.56, 0.2), rng.randf() * 0.7)
		var width := rng.randf_range(1.0, 2.6)
		for k in int(height):
			var t := float(k) / height
			var x := x0 + lean * k * (0.5 + t)
			var wv := maxf(width * (1.0 - t), 0.6)
			for dx in range(-int(wv), int(wv) + 1):
				var px := int(x) + dx
				var py := h - 1 - k
				if px >= 0 and px < w and py >= 0:
					var l := light * (0.65 + 0.5 * t)
					img.set_pixel(px, py, Color(base.r * l, base.g * l, base.b * l, 1.0))
	return img


func _bark(s: int) -> Image:
	var a := _noise(41, 0.2, 2, s)
	var img := Image.create(s, s, false, Image.FORMAT_RGB8)
	for y in s:
		for x in s:
			var v := 0.5 + (a.get_pixel(x / 3, y).r - 0.5) * 0.9
			img.set_pixel(x, y, Color(0.3 * v, 0.24 * v, 0.18 * v))
	return img
