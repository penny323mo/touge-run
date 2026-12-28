shader_type spatial;
render_mode unshaded, cull_disabled;
// One complete retroreflective arrow. Positive curvature puts a left arrow on the right rail.
uniform float dir = 1.0;
void fragment() {
	vec2 p = UV - 0.5;
	float x = p.x * dir;
	float y = abs(p.y);
	float stroke = abs(x - y * 0.89 + 0.19) - 0.17;
	float d = max(stroke, y - 0.426);
	float aa = max(fwidth(d) * 0.5, 0.0001);
	float ink = 1.0 - smoothstep(-aa, aa, d);
	// Rolled rim, filtered independently so it recedes cleanly at a distance.
	float edge = max(abs(x), y);
	float rim = 1.0 - smoothstep(0.0, max(0.016, fwidth(edge)), 0.5 - edge);
	vec3 panel = mix(vec3(0.025, 0.032, 0.039), vec3(0.32, 0.34, 0.35), rim);
	ALBEDO = mix(panel, vec3(1.0, 0.77, 0.035), ink);
}
