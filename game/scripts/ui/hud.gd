class_name Hud
extends Control
## Arcade driving HUD (original design): tachometer with gear + digital speed, minimap, run timer,
## distance bar. Two layouts: desktop (gauge bottom-right, map bottom-left) and touch (both moved to
## the top so they never sit under the thumbs — Master Plan §10.3).
## ASCII-only text for now: no CJK font is bundled yet (R-011, M3).

const CREDITS := "Cars: \"Car Concept\" Eric Chadwick (c) 2024 Darmstadt Graphics Group, CC BY 4.0; \"Toyota AE86\" IvOfficial, CC BY 3.0 (both modified); Unity Fan, Quaternius (CC0).  Sounds: qubodup, audible-edge, CC BY 3.0 (edited); domasx2 (CC0).  Poly Haven, ambientCG (CC0).  Godot (MIT).  Noto Sans TC (OFL).  Full list: CREDITS.txt"

var touch_layout: bool = false: set = _set_touch_layout
var pause_panel: ColorRect
var rotate_panel: ColorRect
var resume_button: Button
var menu_button: Button
var restart_button: Button
var music_button: Button
var view_button: Button
var camera_button := Button.new()
var camera_panel := CameraPanel.new()
var quality_button: Button
var controls_button: Button
var controls_panel: ColorRect      ## steering / pedal options, opened from the pause menu
var tilt_button: Button
var tilt_level_button: Button
var auto_gas_button: Button
var auto_brake_button: AssistStepper
var steer_assist_button: AssistStepper
var drift_assist_button: Button
var steer_sense_button: Button
var easy_button: Button
var controls_back_button: Button
var controls_status: Label
var best_ms: int = 0
var new_record: bool = false
var title_text: String = ""
var timer_label: String = ""
var countdown: int = 0
var go_flash: bool = false
var penalty_ms: int = 0
var split_text: String = ""
const NO_DELTA := 2147483647
var split_delta_ms: int = NO_DELTA   ## vs the record run at the same checkpoint
var results: Dictionary = {}: set = _set_results
var results_panel: ColorRect
var retry_button: Button
var next_button: Button
var results_menu_button: Button
var result_action: Button
var corner_action := Button.new()
var retry_save := Button.new()
var cues_button := Button.new()
var corner_cue: Dictionary = {}
var debug_label: Label
var drift: DriftScore
var ghost_gap_s: float = NAN     ## + = ahead of the ghost
var ghost_label: String = "GHOST"
var ghost_visible: bool = false
var ghost_world: Vector3 = Vector3.ZERO
var versus: bool = false          ## the "ghost" read-outs describe a live rival car instead
var rival_done: bool = false      ## the rival has taken the flag
var rally_left_s: float = NAN     ## endless rally: seconds on the clock; NAN in every other mode
var rally_distance_m: float = 0.0
var rally_target_m: int = -1
var drift_left_s: float = NAN     ## drift attack: seconds left; NAN in every other mode
var drift_goal: int = 0           ## drift attack: points for the next medal
var lap_text: String = ""         ## circuits: "LAP 2 / 3"
var _route_pts: PackedVector2Array = PackedVector2Array()   ## rally minimap: the road around the car, heading up
var chase_lead: bool = false      ## lead battle: the player is the one being hunted
var chase_gap_m: float = NAN      ## chase battle: metres to the rival (+ = it is in front); NAN otherwise

var _font: Font
var _speed_kmh: float = 0.0
var _rpm: float = 900.0
var _results_at_ms: int = 0
## Seconds of the chequered "FINISH" banner before the result card (online battle: covers the moment the
## other player's finish may still be on its way, so the card opens with the result). 0 = card at once.
var finish_banner_s: float = 0.0
var _boost: bool = false
var show_help: bool = false       ## first-run how-to-drive card under the countdown
var free_rev_rpm: float = 0.0     ## engine speed while revving on the start line (0 = not revving)
var _gear_text: String = "1"
var _drift: bool = false
var _time_s: float = 0.0
var _finished: bool = false
var _progress: float = 0.0       # 0..1 along the track
var _track_len: float = 0.0
var _map_pts: PackedVector2Array = PackedVector2Array()  # normalised 0..1
var _map_px: PackedVector2Array = PackedVector2Array()   # _map_pts placed in _map_rect
var _map_rect: Rect2 = Rect2()
var _map_aspect: float = 1.0
var _car_map: Vector2 = Vector2.ZERO
var safe_left: float = 0.0
var safe_right: float = 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = ThemeDB.fallback_font
	debug_label = Label.new()
	# ?debug=1 on a phone (2026-11-24: 14 px at 75% was unreadable on a landscape phone): large, on a
	# dark band at the top centre, frame rate first
	debug_label.add_theme_font_size_override("font_size", 22)
	debug_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	debug_label.add_theme_constant_override("outline_size", 6)
	var dbg_bg := StyleBoxFlat.new()
	dbg_bg.bg_color = Color(0, 0, 0, 0.6)
	dbg_bg.set_content_margin_all(6)
	debug_label.add_theme_stylebox_override("normal", dbg_bg)
	debug_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	debug_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(debug_label)
	_place(debug_label, Control.PRESET_CENTER_TOP, Rect2(-280, 150, 560, 40))

	pause_panel = _overlay(Loc.t("PAUSED"))
	(pause_panel.get_child(0) as Label).position.y -= 96
	resume_button = Button.new()
	resume_button.text = Loc.t("RESUME")
	resume_button.add_theme_font_size_override("font_size", 40)
	pause_panel.add_child(resume_button)
	_place(resume_button, Control.PRESET_CENTER, Rect2(-160, -116, 320, 96))
	restart_button = Button.new()
	restart_button.text = Loc.t("RESTART")
	restart_button.add_theme_font_size_override("font_size", 30)
	pause_panel.add_child(restart_button)
	_place(restart_button, Control.PRESET_CENTER, Rect2(-330, -6, 320, 86))
	menu_button = Button.new()
	menu_button.text = Loc.t("MENU")
	menu_button.add_theme_font_size_override("font_size", 30)
	pause_panel.add_child(menu_button)
	_place(menu_button, Control.PRESET_CENTER, Rect2(10, -6, 320, 86))
	music_button = Button.new()
	music_button.add_theme_font_size_override("font_size", 22)
	pause_panel.add_child(music_button)
	view_button = Button.new()
	view_button.add_theme_font_size_override("font_size", 22)
	pause_panel.add_child(view_button)
	_place(view_button, Control.PRESET_CENTER, Rect2(-330, 92, 320, 84))
	camera_button.text = Loc.t("CHASE CAMERA")
	camera_button.add_theme_font_size_override("font_size", 24)
	pause_panel.add_child(camera_button)
	_place(camera_button, Control.PRESET_CENTER, Rect2(10, 92, 320, 84))
	quality_button = Button.new()
	pause_panel.add_child(quality_button)
	controls_button = Button.new()
	controls_button.text = Loc.t("CONTROLS")
	pause_panel.add_child(controls_button)
	var opts: Array[Button] = [music_button, quality_button, controls_button]
	for i in opts.size():
		opts[i].add_theme_font_size_override("font_size", 20)
		opts[i].clip_text = true
		# 82 tall: ~44 px on a landscape phone (2026-11-24: 64 gave 35 px)
		_place(opts[i], Control.PRESET_CENTER, Rect2(-330 + i * 224, 186, 212, 82))
	_build_controls_panel()
	add_child(camera_panel)
	set_quality_label(false)
	set_view_label(false)
	set_music_label(true)
	var credits := Label.new()
	credits.text = CREDITS
	credits.add_theme_font_size_override("font_size", 13)
	credits.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	credits.modulate = Color(1, 1, 1, 0.8)
	pause_panel.add_child(credits)
	# Full width with wrapping: on a narrow canvas (opened foldable held upright) the two long lines
	# no longer fit side to side, and the attribution must stay readable (CC BY).
	credits.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	credits.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	credits.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	credits.offset_left = 24
	credits.offset_right = -24
	credits.offset_top = -22
	credits.offset_bottom = -22
	credits.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var cbg := StyleBoxFlat.new()            # the HUD dials sit behind this text on keyboard layouts
	cbg.bg_color = Color(0, 0, 0, 0.62)
	cbg.set_content_margin_all(8)
	credits.add_theme_stylebox_override("normal", cbg)
	credits.size_flags_vertical = Control.SIZE_SHRINK_END
	results_panel = ColorRect.new()
	results_panel.color = Color(0, 0, 0, 0.0)          # transparent: the result card is drawn in _draw
	results_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	results_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	results_panel.visible = false
	add_child(results_panel)
	retry_button = Button.new()
	retry_button.text = Loc.t("RETRY")
	retry_button.add_theme_font_size_override("font_size", 26)
	results_panel.add_child(retry_button)
	_place(retry_button, Control.PRESET_CENTER, Rect2(-306, 120, 198, 84))
	next_button = Button.new()
	next_button.text = Loc.t("NEXT COURSE")
	next_button.add_theme_font_size_override("font_size", 26)
	results_panel.add_child(next_button)
	_place(next_button, Control.PRESET_CENTER, Rect2(-99, 120, 198, 84))
	results_menu_button = Button.new()
	results_menu_button.text = Loc.t("MENU")
	results_menu_button.add_theme_font_size_override("font_size", 26)
	results_panel.add_child(results_menu_button)
	_place(results_menu_button, Control.PRESET_CENTER, Rect2(108, 120, 198, 84))
	result_action = Button.new()
	result_action.add_theme_font_size_override("font_size", 24)
	results_panel.add_child(result_action)
	_place(result_action, Control.PRESET_CENTER, Rect2(-306, 235, 612, 68))
	result_action.hide()
	for b: Button in [corner_action, retry_save]:
		b.add_theme_font_size_override("font_size", 23)
		results_panel.add_child(b)
		b.hide()
	_place(corner_action, Control.PRESET_CENTER, Rect2(7, 235, 299, 75))
	_place(retry_save, Control.PRESET_CENTER, Rect2(-306, 235, 612, 75))
	retry_save.text = Loc.t("SAVE FAILED  /  RETRY SAVE")
	rotate_panel = _overlay(Loc.t("Rotate your phone to landscape"))
	# Same plates as the front end; each panel's main action is the red one.
	for panel: Control in [pause_panel, controls_panel, results_panel]:
		for c: Node in panel.get_children():
			if c is Button:
				UiStyle.plate(c as Button, c == resume_button or c == retry_button or c == controls_back_button)
	get_viewport().size_changed.connect(queue_redraw)


func offer_practice(sector: SectorPractice, bend: SectorPractice) -> void:
	result_action.text = Loc.t("PRACTISE SECTOR %d") % sector.sector
	if sector.loss_ms > 0:
		result_action.text += "\n" + Loc.t("LOST %.2f s") % (sector.loss_ms / 1000.0)
	result_action.show()
	if bend != null:
		_place(result_action, Control.PRESET_CENTER, Rect2(-306, 235, 299, 75))
		corner_action.text = Loc.t("PRACTISE  %s") % bend.label()
		if bend.loss_ms > 0:
			corner_action.text += "\n" + Loc.t("LOST %.2f s") % (bend.loss_ms / 1000.0)
		corner_action.show()


func _set_results(v: Dictionary) -> void:
	results = v
	_results_at_ms = Time.get_ticks_msec()
	if results_panel != null:
		results_panel.visible = not v.is_empty()
		result_action.hide()
		corner_action.hide()
		retry_save.hide()
		_place(result_action, Control.PRESET_CENTER, Rect2(-306, 235, 612, 75))
	queue_redraw()
	if finish_banner_s > 0.0 and not v.is_empty() and is_inside_tree():
		results_panel.visible = false            # buttons come with the card
		get_tree().create_timer(finish_banner_s, true, false, true).timeout.connect(func() -> void:
			if not results.is_empty():
				results_panel.visible = true
			queue_redraw())


func _set_touch_layout(v: bool) -> void:
	touch_layout = v
	queue_redraw()


func set_track(path: TrackPath) -> void:
	if path == null:
		return
	_track_len = path.length
	var mn := Vector2(INF, INF)
	var mx := -mn
	for p in path.positions:
		mn = mn.min(Vector2(p.x, p.z))
		mx = mx.max(Vector2(p.x, p.z))
	var span := maxf(mx.x - mn.x, mx.y - mn.y)
	_map_aspect = (mx.x - mn.x) / maxf(mx.y - mn.y, 1.0)
	_map_pts.clear()
	_map_px.clear()
	for i in range(0, path.count(), 3):
		var p := path.positions[i]
		_map_pts.append((Vector2(p.x, p.z) - mn) / span)
	set_meta("map_min", mn)
	set_meta("map_span", span)


## Endless rally minimap: 60 m behind to 340 m ahead of sample `index`, turned so the car points up.
func set_route_window(path: TrackPath, index: int) -> void:
	_route_pts.clear()
	if index < 0 or index >= path.count():
		return
	var o := path.positions[index]
	var h := path.headings[index]
	for i in range(maxi(0, index - 30), mini(path.count(), index + 171), 3):
		var d := path.positions[i] - o
		var right := d.x * cos(h) - d.z * sin(h)
		var fwd := -d.x * sin(h) - d.z * cos(h)
		_route_pts.append(Vector2(0.5 + right / 400.0, 0.82 - fwd / 400.0))


func show_state(t: CarTelemetry, perf: Dictionary, _touch_dbg: String, run_time: float, finished: bool, progress: float, build_text: String) -> void:
	_speed_kmh = t.speed_kmh
	var reverse := t.forward_speed_mps < -0.5
	_rpm = lerpf(_rpm, maxf(GearDisplay.rpm_for(t.speed_kmh, reverse), free_rev_rpm), 0.25)
	_gear_text = "R" if reverse else str(GearDisplay.gear_for(t.speed_kmh))
	_drift = t.drift_state == "DRIFTING" or t.drift_state == "INITIATING"
	_boost = t.boost
	_time_s = run_time
	_finished = finished
	_progress = progress
	if has_meta("map_min"):
		_car_map = (Vector2(t.position.x, t.position.z) - (get_meta("map_min") as Vector2)) / float(get_meta("map_span"))
	if debug_label.visible:
		debug_label.text = "FPS %s   p95 %s ms   draws %s   %s" % [str(perf.get("median_fps", "-")), str(perf.get("p95_frame_ms", "-")), str(perf.get("draw_calls", "-")), build_text]
	queue_redraw()


# ---------- drawing ----------
func _draw() -> void:
	if camera_panel.visible:
		return
	var vp := size
	if touch_layout:
		_draw_timer(Vector2(safe_left + 22, 14), 0.8)
		_draw_minimap(Rect2(safe_left + 22, 124, 140, 140))
		_draw_tacho(Vector2(vp.x - safe_right - 300, 84), 70.0)
	else:
		_draw_timer(Vector2(26, 18), 1.0)
		_draw_minimap(Rect2(26, vp.y - 236, 200, 200))
		_draw_tacho(Vector2(vp.x - 178, vp.y - 176), 138.0)
	if results.is_empty():
		var notice := Vector2(vp.x * 0.5, 104.0 if not touch_layout else 98.0 + _top_row_drop(vp))
		if not corner_cue.is_empty() and not pause_panel.visible and not go_flash and countdown == 0 and (drift == null or not drift.active()):
			_draw_cue(notice)
		else:
			_draw_drift(notice)
		if (not is_nan(rally_left_s) or not is_nan(drift_left_s)) and countdown == 0:
			var low := rally_left_s < RallyRules.LOW_S
			var rtxt := Loc.t("TIME  %.1f     %.2f km") % [rally_left_s, rally_distance_m / 1000.0]
			if is_nan(rally_left_s):
				low = drift_left_s < DriftRules.LOW_S
				rtxt = Loc.t("%d / %d     TIME  %.1f") % [(drift.total + int(drift.chain)) if drift != null else 0, drift_goal, drift_left_s]
			var rfs := (34 if low else 28) if not touch_layout else (26 if low else 22)
			# On a narrow canvas the centred line would run into the timer plate: keep it to the plate's right.
			var plate_right := (safe_left + 22.0 + 240.0) if touch_layout else 326.0
			var rcx := maxf(vp.x * 0.5, plate_right + 14.0 + _font.get_string_size(rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x * 0.5)
			_race_readout(rtxt, Vector2(rcx, 44.0 if not touch_layout else 34.0 + _top_row_drop(vp)), rfs, Color(1.0, 0.35, 0.3) if low else Color(1.0, 0.92, 0.3))
		elif not is_nan(ghost_gap_s) and countdown == 0:
			var ahead := ghost_gap_s >= 0.0
			var gtext := "%s  %s%.2f" % [Loc.t(ghost_label), "-" if ahead else "+", absf(ghost_gap_s)]
			if versus:
				gtext = Loc.t("LEADING  %.1f s" if ahead else "BEHIND  %.1f s") % absf(ghost_gap_s)
				if not is_nan(chase_gap_m):
					gtext = Loc.t("LEADING  %d m" if ahead else "GAP  %d m") % int(absf(chase_gap_m))
					if chase_lead and ahead and absf(chase_gap_m) <= Chase.TAIL_M:
						gtext = Loc.t("ON YOUR TAIL!  %d m") % int(absf(chase_gap_m))
					elif chase_lead and not ahead:
						gtext = Loc.t("OVERTAKEN!  %d m") % int(absf(chase_gap_m))
					elif not chase_lead and Chase.danger(chase_gap_m) > 0.0:
						gtext = Loc.t("LOSING THEM!  %d m") % int(chase_gap_m)
				if rival_done:
					gtext = Loc.t("RIVAL FINISHED")
			_race_readout(gtext, Vector2(vp.x * 0.5, 44.0 if not touch_layout else 34.0 + _top_row_drop(vp)),
				28 if not touch_layout else 22, Color(0.4, 1.0, 0.5) if ahead else Color(1.0, 0.5, 0.42))
	if pause_panel.visible:
		pass                                   # the big countdown digit / GO! would sit on top of the pause title
	elif countdown > 0:
		_centred(str(countdown), Vector2(vp.x * 0.5, vp.y * 0.46), 190, Color.WHITE)
	elif go_flash:
		_centred("GO!", Vector2(vp.x * 0.5, vp.y * 0.46), 170, Color(0.3, 1.0, 0.45))
	if split_text != "" and results.is_empty():
		_centred(split_text, Vector2(vp.x * 0.5, vp.y * 0.26), 34, Color(1.0, 0.92, 0.3))
		if split_delta_ms != NO_DELTA:
			_centred(SaveService.format_delta(split_delta_ms), Vector2(vp.x * 0.5, vp.y * 0.26 + 38.0), 30,
				Color(0.4, 1.0, 0.5) if split_delta_ms < 0 else Color(1.0, 0.5, 0.42))
	if show_help and countdown > 0 and results.is_empty() and not pause_panel.visible:
		_draw_help(vp)
	if not results.is_empty():
		if banner_showing():
			_draw_finish_banner(vp)
		else:
			_draw_results(vp)


func banner_showing() -> bool:
	return finish_banner_s > 0.0 and not results.is_empty() and (Time.get_ticks_msec() - _results_at_ms) / 1000.0 < finish_banner_s


## The moment of crossing the line: chequered band, FINISH, the time.
func _draw_finish_banner(vp: Vector2) -> void:
	var t := (Time.get_ticks_msec() - _results_at_ms) / 1000.0
	var grow := clampf(t / 0.18, 0.0, 1.0)
	var c := vp * 0.5
	var h := 150.0 * grow
	var band := Rect2(0, c.y - h * 0.5 - 40.0, vp.x, h)
	draw_rect(band, Color(UiStyle.INK.r, UiStyle.INK.g, UiStyle.INK.b, 0.88))
	var sq := 18.0
	for row in 2:
		var y := band.position.y + (0.0 if row == 0 else band.size.y - sq)
		var x := -fmod(t * 160.0, sq * 2.0)
		var k := row
		while x < vp.x:
			if k % 2 == 0:
				draw_rect(Rect2(x, y, sq, sq), Color.WHITE)
			x += sq
			k += 1
	if grow >= 1.0:
		_centred(Loc.t("FINISH!"), Vector2(c.x, c.y - 40.0 - 4.0), 60, Color.WHITE)
		_centred(SaveService.format_ms(int(results.get("final_ms", 0))), Vector2(c.x, c.y - 40.0 + 46.0), 34, Color(1.0, 0.92, 0.3))


## On a narrow touch canvas (opened foldable held upright) the dial and the two round buttons take the
## top row right up to the centre, so the centred read-outs move below them.
func _top_row_drop(vp: Vector2) -> float:
	return 150.0 if touch_layout and vp.x < 1000.0 else 0.0


## How-to-drive card shown under the countdown until the player has finished a run once.
func _draw_help(vp: Vector2) -> void:
	var lines: Array = help_lines(touch_layout)
	var r := help_rect(vp, touch_layout, lines.size())
	var fs := 21
	for l: String in lines:
		fs = mini(fs, _fit(Loc.t(l), r.size.x - 24.0, 21, 12))
	draw_rect(r, Color(0.03, 0.035, 0.045, 0.82))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 4)), Color(0.86, 0.12, 0.1))
	var step := (r.size.y - 22.0) / lines.size()
	for i in lines.size():
		_centred(Loc.t(lines[i]), Vector2(r.get_center().x, r.position.y + 14.0 + step * (i + 0.72)), fs, Color(1, 1, 1, 0.92))


func _fit(text: String, width: float, max_size: int, min_size: int) -> int:
	var fs := max_size
	while fs > min_size and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs


## Where the how-to-drive card goes on a canvas of size `vp`. Keyboard: low centre. Touch: the thumbs
## own the bottom corners, so the card sits in the gap of the top row (landscape) or, on an upright
## screen, in the band between the countdown digit and the buttons.
static func help_rect(vp: Vector2, touch: bool, line_count: int) -> Rect2:
	var h := 34.0 + line_count * 30.0
	if not touch:
		return Rect2(vp.x * 0.5 - 310.0, vp.y * 0.66, 620.0, h)
	if vp.x < vp.y:
		var w := minf(620.0, vp.x - 40.0)
		return Rect2(vp.x * 0.5 - w * 0.5, vp.y * 0.5, w, h)
	return Rect2(300.0, 12.0, vp.x - 300.0 - 420.0, h - 12.0)


## Source strings of the how-to-drive card for touch or keyboard players.
static func help_lines(touch: bool) -> Array:
	if touch:
		return ["Left thumb: steer   -   Right thumb: gas / brake", "Tap DRIFT in a corner to slide the tail", "Top right: reset to the road, pause"]
	return ["Arrows / WASD: steer, gas, brake", "Space: drift   -   R: reset to the road", "C: camera view   -   Esc: pause"]


## Drift chain (live), banked pop-up and lost notice, centred at the top.
func _draw_cue(c: Vector2) -> void:
	var left := bool(corner_cue.left)
	var turn := Loc.t("LEFT" if left else "RIGHT")
	if corner_cue.tight:
		turn = Loc.t("TIGHT LEFT" if left else "TIGHT RIGHT")
	var urgent := bool(corner_cue.lift)
	var ink := UiStyle.AMBER if urgent else Color.WHITE
	var text := turn + "   " + (Loc.t("LIFT") if urgent else Loc.t("%d m") % int(corner_cue.metres))
	var plate := Rect2(c + Vector2(-143, -37), Vector2(286, 53))
	_plate(plate, Color(0.035, 0.045, 0.064, 0.92), false)
	draw_rect(Rect2(plate.position, Vector2(6, 53)), ink)
	var arrow := c + Vector2(-101, -13)
	var dx := -1.0 if left else 1.0
	draw_polyline(PackedVector2Array([arrow + Vector2(-9*dx, 15), arrow + Vector2(-9*dx, 1), arrow + Vector2(-3*dx, -6), arrow + Vector2(13*dx, -6)]), ink, 5, true)
	draw_colored_polygon(PackedVector2Array([arrow + Vector2(18*dx,-6), arrow + Vector2(4*dx,-16), arrow + Vector2(4*dx,4)]), ink)
	_centred(text, c + Vector2(26, 0), _fit(text, 209, 26, 18), ink)


func _draw_drift(c: Vector2) -> void:
	if drift == null:
		if _drift:
			_centred(Loc.t("DRIFT"), c, 40, Color(1.0, 0.8, 0.15))
		return
	if drift.active():
		var m := drift.multiplier()
		var col := Color(1.0, 0.8, 0.15).lerp(Color(1.0, 0.35, 0.1), (m - 1.0) / (DriftScore.MAX_MULT - 1.0))
		_centred(Loc.t("DRIFT  %d") % int(drift.chain), c, 40, col)
		if m > 1.0:
			_centred("x%.1f" % m, c + Vector2(0, 34), 26, col)
		if drift.close:
			_centred(Loc.t("CLOSE!  x1.6"), c + Vector2(0, 62 if m > 1.0 else 34), 24, Color(1.0, 0.35, 0.3))
	if _boost and not drift.active():
		_centred(Loc.t("BOOST!"), c + Vector2(0, 40), 30, Color(0.35, 0.85, 1.0))
	if drift.active():
		pass
	elif drift.banked_age < 1.6:
		var a := clampf(1.6 - drift.banked_age, 0.0, 1.0)
		_centred("+%d" % drift.last_banked, c - Vector2(0, drift.banked_age * 14.0), 40, Color(0.4, 1.0, 0.5, a))
	elif drift.lost_age < 1.0:
		_centred(Loc.t("CHAIN LOST"), c, 30, Color(1.0, 0.4, 0.35, 1.0 - drift.lost_age))
	elif _drift:
		_centred(Loc.t("DRIFT"), c, 40, Color(1.0, 0.8, 0.15))


func _centred(s: String, centre_baseline: Vector2, fs: int, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(s, centre_baseline - Vector2(w * 0.5, 0), fs, col)


static func rally_gap_text(distance_m: int, target_m: int) -> String:
	var gap := distance_m - target_m
	if gap == 0:
		return Loc.t("TIED")
	return Loc.t("AHEAD BY %d m" if gap > 0 else "%d m TO TIE") % absi(gap)


func _draw_results(vp: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.55))
	var c := vp * 0.5
	var card := Rect2(c + Vector2(-340, -250), Vector2(680, 480))
	draw_rect(card, Color(UiStyle.INK.r, UiStyle.INK.g, UiStyle.INK.b, 0.94))
	draw_rect(Rect2(card.position, Vector2(card.size.x, 8)), UiStyle.ACCENT)
	draw_rect(Rect2(card.position + Vector2(0, 8), Vector2(card.size.x, 3)), UiStyle.AMBER)
	if results.has("corner"):
		_centred(results.corner + "   /   " + SaveService.format_ms(results.final_ms), c + Vector2(0,-173), 39, Color.WHITE)
		var now: Dictionary = results.speeds
		var before: Dictionary = results.previous
		var labels := ["ENTRY", "MINIMUM", "EXIT"]
		var keys := ["entry", "low", "exit"]
		for i in 3:
			var x := c.x + (i - 1) * 205.0
			_centred(Loc.t(labels[i]), Vector2(x, c.y - 107), 23, Color(0.82,0.84,0.89))
			var value := str(int(now[keys[i]])) if now.has(keys[i]) else "--"
			_centred(value, Vector2(x, c.y - 49), 48, UiStyle.AMBER)
			if before.has(keys[i]) and now.has(keys[i]):
				var delta := int(now[keys[i]]) - int(before[keys[i]])
				_centred("%+d km/h" % delta, Vector2(x, c.y - 12), 21, Color.WHITE)
		_centred(Loc.t("VS PERSONAL BEST  (km/h)") if not before.is_empty() else "km/h", c + Vector2(0, 33), 19, Color(0.75,0.78,0.84))
		_centred(Loc.t("CORNER BEST") + "   " + SaveService.format_ms(results.best_ms), c + Vector2(0, 85), 26, Color.WHITE)
		return
	if results.has("practice"):
		_centred(Loc.t("PRACTISE SECTOR %d") % int(results.practice), Vector2(c.x, c.y - 168), 38, Color.WHITE)
		_centred(SaveService.format_ms(results.final_ms), Vector2(c.x, c.y - 52), 64, UiStyle.AMBER)
		_centred(Loc.t("PRACTICE BEST") + "   " + SaveService.format_ms(results.best_ms), Vector2(c.x, c.y + 12), 27, Color.WHITE)
		if int(results.reference_ms) > 0:
			_centred(Loc.t("VS BEST LAP") + "   " + SaveService.format_delta(results.final_ms - results.reference_ms), Vector2(c.x, c.y + 62), 24, Color.WHITE)
		return
	if results.has("drift_run"):
		var dr: Dictionary = results["drift_run"]
		var medal := int(dr["medal"])
		var dpace: int = results.get("pace_ms", 0)
		_centred(Loc.t("TIME UP" if dr["timed_out"] else "FINISH"), Vector2(c.x, card.position.y + 62), 44, Color.WHITE)
		_centred(title_text, Vector2(c.x, card.position.y + 96), 18, Color(1, 1, 1, 0.6))
		_centred(Loc.t("%d pts") % int(dr["points"]), Vector2(c.x, card.position.y + 200), 74, Color(1.0, 0.92, 0.3))
		var mtxt := Loc.t(Medals.NAMES[medal]) if medal > 0 else ""
		if medal < Medals.Rank.GOLD and dpace > 0:
			mtxt += ("     " if mtxt != "" else "") + Loc.t("%s target  %s") % [Loc.t(Medals.NAMES[medal + 1]), Loc.t("%d pts") % DriftRules.target(medal + 1, dpace)]
		_centred(mtxt, Vector2(c.x, card.position.y + 246), 26, Medals.COLORS[medal] if medal > 0 else Color(1, 1, 1, 0.8))
		if dr["new_best"]:
			_centred(Loc.t("NEW BEST SCORE"), Vector2(c.x, card.position.y + 290), 24, Color(0.4, 1.0, 0.5))
		else:
			_centred(Loc.t("BEST  %d pts") % int(dr["best"]), Vector2(c.x, card.position.y + 290), 22, Color(1, 1, 1, 0.9))
		_centred(Loc.t("best chain %d") % int(dr["best_chain"]) + "     " + SaveService.format_ms(int(results.get("time_ms", 0))), Vector2(c.x, card.position.y + 322), 18, Color(1, 1, 1, 0.6))
		return
	if results.has("rally"):
		var ry: Dictionary = results["rally"]
		var distance := int(ry["distance_m"])
		var heading := Loc.t("TIME UP")
		var detail := title_text
		if ry.has("target_m"):
			heading = rally_gap_text(distance, int(ry["target_m"]))
			detail += "   ·   " + (Loc.t("FRIEND'S TARGET  %d m") % int(ry["target_m"]))
		var score := Loc.t("%.2f km") % (distance / 1000.0) if GameConfig.daily_date.is_empty() else Loc.t("%d m") % distance
		_centred(heading, Vector2(c.x, card.position.y + 62), 44, Color.WHITE)
		_centred(detail, Vector2(c.x, card.position.y + 96), 18, Color(1, 1, 1, 0.6))
		_centred(score, Vector2(c.x, card.position.y + 200), 74, Color(1.0, 0.92, 0.3))
		if ry["new_best"]:
			_centred(Loc.t("NEW BEST DISTANCE"), Vector2(c.x, card.position.y + 246), 30, Color(0.4, 1.0, 0.5))
		else:
			_centred(Loc.t("BEST  %.2f km") % (int(ry["best_m"]) / 1000.0), Vector2(c.x, card.position.y + 246), 26, Color(1, 1, 1, 0.9))
		_centred(Loc.t("checkpoints %d     stage %d") % [int(ry["gates"]), int(ry["seed"])] + "  " + Loc.t(String(ry.get("look", "WOODS"))), Vector2(c.x, card.position.y + 290), 20, Color(1, 1, 1, 0.75))
		_centred(SaveService.format_ms(int(results.get("time_ms", 0))), Vector2(c.x, card.position.y + 322), 18, Color(1, 1, 1, 0.55))
		return
	var vs: Dictionary = results.get("versus", {})
	if vs.is_empty():
		_centred(Loc.t("FINISH"), Vector2(c.x, card.position.y + 62), 44, Color.WHITE)
	elif vs.get("pending", false):
		_centred(Loc.t("FINISH"), Vector2(c.x, card.position.y + 62), 44, Color.WHITE)
	elif vs.get("draw", false):
		_centred(Loc.t("DRAW"), Vector2(c.x, card.position.y + 62), 44, UiStyle.AMBER)
	else:
		_centred(Loc.t("YOU WIN" if vs["win"] else "YOU LOSE"), Vector2(c.x, card.position.y + 62), 44, Color(0.4, 1.0, 0.5) if vs["win"] else Color(1.0, 0.5, 0.42))
	_centred(title_text, Vector2(c.x, card.position.y + 96), 18, Color(1, 1, 1, 0.6))
	var final_ms: int = results.get("final_ms", 0)
	_centred(SaveService.format_ms(final_ms), Vector2(c.x, card.position.y + 200), 74, Color(1.0, 0.92, 0.3))
	var y := card.position.y + 236
	var pen: int = results.get("penalty_ms", 0)
	if pen > 0:
		_centred(Loc.t("includes +%.1f s reset penalty") % (pen / 1000.0), Vector2(c.x, y), 20, Color(1.0, 0.45, 0.4))
		y += 30
	if results.get("new_record", false):
		_centred(Loc.t("NEW RECORD"), Vector2(c.x, y + 8), 34, Color(0.4, 1.0, 0.5))
		var prev: int = results.get("prev_best_ms", 0)
		if prev > 0 and vs.is_empty() and not results.has("traffic"):      # that row belongs to the versus / traffic line
			_centred(Loc.t("%.3f s faster than before") % ((prev - final_ms) / 1000.0), Vector2(c.x, y + 38), 18, Color(1, 1, 1, 0.7))
	elif vs.get("escaped", false):
		_centred(Loc.t("battle over - not recorded"), Vector2(c.x, y + 8), 22, Color(1, 1, 1, 0.7))
	elif not results.get("valid", true):
		_centred(Loc.t("practice start - not recorded"), Vector2(c.x, y + 8), 22, Color(1, 1, 1, 0.7))
	else:
		_centred(Loc.t("BEST  ") + SaveService.format_ms(results.get("best_ms", 0)), Vector2(c.x, y + 8), 28, Color(1, 1, 1, 0.9))
		var best: int = results.get("best_ms", 0)
		if best > 0 and vs.is_empty() and not results.has("traffic"):
			_centred("+%.3f s" % ((final_ms - best) / 1000.0), Vector2(c.x, y + 38), 18, Color(1.0, 0.6, 0.5))
	var pace: int = results.get("pace_ms", 0)
	if not vs.is_empty():
		var vtxt := Loc.t("beat %s by %.2f s" if vs["win"] else "%s was %.2f s ahead") % [String(vs["rival"]), float(vs["gap_s"])]
		if vs.get("pending", false):
			vtxt = Loc.t("Waiting for %s to finish...") % String(vs["rival"])
		elif vs.get("left", false):
			vtxt = Loc.t("%s left the race") % String(vs["rival"])
		elif vs.get("draw", false):
			vtxt = Loc.t("Same time as %s to the millisecond") % String(vs["rival"])
		elif vs.get("ahead", false):
			vtxt = Loc.t("First across the line: %s is still racing") % String(vs["rival"])
		if vs.get("escaped", false):
			vtxt = Loc.t("%s got away") % String(vs["rival"])
		if vs.get("chase", false):
			vtxt += "     " + Loc.t("under pressure %.1f s" if vs.get("lead", false) else "on its tail %.1f s") % float(vs.get("tail_s", 0.0))
		_centred(vtxt, Vector2(c.x, card.position.y + 290), 20, Color(0.4, 1.0, 0.5) if vs["win"] else Color(1.0, 0.6, 0.5))
	if pace > 0 and results.get("valid", true):
		var medal: int = results.get("medal", 0)
		var nxt := Medals.next_rank(medal)
		var my := card.position.y + 124
		if medal > 0:
			var pop := Medals.pop_scale((Time.get_ticks_msec() - _results_at_ms) / 1000.0)
			if pop > 0.0:
				draw_circle(Vector2(c.x - 78, my - 8), 11.0 * pop, Medals.COLORS[medal])
				draw_arc(Vector2(c.x - 78, my - 8), 15.0 * pop, 0.0, TAU, 28, Color(Medals.COLORS[medal], 0.5), 2.0, true)
				var mtxt := Loc.t("%s MEDAL") % Loc.t(Medals.NAMES[medal])
				if Medals.upgraded(int(results.get("prev_best_ms", 0)), int(results.get("final_ms", 0)), pace):
					mtxt += "  " + Loc.t("NEW!")
				_centred(mtxt, Vector2(c.x + 14, my), 22, Medals.COLORS[medal])
		var gap := (int(results.get("final_ms", 0)) - pace) / 1000.0
		var gtxt := Loc.t("vs pace car  %s%.3f s") % ["-" if gap < 0.0 else "+", absf(gap)]
		if nxt > 0:      # same line as the gap: there is no free row between the medal and the time
			gtxt += "     " + Loc.t("%s target  %s") % [Loc.t(Medals.NAMES[nxt]), SaveService.format_ms(Medals.target_ms(nxt, pace))]
		if vs.is_empty() and not results.has("traffic"):      # in a versus / traffic run that row is taken
			_centred(gtxt, Vector2(c.x, card.position.y + 290), 18, Color(0.4, 1.0, 0.5) if gap < 0.0 else Color(1.0, 0.6, 0.5))
	if results.has("traffic"):
		var tr: Dictionary = results["traffic"]
		_centred(Loc.t("overtakes %d / %d     contacts %d") % [int(tr["overtakes"]), int(tr["total"]), int(tr["hits"])],
			Vector2(c.x, card.position.y + 290), 20, Color(0.4, 1.0, 0.5) if int(tr["hits"]) == 0 else Color(1.0, 0.8, 0.45))
	var splits: Array = results.get("splits", [])
	var parts: PackedStringArray = []
	for i in splits.size():
		parts.append("S%d %s" % [i + 1, SaveService.format_ms(int(splits[i]))])
	if not parts.is_empty():
		_centred("   ".join(parts), Vector2(c.x, card.position.y + 322), 18, Color(1, 1, 1, 0.7))
	var dp: int = results.get("drift", 0)
	if dp > 0:
		var tail := Loc.t("NEW BEST") if results.get("drift_record", false) else Loc.t("best %d") % int(results.get("drift_best", 0))
		_centred(Loc.t("DRIFT  %d pts   (%s)") % [dp, tail], Vector2(c.x, card.position.y + 352), 20, Color(1.0, 0.8, 0.15))


## A compact backing keeps the live gap and rally clock readable against the sky.
func _race_readout(text: String, at: Vector2, fs: int, colour: Color) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_plate(Rect2(at.x - width * 0.5 - 12.0, at.y - fs * 1.12, width + 24.0, fs * 1.48), Color(0.02, 0.03, 0.05, 0.68), false)
	_centred(text, at, fs, colour)


func _draw_timer(pos: Vector2, k: float) -> void:
	var w := 300.0 * k
	_plate(Rect2(pos + Vector2(0, 34 * k), Vector2(w, 99 * k)), Color(UiStyle.INK.r, UiStyle.INK.g, UiStyle.INK.b, 0.7), false)      # behind the digits and the bar
	_plate(Rect2(pos, Vector2(w, 34 * k)), Color(UiStyle.ACCENT.r, UiStyle.ACCENT.g, UiStyle.ACCENT.b, 0.94))
	var label := timer_label if not timer_label.is_empty() else Loc.t("FINISH" if _finished else "TIME")
	var label_size := _fit(label, w - 20 * k, int(22 * k), int(14 * k)) if rally_target_m >= 0 else int(22 * k)
	_text(label, pos + Vector2(12 * k, 25 * k), label_size, Color.WHITE)
	var total_ms := int(_time_s * 1000.0)
	var txt := "%d'%02d\"%03d" % [total_ms / 60000, (total_ms / 1000) % 60, total_ms % 1000]
	var fs := int(50 * k)
	var progress := _progress
	var detail := Loc.t("NEW RECORD  " if new_record else "BEST  ") + SaveService.format_ms(best_ms)
	if rally_target_m >= 0:
		txt = rally_gap_text(int(rally_distance_m), rally_target_m)
		fs = _fit(txt, w - 10 * k, fs, int(20 * k))
		detail = Loc.t("DISTANCE  %d m") % int(rally_distance_m)
		progress = rally_distance_m / rally_target_m if rally_target_m > 0 else 1.0
	_text(txt, pos + Vector2(4 * k, 84 * k), fs, Color(1.0, 0.92, 0.3) if _finished else Color.WHITE)
	if penalty_ms > 0:
		_text("+%d s" % (penalty_ms / 1000), pos + Vector2(w + 10 * k, 84 * k), int(26 * k), Color(1.0, 0.4, 0.35))
	# distance bar
	var bar := Rect2(pos + Vector2(0, 96 * k), Vector2(w, 9 * k))
	draw_rect(bar, Color(0, 0, 0, 0.55))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y)), UiStyle.AMBER)
	var best_col := Color(0.4, 1.0, 0.5) if new_record else Color(1, 1, 1, 0.9)
	_text(detail, pos + Vector2(8 * k, 127 * k), int(21 * k), best_col)
	var row := 154.0
	if lap_text != "":
		_text(lap_text, pos + Vector2(0, row * k), int(22 * k), Color.WHITE)
		row += 26.0
	if drift != null and drift.total > 0:
		_text(Loc.t("DRIFT  %d") % drift.total, pos + Vector2(0, row * k), int(20 * k), Color(1.0, 0.8, 0.15))


func _draw_minimap(r: Rect2) -> void:
	draw_rect(r, Color(UiStyle.INK.r, UiStyle.INK.g, UiStyle.INK.b, 0.76))
	draw_rect(r, Color(1, 1, 1, 0.26), false, 1.5)
	draw_rect(Rect2(r.position, Vector2(r.size.x, 3.0)), UiStyle.AMBER)
	if not is_nan(rally_left_s):
		var box := r.grow(-8)
		if _route_pts.size() >= 2:
			var rp := PackedVector2Array()
			for p in _route_pts:
				rp.append(box.position + Vector2(clampf(p.x, 0.0, 1.0), clampf(p.y, 0.0, 1.0)) * box.size.x)
			draw_polyline(rp, Color(0, 0, 0, 0.8), 7.0, true)
			draw_polyline(rp, Color(0.95, 0.95, 0.95), 3.5, true)
		var me := box.position + Vector2(0.5, 0.82) * box.size.x
		draw_circle(me, 7.0, Color(0, 0, 0, 0.9))
		draw_circle(me, 5.0, Color(0.25, 0.75, 1.0))
		return
	if _map_pts.size() < 2:
		return
	var inner := r.grow(-14)
	if inner != _map_rect or _map_px.size() != _map_pts.size():
		_map_rect = inner                       # the course outline in pixels: rebuilt only when the map moves
		_map_px = PackedVector2Array()
		for p in _map_pts:
			_map_px.append(inner.position + p * inner.size.x)
	var pts := _map_px
	draw_polyline(pts, Color(0, 0, 0, 0.8), 7.0, true)
	draw_polyline(pts, Color(0.95, 0.95, 0.95), 3.5, true)
	draw_circle(pts[0], 4.0, Color(0.3, 0.9, 0.4))
	draw_circle(pts[pts.size() - 1], 4.0, Color(0.95, 0.3, 0.25))
	if ghost_visible and has_meta("map_min"):
		var g := (Vector2(ghost_world.x, ghost_world.z) - (get_meta("map_min") as Vector2)) / float(get_meta("map_span"))
		draw_circle(inner.position + g * inner.size.x, 5.0 if versus else 4.5, Color(1.0, 0.35, 0.3) if versus else Color(0.75, 0.95, 1.0, 0.9))
	var c := inner.position + _car_map * inner.size.x
	draw_circle(c, 9.0, Color(0, 0, 0, 0.9))
	draw_circle(c, 7.0, Color(0.25, 0.75, 1.0))
	draw_circle(c, 3.0, Color.WHITE)


func _draw_tacho(c: Vector2, radius: float) -> void:
	var a0 := deg_to_rad(140.0)      # 0 rpm
	var a1 := deg_to_rad(400.0)      # 9000 rpm
	draw_circle(c, radius, Color(UiStyle.INK.r, UiStyle.INK.g, UiStyle.INK.b, 0.74))
	draw_arc(c, radius, 0, TAU, 64, Color(1, 1, 1, 0.55), 3.0, true)
	var red0 := lerpf(a0, a1, GearDisplay.SHIFT_RPM / GearDisplay.MAX_RPM)
	draw_arc(c, radius * 0.9, red0, a1, 24, Color(0.9, 0.1, 0.1), radius * 0.09, true)
	for i in 10:
		var a := lerpf(a0, a1, i / 9.0)
		var dir := Vector2(cos(a), sin(a))
		draw_line(c + dir * radius * 0.78, c + dir * radius * 0.95, Color.WHITE, 3.0, true)
		if radius > 100.0:
			_text(str(i), c + dir * radius * 0.63 - Vector2(6, -8), 20, Color(1, 1, 1, 0.95))
	var an := lerpf(a0, a1, clampf(_rpm / GearDisplay.MAX_RPM, 0.0, 1.0))
	if an > a0:
		draw_arc(c, radius * 0.9, a0, an, 40, UiStyle.AMBER if an < red0 else UiStyle.ACCENT, radius * 0.055, true)
	var nd := Vector2(cos(an), sin(an))
	draw_line(c - nd * radius * 0.12, c + nd * radius * 0.86, Color(1.0, 0.25, 0.1), maxf(radius * 0.035, 3.0), true)
	draw_circle(c, radius * 0.09, Color(0.85, 0.85, 0.88))
	# gear + speed
	var gs := int(radius * 0.38)
	_text(_gear_text, c + Vector2(-radius * 0.12, -radius * 0.2), gs, Color(1.0, 0.85, 0.2))
	# Centre the speed window under the needle, clear of the phone reset button.
	var box := Rect2(c + Vector2(-radius * 0.78, radius * 0.29), Vector2(radius * 1.56, radius * 0.54))
	_plate(box, Color(UiStyle.ACCENT.r, UiStyle.ACCENT.g, UiStyle.ACCENT.b, 0.94))
	var sp := "%d" % roundi(_speed_kmh)
	var fs := int(radius * 0.45)
	var w := _font.get_string_size(sp, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(sp, box.position + Vector2(box.size.x * 0.62 - w, box.size.y * 0.8), fs, Color.WHITE)
	_text("km/h", box.position + Vector2(box.size.x * 0.66, box.size.y * 0.8), int(radius * 0.17), Color.WHITE)


## Slanted plate (the front end's look) with the amber under-edge.
func _plate(r: Rect2, col: Color, edge: bool = true) -> void:
	var d := UiStyle.SLANT * r.size.y * 0.5
	draw_colored_polygon(PackedVector2Array([Vector2(r.position.x + d, r.position.y), Vector2(r.end.x + d, r.position.y),
		Vector2(r.end.x - d, r.end.y), Vector2(r.position.x - d, r.end.y)]), col)
	if edge:
		var e := maxf(3.0, r.size.y * 0.08)
		draw_rect(Rect2(r.position.x - d, r.end.y - e, r.size.x, e), UiStyle.AMBER)


func _text(s: String, baseline: Vector2, fs: int, col: Color) -> void:
	draw_string_outline(_font, baseline, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(fs / 6, 3), Color(0, 0, 0, 0.85 * col.a))
	draw_string(_font, baseline, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _overlay(text: String) -> ColorRect:
	var p := ColorRect.new()
	p.color = Color(UiStyle.INK.r, UiStyle.INK.g, UiStyle.INK.b, 0.74)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.visible = false
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 44)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	_place(l, Control.PRESET_CENTER, Rect2(-420, -110, 840, 80))
	# a short title sits on a dark board with the amber edge (red is kept for the panel's main action)
	if ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 44).x < 300.0:
		var board := StyleBoxFlat.new()
		board.bg_color = Color(0.1, 0.115, 0.15, 0.96)
		board.skew = Vector2(UiStyle.SLANT, 0.0)
		board.border_width_bottom = 5
		board.border_color = UiStyle.AMBER
		l.add_theme_stylebox_override("normal", board)
		_place(l, Control.PRESET_CENTER, Rect2(-170, -116, 340, 76))
	add_child(p)
	return p


func _build_controls_panel() -> void:
	controls_panel = _overlay(Loc.t("CONTROLS"))
	controls_panel.color = UiStyle.INK      # opaque: the pause menu underneath must not show through
	(controls_panel.get_child(0) as Label).offset_top = -300
	(controls_panel.get_child(0) as Label).offset_bottom = -230
	easy_button = Button.new()
	easy_button.add_theme_font_size_override("font_size", 26)
	controls_panel.add_child(easy_button)
	_place(easy_button, Control.PRESET_CENTER, Rect2(-330, -216, 660, 68))
	tilt_button = Button.new()
	tilt_level_button = Button.new()
	auto_gas_button = Button.new()
	auto_brake_button = AssistStepper.new()
	steer_assist_button = AssistStepper.new()
	drift_assist_button = Button.new()
	steer_sense_button = Button.new()
	# rows: auto gas | auto brake, steering assist | drift assist, steering sensitivity | steering (stick/tilt),
	# tilt sensitivity
	var grid: Array[Button] = [auto_gas_button, auto_brake_button, steer_assist_button, drift_assist_button, steer_sense_button, tilt_button, tilt_level_button, cues_button]
	for i in grid.size():
		grid[i].add_theme_font_size_override("font_size", 22)
		grid[i].clip_text = true
		controls_panel.add_child(grid[i])
		# 78 tall: ~42 px on a landscape phone (2026-11-24: 56 gave 30 px)
		_place(grid[i], Control.PRESET_CENTER, Rect2(-330 + (i % 2) * 340, -140 + (i / 2) * 86, 320, 78))
	controls_status = Label.new()
	controls_status.add_theme_font_size_override("font_size", 18)
	controls_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	controls_status.modulate = Color(1.0, 0.86, 0.5)
	controls_panel.add_child(controls_status)
	_place(controls_status, Control.PRESET_CENTER, Rect2(-330, 204, 660, 40))
	controls_back_button = Button.new()
	controls_back_button.text = Loc.t("BACK")
	controls_back_button.add_theme_font_size_override("font_size", 30)
	controls_panel.add_child(controls_back_button)
	_place(controls_back_button, Control.PRESET_CENTER, Rect2(-160, 248, 320, 78))
	controls_back_button.pressed.connect(func() -> void: controls_panel.visible = false)
	refresh_controls("")


## Labels of the controls panel from ControlPrefs; `tilt_state` is the shell's sensor state.
func refresh_controls(tilt_state: String) -> void:
	easy_button.text = Loc.t("EASY MODE: ON" if ControlPrefs.easy() else "EASY MODE: OFF")
	tilt_button.text = Loc.t("STEERING: TILT" if ControlPrefs.tilt else "STEERING: STICK")
	tilt_level_button.text = Loc.t("TILT SENSITIVITY: %s" % ControlPrefs.TILT_NAMES[ControlPrefs.tilt_level])
	tilt_level_button.disabled = not ControlPrefs.tilt
	auto_gas_button.text = Loc.t("AUTO GAS: ON" if ControlPrefs.auto_gas else "AUTO GAS: OFF")
	auto_brake_button.show_level(Loc.t("AUTO BRAKE"), ControlPrefs.brake_level)
	steer_assist_button.show_level(Loc.t("STEER ASSIST"), ControlPrefs.steer_level)
	drift_assist_button.text = Loc.t("DRIFT ASSIST: ON" if ControlPrefs.drift_assist else "DRIFT ASSIST: OFF")
	steer_sense_button.text = Loc.t("STEERING SENSITIVITY: %s" % ControlPrefs.SENSE_NAMES[ControlPrefs.steer_sense])
	cues_button.text = Loc.t("CORNER CUES ON" if ControlPrefs.corner_cues else "CORNER CUES OFF")
	controls_status.text = Loc.t(ControlPrefs.status_text(tilt_state))


## Anchor to `preset` and set offsets relative to that anchor.
static func _place(c: Control, preset: int, r: Rect2) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = r.position.x
	c.offset_top = r.position.y
	c.offset_right = r.position.x + r.size.x
	c.offset_bottom = r.position.y + r.size.y


func set_music_label(on: bool) -> void:
	music_button.text = Loc.t("MUSIC: ON" if on else "MUSIC: OFF")


func set_view_label(hood: bool) -> void:
	view_button.text = Loc.t("VIEW: BONNET" if hood else "VIEW: CHASE")


func set_quality_label(low: bool) -> void:
	quality_button.text = Loc.t("QUALITY: LOW" if low else "QUALITY: AUTO")
