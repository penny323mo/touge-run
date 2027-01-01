class_name Hud
extends Control
## Driving HUD: shift lights, gear and speed, minimap, run timer,
## distance bar. Two layouts: desktop (gauge bottom-right, map bottom-left) and touch (both moved to
## the top so they never sit under the thumbs — Master Plan §10.3).

const CREDITS := "Cars: \"Car Concept\" Eric Chadwick (c) 2024 Darmstadt Graphics Group, CC BY 4.0 (modified), Quaternius (CC0). Earlier cars by Unity Fan (CC0) and IvOfficial, \"Toyota AE86\" (CC BY 3.0, modified).  Sounds: qubodup, audible-edge, CC BY 3.0 (edited); domasx2 (CC0).  Poly Haven, ambientCG (CC0).  Godot (MIT).  Noto Sans TC (OFL).  Full list: CREDITS.txt"

var touch_layout: bool = false: set = _set_touch_layout
var pause_panel: ColorRect
var rotate_panel: ColorRect
var resume_button: Button
var practice_switch := Button.new()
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
var layout_button := Button.new()
var fade_button := Button.new()
var left_pedals := false
var controls_status: Label
var best_ms: int = 0
var new_record: bool = false
var title_text: String = ""
var timer_label: String = ""
var series_goal := ""
var series_failed := false
var series_ready := false
var countdown: int = 0
var go_flash: bool = false
var penalty_ms: int = 0
var split_text: String = ""
const NO_DELTA := 2147483647
var live_sector := 0   ## The active timed gate below the map.
var checkpoint_clock := false   ## Cumulative CP clock in local contests, individual S times in solo.
var traffic: Traffic
var traffic_notice := ""
var pass_streak := 0
const GOAL_NOTICE_S := 1.45
var pass_goal_left := 0.0
var pass_side := 0
var traffic_contact := false
const CLOSE_NOTICE_S := 1.85
var close_time_left := 0.0
var close_chain := 0
var close_gap_m := 0.0
var split_delta_ms: int = NO_DELTA
var results: Dictionary = {}: set = _set_results
var results_panel: ColorRect
var retry_button: Button
var next_button: Button
var results_menu_button: Button
var result_action: Button
var corner_action := Button.new()
var invite_button := Button.new()
var friend_lap: LapChallenge
var retry_save := Button.new()
var cues_button := Button.new()
var line_button := Button.new()
var corner_cue: Dictionary = {}
var debug_label: Label
var drift: DriftScore
var flow: CornerFlow
var nearby := Proximity.new()
var ghost_gap_s: float = NAN     ## + = ahead of the ghost
var ghost_label: String = "GHOST"
var ghost_visible: bool = false
var ghost_world: Vector3 = Vector3.ZERO
var versus: bool = false          ## the "ghost" read-outs describe a live rival car instead
var rival_done: bool = false      ## the rival has taken the flag
var rally_left_s: float = NAN     ## endless rally: seconds on the clock; NAN in every other mode
var rally_distance_m: float = 0.0
var net_status := ""
var rally_split := ""
var rally_notice := ""
var rally_target_m: int = -1
var drift_left_s: float = NAN     ## drift attack: seconds left; NAN in every other mode
var drift_goal: int = 0           ## drift attack: points for the next medal
var lap_text: String = ""         ## circuits: "LAP 2 / 3"
var _route_pts: PackedVector2Array = PackedVector2Array()   ## rally minimap: the road around the car, heading up
var chase_lead: bool = false      ## lead battle: the player is the one being hunted
var chase_gap_m: float = NAN      ## chase battle: metres to the rival (+ = it is in front); NAN otherwise

var _font: Font
var _speed_kmh: float = 0.0
const GEAR_NORMAL := Color("ffc14f")
const GEAR_WARNING := Color("ff6047")
const GEAR_SHIFT := Color("e4f5ff")
const SHIFT_FRACTION := GearDisplay.SHIFT_RPM / GearDisplay.REDLINE_RPM
var _rpm := GearDisplay.IDLE_RPM
var _rpm_scale := GearDisplay.MAX_RPM
var _gear_color := GEAR_NORMAL
var _live_gearbox := false
var _results_at_ms: int = 0
var _prime_drive := false
var _prime_finish := false
var _prime_contest := false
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
var _driven := PackedVector2Array()
var guide: CourseGuide
var map_progress := 0.0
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
	_place(pause_panel.get_child(0), Control.PRESET_CENTER, Rect2(-330, -214, 278, 82))
	fade_button.text = TouchControls.visibility_label(TouchControls.saved_fade())
	fade_button.add_theme_font_size_override("font_size", 21)
	pause_panel.add_child(fade_button)
	_place(fade_button, Control.PRESET_CENTER, Rect2(-38, -214, 368, 82))
	resume_button = Button.new()
	resume_button.text = Loc.t("RESUME")
	resume_button.add_theme_font_size_override("font_size", 40)
	pause_panel.add_child(resume_button)
	_place(resume_button, Control.PRESET_CENTER, Rect2(-160, -116, 320, 96))
	practice_switch.add_theme_font_size_override("font_size", 24)
	practice_switch.hide()
	pause_panel.add_child(practice_switch)
	_place(practice_switch, Control.PRESET_CENTER, Rect2(10, -116, 320, 96))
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
	invite_button.text = Loc.t("INVITE")
	for b: Button in [corner_action, retry_save, invite_button]:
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
	practice_switch.add_theme_color_override("font_color", UiStyle.AMBER)
	get_viewport().size_changed.connect(queue_redraw)


## Only reserve the second slot after a real corner. Switches out of
## an active run require a distinct confirmation. Resume stays primary.
func offer_switch(bend: SectorPractice, practising: bool, confirming := false) -> void:
	var show_offer := practising or bend != null
	practice_switch.visible = show_offer
	_place(resume_button, Control.PRESET_CENTER, Rect2(-330 if show_offer else -160, -116, 320, 96))
	if not show_offer:
		return
	if confirming:
		var prompt := Loc.t("LEAVE PRACTICE?" if practising else "LEAVE THIS RUN?")
		var action := Loc.t("RETURN TO GRID" if practising else "TAP AGAIN TO PRACTISE")
		practice_switch.text = prompt + "\n" + action
	elif practising:
		practice_switch.text = Loc.t("FULL RACE")
	else:
		practice_switch.text = Loc.t("PRACTISE  %s") % bend.label()


func offer_practice(sector: SectorPractice, bend: SectorPractice) -> void:
	result_action.text = Loc.t("PRACTISE SECTOR %d") % sector.sector
	if sector.loss_ms > 0:
		result_action.text += "\n" + Loc.t("LOST %.2f s") % (sector.loss_ms / 1000.0)
	result_action.show()
	if bend != null:
		_place(result_action, Control.PRESET_CENTER, Rect2(-306, 235, 299, 75))
		corner_action.text = Loc.t("PRACTISE  %s") % bend.label()
		var reason := Loc.t("CONTACT" if bend.contact else "LONGEST TURN")
		if bend.loss_ms > 0:
			reason = Loc.t("LOST %.2f s") % (bend.loss_ms / 1000.0)
		corner_action.text += "\nS%d  ·  %s" % [bend.sector, reason]
		corner_action.show()


func offer_invite() -> void:
	_place(invite_button, Control.PRESET_CENTER, Rect2(221, 235, 155, 80))
	if corner_action.visible:
		_place(result_action, Control.PRESET_CENTER, Rect2(-376, 235, 279, 80))
		_place(corner_action, Control.PRESET_CENTER, Rect2(-84, 235, 292, 80))
	else:
		_place(result_action, Control.PRESET_CENTER, Rect2(-376, 235, 585, 80))
	invite_button.add_theme_color_override("font_color", Color("72f0da"))
	invite_button.show()


func _set_results(v: Dictionary) -> void:
	results = v
	_results_at_ms = Time.get_ticks_msec()
	if results_panel != null:
		results_panel.visible = not v.is_empty()
		result_action.hide()
		corner_action.hide()
		invite_button.hide()
		retry_save.hide()
		_place(corner_action, Control.PRESET_CENTER, Rect2(7, 235, 299, 75))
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
	var span := maxf(1.0, maxf(mx.x - mn.x, mx.y - mn.y))
	_map_aspect = (mx.x - mn.x) / maxf(mx.y - mn.y, 1.0)
	mn = (mn + mx - Vector2.ONE * span) * 0.5
	_map_pts.clear()
	_map_px.clear()
	for i in range(0, path.count(), 3):
		var p := path.positions[i]
		_map_pts.append((Vector2(p.x, p.z) - mn) / span)
	if (path.count() - 1) % 3 != 0:
		var finish := path.positions[-1]
		_map_pts.append((Vector2(finish.x, finish.z) - mn) / span)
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


func _update_tachometer(t: CarTelemetry, state: CarState, spec: CarSpec) -> void:
	var gears := spec.transmission.size() if state != null and spec != null else 0
	if gears == 0:
		# Start the classic filter at idle when leaving a high-revving car.
		if _live_gearbox:
			_rpm = GearDisplay.IDLE_RPM
		_live_gearbox = false
		_rpm_scale = GearDisplay.MAX_RPM
		var reverse := t.forward_speed_mps < -0.5
		_rpm = lerpf(_rpm, maxf(GearDisplay.rpm_for(t.speed_kmh, reverse), free_rev_rpm), 0.25)
		_gear_text = "R" if reverse else str(GearDisplay.gear_for(t.speed_kmh))
		_gear_color = GEAR_WARNING if _rpm >= GearDisplay.SHIFT_RPM else GEAR_NORMAL
		return
	# Read the crank and its gear together, even when sliding or skipping gears.
	_live_gearbox = true
	_rpm_scale = spec.redline_rpm
	_rpm = maxf(spec.idle_rpm, state.rpm)
	if countdown > 0:
		_rpm = maxf(_rpm, free_rev_rpm)
	_gear_text = "R" if state.gear < 0 else str(state.gear)
	_gear_color = GEAR_NORMAL
	if state.gear > 0 and gears > 1:
		if state.shift_left > 0.0:
			_gear_color = GEAR_SHIFT
		elif state.gear < gears and _rpm >= _rpm_scale * SHIFT_FRACTION:
			_gear_color = GEAR_WARNING


func _rev_lights() -> int:
	return ceili(clampf(_rpm / _rpm_scale, 0.0, 1.0) * 15.0)


func show_state(t: CarTelemetry, perf: Dictionary, _touch_dbg: String, run_time: float, finished: bool,
		progress: float, build_text: String, state: CarState = null, spec: CarSpec = null) -> void:
	_speed_kmh = t.speed_kmh
	_update_tachometer(t, state, spec)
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
	if _prime_drive:
		_prime_drive = false
		_prime_drive_glyphs()
		if MountainSeries.current != null:
			_prime_series_glyphs(MountainSeries.current)
	if _prime_finish:
		_prime_finish = false
		_prime_result_glyphs()
	if camera_panel.visible:
		return
	var vp := size
	# The race HUD uses simulation time and the score at the start of this heat.
	# At the flag show only the official wall-clock result and updated score.
	if results.has("online"):
		if banner_showing():
			_draw_finish_banner(vp)
		else:
			_draw_results(vp)
		return
	if touch_layout:
		_draw_timer(Vector2(safe_left + 22, 14), 0.8)
		_draw_navigation(Rect2(safe_left + 22, 124, 140, 140))
		var k := 0.83 if vp.x - safe_left - safe_right < 1110.0 else 1.0
		_draw_cluster(Vector2(vp.x - safe_right - 226 - 222 * k, 14), k)
	else:
		_draw_timer(Vector2(26, 18), 1.0)
		_draw_navigation(Rect2(26, vp.y - 236, 200, 200))
		_draw_cluster(Vector2(vp.x - 320, vp.y - 186), 1.30)
	if results.is_empty():
		if not pause_panel.visible and countdown == 0:
			_draw_nearby(vp)
		if flow != null and flow.age < CornerFlow.SHOW_S and ControlPrefs.corner_feedback and not pause_panel.visible and not go_flash and countdown == 0:
			_draw_corner_exit(vp)
		if not corner_cue.is_empty() and not pause_panel.visible and not go_flash and countdown == 0 and (drift == null or not drift.active()):
			var message := not net_status.is_empty() or not traffic_notice.is_empty() or (traffic != null and traffic.target > 0 and _time_s < 3.7)
			message = message or not is_nan(rally_left_s) or not is_nan(drift_left_s) or (not is_nan(ghost_gap_s) and not _timer_gap_visible())
			_draw_cue(cue_rect(vp, touch_layout, safe_left, safe_right, message))
		else:
			# A scoring chain uses its own 300 px meter, independent of advice.
			var narrow := touch_layout and vp.x - safe_left - safe_right < 1110.0
			var centre_x := maxf(vp.x * 0.5, safe_left + 424.0) if touch_layout else maxf(vp.x * 0.5, 488.0)
			_draw_drift(Vector2(centre_x, 231.0 if narrow else 100.0))
		if not net_status.is_empty():
			_race_readout(net_status, Vector2(vp.x * 0.5, 44.0 if not touch_layout else readout_baseline(vp, safe_left, safe_right)), 25, UiStyle.AMBER)
		elif not traffic_notice.is_empty() and not pause_panel.visible and countdown == 0:
			var y := readout_baseline(vp, safe_left, safe_right) if touch_layout else 44.0
			var at := Vector2(vp.x * 0.5, y)
			if traffic_contact or traffic == null:
				draw_rect(Rect2(at - Vector2(102, 29), Vector2(204, 42)), Color("10151deb"))
				_panel_line(traffic_notice, at - Vector2(96, 0), 192, Color("ff9474"), 26, HORIZONTAL_ALIGNMENT_CENTER)
			else:
				_draw_pass(_pass_origin(vp, y))
		elif traffic != null and traffic.target > 0 and countdown == 0 and not go_flash and not pause_panel.visible and _time_s < 3.7:
			var at := _pass_origin(vp, readout_baseline(vp, safe_left, safe_right) if touch_layout else 34.0)
			var defending := traffic.target == traffic.personal.x
			var goal := Loc.t("MATCH %d CLEAN PASSES" if defending else "PASS %d WITHOUT CONTACT") % traffic.target
			_plate(Rect2(at - Vector2(167, 29), Vector2(334, 43)), Color("0c1623ed"), false)
			_panel_line(goal, at - Vector2(156, 0), 312, Color("80f5d6"), 24, HORIZONTAL_ALIGNMENT_CENTER)
		elif (not is_nan(rally_left_s) or not is_nan(drift_left_s)) and countdown == 0:
			var low := rally_left_s < RallyRules.LOW_S
			var rtxt := Loc.t("TIME  %.1f     %.2f km") % [rally_left_s, rally_distance_m / 1000.0]
			if is_nan(rally_left_s):
				low = drift_left_s < DriftRules.LOW_S
				rtxt = Loc.t("%d / %d     TIME  %.1f") % [(drift.total + int(drift.chain)) if drift != null else 0, drift_goal, drift_left_s]
			var rfs := (34 if low else 28) if not touch_layout else (26 if low else 22)
			# On a narrow canvas the centred line would run into the timer plate: keep it to the plate's right.
			var plate_right := (safe_left + 22.0 + 240.0) if touch_layout else 326.0
			var rcx := maxf(vp.x * 0.5, plate_right + 14.0 + _font.get_string_size(rtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, rfs).x * 0.5)
			_race_readout(rtxt, Vector2(rcx, 44.0 if not touch_layout else readout_baseline(vp, safe_left, safe_right)), rfs, Color(1.0, 0.35, 0.3) if low else Color(1.0, 0.92, 0.3))
		elif not is_nan(ghost_gap_s) and countdown == 0 and not go_flash and not _timer_gap_visible():
			var ahead := ghost_gap_s >= 0.0
			var gtext := _ghost_text()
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
			_race_readout(gtext, Vector2(vp.x * 0.5, 44.0 if not touch_layout else readout_baseline(vp, safe_left, safe_right)),
				28 if not touch_layout else 22, Color(0.4, 1.0, 0.5) if ahead else Color(1.0, 0.5, 0.42))
	if not pause_panel.visible and (countdown > 0 or go_flash):
		_draw_start(vp)
	if live_sector > 0 and results.is_empty():
		if not pause_panel.visible:
			_draw_live_sector(Vector2(safe_left + 22, 274) if touch_layout else Vector2(26, 170))
	elif split_text != "" and split_text != net_status and results.is_empty() and not pause_panel.visible:
		var w := minf(540.0, vp.x - safe_left - safe_right - (495.0 if touch_layout else 0.0))
		var narrow_info := touch_layout and vp.x - safe_left - safe_right < 1110.0
		var at := Vector2(vp.x * .5, 151.0)
		if narrow_info:
			# The clock shelf below the map is otherwise unused here.
			at = Vector2(safe_left + 141, 306)
			w = 234.0
		elif touch_layout:
			at.x = clampf(at.x, safe_left + 274.0 + w * .5, vp.x - safe_right - 209.0 - w * .5)
		_centred(split_text, at, _fit(split_text, w, 28, 16), Color(1.0, 0.92, 0.3))
		if split_delta_ms != NO_DELTA:
			_centred(SaveService.format_delta(split_delta_ms), at + Vector2(0, 27.0), 24,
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
static func readout_baseline(vp: Vector2, left: float, right: float) -> float:
	if vp.x - left - right < 843.0:
		return 211.0
	return 151.0 if vp.x - left - right < 1110.0 else 34.0


## How-to-drive card shown under the countdown until the player has finished a run once.
func _draw_help(vp: Vector2) -> void:
	var lines: Array = help_lines(touch_layout, left_pedals)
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
	return Rect2(300.0, 12.0, maxf(280.0, vp.x - 300.0 - (421.0 if vp.x < 1110.0 else 462.0)), h - 12.0)


## Source strings of the how-to-drive card for touch or keyboard players.
static func help_lines(touch: bool, left: bool = false) -> Array:
	if touch:
		return ["Right thumb: steer   -   Left thumb: gas / brake" if left else "Left thumb: steer   -   Right thumb: gas / brake", "Tap DRIFT in a corner to slide the tail", "Top right: reset to the road, pause"]
	return ["Arrows / WASD: steer, gas, brake", "Space: drift   -   R: reset to the road", "C: camera view   -   Esc: pause"]


## Size the advice from the real slot between the clock and the rev counter.
## A tablet gets a shorter label, never a banner over the vanishing point.
static func cue_rect(vp: Vector2, touch: bool, left: float, right: float, message := false) -> Rect2:
	var room := vp.x - left - right
	var first := left + (274.0 if touch else 338.0)
	var last := vp.x - right - ((421.0 if room < 1110.0 else 459.0) if touch else 0.0)
	var y := 64.0 if message and (not touch or room >= 1110.0) else 14.0
	if touch and last - first < 148.0:
		# Only with exceptionally large simultaneous left and right cutouts.
		last = vp.x - right - 214.0
		y = 120.0
	var width := minf(316.0, last - first)
	var x := clampf((vp.x - width) * .5, first, last - width)
	return Rect2(floorf(x), y, width, 58)


func _pass_origin(vp: Vector2, y: float) -> Vector2:
	var x := vp.x * 0.5
	if touch_layout and y < 100.0:
		x = clampf(x, safe_left + 450.0, vp.x - safe_right - 635.0)
	return Vector2(x, y)


## The little pair of cars shows the side of the completed pass, not an
## instruction to steer. Leave the whole road, split clock and brake cue free.
func _draw_pass(at: Vector2) -> void:
	var tight := close_chain > 0
	var elapsed := (CLOSE_NOTICE_S if tight else 1.6) - close_time_left
	var enter := smoothstep(0.0, 0.33, elapsed)
	var alpha := smoothstep(0.0, 0.20, close_time_left)
	var ink := Color("ffbf54" if tight else "67efc8", alpha)
	var dark := Color("0b1723", alpha * 0.96)
	draw_set_transform(at, 0.0)
	_plate(Rect2(-166, -29, 332, 43), dark, false)
	draw_rect(Rect2(-166, 11, 261 * enter, 3), ink)
	var side := pass_side
	if side != 0:
		for lane in [-1, 1]:
			var mine: bool = lane != side
			var centre := Vector2(-136 + lane * 9, -8 + (8 - 16 * enter) * (1 if mine else -1))
			var paint := ink if mine else Color("b2c2d0", alpha)
			draw_rect(Rect2(centre - Vector2(6, 11), Vector2(12, 22)), paint)
			draw_rect(Rect2(centre - Vector2(5, 6), Vector2(10, 5)), dark)
			draw_rect(Rect2(centre + Vector2(-5, 5), Vector2(10, 3)), dark)
	_plate(Rect2(99, -29, 67, 43), ink, false)
	_panel_line(Loc.t("CLOSE PASS" if tight else "CLEAN PASS"), Vector2(-109, 0), 118, Color(1,1,1,alpha), 24)
	var tally := "%.2f m" % close_gap_m if tight else "#%d" % traffic.overtakes
	_panel_line(tally, Vector2(10, 0), 80, ink, 22, HORIZONTAL_ALIGNMENT_RIGHT)
	_panel_line("x%d" % (close_chain if tight else pass_streak), Vector2(102, 2), 60, Color("101921", alpha), 28, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)


## Banked progress survives a mistake. The number always shows the live streak.
func _draw_pass_meter() -> void:
	var earned := traffic.clean_best >= traffic.target
	var ink := Color("67efc8" if traffic.clean_chain >= traffic.target else "d4e2ef")
	var value := "x%d" % traffic.clean_chain if earned else "%d/%d" % [traffic.clean_chain, traffic.target]
	var fresh := earned and pass_goal_left > 0.0
	if fresh:
		_plate(Rect2(93, 1, 197, 33), ink, false)
		ink = Color("091b20")
	_panel_line(Loc.t("GOAL" if fresh else "CLEAN") + "  " + value, Vector2(92, 27), 153, ink, 24, HORIZONTAL_ALIGNMENT_RIGHT)
	# A check means the goal is banked. The separate number is always live.
	if earned:
		var green := Color("091b20" if fresh else "67efc8")
		draw_line(Vector2(256, 18), Vector2(264, 26), green, 5.0)
		draw_line(Vector2(262, 26), Vector2(280, 8), green, 5.0)
	else:
		draw_rect(Rect2(256, 8, 25, 20), Color("46505d"))
		draw_rect(Rect2(261, 12, 15, 12), Color("111b25"))


func _draw_cue(plate: Rect2) -> void:
	var left := bool(corner_cue.left)
	var turn := Loc.t("LEFT" if left else "RIGHT")
	if corner_cue.tight:
		turn = Loc.t("TIGHT LEFT" if left else "TIGHT RIGHT")
	var urgent := bool(corner_cue.lift)
	var ink := UiStyle.AMBER if urgent else Color.WHITE
	var detail := Loc.t("%d m") % int(corner_cue.metres)
	if urgent:
		detail = Loc.t("LIFT") + "   " + detail
	var at := plate.position
	var width := plate.size.x
	var short := width < 242.0
	var icon := 38.0 if short else 46.0
	draw_rect(plate, Color("0b1626dd"))
	draw_rect(Rect2(at, Vector2(icon, plate.size.y)), UiStyle.AMBER if urgent else Color("243950"))
	var arrow := at + Vector2(icon * .5, 29)
	var dx := -1.0 if left else 1.0
	var arrow_ink := UiStyle.INK if urgent else Color.WHITE
	# A tight turn has a square elbow. The sweeping bend is diagonal.
	var corner := Vector2(-9 * dx, -8) if corner_cue.tight else Vector2(-9 * dx, 4)
	draw_polyline(PackedVector2Array([arrow + Vector2(-9*dx, 14), arrow + corner, arrow + Vector2(4*dx, -8), arrow + Vector2(10*dx, -8)]), arrow_ink, 4, true)
	draw_colored_polygon(PackedVector2Array([arrow + Vector2(16*dx,-8), arrow + Vector2(4*dx,-17), arrow + Vector2(4*dx,1)]), arrow_ink)
	var speed := "%d km/h" % int(corner_cue.target)
	if short:
		_panel_line(speed, at + Vector2(icon + 3, 25), width - icon - 6, ink, 24, HORIZONTAL_ALIGNMENT_CENTER)
		_panel_line(detail.replace("   ", " "), at + Vector2(icon + 3, 50), width - icon - 6, Color.WHITE, 22, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var divider := width - (122.0 if width >= 290 else 105.0)
	_panel_line(turn, at + Vector2(55, 25), divider - 60, Color.WHITE, 24)
	_panel_line(detail, at + Vector2(55, 50), divider - 60, ink, 22)
	draw_rect(Rect2(at + Vector2(divider, 8), Vector2(1, 42)), Color("536274"))
	_panel_line(Loc.t("ENTRY"), at + Vector2(divider + 3, 23), width - divider - 6, Color("ccdae7"), 22, HORIZONTAL_ALIGNMENT_CENTER)
	_panel_line(speed, at + Vector2(divider + 3, 50), width - divider - 6, ink, 26, HORIZONTAL_ALIGNMENT_CENTER)


## The phone map covers the rows below the clock. Keep the banked total and lap
## in the remaining width of the timer column, leaving sector notifications free.
func _draw_map_stats(at: Vector2) -> void:
	if not results.is_empty():
		return
	if not lap_text.is_empty():
		draw_rect(Rect2(at, Vector2(100, 46)), Color("10151deb"))
		_panel_line(lap_text, at + Vector2(4, 31), 92, Color.WHITE, 22, HORIZONTAL_ALIGNMENT_CENTER)
		at.y += 52
	if drift != null and drift.total > 0:
		draw_rect(Rect2(at, Vector2(100, 70)), Color("10151deb"))
		_panel_line(Loc.t("DRIFT"), at + Vector2(4, 27), 92, UiStyle.AMBER, 22, HORIZONTAL_ALIGNMENT_CENTER)
		_panel_line(str(drift.total), at + Vector2(4, 57), 92, Color.WHITE, 26, HORIZONTAL_ALIGNMENT_CENTER)


## The point faces the other car and moves aft as the car drops back.
## The chevron gets a second edge only when the two bodies are very close.
func _draw_nearby(vp: Vector2) -> void:
	if nearby.closing_s > 0.0:
		_draw_closing(vp)
	for side in range(-1, 2):
		var relative := nearby.at(side)
		if relative == Vector2.ZERO:
			continue
		var distance := relative.length()
		var close := 1.0 - smoothstep(3.7, 7.5, distance)
		var alpha := 1.0 - smoothstep(9.0, 13.0, distance)
		var tint := Color("ffd47b").lerp(Color("ff6e42"), close)
		tint.a = alpha
		var anchor := Vector2(vp.x * 0.5, vp.y * 0.885)
		if side != 0:
			var lateral := maxf(smoothstep(0.85, 2.15, absf(relative.x)), 1.0 - smoothstep(2.5, 5.0, relative.y))
			anchor.x += side * minf(vp.x * 0.154, 244.0) * lateral
			var side_y := vp.y * (0.55 + clampf(relative.y / 12.0, -0.23, 1.0) * 0.185)
			anchor.y = lerpf(anchor.y, side_y, smoothstep(0.45, 1.0, lateral))
		var dir := relative.normalized()
		var edge := dir.orthogonal() * 16.0
		var tip := anchor + dir * 14
		var back := anchor - dir * 9
		var points := PackedVector2Array([back + edge, tip, back - edge])
		draw_polyline(points, Color(0.01, 0.03, 0.08, alpha * 0.88), 14, true)
		draw_polyline(points, tint, 7, true)
		if close > 0.1:
			var tail := back - dir * 10
			draw_polyline(PackedVector2Array([tail + edge, anchor, tail - edge]), Color(1, 0.94, 0.75, close * alpha), 4, true)


## Two short corners frame the actual car, from the chase or hood camera.
## Leave its brake lamps, the lane markings and the player's car unobstructed.
func _draw_closing(vp: Vector2) -> void:
	var centre := nearby.closing_at
	var radius := maxf(nearby.half_span, 14.0) + 8.0
	if centre.y < vp.y * 0.25 or centre.y > vp.y * 0.76 or absf(centre.x - vp.x * 0.5) + radius > vp.x * 0.38:
		return
	var urgency := 1.0 - smoothstep(0.63, 1.37, nearby.closing_s)
	var alpha := smoothstep(0.05, 0.24, nearby.closing_s) * (1.0 - smoothstep(1.48, Proximity.WATCH_S, nearby.closing_s))
	var ink := Color("ffdb78").lerp(Color("ff5936"), urgency)
	ink.a = alpha
	var length := clampf(radius * 0.53, 14.0, 24.0)
	for side: float in [-1.0, 1.0]:
		var foot := centre + Vector2(side * radius, length * 0.55)
		var corner := PackedVector2Array([foot + Vector2(0, -length), foot - Vector2(0, 3), foot - Vector2(side * 3, 0), foot - Vector2(side * length * 0.66, 0)])
		draw_polyline(corner, Color(0.02, 0.015, 0.01, alpha * 0.85), 8.0, true)
		draw_polyline(corner, ink, 4.5, true)


## The outside of the instrument cluster is free of brake advice and the road.
## A moving point traces the turn just completed, then the ribbon recedes.
func _draw_corner_exit(vp: Vector2) -> void:
	var compact := touch_layout and vp.x - safe_left - safe_right < 1110.0
	var enter := smoothstep(0.0, 0.15, flow.age)
	var leave := smoothstep(CornerFlow.SHOW_S - 0.31, CornerFlow.SHOW_S, flow.age)
	var alpha := enter * (1.0 - leave)
	var accent := Color("ffbe50") if flow.drift or flow.chain % 3 == 0 else Color("52efce")
	accent.a = alpha
	var unit := 0.82 if compact else 1.0
	var span := 214.0 if compact else 314.0
	var at := Vector2(vp.x - safe_right - span * unit - 25.0 + 48.0 * (1.0 - alpha), 121.0 if compact else (148.0 if touch_layout else 36.0))
	draw_set_transform(at, 0.0, Vector2.ONE * unit)
	var ink := Color(0.019, 0.049, 0.09, 0.92 * alpha)
	var white := Color(1, 1, 1, alpha)
	_plate(Rect2(0, 0, span, 82), ink, false)
	_plate(Rect2(0, 0, 6, 82), accent, false)
	_plate(Rect2(-11, 78, span * smoothstep(0.0, 0.26, flow.age), 4), accent, false)
	var base := 13.0 if compact else 82.0
	if not compact:
		var path := PackedVector2Array()
		var side := -1.0 if flow.left else 1.0
		for i in 19:
			var u := i / 18.0
			var dx := sin((u - 0.25) * TAU) if flow.linked else 2.0 * smoothstep(0.23, 0.95, u) - 1.0
			path.append(Vector2(40.0 + side * 15.0 * dx, 63.0 - u * 46.0))
		draw_polyline(path, Color(0.7, 0.87, 0.96, alpha * 0.32), 8, true)
		var count := 2 + roundi(smoothstep(0.05, 0.45, flow.age) * (path.size() - 2))
		draw_polyline(path.slice(0, count), accent, 5, true)
		draw_circle(path[count - 1], 7.0, Color(accent, alpha * 0.34))
		draw_circle(path[count - 1], 4.0, white)
	var title := "DRIFT EXIT" if flow.drift else ("LINKED EXIT" if flow.linked else "CLEAN EXIT")
	_panel_line(Loc.t(title), Vector2(base, 33), span - base - 75, white, 27)
	_panel_line("%d km/h" % flow.kmh, Vector2(base - 4, 64), 131, accent, 24)
	if flow.chain > 1:
		_panel_line("x%d" % flow.chain, Vector2(span - 80, 52), 66, accent, 36, HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		for i in 3:
			_plate(Rect2(span - 55 + i * 12, 25, 7, 30), Color(accent, alpha * (0.3 + 0.35 * i)), false)
	draw_set_transform(Vector2.ZERO)


func _draw_drift(c: Vector2) -> void:
	if drift == null:
		if _drift:
			_centred(Loc.t("DRIFT"), c, 40, Color(1.0, 0.8, 0.15))
		return
	if drift.active():
		var m := drift.multiplier()
		var col := Color(1.0, 0.8, 0.15).lerp(Color(1.0, 0.35, 0.1), (m - 1.0) / (DriftScore.MAX_MULT - 1.0))
		var at := c - Vector2(150, 42)
		draw_rect(Rect2(at, Vector2(300, 60)), Color("10151df2"))
		_panel_line(Loc.t("DRIFT  %d") % int(drift.chain), at + Vector2(14, 38), 190, Color.WHITE, 26)
		_panel_line("x%.1f" % m, at + Vector2(206, 38), 80, col, 26, HORIZONTAL_ALIGNMENT_RIGHT)
		var progress := 1.0 if m >= DriftScore.MAX_MULT else fmod(drift.chain_time, DriftScore.MULT_STEP_S) / DriftScore.MULT_STEP_S
		draw_rect(Rect2(at + Vector2(0, 54), Vector2(300, 6)), Color("39414a"))
		draw_rect(Rect2(at + Vector2(0, 54), Vector2(300 * progress, 6)), col)
		if drift.close:
			_race_readout(Loc.t("CLOSE!  x1.6"), c + Vector2(0, 50), 24, Color(1.0, 0.45, 0.3))
		return
	if _boost:
		_centred(Loc.t("BOOST!"), c + Vector2(0, 40), 30, Color(0.35, 0.85, 1.0))
	if drift.banked_age < 1.6:
		var a := clampf(1.6 - drift.banked_age, 0.0, 1.0)
		_centred("+%d" % drift.last_banked, c - Vector2(0, drift.banked_age * 14.0), 40, Color(0.4, 1.0, 0.5, a))
	elif drift.lost_age < 1.0:
		_centred(Loc.t("CHAIN LOST"), c, 30, Color(1.0, 0.4, 0.35, 1.0 - drift.lost_age))
	elif _drift:
		_centred(Loc.t("DRIFT"), c, 40, Color(1.0, 0.8, 0.15))


func _centred(s: String, centre_baseline: Vector2, fs: int, col: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(s, centre_baseline - Vector2(w * 0.5, 0), fs, col)


static func split_gap(gate: int, diff_ms: int) -> String:
	var gap := Loc.t("TIED") if diff_ms == 0 else Loc.t("%.3f s ahead" if diff_ms < 0 else "%.3f s behind") % (absi(diff_ms) / 1000.0)
	return "CP %d   %s" % [gate, gap]


static func rally_gap_text(distance_m: int, target_m: int) -> String:
	var gap := distance_m - target_m
	if gap == 0:
		return Loc.t("TIED")
	return Loc.t("AHEAD BY %d m" if gap > 0 else "%d m TO TIE") % absi(gap)


## Draw once under the opaque loading overlay. No live state or controls are changed.
func prime_race_text(include_finish: bool, contest := false) -> void:
	_prime_drive = true
	_prime_finish = include_finish
	_prime_contest = contest
	queue_redraw()


func _prime_drive_glyphs() -> void:
	var digits := "0123456789"
	var at := Vector2(4, 90)
	if guide != null:
		var places := "".join(guide.labels) + Loc.t("Finish line")
		for fs in [22, 26] if Loc.lang != "en" else [20, 22]:
			draw_string(_font, at, places, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		draw_string(_font, at, digits + " m", HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		draw_string(_font, at, next_button.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	# The glyph cache includes subpixel placement. Prime the very same centred
	# digit as the dial, otherwise each first upshift uploads the entire atlas.
	for gear: String in ["1", "2", "3", "4", "5", "6", "7", "8", "R"]:
		_draw_gear(gear)
	draw_string(_font, at, digits + " km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	if _prime_contest and GameConfig.traffic:
		draw_string(_font, at, Loc.t("CLEAN") + Loc.t("GOAL") + " x/" + digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		draw_string(_font, at, Loc.t("PASS %d WITHOUT CONTACT") + Loc.t("MATCH %d CLEAN PASSES"), HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
		draw_string(_font, at, digits + ". m#", HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
		for label: String in ["CLOSE PASS", "CLEAN PASS"]:
			_panel_line(Loc.t(label), at, 118, Color.WHITE, 24)
		for chain in range(1, 10):
			_panel_line("x%d" % chain, at, 60, Color.WHITE, 28, HORIZONTAL_ALIGNMENT_CENTER)
	# Outlines use a separate atlas. Match the touch dial, clock, drift and ghost read-outs.
	if touch_layout:
		draw_string(_font, at, digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 70)
		draw_string(_font, at, digits + "'\"", HORIZONTAL_ALIGNMENT_LEFT, -1, 53)
		_text(digits + "+-." + Loc.t("PACE") + Loc.t("BEST"), at, 22, Color.WHITE)
	draw_string(_font, at, digits + "+-." + Loc.t("PACE") + Loc.t("BEST"), HORIZONTAL_ALIGNMENT_LEFT, -1, 25)
	# Prime the stand-alone banked score, including its outline. Joining it to the
	# English label re-uploads both glyph atlases on the first drift.
	_text("+" + digits, at, 40, Color.WHITE)
	_text(Loc.t("DRIFT"), at, 40, Color.WHITE)
	_text(Loc.t("CLOSE!  x1.6"), at, 24, Color.WHITE)
	_text(Loc.t("BOOST!") + Loc.t("CHAIN LOST"), at, 30, Color.WHITE)
	draw_string(_font, at, Loc.t("CLEAN EXIT") + Loc.t("DRIFT EXIT") + Loc.t("LINKED EXIT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 27)
	draw_string(_font, at, digits + "x", HORIZONTAL_ALIGNMENT_LEFT, -1, 36)
	for turn: String in ["LEFT", "RIGHT", "TIGHT LEFT", "TIGHT RIGHT"]:
		_panel_line(Loc.t(turn), at, 161, Color.WHITE, 26)
	draw_string(_font, at, digits + Loc.t("LIFT") + Loc.t("%d m") + Loc.t("ENTRY") + Loc.t("DRIFT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 22)
	draw_string(_font, at, digits + "x. km/h" + Loc.t("DRIFT"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26)


func _prime_series_glyphs(event: MountainSeries) -> void:
	var at := Vector2(4, 90)
	var digits := "0123456789'\".+- /"
	var labels := Loc.t(event.schedule.name) + MountainSeries.description(event.rule)
	var status := Loc.t("ROUND PASSED") + Loc.t("TRY AGAIN")
	var next := retry_button.text + next_button.text + results_menu_button.text
	draw_string(_font, at, labels + digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 24)
	draw_string(_font, at, digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 60)
	draw_string(_font, at, status, HORIZONTAL_ALIGNMENT_LEFT, -1, 48)
	draw_string(_font, at, Loc.t("STAGE BEST") + digits + next, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	if event.index == MountainSeries.ROUNDS - 1:
		draw_string(_font, at, Loc.t(event.schedule.badge), HORIZONTAL_ALIGNMENT_LEFT, -1, 43)
		draw_string(_font, at, Loc.t("STAGE BEST") + Loc.t("SET COMPLETE") + digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 21)
		draw_string(_font, at, Loc.t("THIS RUN") + digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 25)
		for race: Dictionary in event.schedule.rounds:
			labels += Loc.t(TrackCatalog.get_def(race.track).name)
		draw_string(_font, at, labels + Loc.t("BADGE UNLOCKED") + Loc.t("BADGE"), HORIZONTAL_ALIGNMENT_LEFT, -1, 23)


func _prime_result_glyphs() -> void:
	var digits := "0123456789'\".+- /"
	# The font caches different glyphs according to position. Rotate digits
	# through the right-aligned clock columns, with separators in place.
	for time: String in ["0'12\"345", "6'78\"901", "2'34\"567", "8'90\"123", "4'56\"789"]:
		_panel_line(time, Vector2(87, 308), 151, Color.WHITE, 26, HORIZONTAL_ALIGNMENT_RIGHT)
	var labels := title_text + Loc.t("SECTOR TIMES") + Loc.t("VS BEST") + Loc.t("PREVIOUS BEST")
	labels += Loc.t("BEST  ") + Loc.t("practice start - not recorded") + Loc.t("NEW!")
	labels += Loc.t("vs pace car  %s%.3f s") + Loc.t("%s target  %s") + Loc.t("RESET +%.1f s")
	labels += Loc.t("DRIFT  %d pts   (%s)") + Loc.t("best %d") + Loc.t("NEW BEST")
	labels += Loc.t("TARGET   %s") + Loc.t("NO COMPARISON") + Loc.t("PREVIOUS   x%d") + Loc.t("LINK RECORD")
	if friend_lap != null:
		labels += Loc.t("FRIEND  %s") + Loc.t("VS FRIEND")
		draw_string(_font, Vector2(4, 90), digits + Loc.t("AHEAD  %.3f s") + Loc.t("BEHIND  %.3f s") + Loc.t("TIED"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	labels += Loc.t("NEXT   x%d") + Loc.t("FULL CHAIN") + Loc.t("LINK BEST   x%d") + Loc.t("FIRST RUN")
	if _prime_contest:
		# Reuse the 26 px, non-outlined clock digits on both timed gates.
		draw_string(_font, Vector2(4, 90), "CP12" + Loc.t("OVERTAKE  %d") + Loc.t("CONTACT!"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		if GameConfig.traffic:
			for text: String in ["FIRST PB", "PB +%d", "TIED PB", "BEST x%d", "NEXT  %d CLEAN", "DEFEND  x%d",
					"Close %d    best x%d", "Close %d    NEW x%d    WAS x%d", "Close %d    x%d    PB x%d"]:
				labels += Loc.t(text)
			draw_string(_font, Vector2(4, 90), Loc.t("CLEAN x%d") + Loc.t("Passed %d    Hits %d"), HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
		labels += title_text + Loc.t("battle over - not recorded")
		for text: String in ["on its tail %.1f s", "under pressure %.1f s", "overtakes %d / %d     contacts %d"]:
			labels += Loc.t(text)
		var report := digits + title_text + Loc.t("YOU WIN") + Loc.t("YOU LOSE") + Loc.t("DRAW")
		for text: String in ["beat %s by %.2f s", "%s was %.2f s ahead", "Waiting for %s to finish...", "First across the line: %s is still racing",
				"Same time as %s to the millisecond", "%s got away", "overtakes %d / %d     contacts %d"]:
			report += Loc.t(text)
		draw_string(_font, Vector2(4, 90), report, HORIZONTAL_ALIGNMENT_LEFT, -1, 26)
	for rank: String in ["GOLD", "SILVER", "BRONZE"]:
		labels += Loc.t(rank)
	for fs: int in [22, 23, 24, 26, 60]:
		var chars := digits
		if fs == 22:
			chars += labels + Loc.t("%s MEDAL") + Loc.t("TIME")
		elif fs == 23:
			chars += "S·" + invite_button.text + Loc.t("CONTACT") + Loc.t("LONGEST TURN")
			chars += Loc.t("PRACTISE  %s") + Loc.t("LEFT T%d") + Loc.t("RIGHT T%d") + Loc.t("LOST %.2f s")
		elif fs == 24:
			chars += Loc.t("PRACTISE SECTOR %d") + Loc.t("LOST %.2f s")
		elif fs == 26:
			chars += Loc.t("TO %s   %.3f s") + Loc.t("LINKS   x%d") + Loc.t("FASTER BY  %.3f s") + Loc.t("MATCHED BEST")
			chars += Loc.t("GOLD") + Loc.t("SILVER") + Loc.t("BRONZE") + Loc.t("PERSONAL BEST")
			chars += "Ss" + Loc.t("FINISH") + Loc.t("NEW RECORD") + retry_button.text + next_button.text + results_menu_button.text
		draw_string(_font, Vector2(4, 90), chars, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)


## Text on dark panels needs no outline. Keep numeric columns aligned as values change.
func _panel_line(text: String, at: Vector2, width: float, colour: Color, fs: int = 22, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(_font, at, text, align, width, _fit(text, width, fs, 16), colour)


func _sector_reference_label() -> String:
	return Loc.t("VS FRIEND" if friend_lap != null and not friend_lap.sectors.is_empty() else "VS BEST")


func _draw_live_sector(at: Vector2) -> void:
	var compare := split_delta_ms != NO_DELTA
	var rect := Rect2(at, Vector2(230, 80 if compare else 50))
	draw_rect(rect, Color("10151deb"))
	draw_rect(Rect2(at, Vector2(5, rect.size.y)), UiStyle.AMBER)
	var label := ("CP%d" if checkpoint_clock else "S%d") % live_sector
	_panel_line(label, at + Vector2(12 if checkpoint_clock else 14, 34), 53, UiStyle.AMBER, 26)
	_panel_line(split_text, at + Vector2(65, 34), 151, Color.WHITE, 26, HORIZONTAL_ALIGNMENT_RIGHT)
	if compare:
		var ink := Color("69e6ae") if split_delta_ms < 0 else (Color("ff9474") if split_delta_ms > 0 else Color.WHITE)
		_panel_line(_sector_reference_label(), at + Vector2(14, 65), 96, Color("adbcc9"))
		_panel_line(SaveService.format_delta(split_delta_ms), at + Vector2(110, 65), 106, ink, 22, HORIZONTAL_ALIGNMENT_RIGHT)


## Keep the split clock independent of the evolving computer result. A rival
## crossing later can resolve a pending win without changing any split.
static func lost_contact(vs: Dictionary) -> bool:
	# In a lead battle, "escaped" means the PLAYER pulled away. That
	# driver still reaches the line and has a third timed sector.
	return vs.get("escaped", false) and not vs.get("lead", false)


static func race_report(r: Dictionary) -> Dictionary:
	if r.has("sectors"):
		return r.sectors
	var ends: Array = r.get("splits", []).duplicate()
	if ends.size() == 2 and not lost_contact(r.get("versus", {})):
		ends.append(r.get("time_ms", 0))
	return {"times": SectorPractice.durations(ends), "delta": [], "practice": 0}


static func battle_title(vs: Dictionary) -> String:
	if vs.is_empty() or vs.get("pending", false):
		return Loc.t("FINISH")
	if vs.get("draw", false):
		return Loc.t("DRAW")
	return Loc.t("YOU WIN" if vs.win else "YOU LOSE")


static func battle_detail(vs: Dictionary) -> String:
	if vs.get("pending", false):
		return Loc.t("Waiting for %s to finish...") % vs.rival
	if vs.get("left", false):
		return Loc.t("%s left the race") % vs.rival
	if vs.get("draw", false):
		return Loc.t("Same time as %s to the millisecond") % vs.rival
	if vs.get("ahead", false):
		return Loc.t("First across the line: %s is still racing") % vs.rival
	if lost_contact(vs):
		return Loc.t("%s got away") % vs.rival
	return Loc.t("beat %s by %.2f s" if vs.win else "%s was %.2f s ahead") % [vs.rival, vs.gap_s]


static func clean_report(tr: Dictionary) -> String:
	if tr.get("record", 0) <= 0:
		return ""
	if tr.clean < tr.record:
		return Loc.t("BEST x%d") % tr.record
	if tr.previous == 0:
		return Loc.t("FIRST PB")
	if tr.clean == tr.previous:
		return Loc.t("TIED PB")
	return Loc.t("PB +%d") % (tr.clean - tr.previous)


static func close_report(tr: Dictionary) -> String:
	if not tr.has("close"):
		return ""
	if tr.has("record_close"):
		if tr.best > tr.previous_close and tr.previous_close > 0:
			return Loc.t("Close %d    NEW x%d    WAS x%d") % [tr.close, tr.best, tr.previous_close]
		if tr.record_close > tr.best:
			return Loc.t("Close %d    x%d    PB x%d") % [tr.close, tr.best, tr.record_close]
	return Loc.t("Close %d    best x%d") % [tr.close, tr.best]


func _draw_contest_line(c: Vector2, vs: Dictionary, accent: Color) -> void:
	var summary := ""
	var aside := ""
	if not vs.is_empty():
		summary = battle_detail(vs)
		if vs.get("chase", false):
			aside = Loc.t("under pressure %.1f s" if vs.get("lead", false) else "on its tail %.1f s") % float(vs.tail_s)
	else:
		var tr: Dictionary = results.traffic
		summary = Loc.t("Passed %d    Hits %d") % [tr.overtakes, tr.hits]
		aside = close_report(tr)
		if tr.hits > 0:
			accent = Color("ffca70")
	var left := c.x - 376
	draw_rect(Rect2(left, c.y + 31, 752, 44), Color("1d2d3b"))
	draw_rect(Rect2(left, c.y + 31, 5, 44), accent)
	var divide := 331 if vs.is_empty() else 477
	_panel_line(summary, Vector2(left + 16, c.y + 62), 720 if aside.is_empty() else divide - 20, accent, 26)
	if not aside.is_empty():
		_panel_line(aside, Vector2(left + divide, c.y + 61), 736 - divide, Color.WHITE, 22, HORIZONTAL_ALIGNMENT_RIGHT)


## The fallback in a timed contest is a storage status or a personal time.
## A medal target belongs to timed solo runs. It is never a save receipt.
func contest_note() -> String:
	if results.get("save_failed", false):
		return Loc.t("NOT SAVED")
	if results.get("new_record", false):
		return Loc.t("NEW RECORD")
	return Loc.t("BEST  ") + SaveService.format_ms(results.get("best_ms", 0))


func _draw_sectors(c: Vector2) -> void:
	var report := race_report(results)
	var vs: Dictionary = results.get("versus", {})
	var contest := not vs.is_empty() or results.has("traffic")
	var times: Array = report.times
	var delta: Array = report.delta
	var muted := Color("adbcc9")
	var gain := Color("69e6ae")
	var loss := Color("ff9474")
	var valid := bool(results.get("valid", true))
	var record := bool(results.get("new_record", false))
	var pen := int(results.get("penalty_ms", 0))
	var extra := result_action.visible or retry_save.visible
	var origin := c + Vector2(-404, -268)
	draw_rect(Rect2(origin, Vector2(808, 596 if extra else 498)), Color("10151d"))
	draw_rect(Rect2(origin, Vector2(808, 6)), UiStyle.ACCENT)
	for row in 2:
		for col in 4:
			if (row + col) % 2 == 0:
				draw_rect(Rect2(origin + Vector2(26 + col * 12, 28 + row * 12), Vector2(12, 12)), Color.WHITE)
	var heading := Loc.t("NEW RECORD" if record else "FINISH")
	var colour := gain if record else Color.WHITE
	if not vs.is_empty():
		heading = battle_title(vs)
		colour = UiStyle.AMBER if vs.get("draw", false) or vs.get("pending", false) else (gain if vs.win else loss)
	var event_name := title_text
	if friend_lap != null:
		var margin := friend_lap.compare(results.final_ms)
		heading = Loc.t("TIED") if margin == 0 else Loc.t("AHEAD  %.3f s" if margin < 0 else "BEHIND  %.3f s") % (absi(margin) / 1000.0)
		colour = gain if margin < 0 else (loss if margin > 0 else UiStyle.AMBER)
		event_name = Loc.t("FRIEND  %s") % SaveService.format_ms(friend_lap.target) + "  /  " + title_text
	_panel_line(heading, origin + Vector2(92, 50), 219, colour, 26)
	_panel_line(event_name, origin + Vector2(315, 50), 465, muted, 22, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_rect(Rect2(origin + Vector2(26, 72), Vector2(756, 2)), Color("34404c"))

	# Race time includes penalties. The comparison at the right is driving time only.
	var left := c.x - 376
	var prev := int(results.get("prev_best_ms", 0))
	var pace := int(results.get("pace_ms", 0))
	var medal := int(results.get("medal", 0))
	var status := Loc.t("TIME")
	var ink := UiStyle.AMBER
	if not valid:
		status = Loc.t("battle over - not recorded" if lost_contact(vs) else "practice start - not recorded")
	elif medal > 0:
		status = Loc.t("%s MEDAL") % Loc.t(Medals.NAMES[medal])
		if not results.get("save_failed", false) and Medals.upgraded(prev, results.final_ms, pace):
			status += "   " + Loc.t("NEW!")
		ink = Medals.COLORS[medal]
		var pop := Medals.pop_scale((Time.get_ticks_msec() - _results_at_ms) * 0.001)
		if pop > 0.0:
			draw_circle(Vector2(left + 11, c.y - 150), 10.0 * pop, ink)
	var indent := 32 if medal > 0 else 0
	_panel_line(status, Vector2(left + indent, c.y - 142), 352 - indent, ink)
	_panel_line(SaveService.format_ms(results.final_ms), Vector2(left, c.y - 78), 356, Color("ffdc76"), 60)
	var goal: Dictionary = results.get("goal", {})
	if not goal.is_empty():
		var label := Loc.t(Medals.NAMES[goal.rank]) if goal.rank > 0 else Loc.t("PERSONAL BEST")
		var line := Loc.t("TO %s   %.3f s") % [label, goal.gap / 1000.0]
		if goal.gap <= 0:
			line = Loc.t("FASTER BY  %.3f s") % (-goal.gap / 1000.0) if goal.gap < 0 else Loc.t("MATCHED BEST")
		_panel_line(line, Vector2(left, c.y - 29), 355, gain if goal.gap <= 0 else Color.WHITE, 26)
		_panel_line(Loc.t("TARGET   %s") % SaveService.format_ms(goal.target), Vector2(left, c.y + 10), 193 if pen > 0 else 350, muted)
	elif valid and results.has("traffic") and results.traffic.has("record") and results.traffic.target > 0:
		var tr: Dictionary = results.traffic
		var achieved: bool = tr.clean >= tr.target
		var accent := Color("67efc8") if achieved else Color("ffca70")
		_plate(Rect2(left + 5, c.y - 58, 343, 39), Color("133332" if achieved else "32291f"), false)
		_panel_line(Loc.t("CLEAN x%d") % tr.clean, Vector2(left + 15, c.y - 29), 185, accent, 26)
		_panel_line(clean_report(tr),
			Vector2(left + 202, c.y - 30), 133, Color.WHITE, 22, HORIZONTAL_ALIGNMENT_RIGHT)
		var label := Loc.t("DEFEND  x%d" if tr.next == tr.record else "NEXT  %d CLEAN") % tr.next
		_panel_line(label, Vector2(left, c.y + 10), 204 if pen > 0 else 349, accent, 22)
	elif valid and contest:
		var colour_note := loss if results.get("save_failed", false) else (gain if record else Color.WHITE)
		_panel_line(contest_note(), Vector2(left, c.y - 24), 355, colour_note, 26)
	elif valid:
		_panel_line(Loc.t("FIRST RUN") if pace <= 0 else Loc.t("GOLD"), Vector2(left, c.y - 24), 355, ink, 26)
	if pen > 0:
		_panel_line(Loc.t("RESET +%.1f s") % (pen / 1000.0), Vector2(left, c.y + 10), 358, loss, 20, HORIZONTAL_ALIGNMENT_RIGHT)

	_panel_line(Loc.t("SECTOR TIMES"), c + Vector2(4, -153), 186, muted)
	_panel_line(Loc.t("NO COMPARISON") if delta.is_empty() else _sector_reference_label(), c + Vector2(190, -153), 186, muted, 22, HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3:
		var y := c.y - 137 + 56 * i
		var focus: bool = i + 1 == report.practice and result_action.visible
		var panel := Rect2(c.x, y, 377, 50)
		draw_rect(panel, Color("32291f") if focus else Color("1c2631"))
		if focus:
			draw_rect(Rect2(c.x, y, 5, 50), UiStyle.AMBER)
		_panel_line("S%d" % (i + 1), Vector2(c.x + 14, y + 34), 50, UiStyle.AMBER if focus else muted, 26)
		if i >= times.size():
			_panel_line("--", Vector2(c.x + 70, y + 34), 142, muted, 26, HORIZONTAL_ALIGNMENT_RIGHT)
			continue
		_panel_line(SaveService.format_ms(times[i]), Vector2(c.x + 70, y + 34), 142, Color.WHITE, 26, HORIZONTAL_ALIGNMENT_RIGHT)
		if delta.is_empty():
			draw_rect(Rect2(c.x + 235, y + 22, 124, 6), Color("364552"))
			draw_rect(Rect2(c.x + 235, y + 22, 124.0 * times[i] / times.max(), 6), UiStyle.AMBER if focus else muted)
		else:
			var gap := int(delta[i])
			_panel_line(SaveService.format_delta(gap), Vector2(c.x + 226, y + 34), 134, gain if gap < 0 else (loss if gap > 0 else muted), 26, HORIZONTAL_ALIGNMENT_RIGHT)

	if contest:
		_draw_contest_line(c, vs, colour if not vs.is_empty() else gain)
	var links: Dictionary = results.get("links", {})
	if not links.is_empty() and links.count > 0:
		var next := CornerFlow.next_link(maxi(links.previous, links.run), links.count)
		var accent := UiStyle.AMBER if next == 0 else Color("64efce")
		var previous := Loc.t("PREVIOUS   x%d" if links.new else "LINK BEST   x%d") % links.previous
		if links.previous == 0:
			previous = Loc.t("FIRST RUN") if prev == 0 else Loc.t("NO COMPARISON")
		draw_rect(Rect2(left, c.y + 31, 752, 44), Color("152f39"))
		draw_rect(Rect2(left, c.y + 31, 5, 44), accent)
		_panel_line(Loc.t("LINKS   x%d") % links.run, Vector2(left + 16, c.y + 62), 198, accent, 26)
		_panel_line(Loc.t("LINK RECORD") if links.new and links.previous == 0 else previous,
			Vector2(left + 215, c.y + 61), 284, Color.WHITE, 22, HORIZONTAL_ALIGNMENT_CENTER)
		_panel_line(Loc.t("NEXT   x%d") % next if next > 0 else Loc.t("FULL CHAIN"),
			Vector2(left + 508, c.y + 61), 229, accent, 22, HORIZONTAL_ALIGNMENT_RIGHT)

	var notes := PackedStringArray()
	if valid and prev > 0:
		notes.append(Loc.t("PREVIOUS BEST" if record else "BEST") + "  " + SaveService.format_ms(prev) + "  " + SaveService.format_delta(int(results.final_ms) - prev))
	if valid and pace > 0 and not contest:
		var gap_s := (int(results.final_ms) - pace) / 1000.0
		notes.append(Loc.t("vs pace car  %s%.3f s") % ["-" if gap_s < 0.0 else "+", absf(gap_s)])
	if int(results.get("drift", 0)) > 0:
		var tail := Loc.t("NEW BEST") if results.drift_record else Loc.t("best %d") % int(results.drift_best)
		notes.append(Loc.t("DRIFT  %d pts   (%s)") % [results.drift, tail])
	_panel_line("    /    ".join(notes), Vector2(left, c.y + 103), 752, muted, 22, HORIZONTAL_ALIGNMENT_CENTER)


func _draw_completed_set(c: Vector2, result: Dictionary) -> void:
	var set_info: Dictionary = MountainSeries.SETS[result.group]
	var tint: Color = SeriesEmblem.SKY[result.group]
	var side := Rect2(c + Vector2(-317, -216), Vector2(194, 258))
	draw_rect(side, Color("172838"))
	draw_rect(Rect2(side.position, Vector2(side.size.x, 4)), tint)
	var age := (Time.get_ticks_msec() - _results_at_ms) * 0.001
	var scale_in := 1.0
	if result.awarded:
		scale_in = 0.73 + 0.27 * smoothstep(0.0, 0.38, age) + 0.08 * sin(PI * minf(1.0, age / 0.38))
	SeriesEmblem.draw(self, c + Vector2(-220, -111), result.group, 84.0 * scale_in)
	var badge := Loc.t("BADGE UNLOCKED" if result.awarded else "BADGE")
	_panel_line(badge, c + Vector2(-308, 12), 176, SeriesEmblem.GOLD, 23, HORIZONTAL_ALIGNMENT_CENTER)
	_panel_line(Loc.t(set_info.name), c + Vector2(-98, -191), 238, tint, 23)
	_panel_line(Loc.t("SET COMPLETE"), c + Vector2(138, -191), 176, Color.WHITE, 21, HORIZONTAL_ALIGNMENT_RIGHT)
	_panel_line(Loc.t(set_info.badge), c + Vector2(-98, -139), 410, SeriesEmblem.RIM, 43)
	_panel_line(Loc.t("STAGE BEST"), c + Vector2(-98, -103), 410, Color("a6b9c6"), 21)
	for i in MountainSeries.ROUNDS:
		var y := -63 + i * 44
		var road := Loc.t(TrackCatalog.get_def(result.roads[i]).name)
		draw_rect(Rect2(c + Vector2(-100, y - 29), Vector2(414, 39)), Color("192531"))
		_panel_line("%02d" % (i + 1), c + Vector2(-89, y), 42, tint, 21)
		_panel_line(road, c + Vector2(-45, y), 219, Color.WHITE, 23)
		_panel_line(SaveService.format_ms(result.stage_bests[i]), c + Vector2(174, y), 130, Color.WHITE, 24, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_line(c + Vector2(-318, 54), c + Vector2(318, 54), Color("38505f"), 2)
	_panel_line(result.goal, c + Vector2(-313, 90), 342, Color("b3c9da"), 23)
	_panel_line(Loc.t("THIS RUN") + "    " + SaveService.format_ms(result.final_ms), c + Vector2(36, 90), 277, Color.WHITE, 25, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_results(vp: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO, vp), Color(0, 0, 0, 0.55))
	var c := vp * 0.5
	if results.has("sectors") or results.has("traffic") or (results.has("versus") and not results.has("online")):
		_draw_sectors(c)
		return
	var card := Rect2(c + Vector2(-340, -250), Vector2(680, 480))
	draw_rect(card, Color(UiStyle.INK.r, UiStyle.INK.g, UiStyle.INK.b, 0.94))
	draw_rect(Rect2(card.position, Vector2(card.size.x, 8)), UiStyle.ACCENT)
	draw_rect(Rect2(card.position + Vector2(0, 8), Vector2(card.size.x, 3)), UiStyle.AMBER)
	if results.has("online"):
		var match_info: Dictionary = results.online
		var outcome := Loc.t("FINISH!")
		if match_info.mine > 0 and match_info.theirs > 0:
			var tied: bool = match_info.mine == match_info.theirs
			outcome = Loc.t("DRAW" if tied else ("YOU WIN" if match_info.mine < match_info.theirs else "YOU LOSE"))
		elif match_info.left:
			outcome = Loc.t("NO RESULT")
		_centred(match_info.title, c + Vector2(0, -184), 28, UiStyle.AMBER)
		_centred(outcome, c + Vector2(0, -116), 54, Color.WHITE)
		var other := SaveService.format_ms(match_info.theirs) if match_info.theirs > 0 else "—"
		var times := "P%d   %s       P%d   %s" % [match_info.seat, SaveService.format_ms(match_info.mine), 3 - match_info.seat, other]
		_centred(times, c + Vector2(0, -53), 29, Color.WHITE)
		if not match_info.left:
			_centred(Loc.t("NEXT GRID  /  P%d IN FRONT") % match_info.lead, c + Vector2(0, 10), 23, Color("a9becb"))
		_centred(match_info.info, c + Vector2(0, 76), _fit(match_info.info, 610, 27, 18), UiStyle.AMBER)
		return
	if results.has("series"):
		var r: Dictionary = results.series
		var finished_set: bool = r.passed and r.round == MountainSeries.ROUNDS and not results.save_failed
		if finished_set:
			_draw_completed_set(c, r)
			return
		var heading := Loc.t("ROUND PASSED" if r.passed else "TRY AGAIN")
		var sub: String = Loc.t(MountainSeries.SETS[r.group].name) + "   /   %d / 3" % r.round
		_panel_line(sub, c + Vector2(-305, -189), 610, Color.WHITE, 24, HORIZONTAL_ALIGNMENT_CENTER)
		_panel_line(heading, c + Vector2(-305, -123), 610, UiStyle.AMBER if r.passed else Color("ff7969"), 48, HORIZONTAL_ALIGNMENT_CENTER)
		_panel_line(r.goal, c + Vector2(-305, -78), 610, Color.WHITE, 24, HORIZONTAL_ALIGNMENT_CENTER)
		_panel_line(SaveService.format_ms(r.final_ms), c + Vector2(-305, -4), 610, Color.WHITE, 60, HORIZONTAL_ALIGNMENT_CENTER)
		var line := Loc.t("STAGE BEST") + "    " + SaveService.format_ms(r.best_ms)
		if not r.passed:
			line = r.reason
		_panel_line(line, c + Vector2(-305, 46), 610, UiStyle.AMBER, 26, HORIZONTAL_ALIGNMENT_CENTER)
		for i in MountainSeries.ROUNDS:
			var done: bool = i < r.round - 1 or (i == r.round - 1 and r.passed and not results.save_failed)
			draw_rect(Rect2(c.x - 153 + i * 104, c.y + 77, 97, 7), UiStyle.AMBER if done else Color("434e61"))
		return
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
		var comparison := Loc.t("VS LAST PASS  (km/h)" if results.get("last_pass", false) else "VS PERSONAL BEST  (km/h)")
		_centred(comparison if not before.is_empty() else "km/h", c + Vector2(0, 33), 19, Color(0.75,0.78,0.84))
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
		var comparison := rally_split
		if not comparison.is_empty() and int(ry["gates"]) == 0:
			comparison = Loc.t("FIRST CHECKPOINT NOT REACHED")
		var last_line := (rally_notice + "   " + comparison).strip_edges()
		if last_line.is_empty():
			last_line = SaveService.format_ms(int(results.get("time_ms", 0)))
		_centred(last_line, Vector2(c.x, card.position.y + 328), _fit(last_line, 630, 23, 16), UiStyle.AMBER)
		return
	_draw_sectors(c)


## A compact backing keeps the live gap and rally clock readable against the sky.
func _race_readout(text: String, at: Vector2, fs: int, colour: Color) -> void:
	var width := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_plate(Rect2(at.x - width * 0.5 - 12.0, at.y - fs * 1.12, width + 24.0, fs * 1.48), Color(0.02, 0.03, 0.05, 0.68), false)
	_centred(text, at, fs, colour)


## Cut the trailing corner to match the sheet-metal edges in the race menu.
## Keep the panel opaque where the digits cross a bright sky or road marking.
func _instrument(at: Vector2, w: float, h: float, notch: float = 14.0) -> void:
	draw_colored_polygon(PackedVector2Array([at, at + Vector2(w, 0), at + Vector2(w, h - notch),
		at + Vector2(w - notch, h), at + Vector2(0, h)]), Color(0.022, 0.051, 0.088, 0.88))
	draw_line(at + Vector2(0, 1), at + Vector2(w, 1), Color("91a8c18a"), 2.0)
	draw_line(at + Vector2(w, h - notch), at + Vector2(w - notch, h), Color("93b3d584"), 2.0, true)


## Keep a time-trial reference beside the clock and off the start
## gantry. Battle warnings and named event timers need their own space.
func _timer_gap_visible() -> bool:
	return not is_nan(ghost_gap_s) and not versus and not _finished and results.is_empty() \
		and countdown == 0 and not go_flash and friend_lap == null and timer_label.is_empty() \
		and net_status.is_empty() and is_nan(rally_left_s) and is_nan(drift_left_s)


func _ghost_text() -> String:
	var sign_text := "" if absf(ghost_gap_s) < 0.005 else ("-" if ghost_gap_s >= 0.0 else "+")
	return "%s  %s%.2f" % [Loc.t(ghost_label), sign_text, absf(ghost_gap_s)]


func _draw_timer(pos: Vector2, k: float) -> void:
	draw_set_transform(pos, 0, Vector2.ONE * k)
	_instrument(Vector2.ZERO, 300, 131, 16)
	draw_rect(Rect2(0, 0, 7, 87), UiStyle.ACCENT)
	var label := timer_label if not timer_label.is_empty() else Loc.t("FINISH" if _finished else "TIME")
	if friend_lap != null:
		label = Loc.t("FRIEND RUN")
	var total_ms := int(_time_s * 1000.0)
	var txt := "%d'%02d\"%03d" % [total_ms / 60000, (total_ms / 1000) % 60, total_ms % 1000]
	var progress := _progress
	var detail := Loc.t("NEW RECORD  " if new_record else "BEST  ") + SaveService.format_ms(best_ms)
	if best_ms <= 0:
		detail = Loc.t("PROGRESS   %d%%") % clampi(floori(progress * 100.0), 0, 100)
	if rally_target_m >= 0:
		txt = rally_gap_text(int(rally_distance_m), rally_target_m)
		detail = Loc.t("DISTANCE  %d m") % int(rally_distance_m)
		progress = rally_distance_m / rally_target_m if rally_target_m > 0 else 1.0
	var show_gap := _timer_gap_visible()
	var passes := traffic != null and traffic.target > 0 and results.is_empty() and not show_gap
	if passes:
		_draw_pass_meter()
	_panel_line(label, Vector2(19, 27), 75 if show_gap or passes else 273, Color("e1edf8"), 23)
	if show_gap:
		var tint := Color("69e6ae") if ghost_gap_s >= 0.0 else Color("ff9474")
		_panel_line(_ghost_text(), Vector2(99, 27), 188, tint, 25, HORIZONTAL_ALIGNMENT_RIGHT)
	_panel_line(txt, Vector2(15, 79), 276, UiStyle.AMBER if _finished else Color.WHITE, 53)
	var fill := clampf(progress, 0.0, 1.0)
	draw_rect(Rect2(0, 87, 300, 7), Color("415065"))
	draw_rect(Rect2(0, 87, 300 * fill, 7), UiStyle.AMBER)
	var best_col := Color("66f3bd") if new_record else Color("cddeed")
	if friend_lap != null:
		detail = Loc.t("TARGET   %s") % SaveService.format_ms(friend_lap.target)
		best_col = Color("69f1d6")
	if not series_goal.is_empty():
		detail = series_goal
		best_col = Color("ff7969") if series_failed else (Color("66f3bd") if series_ready else Color("ffd26b"))
	if not rally_split.is_empty():
		detail = rally_split
		best_col = UiStyle.AMBER
	# Keep the recovery cost inside the clock. A separate label to
	# the right of the timer would be under the compact turn arrow.
	if penalty_ms > 0:
		_panel_line("+%d s" % (penalty_ms / 1000), Vector2(213, 122), 73, Color("ff9474"), 24, HORIZONTAL_ALIGNMENT_RIGHT)
	_panel_line(detail, Vector2(14, 122), 194 if penalty_ms > 0 else 270, best_col, 24)
	draw_set_transform(Vector2.ZERO)
	if not rally_notice.is_empty():
		_race_readout(rally_notice, Vector2(pos.x + 150.0 * k, pos.y + (350 if touch_layout else 166) * k), int(22 * k), UiStyle.AMBER)
	if touch_layout:
		return
	var row := 157.0
	if lap_text != "":
		_text(lap_text, pos + Vector2(0, row * k), int(22 * k), Color.WHITE)
		row += 26.0
	if drift != null and drift.total > 0:
		_text(Loc.t("DRIFT  %d") % drift.total, pos + Vector2(0, row * k), int(20 * k), UiStyle.AMBER)


## On wide phones use the open side of the map. On a tablet the same space
## is used by corner and battle cues. Borrow the split shelf between gates.
static func guide_rect(vp: Vector2, touch: bool, left: float, right: float, english: bool) -> Rect2:
	var w := 244.0 if english else 208.0
	if not touch:
		# Keep the centre third clear for the car on compact desktops.
		# The desktop map has an unused strip above it below the splits.
		if 234.0 + w > vp.x / 3.0:
			return Rect2(26, vp.y - 342, w, 98)
		return Rect2(234, vp.y - 236, w, 98)
	if vp.x - left - right < 1110.0:
		return Rect2(left + 22, 274, w, 98)
	return Rect2(left + 170, 124, w, 98)


func _draw_navigation(map: Rect2) -> void:
	var narrow := touch_layout and size.x - safe_left - safe_right < 1110.0
	var show_guide := guide != null and not _finished and results.is_empty() and not pause_panel.visible \
		and not rotate_panel.visible and lap_text.is_empty() and not (narrow and (live_sector > 0 or not split_text.is_empty()))
	_draw_minimap(map, show_guide)
	if touch_layout and (not show_guide or narrow):
		_draw_map_stats(Vector2(safe_left + 170, 124))
	if not show_guide:
		return
	var english := Loc.lang == "en"
	var box := guide_rect(size, touch_layout, safe_left, safe_right, english)
	var at := box.position
	_instrument(at, box.size.x, box.size.y)
	draw_string(_font, at + Vector2(12, 29), guide.current, HORIZONTAL_ALIGNMENT_LEFT, -1, 22 if english else 26)
	# Same point and colour as the destination on the map. No overlay on the road.
	draw_circle(at + Vector2(16, 53), 5, UiStyle.AMBER)
	draw_string(_font, at + Vector2(30, 60), guide.upcoming, HORIZONTAL_ALIGNMENT_LEFT, -1, 20 if english else 22, Color("d6e6f5"))
	draw_string(_font, at + Vector2(30, 88), guide.distance_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UiStyle.AMBER)
	if touch_layout and not narrow and drift != null and drift.total > 0:
		var bank := at + Vector2(0, 104)
		draw_rect(Rect2(bank, Vector2(box.size.x, 36)), Color("10151deb"))
		_panel_line(Loc.t("DRIFT  %d") % drift.total, bank + Vector2(12, 26), box.size.x - 24, UiStyle.AMBER)


func _draw_minimap(r: Rect2, show_guide := false) -> void:
	_instrument(r.position, r.size.x, r.size.y)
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
		_driven.clear()
		_map_px = PackedVector2Array()
		for p in _map_pts:
			_map_px.append(inner.position + p * inner.size.x)
	var pts := _map_px
	draw_polyline(pts, Color(0, 0, 0, 0.8), 7.0, true)
	draw_polyline(pts, Color("d6e6f5"), 4.0, true)
	var passed := clampi(roundi(map_progress * (pts.size() - 1)) + 1, 1, pts.size())
	if _driven.size() != passed:
		_driven = pts.slice(0, passed)
	if _driven.size() > 1:
		draw_polyline(_driven, Color("43dbc4"), 5.0, true)
	draw_circle(pts[0], 5.0, Color("50e6bd"))
	draw_rect(Rect2(pts[-1] - Vector2(5, 5), Vector2(10, 10)), Color("ff6757"))
	if show_guide and _track_len > 0.0:
		var pin := pts[clampi(roundi(guide.target_m / _track_len * (pts.size() - 1)), 0, pts.size() - 1)]
		draw_circle(pin, 7.5, UiStyle.INK)
		draw_circle(pin, 5, UiStyle.AMBER)
	if ghost_visible and has_meta("map_min"):
		var g := (Vector2(ghost_world.x, ghost_world.z) - (get_meta("map_min") as Vector2)) / float(get_meta("map_span"))
		draw_circle(inner.position + g * inner.size.x, 5.0 if versus else 4.5, Color(1.0, 0.35, 0.3) if versus else Color(0.75, 0.95, 1.0, 0.9))
	var c := inner.position + _car_map * inner.size.x
	draw_circle(c, 9.0, Color(0, 0, 0, 0.9))
	draw_circle(c, 7.0, Color(0.25, 0.75, 1.0))
	draw_circle(c, 3.0, Color.WHITE)


func _draw_gear(value: String) -> void:
	_panel_line(value, Vector2(156, 80), 50, Color("0a1623"), 43, HORIZONTAL_ALIGNMENT_CENTER)


## The gearbox, rev bar and speed form one peripheral read. The number stays
## in place through shifts, including high-contrast and reverse conditions.
func _draw_cluster(at: Vector2, k: float) -> void:
	draw_set_transform(at, 0.0, Vector2.ONE * k)
	_instrument(Vector2.ZERO, 222, 117, 17)
	var count := _rev_lights()
	for i in 15:
		var hot := i >= 12
		var shade := Color("ff5549") if hot else (Color("ffbc3d") if i >= 9 else Color("e4f5ff"))
		if i >= count:
			shade = Color("76332e") if hot else Color("34465a")
		_plate(Rect2(12 + 13.4 * i, 10, 10.0, 12.0), shade, false)
	_plate(Rect2(155, 35, 52, 59), _gear_color, false)
	_draw_gear(_gear_text)
	_panel_line("km/h", Vector2(20, 107), 110, Color("bcd3e6"), 21, HORIZONTAL_ALIGNMENT_RIGHT)
	draw_set_transform_matrix(Transform2D(Vector2(k, 0), Vector2(-0.105 * k, k), at))
	draw_string(_font, Vector2(17, 84), str(roundi(_speed_kmh)), HORIZONTAL_ALIGNMENT_RIGHT, 128, 70, Color.WHITE)
	draw_set_transform(Vector2.ZERO)


func _draw_start(vp: Vector2) -> void:
	# Keep the road and the car fully exposed. During the first countdown
	# the instructions occupy the row above these lights.
	var narrow := touch_layout and vp.x - safe_left - safe_right < 1110.0
	var over_help := show_help and countdown > 0 and touch_layout and vp.x >= vp.y
	var above := not net_status.is_empty() or (go_flash and (not is_nan(rally_left_s) or not is_nan(drift_left_s)))
	var y := 179.0 if narrow and above and go_flash else (136.0 if over_help or narrow else (62.0 if above else 25.0))
	var c := Vector2((vp.x + safe_left - safe_right) * 0.5, y + 38.0)
	if not narrow and touch_layout:
		c.x = minf(c.x, vp.x - safe_right - 615.0)
	var active := Color("64f5be") if go_flash else Color("ff5747")
	_plate(Rect2(c - Vector2(145, 38), Vector2(290, 76)), Color("07121ef2"), false)
	for i in 3:
		var dot := c + Vector2(-102 + i * 49, 0)
		var on := go_flash or i < 4 - countdown
		draw_circle(dot, 20.0, Color("020810"))
		draw_circle(dot, 15.0, active if on else Color("364657"))
		if on:
			draw_circle(dot + Vector2(-4, -4), 5.0, Color(1, 1, 1, 0.53))
	draw_line(c + Vector2(31, -23), c + Vector2(31, 23), Color("4c6072"), 2)
	_panel_line("GO" if go_flash else str(countdown), c + Vector2(38, 17), 92, active if go_flash else Color.WHITE, 46, HORIZONTAL_ALIGNMENT_CENTER)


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
	line_button.add_theme_font_size_override("font_size", 22)
	controls_panel.add_child(line_button)
	_place(line_button, Control.PRESET_CENTER, Rect2(10, -216, 320, 68))
	line_button.hide()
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
	_place(controls_back_button, Control.PRESET_CENTER, Rect2(-330, 248, 320, 78))
	layout_button.text = Loc.t("TOUCH LAYOUT")
	layout_button.add_theme_font_size_override("font_size", 26)
	controls_panel.add_child(layout_button)
	_place(layout_button, Control.PRESET_CENTER, Rect2(10, 248, 320, 78))
	controls_back_button.pressed.connect(func() -> void: controls_panel.visible = false)
	refresh_controls("")


func enable_line_control(tilt_state: String) -> void:
	line_button.show()
	_place(easy_button, Control.PRESET_CENTER, Rect2(-330, -216, 320, 68))
	refresh_controls(tilt_state)


## Labels of the controls panel from ControlPrefs; `tilt_state` is the shell's sensor state.
func refresh_controls(tilt_state: String) -> void:
	easy_button.text = Loc.t("EASY MODE: ON" if ControlPrefs.easy() else "EASY MODE: OFF")
	if line_button.visible:
		easy_button.text = easy_button.text.get_slice("（", 0)
		line_button.text = Loc.t("RACING LINE: ON" if ControlPrefs.racing_line else "RACING LINE: OFF")
	tilt_button.text = Loc.t("STEERING: TILT" if ControlPrefs.tilt else "STEERING: STICK")
	tilt_level_button.text = Loc.t("TILT SENSITIVITY: %s" % ControlPrefs.TILT_NAMES[ControlPrefs.tilt_level])
	tilt_level_button.disabled = not ControlPrefs.tilt
	auto_gas_button.text = Loc.t("AUTO GAS: ON" if ControlPrefs.auto_gas else "AUTO GAS: OFF")
	auto_brake_button.show_level(Loc.t("AUTO BRAKE"), ControlPrefs.brake_level)
	steer_assist_button.show_level(Loc.t("STEER ASSIST"), ControlPrefs.steer_level)
	drift_assist_button.text = Loc.t("DRIFT ASSIST: ON" if ControlPrefs.drift_assist else "DRIFT ASSIST: OFF")
	steer_sense_button.text = Loc.t("STEERING SENSITIVITY: %s" % ControlPrefs.SENSE_NAMES[ControlPrefs.steer_sense])
	cues_button.text = Loc.t("BEND + CAR CUES ON" if ControlPrefs.corner_cues else "BEND + CAR CUES OFF")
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
