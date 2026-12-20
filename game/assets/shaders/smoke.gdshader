shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Tyre smoke / snow spray puff. Only the particle's ALPHA is taken from its colour: a particle whose
// colour has not been written yet (first frame after emission starts) arrives as black, and with a
// vertex-colour albedo that showed as a black square at the wheel.
// Billowing look (not a flat fog disc): a cauliflower-edged mask from layered noise, turned per
// particle, lit from above (lighter crown, darker underside) and denser in the core.
uniform sampler2D tex : source_color, filter_linear, repeat_disable;      // soft round falloff
uniform sampler2D billow : filter_linear, repeat_enable;                 // tiling noise
uniform vec3 tint : source_color = vec3(0.93, 0.93, 0.95);
uniform float max_alpha = 0.4;
uniform float wake = 0.0;
uniform float shade = 0.35;          // how much darker the underside is
varying float seed;
void vertex() {
	seed = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	// camera-facing quad that keeps the particle's scale
	mat4 world = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	world = world * mat4(vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0), vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
		vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * world;
}
void fragment() {
	vec2 c = UV - 0.5;
	float a = seed * 6.2831;
	vec2 r = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * c;
	float n = texture(billow, r * 0.9 + seed * 7.3).r * 0.65 + texture(billow, r * 2.1 + seed * 3.1).r * 0.35;
	float radial = texture(tex, UV).a;
	// lumpy edge: the noise eats into the falloff, the core stays solid
	float puff = smoothstep(0.18, 0.62, radial * (0.55 + n * 0.9));
	// Dry smoke is sheared by the passing air. Keep the diffuse skirt and
	// vary density through the core, avoiding equally spaced white discs.
	float haze = radial * (0.26 + 1.08 * n);
	float body = mix(puff, haze, wake);
	float light = mix(1.0 - shade, 1.08, clamp(0.5 - c.y * 1.4 + (n - 0.5) * 0.6, 0.0, 1.0));
	ALBEDO = tint * light;
	ALPHA = min(COLOR.a, max_alpha) * body;
}
