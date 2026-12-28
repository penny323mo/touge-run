shader_type spatial;
render_mode cull_disabled;
// The farthest blade is already below the ground when its cell is retired.
uniform vec3 tone;
uniform bool night;
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float distance_m = length(root - CAMERA_POSITION_WORLD);
	float fade = 1.0 - smoothstep(16.0, 30.0, distance_m);
	float gust = sin(dot(root.xz, vec2(0.47, 0.21)) + TIME * 1.5);
	VERTEX.xz += vec2(0.055, 0.025) * gust * UV.y;
	VERTEX.y = mix(-0.075, VERTEX.y, fade);
	NORMAL = vec3(0.0, 1.0, 0.0);
}
void fragment() {
	vec3 straw = mix(vec3(0.17, 0.26, 0.07), vec3(0.43, 0.41, 0.17), UV.x * UV.x);
	ALBEDO = straw * mix(0.61, 1.22, UV.y) * COLOR.rgb * (night ? vec3(1.0) : tone);
	// Thin blades transmit skylight even when facing away from the sun.
	EMISSION = straw * tone * (night ? 0.02 * UV.y : mix(0.63, 0.91, UV.y));
	ROUGHNESS = 0.97;
	SPECULAR = 0.02;
}
