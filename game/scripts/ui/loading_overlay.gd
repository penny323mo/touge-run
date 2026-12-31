class_name LoadingOverlay
extends CanvasLayer
## Full-screen "LOADING" card. Put on the tree ROOT when START is pressed, so it is drawn before the
## (synchronous) course build and survives the scene change; main.gd removes it once the course has been
## drawn and its shaders warmed up. Without it the menu just froze for seconds on a phone.

const NODE_NAME := "LoadingOverlay"

var _board: Control
var _title: String
var _info: String
var _detail: String
var _elevation: String
var _tip: String
var _route := PackedVector2Array()
var _profile := PackedVector2Array()
var _label: Label
var _dots: float = 0.0
var _retry := Button.new()
var _back := Button.new()
var cancelled := false
var failed := false
signal decided


static func open(tree: SceneTree, subtitle: String = "") -> LoadingOverlay:
	var o := tree.root.get_node_or_null(NODE_NAME) as LoadingOverlay
	if o == null:
		o = LoadingOverlay.new()
		o.name = NODE_NAME
		o.layer = 120
		o.process_mode = Node.PROCESS_MODE_ALWAYS
		tree.root.add_child(o)
		o._build(subtitle)
	return o


static func close(tree: SceneTree) -> void:
	var o := tree.root.get_node_or_null(NODE_NAME)
	if o != null:
		var tw := o.create_tween()
		tw.tween_property(o.get_child(0), "modulate:a", 0.0, 0.25)
		tw.tween_callback(o.queue_free)


## Sample the same centreline as the race, in driving order. An endless stage
## has no fixed route, so it gets the checkpoint symbol and no distance claim.
func _prepare(subtitle: String) -> void:
	var car_name := String(CarCatalog.get_def(GameConfig.car_id).get("name", ""))
	if GameConfig.rally:
		_title = Loc.t("ENDLESS RALLY" if GameConfig.daily_date.is_empty() else "DAILY RALLY")
		_info = "   /   ".join(PackedStringArray([GameConfig.daily_date, car_name])) if not GameConfig.daily_date.is_empty() else car_name
		_tip = Loc.t("Clear the next gate to earn more time.")
		return
	var track := TrackCatalog.get_def(GameConfig.track_id)
	_title = Loc.t(String(track["name"]))
	_info = Loc.t("ONLINE MATCH") if GameConfig.online else car_name
	if not subtitle.is_empty() and not subtitle.begins_with(_title):
		_info = subtitle
	_tip = Loc.t("Brake before the apex. Accelerate as you unwind.")
	if MountainSeries.current != null:
		var event := MountainSeries.current
		_info = Loc.t(event.schedule.name) + "   /   %d/3   /   " % (event.index + 1) + car_name
		_tip = MountainSeries.description(event.rule)
	elif GameConfig.drift:
		_tip = Loc.t("Slide the rear, then straighten up to bank the drift.")
	var road := TrackCatalog.build_path(track, GameConfig.reverse)
	var laps := int(track.get("laps", 1))
	if GameConfig.versus == 0 and not GameConfig.online and not GameConfig.traffic and not GameConfig.drift and ControlPrefs.corner_feedback and MountainSeries.current == null:
		var run_key := TrackCatalog.run_key(track, GameConfig.reverse)
		var record := SaveService.best_link(run_key, GameConfig.car_id)
		var full := road.repeated(laps)
		var groups := CornerFlow.new(full, CarCatalog.make_spec(CarCatalog.get_def(GameConfig.car_id)))
		var target := CornerFlow.next_link(record, groups.available(full.index_at(22.0), full.index_at(full.length - 40.0)))
		if target > 0:
			_tip = Loc.t("GRIP OR DRIFT   /   LINK %d") % target
		else:
			_tip = Loc.t("FULL CHAIN") + "   /   " + Loc.t("LINK BEST   x%d") % record
	_detail = "%s    /    %.2f km    /    %s" % [GameConfig.track_id, road.length * laps / 1000.0, Loc.t("REVERSE" if GameConfig.reverse else "FORWARD")]
	if laps > 1:
		_detail += "    /    " + Loc.t("%d LAPS") % laps
	var mn := Vector3(INF, INF, INF)
	var mx := -mn
	for point in road.positions:
		mn = mn.min(point)
		mx = mx.max(point)
	var span := mx - mn
	var centre := (mx + mn) * 0.5
	# The closed surveys and the two-sided Twisk climb are best described by relief.
	if not road.widths.is_empty():
		_elevation = (Loc.t("ELEVATION  %+d m") % roundi(span.y)).replace("+", "")
	else:
		_elevation = Loc.t("ELEVATION  %+d m") % roundi(road.positions[-1].y - road.positions[0].y)
	for i in road.count():
		if i % 4 != 0 and i != road.count() - 1:
			continue
		var delta := road.positions[i] - centre
		_route.append(Vector2(delta.x, delta.z) / maxf(maxf(span.x, span.z), 1.0))
		_profile.append(Vector2(float(i) / (road.count() - 1), -delta.y / maxf(span.y, 10.0)))


func _line(value: String, at: Vector2, width: float, fs: int, ink: Color) -> void:
	var font := ThemeDB.fallback_font
	while fs > 16 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	_board.draw_string(font, at, value, HORIZONTAL_ALIGNMENT_LEFT, width, fs, ink)


func _draw_briefing() -> void:
	var v := _board.size
	var w := v.x
	var h := v.y
	var x := w * 0.087
	var width := w * 0.45
	var mint := Color("63edd4")
	_board.draw_rect(Rect2(Vector2.ZERO, v), Color("08111c"))
	_board.draw_colored_polygon(PackedVector2Array([Vector2(w * 0.61, 0), Vector2(w, 0), v, Vector2(w * 0.48, h)]), Color("102437"))
	for i in 11:
		_board.draw_line(Vector2(w * 0.61, 0) + Vector2(i * 68, 0), Vector2(w * 0.48 + i * 68, h), Color("1b3347"), 1.3, true)
	for i in 8:
		_board.draw_line(Vector2(w * (0.61 - 0.13 * i / 8.0), i * h / 8.0), Vector2(w, i * h / 8.0), Color("1b3347"), 1.3)
	_board.draw_rect(Rect2(x, h * 0.12, 11, 32), UiStyle.ACCENT)
	_line("TOUGE RUN    /    " + Loc.t("COURSE BRIEFING"), Vector2(x + 28, h * 0.12 + 25), width - 28, 25, UiStyle.AMBER)
	_line(_title, Vector2(x, h * 0.335), width, 89, Color.WHITE)
	_line(_info, Vector2(x, h * 0.414), width, 32, Color("b5cce2"))
	_line(_detail, Vector2(x, h * 0.505), width, 29, mint)
	var centre := Vector2(w * 0.752, h * 0.418)
	var scale_px := minf(w * 0.29, h * 0.52)
	if _route.size() >= 2:
		var road := PackedVector2Array()
		for q in _route:
			road.append(centre + q * scale_px)
		_board.draw_polyline(road, Color("07121d"), 19.0, true)
		_board.draw_polyline(road, Color("cbdeee"), 8.0, true)
		_board.draw_circle(road[0], 16, Color("081219"))
		_board.draw_circle(road[0], 11, mint)
		for j in 9:
			_board.draw_rect(Rect2(road[-1] + Vector2(j % 3, j / 3) * 10.0 - Vector2(15, 15), Vector2(10, 10)), Color.WHITE if j % 2 == 0 else Color("092137"))
		var profile := PackedVector2Array()
		for pt in _profile:
			profile.append(Vector2(x + pt.x * width * 0.57, h * (0.621 + pt.y * 0.097)))
		_board.draw_line(Vector2(x, h * 0.68), Vector2(profile[-1].x, h * 0.68), Color("29485e"), 2.0)
		_board.draw_polyline(profile, Color("74a2be"), 3.0, true)
		_line(_elevation, Vector2(x + width * 0.62, h * 0.64), width * 0.33, 24, Color("9bb9d0"))
	else:
		for k in 3:
			var a := centre + Vector2(0, (k - 1) * 0.18 * scale_px)
			_board.draw_polyline(PackedVector2Array([a + Vector2(-0.27, 0.08) * scale_px, a - Vector2(0, 0.09) * scale_px,
				a + Vector2(0.27, 0.08) * scale_px]), Color(mint, 1.0 - k * 0.28), 26.0, true)
	_line(_tip, Vector2(x, h * 0.778), w * 0.79, 28, Color("e5eff7"))


func _build(subtitle: String) -> void:
	_prepare(subtitle)
	_board = Control.new()
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_STOP
	_board.draw.connect(_draw_briefing)
	_board.resized.connect(_board.queue_redraw)
	add_child(_board)
	var status := HBoxContainer.new()
	status.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	status.anchor_left = 0.087
	status.anchor_right = 0.925
	status.anchor_top = 0.81
	status.anchor_bottom = 0.96
	status.alignment = BoxContainer.ALIGNMENT_BEGIN
	status.add_theme_constant_override("separation", 15)
	_board.add_child(status)
	_label = Label.new()
	_label.text = Loc.t("LOADING")
	_label.add_theme_font_size_override("font_size", 27)
	_label.add_theme_color_override("font_color", UiStyle.AMBER)
	_label.custom_minimum_size.x = 168
	status.add_child(_label)
	_sub = Label.new()
	_sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sub.add_theme_font_size_override("font_size", 22)
	status.add_child(_sub)
	var actions := HBoxContainer.new()
	status.add_child(actions)
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 26)

	for b: Button in [_back, _retry]:
		b.custom_minimum_size = Vector2(170, 82)
		b.add_theme_font_size_override("font_size", 26)
		b.text = Loc.t("MENU" if b == _back else "RETRY")
		UiStyle.plate(b, b == _retry)
		b.hide()
		actions.add_child(b)
	_back.pressed.connect(func() -> void:
		cancelled = true
		decided.emit())
	_retry.pressed.connect(func() -> void:
		_retry.hide()
		decided.emit())


var _sub: Label


func set_subtitle(text: String) -> void:
	_sub.text = text


func download_state(error: bool) -> void:
	failed = error
	_retry.visible = failed
	_back.show()
	_label.text = Loc.t("DOWNLOAD FAILED") if failed else Loc.t("LOADING")
	set_subtitle(Loc.t("Check your connection and retry.") if failed else Loc.t("Downloading course data  %d%%") % 0)


func building() -> void:
	failed = false
	_back.hide()
	_retry.hide()
	set_subtitle("")


func _process(delta: float) -> void:
	_dots = fmod(_dots + delta * 2.5, 4.0)
	if _label != null and not failed:
		_label.text = Loc.t("LOADING") + ".".repeat(int(_dots))
