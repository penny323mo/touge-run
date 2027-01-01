extends SceneTree
## Invoke on a packaged resource with the independent NPZ lens centroids.
## WetLighting is intentionally empty first to reveal stray or missing lights.
const PREFIX := "res://game/assets/models/trk16_"


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var expected: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var survey := load(PREFIX + "light.res") as StreetSurvey
	var heads = survey.get("walkway_lamps")
	if not heads is PackedVector3Array or heads.size() != expected.size() or heads.size() != 21:
		push_error("Missing promenade centres")
		quit(1)
		return
	var road := WetLighting.new(ShaderMaterial.new(), Vector3.ONE, 0.0)
	var boxes := PackedVector3Array()
	var offset := Vector2(survey.uv.x, survey.uv.y)
	var extent := Vector2(survey.uv.z, survey.uv.w)
	var size := survey.roofs.get_size()/2
	var chart := survey.lamp_chart(road, size)
	var peak_error := 0.
	var dimmest := 1.
	var minimum := INF
	var ok := road.lamps.is_empty() and road.distances.is_empty()
	for row: Array in expected:
		var fixture := Vector3(row[0],row[1],row[2])
		var nearest := INF
		for lamp: Vector3 in heads:
			nearest = minf(nearest,fixture.distance_to(lamp))
		for earlier in boxes:
			minimum = minf(minimum,fixture.distance_to(earlier))
		peak_error = maxf(nearest,peak_error)
		var tile := Vector2i((Vector2(fixture.x,fixture.z)-offset)*extent*Vector2(size))
		dimmest = minf(dimmest, chart.get_pixelv(tile).r)
		boxes.append(fixture)
	var nonlocal := 0
	var nonzero := 0
	var buffer := chart.get_data()
	if chart.get_format() != Image.FORMAT_RGBA8 or buffer.size() != 4*size.x*size.y:
		push_error("Expected one RGBA8 field with lampposts and shopfronts")
		quit(1)
		return
	# Check every point in a separate +/- 14 m square around each lamp.
	# Compute in world units, without using the product chart's loop bounds.
	var predicted := PackedByteArray()
	predicted.resize(size.x*size.y)
	var density := extent*Vector2(size)
	for head: Vector3 in boxes:
		var centre := Vector2(head.x, head.z)
		var a := Vector2i((centre-offset-Vector2.ONE*14.)*density)
		var b := Vector2i((centre-offset+Vector2.ONE*14.)*density)
		for j in range(maxi(a.y,0), mini(b.y+1,size.y)):
			for i in range(maxi(a.x,0), mini(b.x+1,size.x)):
				var wp := (Vector2(i,j)+Vector2(.5,.5))/density+offset
				var d2 := wp.distance_squared_to(centre)
				var expected_byte := roundi(255.*(169.-d2)*31./(169.*(31.+d2)))
				predicted[j*size.x+i] = maxi(predicted[j*size.x+i],expected_byte)
	var worst_delta := 0
	var shop_cells := 0
	var warm_cells := 0
	var cool_cells := 0
	for key in size.x*size.y:
		worst_delta = maxi(worst_delta,absi(buffer[4*key]-predicted[key]))
		var index := key*4
		if buffer[index+1]+buffer[index+2]+buffer[index+3] > 0:
			shop_cells += 1
		if buffer[index+1] > buffer[index+3]+4:
			warm_cells += 1
		elif buffer[index+3] > buffer[index+1]+4:
			cool_cells += 1
		if survey.frontage_rgba[index] != 0:
			ok = false
		for channel in range(1,4):
			if buffer[index+channel] != survey.frontage_rgba[index+channel]:
				ok = false
		if buffer[index] == 0:
			continue
		nonzero += 1
		var pixel := Vector2(key % size.x, floori(float(key)/size.x)) + Vector2(.5,.5)
		var at := pixel / (extent*Vector2(size)) + offset
		var distance := INF
		for lamp in boxes:
			distance = minf(distance, at.distance_to(Vector2(lamp.x,lamp.z)))
		if distance > 13.001:
			nonlocal += 1
	ok = ok and worst_delta <= 1 and shop_cells > 100 and warm_cells > 20 and cool_cells > 20 and peak_error < .001 and minimum > 15. and dimmest > .6 and nonlocal == 0 and nonzero > 250
	# A change in driving direction can alter the road lights only.
	var changed := 0
	for point in [Vector3(3.,11.,-201.),Vector3(38.,8.,-198.)]:
		var temp := WetLighting.new(ShaderMaterial.new(), Vector3.ONE, 0.0)
		temp.add_lamp(24., point)
		var painted := survey.lamp_chart(temp, size).get_data()
		ok = ok and temp.lamps == PackedVector3Array([point]) and temp.distances == PackedFloat32Array([24.])
		var alterations := 0
		for k in painted.size():
			if painted[k] != buffer[k]:
				alterations += 1
				if k % 4 != 0 or buffer[k] != 0:
					ok = false
		ok = ok and alterations > 0 and alterations < 200
		changed += alterations
	var other := load("res://game/assets/models/trk15_light.res") as StreetSurvey
	ok = ok and other.get("walkway_lamps").is_empty()
	var report := {"anchors":heads.size(),"image":str(size),"max_error_m":peak_error,
		"min_separation_m":minimum,"min_centre_level":dimmest,"illuminated_pixels":nonzero,
		"warm":warm_cells,"cool":cool_cells,"max_field_delta":worst_delta,"shop_cells":shop_cells,"outside_13m":nonlocal,"test_road_pixels":changed,"passed":ok}
	print(JSON.stringify(report))
	if args.size()>1:
		FileAccess.open(args[1],FileAccess.WRITE).store_string(JSON.stringify(report,"  ")+"\n")
	quit(0 if ok else 1)
