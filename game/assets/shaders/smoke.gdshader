shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Tyre smoke / snow spray puff. Only the particle's ALPHA is taken from its colour: a particle whose
// colour has not been written yet (first frame after emission starts) arrives as black, and with a
// vertex-colour albedo that showed as a black square at the wheel.
uniform sampler2D tex : source_color, filter_linear, repeat_disable;
uniform vec3 tint : source_color = vec3(0.93, 0.93, 0.95);
uniform float max_alpha = 0.4;
void vertex() {
	// camera-facing quad that keeps the particle's scale
	mat4 world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	world = world * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * world;
}
void fragment() {
	ALBEDO = tint;
	ALPHA = min(COLOR.a, max_alpha) * texture(tex, UV).a;
}
