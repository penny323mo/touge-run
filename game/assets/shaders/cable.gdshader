shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// The segment tangent rides in NORMAL. Give subpixel wires partial coverage
// instead of allowing a one-pixel staircase to flash across the sky.
varying float coverage;
void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD - VERTEX;
	float m = max(0.022, length(eye) * 0.002);
	VERTEX += normalize(cross(eye, NORMAL)) * UV.x * m;
	coverage = 0.022 / m;
}
void fragment() {
	ALBEDO = vec3(0.076, 0.085, 0.10);
	ALPHA = min(0.89, coverage) * (1.0 - smoothstep(72.0, 145.0, length(VERTEX)));
}
