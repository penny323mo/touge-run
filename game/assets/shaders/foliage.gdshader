shader_type spatial;
render_mode unshaded, cull_disabled;
// Alpha-scissor leaf cards with wrapped (half-Lambert) sun shading so back faces never go black.
uniform sampler2D tex : source_color, filter_linear_mipmap, repeat_disable;
uniform vec3 sun_dir = vec3(0.37, 0.77, 0.53);   // world space, towards the sun
uniform bool golden_hour = false;
uniform vec3 tone = vec3(1.0, 1.0, 1.0);
uniform float frost = 0.0;               // 0..1 snow dusting
uniform float blossom = 0.0;             // 1 = cherry in bloom: the leaves turn to pale pink blossom, the wood stays
uniform float wrap_min = 0.42;
uniform float wrap_gain = 0.78;
uniform vec3 shade_tint = vec3(1.0);
varying vec3 leaf_light;
uniform float sway = 0.014;              // wind: sideways lean of the card top as a fraction of its height
void vertex() {
	vec3 wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float sun_face = dot(wn, normalize(sun_dir)) * 0.5 + 0.5;
	float shelter = (1.0 - smoothstep(0.12, 0.84, sun_face)) * mix(0.65, 1.0, UV.y);
	leaf_light = mix(vec3(1.0), shade_tint, shelter) * (wrap_min + wrap_gain * sun_face);
	// Wind sway: the base stays planted, the crown leans. Phase comes from the instance position so
	// neighbouring trees do not move in step.
	vec3 origin = MODEL_MATRIX[3].xyz;
	float phase = origin.x * 0.37 + origin.z * 0.23;
	float lift = 1.0 - UV.y;
	if (golden_hour) {
		// Backlit crown edges transmit warm light. The shaded trunk remains cool.
		vec3 toward_tree = normalize((MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - CAMERA_POSITION_WORLD);
		float rim = smoothstep(0.68, 1.0, dot(toward_tree, sun_dir)) * smoothstep(0.27, 0.96, lift);
		leaf_light = leaf_light * vec3(0.77, 0.76, 0.86) + vec3(0.8, 0.39, 0.11) * rim;
	}
	float gust = sin(TIME * 1.1 + phase) + 0.45 * sin(TIME * 2.7 + phase * 1.7);
	VERTEX.x += gust * sway * VERTEX.y * lift;
	VERTEX.z += cos(TIME * 0.9 + phase) * sway * 0.6 * VERTEX.y * lift;
}
void fragment() {
	vec4 t = texture(tex, UV);
	float depth = mix(0.53, 1.0, smoothstep(0.0, 0.86, 1.0 - UV.y));          // darker towards the bottom of each card
	vec3 c = t.rgb * COLOR.rgb * tone;
	// blossom: wherever the scan is leaf-green, paint pink instead (lighter on the sunlit clusters)
	float leaf = smoothstep(-0.02, 0.06, t.g - t.r) * blossom;
	float tl = dot(t.rgb, vec3(0.3, 0.55, 0.15));
	vec3 pink = mix(vec3(0.86, 0.42, 0.56), vec3(1.0, 0.86, 0.9), smoothstep(0.08, 0.5, tl)) * (0.55 + tl * 1.5);
	c = mix(c, pink * mix(vec3(1.0), COLOR.rgb, 0.45) * tone, leaf);     // tone: the light of the hour (dark at night)
	float lum = dot(c, vec3(0.3, 0.55, 0.15));
	c = mix(c, vec3(0.86, 0.9, 0.96) * clamp(lum * 2.6, 0.35, 1.0), frost * smoothstep(0.1, 0.5, lum + (1.0 - UV.y) * 0.25));
	// Desaturate shadowed foliage without bleaching the spring blossom.
	float grey = dot(c, vec3(0.27, 0.63, 0.1));
	ALBEDO = mix(c, vec3(grey), 0.12 * (1.0 - blossom)) * leaf_light * depth;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.33;
}
