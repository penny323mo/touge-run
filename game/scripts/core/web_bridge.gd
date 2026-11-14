class_name WebBridge
extends Node
## Browser integration (web only; inert elsewhere):
##  - visibilitychange / pagehide / blur -> `interrupted` (pause + release all input, AC-010)
##  - orientation / resize -> `layout_changed` (re-read CSS safe-area insets, AC-011)
##  - publishes window.__tougeRun JSON (build, perf, telemetry, touch) for E2E evidence

signal interrupted(reason: String)
signal layout_changed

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
