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
	vec3 straw = mix(vec3(0.085, 0.17, 0.04), vec3(0.42, 0.36, 0.12), UV.x * UV.x);
	ALBEDO = straw * mix(0.28, 1.27, UV.y) * COLOR.rgb * (night ? vec3(1.0) : tone);
	// Thin blades transmit skylight even when facing away from the sun.
	EMISSION = straw * tone * UV.y * (night ? 0.02 : 0.29);
	ROUGHNESS = 0.97;
	SPECULAR = 0.02;
}
