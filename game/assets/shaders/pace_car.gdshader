shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_always, cull_back, shadows_disabled;

// The replay uses the real model. Darker vertical panels and the soft horizon
// identify the roof line without adding an outline pass or obscuring the road.
uniform float strength : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	if (strength < 0.001) {
		discard;
	}
	float sky = dot(NORMAL, VIEW_MATRIX[1].xyz);
	float roll = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge = roll * roll;
	float glass = smoothstep(-0.08, 0.74, sky);
	vec3 panel = mix(vec3(0.025, 0.20, 0.32), vec3(0.16, 0.67, 0.81), glass);
	float line = 1.0 - smoothstep(0.0, 0.13, abs(sky - 0.27));
	ALBEDO = mix(panel, vec3(0.54, 0.97, 1.0), min(0.95, edge + 0.46 * line));
	ALPHA = strength * (0.57 + 0.33 * glass + 0.51 * edge);
}
