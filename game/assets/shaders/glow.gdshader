shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// Soft additive disc (lamp light pools on the road, lamp halos).
uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.4);
uniform float strength = 0.5;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float a = pow(clamp(1.0 - d, 0.0, 1.0), 2.0);
	// Additive fog also lights the transparent corners of the square. Fade just
	// the pool with distance to keep the haze off the rest of the road.
	ALBEDO = tint * a * strength * (1.0 - smoothstep(30.0, 90.0, length(VERTEX)));
}
