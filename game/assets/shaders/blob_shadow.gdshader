shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Soft contact shadow under the car (cheap stand-in for real-time shadows on mobile).
void fragment() {
	// Rounded box, not a disc: dark under the floor pan, fading out just past the body outline, so
	// the car sits on the road instead of hovering over a grey smudge.
	vec2 p = abs((UV - vec2(0.5)) * 2.0);
	vec2 q = max(p - vec2(0.42, 0.5), vec2(0.0)) / vec2(0.58, 0.5);
	float d = length(q);
	float soft = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	ALBEDO = vec3(0.0);
	ALPHA = 0.66 * soft;
}
