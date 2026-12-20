shader_type spatial;
render_mode cull_disabled, unshaded, depth_draw_never;
// Pixel-filtered wire mesh. Fade the weave as soon as it becomes subpixel.
float wire(float coord, float width) {
	float aa = max(fwidth(coord), 0.001);
	float centre = abs(fract(coord + 0.5) - 0.5);
	return (1.0 - smoothstep(width, width + aa * 0.6, centre)) * min(1.0, width * 2.0 / aa);
}
void fragment() {
	float post = wire(UV.x / 4.0, 0.012);
	float rail = wire(UV.y, 0.015);
	vec2 mesh = vec2(UV.x, UV.y * 1.9) * 4.0;
	float weave = max(wire(mesh.x + mesh.y, 0.035), wire(mesh.x - mesh.y, 0.035));
	float fade = 1.0 - smoothstep(18.0, 75.0, length(VERTEX));
	ALBEDO = mix(vec3(0.16, 0.19, 0.22), vec3(0.46, 0.5, 0.54), rail);
	ALPHA = max(max(post, rail) * 0.94, weave * 0.6) * fade;
}
