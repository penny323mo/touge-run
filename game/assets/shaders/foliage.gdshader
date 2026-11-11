shader_type spatial;
render_mode unshaded, cull_disabled;
// Alpha-scissor leaf cards with wrapped (half-Lambert) sun shading so back faces never go black.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sun_dir = vec3(0.37, 0.77, 0.53);   // world space, towards the sun
uniform vec3 tone = vec3(1.0, 1.0, 1.0);
uniform float wrap_min = 0.42;
uniform float wrap_gain = 0.78;
varying vec3 wn;
void vertex() {
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	vec4 t = texture(tex, UV);
	float l = dot(normalize(wn), normalize(sun_dir)) * 0.5 + 0.5;
	float depth = mix(0.72, 1.0, 1.0 - UV.y);          // darker towards the bottom of each card
	ALBEDO = t.rgb * COLOR.rgb * tone * (wrap_min + wrap_gain * l) * depth;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.33;
}
