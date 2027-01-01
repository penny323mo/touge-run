class_name WebBridge
extends Node
## Browser integration (web only; inert elsewhere):
##  - visibilitychange / pagehide / blur -> `interrupted` (pause + release all input, AC-010)
##  - orientation / resize -> `layout_changed` (re-read CSS safe-area insets, AC-011)
##  - publishes window.__tougeRun JSON (build, perf, telemetry, touch) for E2E evidence

signal interrupted(reason: String)
signal layout_changed
signal launch_requested(action: String)

var _callbacks: Array = []  # keep JavaScriptObject callbacks alive
var _window: JavaScriptObject
var enabled: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = OS.has_feature("web")
	if not enabled:
		return
	_window = JavaScriptBridge.get_interface("window")
	var doc: JavaScriptObject = JavaScriptBridge.get_interface("document")
	_listen(doc, "visibilitychange", func(_a: Array) -> void:
		if str(JavaScriptBridge.eval("document.visibilityState", true)) == "hidden":
			interrupted.emit("visibility_hidden"))
	_listen(_window, "pagehide", func(_a: Array) -> void: interrupted.emit("pagehide"))
	_listen(_window, "blur", func(_a: Array) -> void: interrupted.emit("blur"))
	_listen(_window, "resize", func(_a: Array) -> void: layout_changed.emit())
	_listen(_window, "orientationchange", func(_a: Array) -> void:
		interrupted.emit("orientationchange")
		layout_changed.emit())


func _listen(target: JavaScriptObject, ev: String, fn: Callable) -> void:
	var cb := JavaScriptBridge.create_callback(fn)
	_callbacks.append(cb)
	target.addEventListener(ev, cb)


## CSS px insets from env(safe-area-inset-*) measured by web/touge_shell.js.
func safe_area_css() -> Dictionary:
	if not enabled:
		return {}
	var s: Variant = JavaScriptBridge.eval("JSON.stringify(window.__tougeSafeArea ? window.__tougeSafeArea() : {})", true)
	var parsed: Variant = JSON.parse_string(str(s))
	return parsed if parsed is Dictionary else {}


func is_portrait() -> bool:
	if not enabled:
		var sz := DisplayServer.window_get_size()
		return ScreenFit.needs_rotate(sz.x, sz.y)
	# CSS px: an opened foldable held upright is wide enough to play; a phone held upright is not.
	return ScreenFit.needs_rotate(float(JavaScriptBridge.eval("window.innerWidth", true)), float(JavaScriptBridge.eval("window.innerHeight", true)))


func publish(data: Dictionary) -> void:
	if not enabled:
		return
	JavaScriptBridge.eval("window.__tougeRun = " + JSON.stringify(data) + ";", true)


## URL query parameter (web only), e.g. ?s=560 -> "560". Empty string if absent.
func query_param(key: String) -> String:
	if not enabled:
		return ""
	var v: Variant = JavaScriptBridge.eval("new URLSearchParams(window.location.search).get(%s) || ''" % JSON.stringify(key), true)
	return str(v)


## Tilt steering (web/touge_shell.js): start / stop listening to the motion sensor.
func tilt_enable(on: bool) -> void:
	if enabled:
		JavaScriptBridge.eval("window.__tougeTilt && window.__tougeTilt.%s();" % ("enable" if on else "disable"), true)


## "state,ax,ay,landscape" from the shell; "" where there is no browser.
func tilt_report() -> String:
	if not enabled:
		return ""
	return str(JavaScriptBridge.eval("window.__tougeTilt ? window.__tougeTilt.packed() : ''", true))


## The web launcher runs before WebAssembly. Its selection is consumed once,
## including when the player returns to the menu after a race or cancels a download.
func launch_choice(lang: String = "") -> String:
	if not enabled:
		return ""
	var action := str(JavaScriptBridge.eval("window.__tougeStartup ? window.__tougeStartup.take(%s) : ''" % JSON.stringify(lang), true))
	if action == "pending" and lang != "":
		_listen(_window, "touge-launch", func(_a: Array) -> void:
			launch_requested.emit.call_deferred(launch_choice()))
	return action


func showroom_ready() -> void:
	if enabled:
		JavaScriptBridge.eval("window.__tougeStartup && window.__tougeStartup.ready()", true)


func remember_language(lang: String) -> void:
	if enabled:
		JavaScriptBridge.eval("try { localStorage.setItem('touge-language', %s) } catch (_) {}" % JSON.stringify(lang), true)


# Godot writes user:// through an asynchronous filesystem on the web. Cache
# only this small display choice synchronously so that even an immediate reload
# can recover the last successful Apply. Never mirror the save or ghost data.
static var _touch_fade := -1


static func touch_fade(fallback: int) -> int:
	if not OS.has_feature("web"):
		return fallback
	if _touch_fade < 0:
		var saved: Variant = JavaScriptBridge.eval("(() => { try { return localStorage.getItem('touge-touch-fade') } catch (_) { return null } })()", true)
		if saved is String and saved.is_valid_int() and int(saved) >= 0 and int(saved) <= 100:
			_touch_fade = int(saved)
	return _touch_fade if _touch_fade >= 0 else fallback


static func remember_touch_fade(value: int) -> void:
	if OS.has_feature("web"):
		_touch_fade = clampi(value, 0, 100)
		JavaScriptBridge.eval("try { localStorage.setItem('touge-touch-fade', '%d') } catch (_) { try { localStorage.removeItem('touge-touch-fade') } catch (_) {} }" % _touch_fade, true)


static func finish_launch() -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__tougeStartup && window.__tougeStartup.close()", true)


## Keep the loading card's cancellation independent of whether the browser
## has returned a response yet. Optional when running with an older shell.
static func pack_download(pack: String, state: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__tougePackDownload?.(%s,%s)" % [JSON.stringify(pack), JSON.stringify(state)], true)


static func mark_startup(stage: String) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__tougeStartup && window.__tougeStartup.mark(%s)" % JSON.stringify(stage), true)
