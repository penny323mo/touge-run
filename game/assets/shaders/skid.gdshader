shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// Rubber laid on the road by a sliding tyre: dark, soft-edged across the strip, opacity per vertex.
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = COLOR.a;
}
