shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Soft contact shadow under the car (cheap stand-in for real-time shadows on mobile).
uniform vec2 wheel_centre = vec2(0.635, 0.535);
void fragment() {
	// Rounded box, not a disc: dark under the floor pan, fading out just past the body outline, so
	// the car sits on the road instead of hovering over a grey smudge.
	vec2 p = abs((UV - vec2(0.5)) * 2.0);
	vec2 q = max(p - vec2(0.42, 0.5), vec2(0.0)) / vec2(0.58, 0.5);
	float d = length(q);
	float soft = pow(clamp(1.0 - d, 0.0, 1.0), 1.6);
	ALBEDO = vec3(0.0);
	// Pair the soft floor shadow with a tighter footprint under each tyre.
	vec2 tyre = (p - wheel_centre) / vec2(0.16, 0.14);
	float contact = 1.0 - smoothstep(0.28, 1.0, length(tyre));
	ALPHA = max(0.76 * soft, 0.88 * contact);
}
