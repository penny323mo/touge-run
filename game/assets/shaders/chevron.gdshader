shader_type spatial;
render_mode unshaded, cull_disabled;
// Hairpin warning board: yellow chevrons on black. dir = +1 points right, -1 points left.
uniform float dir = 1.0;
void fragment() {
	float u = UV.x * dir;
	float v = abs(UV.y - 0.5);
	float c = step(0.5, fract(u * 2.0 - v * 1.6));
	ALBEDO = mix(vec3(0.03), vec3(1.0, 0.78, 0.05), c) * 0.9;
}
