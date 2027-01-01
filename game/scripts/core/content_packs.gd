class_name ContentPacks
extends RefCounted
## On-demand content (review 2026-11-18: the first visit downloaded ~60 MB). The web build ships a base
## pack (menu, scripts, common textures, TRK-01, TRK-02 trees and the CONCEPT GT).
## City, snow and traffic are shared on-demand packs. Each other course
## bake and each other car body is its own pack (tools/split_pck.py), fetched over HTTP and mounted
## with ProjectSettings.load_resource_pack just before it is needed. The browser caches them (the
## files are immutable per build). Off the web (editor, headless tests) every file is already in the
## project, so nothing is fetched.

const LOCAL := "user://packs/"

static var _mounted: Dictionary = {}


## Absolute URL of this export's pack directory, alongside index.html.
static func _pack_url(filename: String) -> String:
	var href := str(JavaScriptBridge.eval("window.location.href.split('?')[0].split('#')[0]", true))
	return href.substr(0, href.rfind("/") + 1) + str(BuildInfo.load_info().get("pack_dir", "packs/")) + filename


## A new stage from the results screen can still have an undecided forecast.
## Otherwise the seed tells us whether to fetch snow before the race.
static func extras(theme: String, traffic: bool, rally: bool, seed_value: int) -> Array[String]:
	var out: Array[String] = []
	if traffic and not rally:
		out.append("traffic")
	if rally:
		if seed_value == 0 or RallyStage.look_for(seed_value) == "rally_snow":
			out.append("snow")
	elif theme == "city" or theme == "snow":
		out.append(theme)
	return out


static func for_conditions(theme: String) -> Array[String]:
	var out: Array[String] = []
	for name: String in extras(theme, GameConfig.traffic, GameConfig.rally, GameConfig.rally_seed):
		if OS.has_feature("web") and not _mounted.has(name):
			out.append(name)
	return out


## Pack names a race needs: the course bake, the player's car, and the other car on the road.
static func for_race(track_id: String, reverse: bool, car_id: String, other_car_id: String = "") -> Array[String]:
	var def := TrackCatalog.get_def(track_id)
	var out := for_conditions(def["theme"])
	if not GameConfig.rally:
		_add(out, "course_" + TrackCatalog.file_key(def), "res://game/assets/models/%s_terrain.res" % TrackCatalog.file_key(def))
	for id: String in [car_id, other_car_id]:
		if id != "":
			var body := String(CarCatalog.get_def(id)["body"])
			if body != "concept":                 # the CONCEPT GT is in the base pack
				_add(out, "car_" + body, CarVisualBuilder.CARS_DIR + body + ".scn")
	return out


static func for_car(car_id: String) -> Array[String]:
	var out: Array[String] = []
	var body := String(CarCatalog.get_def(car_id)["body"])
	if body != "concept":
		_add(out, "car_" + body, CarVisualBuilder.CARS_DIR + body + ".scn")
	return out


static func _add(out: Array[String], name: String, probe: String) -> void:
	if not OS.has_feature("web") or _mounted.has(name) or ResourceLoader.exists(probe):
		return
	if not name in out:
		out.append(name)


## The course selector may already own the active transfer when the user
## presses START. Keep that one batch cancellable, independently of the garage.
class CoursePrefetch:
	var cancelled := false


static func prefetch_course(tree: SceneTree, names: Array[String]) -> void:
	ensure(tree, names, Callable(), null, CoursePrefetch.new())


## Fetch and mount `names`. `progress` gets 0..1 while downloading. Returns false if any failed (the
## showroom can fall back, but a race must wait for all required packs).
## Safe to call again for a pack that is still on its way (the showroom fetches the cars beside the
## selected one in the background): the second call waits for the first.
static func ensure(tree: SceneTree, names: Array[String], progress: Callable = Callable(),
		overlay: LoadingOverlay = null, selection: CoursePrefetch = null) -> bool:
	if names.is_empty():
		return true
	DirAccess.make_dir_recursive_absolute(LOCAL)
	await tree.process_frame                 # never add the request node while a scene is still entering
	await _load_sizes(tree)
	for k in names.size():
		var name := names[k]
		while _loading.has(name):
			if overlay != null and overlay.cancelled:
				return false
			var existing: CoursePrefetch = _loading[name]
			await tree.process_frame
			# Repeated menu selections must not restart a cancelled download.
			if selection != null and existing != null and existing.cancelled:
				return false
		if (overlay != null and overlay.cancelled) or (selection != null and selection.cancelled):
			return false
		if _mounted.has(name):
			continue
		_loading[name] = selection
		var can_cancel := overlay != null or selection != null
		if can_cancel:
			WebBridge.pack_download(name, "begin")
		var got: bool = await _fetch_one(tree, name, func(f: float) -> void:
			if progress.is_valid():
				progress.call((float(k) + f) / names.size()), overlay, selection)
		if can_cancel:
			WebBridge.pack_download(name, "done" if got else "cancel")
		_loading.erase(name)
		if not got:
			return false
	if progress.is_valid():
		progress.call(1.0)
	return true


static var _loading: Dictionary = {}
static var _sizes: Dictionary = {}       ## packs.json (tools/split_pck.py): {name: bytes}
static var _sizes_asked: bool = false


static func _load_sizes(tree: SceneTree) -> void:
	if _sizes_asked:
		return
	_sizes_asked = true
	if OS.has_feature("web"):
		var packed: Variant = JavaScriptBridge.eval("JSON.stringify(window.__tougeStartup?.sizes || {})", true)
		var embedded: Variant = JSON.parse_string(str(packed))
		if embedded is Dictionary and not embedded.is_empty():
			_sizes = embedded
			return
	var http := HTTPRequest.new()
	http.use_threads = false
	http.timeout = 3.0
	tree.root.add_child(http)
	if http.request(_pack_url("packs.json")) != OK:
		http.queue_free()
		return
	var res: Array = await http.request_completed
	http.queue_free()
	if int(res[0]) == HTTPRequest.RESULT_SUCCESS and int(res[1]) == 200:
		var d: Variant = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
		if d is Dictionary:
			_sizes = d


static func _fetch_one(tree: SceneTree, name: String, progress: Callable, overlay: LoadingOverlay,
		selection: CoursePrefetch) -> bool:
	var http := HTTPRequest.new()
	http.use_threads = false
	http.timeout = 20.0
	# Read more than a single 64 KiB block when the browser has it ready.
	# Leave small packs, cancellation, timeout and mount validation unchanged.
	if OS.has_feature("web") and int(_sizes.get(name,0)) >= 1024 * 1024:
		http.download_chunk_size = 512 * 1024
	http.body_size_limit = 64 * 1024 * 1024
	tree.root.add_child(http)
	var err := http.request(_pack_url(name + ".pck"))
	if err != OK:
		http.queue_free()
		return false
	var done := [false, 0, 0, PackedByteArray()]
	http.request_completed.connect(func(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
		done[0] = true
		done[1] = result
		done[2] = code
		done[3] = body)
	while not done[0]:
		if (overlay != null and overlay.cancelled) or (selection != null and selection.cancelled):
			http.cancel_request()
			http.queue_free()
			return false
		# the response has no length when the host compresses it: the sizes come from packs.json
		var total := http.get_body_size()
		if total <= 0:
			total = int(_sizes.get(name, 0))
		progress.call(clampf(float(http.get_downloaded_bytes()) / total, 0.0, 0.99) if total > 0 else 0.0)
		await tree.process_frame
	http.queue_free()
	if selection != null and selection.cancelled:
		return false
	if int(done[1]) != HTTPRequest.RESULT_SUCCESS or int(done[2]) != 200:
		push_warning("content pack %s: download failed (%s / %s)" % [name, done[1], done[2]])
		return false
	var bytes: PackedByteArray = done[3]
	if bytes.size() < 4 or bytes.slice(0, 4).get_string_from_ascii() != "GDPC" or (_sizes.has(name) and int(_sizes[name]) != bytes.size()):
		return false
	# written by hand (HTTPRequest.download_file does not write on the web build)
	var file := LOCAL + name + ".pck"
	var fa := FileAccess.open(file, FileAccess.WRITE)
	if fa == null:
		push_warning("content pack %s: cannot write %s (%s)" % [name, file, error_string(FileAccess.get_open_error())])
		return false
	fa.store_buffer(bytes)
	fa.flush()
	var written := fa.get_error() == OK and fa.get_length() == bytes.size()
	fa.close()
	if not written:
		return false
	print("[packs] %s: %d bytes" % [name, (done[3] as PackedByteArray).size()])      # (browser checks read this line)
	if not ProjectSettings.load_resource_pack(file):
		push_warning("content pack %s: could not be mounted" % name)
		return false
	_mounted[name] = true
	return true


## The car the race will put beside the player: the computer rival (as main._add_rival picks it) or
## the other online player's car.
static func other_car_id() -> String:
	if GameConfig.online:
		var link := NetLink.get_link(Engine.get_main_loop() as SceneTree)
		return String(link.room.peer.get("car", "")) if link != null and link.is_open() else ""
	if GameConfig.versus <= 0 or GameConfig.rally:
		return ""
	var track_i := 0
	var tracks := TrackCatalog.all()
	for i in tracks.size():
		if tracks[i]["id"] == GameConfig.track_id:
			track_i = i
	return String(Rival.pick_def(CarCatalog.get_def(GameConfig.car_id), track_i + (1 if GameConfig.reverse else 0))["id"])


## Every way into a race goes through here: fetch what it needs behind the loading card, then load it.
static func go_to_race(tree: SceneTree, scene: String, subtitle: String) -> void:
	if tree.root.has_node(LoadingOverlay.NODE_NAME):
		return
	var o := LoadingOverlay.open(tree, subtitle)
	WebBridge.finish_launch()
	var need := for_race(GameConfig.track_id, GameConfig.reverse, GameConfig.car_id, other_car_id())
	while not need.is_empty():
		o.download_state(false)
		var ok := await ensure(tree, need, func(f: float) -> void:
			o.set_subtitle(Loc.t("Downloading course data  %d%%") % int(f * 100.0)), o)
		# Release the launcher's pending course even when a shared pack failed first.
		if not ok:
			WebBridge.mark_startup("pack_cancelled" if o.cancelled else "pack_error")
		if not ok and not o.cancelled:
			o.download_state(true)
			await o.decided
		if o.cancelled:
			for name in need:
				var selection: CoursePrefetch = _loading.get(name)
				if selection != null:
					selection.cancelled = true
			# A deep link bypassed menu construction. Rebuild it without reapplying the URL.
			MountainSeries.leave()
			GameConfig.query_applied = true
			GameConfig.clear_daily()
			GameConfig.menu_page = 7 if GameConfig.online else 1
			if GameConfig.online:
				var link := NetLink.get_link(tree)
				if link != null:
					link.leave()
					ControlPrefs.load_saved(true)
			o.queue_free()
			tree.change_scene_to_file("res://game/scenes/menus/menu.tscn")
			return
		if ok:
			break
	o.building()
	WebBridge.mark_startup("packs")
	await tree.process_frame
	await tree.process_frame
	tree.change_scene_to_file(scene)
