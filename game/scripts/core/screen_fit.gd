class_name ScreenFit
extends RefCounted
## Fits the game to screens that are not phone-wide: foldables opened flat (iPhone Duo inner display,
## about 1.42:1, in either orientation), tablets, squarish desktop windows. Pure functions + one
## `apply` that sets the window's content scale.
##
## The UI is authored for a 1280 x 720 canvas. On a squarer screen a fixed 1280-wide canvas would
## shrink every control (951 px wide -> 74 %); instead the reference width follows the aspect ratio
## down to MIN_REF_W, so controls keep their size and the extra room becomes height.

const REF_H := 720
const MAX_REF_W := 1280
const MIN_REF_W := 860
## Narrower than this (width / height) the 3D camera widens its vertical FOV to keep the road in view.
const FOV_REF_ASPECT := 1.4
const MAX_FOV := 94.0
## A tall window is still playable when it is this wide (CSS px) and not much taller than wide:
## an opened foldable held upright. A folded phone held upright is too narrow and must rotate.
const TALL_MIN_CSS_W := 600.0
const TALL_MIN_ASPECT := 0.68


## Canvas size the UI is laid out against for a window of the given pixel size.
static func ref_size(win_w: float, win_h: float) -> Vector2i:
	if win_w <= 0.0 or win_h <= 0.0:
		return Vector2i(MAX_REF_W, REF_H)
	return Vector2i(int(clampf(round(REF_H * win_w / win_h), MIN_REF_W, MAX_REF_W)), REF_H)


## True when the "rotate your phone" overlay is needed for a browser window of this CSS size.
static func needs_rotate(css_w: float, css_h: float) -> bool:
	if css_h <= css_w:
		return false
	return not (css_w >= TALL_MIN_CSS_W and css_w / css_h >= TALL_MIN_ASPECT)


## Vertical FOV to use on a viewport of `aspect` so the horizontal view is not narrower than it
## would be at FOV_REF_ASPECT with the designed `fov_v` (both in degrees).
static func fov_for_aspect(fov_v: float, aspect: float) -> float:
	if aspect >= FOV_REF_ASPECT or aspect <= 0.0:
		return fov_v
	var half_h := tan(deg_to_rad(fov_v) * 0.5) * FOV_REF_ASPECT
	return minf(rad_to_deg(2.0 * atan(half_h / aspect)), MAX_FOV)


## 0 for landscape screens, rising to 1 as the viewport becomes upright (aspect 1.15 -> 0.75).
static func tall_bias(aspect: float) -> float:
	return clampf((1.15 - aspect) / 0.4, 0.0, 1.0)


## Layouts switch to their stacked form on a canvas narrower than this.
static func is_tall_canvas(canvas: Vector2) -> bool:
	return canvas.x < canvas.y


static func apply(tree: SceneTree) -> void:
	var win := tree.root
	var px := DisplayServer.window_get_size()
	var want := ref_size(px.x, px.y)
	if win.content_scale_size != want:
		win.content_scale_size = want
