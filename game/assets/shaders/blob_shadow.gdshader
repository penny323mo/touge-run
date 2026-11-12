shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Soft contact shadow under the car (cheap stand-in for real-time shadows on mobile).
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float d = length(p * vec2(1.0, 1.0));
	ALBEDO = vec3(0.0);
	ALPHA = 0.42 * pow(clamp(1.0 - d, 0.0, 1.0), 1.3);
}
