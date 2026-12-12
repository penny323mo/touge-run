class_name LoadingOverlay
extends CanvasLayer
## Full-screen "LOADING" card. Put on the tree ROOT when START is pressed, so it is drawn before the
## (synchronous) course build and survives the scene change; main.gd removes it once the course has been
## drawn and its shaders warmed up. Without it the menu just froze for seconds on a phone.

const NODE_NAME := "LoadingOverlay"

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


func _build(subtitle: String) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(root)
	var bg := ColorRect.new()
	bg.color = UiStyle.INK
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(box)
	_label = Label.new()
	_label.text = Loc.t("LOADING")
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override("font_size", 34)
	_label.add_theme_color_override("font_color", Color.WHITE)
	box.add_child(_label)
	var bar := ColorRect.new()
	bar.color = UiStyle.ACCENT
	bar.custom_minimum_size = Vector2(180, 4)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(bar)
	if subtitle != "":
		var sub := Label.new()
		sub.text = subtitle
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 18)
		sub.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
		box.add_child(sub)


	_sub = Label.new()
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.add_theme_font_size_override("font_size", 23)
	box.add_child(_sub)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 26)
	box.add_child(actions)
	for b: Button in [_back, _retry]:
		b.custom_minimum_size = Vector2(250, 78)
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
	_back.hide()
	_retry.hide()
	set_subtitle("")


func _process(delta: float) -> void:
	_dots = fmod(_dots + delta * 2.5, 4.0)
	if _label != null and not failed:
		_label.text = Loc.t("LOADING") + ".".repeat(int(_dots))
